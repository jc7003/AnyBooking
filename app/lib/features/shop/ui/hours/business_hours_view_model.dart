import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../data/business_hours_repository.dart';
import '../../data/shop_repository.dart';
import '../../domain/business_hours.dart';

part 'business_hours_view_model.freezed.dart';
part 'business_hours_view_model.g.dart';

@freezed
abstract class BusinessHoursState with _$BusinessHoursState {
  const BusinessHoursState._();

  const factory BusinessHoursState({
    /// 資料庫中的時段
    required WeekHours saved,

    /// 編輯中的時段（按「儲存」才送出）
    required WeekHours draft,
    @Default(false) bool isSaving,
    AppErrorCode? error,

    /// 每次儲存成功 +1，View 用來顯示「已儲存」
    @Default(0) int savedCount,
  }) = _BusinessHoursState;

  bool get isDirty => draft != saved;
  bool get canSave => isDirty && draft.isValid && !isSaving;
}

/// M07 營業時間：每天多個時段、套用到其他天（docs/09 §3.5）。
/// 編輯都在記憶體中的 draft 進行，按「儲存」才一次送出整週。
@riverpod
class BusinessHoursViewModel extends _$BusinessHoursViewModel {
  @override
  Future<BusinessHoursState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    final hours = await ref
        .read(businessHoursRepositoryProvider)
        .fetch(shop.id);
    return BusinessHoursState(saved: hours, draft: hours);
  }

  void _editDraft(WeekHours Function(WeekHours draft) change) {
    final current = state.value;
    if (current == null || current.isSaving) return;
    state = AsyncData(
      current.copyWith(draft: change(current.draft), error: null),
    );
  }

  void addRange(int weekday) => _editDraft((draft) {
    final next = draft.suggestNext(weekday);
    if (next == null) return draft;
    return draft.withDay(weekday, [...draft.of(weekday), next]);
  });

  void removeRange(int weekday, int index) => _editDraft(
    (draft) => draft.withDay(weekday, [...draft.of(weekday)]..removeAt(index)),
  );

  void updateRange(int weekday, int index, {int? open, int? close}) =>
      _editDraft((draft) {
        final ranges = [...draft.of(weekday)];
        final range = ranges[index];
        ranges[index] = range.copyWith(
          open: open ?? range.open,
          close: close ?? range.close,
        );
        return draft.withDay(weekday, ranges);
      });

  void copyDay(int from, Iterable<int> targets) =>
      _editDraft((draft) => draft.copyDay(from, targets));

  Future<void> save() async {
    final current = state.value;
    if (current == null || !current.canSave) return;
    state = AsyncData(current.copyWith(isSaving: true, error: null));
    try {
      final saved = await ref
          .read(businessHoursRepositoryProvider)
          .save(current.draft);
      if (!ref.mounted) return;
      state = AsyncData(
        current.copyWith(
          saved: saved,
          draft: saved,
          isSaving: false,
          savedCount: current.savedCount + 1,
        ),
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = AsyncData(current.copyWith(isSaving: false, error: e.code));
    }
  }
}
