import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/time/shop_time.dart';
import '../../../chat/data/chat_repository.dart';
import '../../../shop/data/shop_repository.dart';
import '../../data/time_off_repository.dart';
import '../../domain/time_off.dart';
import '../../domain/time_off_range.dart';
import '../list/time_off_list_view_model.dart';

part 'new_time_off_view_model.freezed.dart';
part 'new_time_off_view_model.g.dart';

enum TimeOffStep {
  /// 填寫期間與原因
  form,

  /// 列出會被取消的預約，填寫給客人的訊息
  review,

  /// 已請假並取消預約：列出已通知的客人
  done,
}

/// [NewTimeOffViewModel.next] 的結果
enum TimeOffNext { invalidRange, noneAffected, review, failed }

@freezed
abstract class NewTimeOffState with _$NewTimeOffState {
  const factory NewTimeOffState({
    required String shopId,
    required String timezone,
    required TimeOffDraft draft,
    @Default(TimeOffStep.form) TimeOffStep step,

    /// 預覽時的實際期間（UTC）
    DateTime? start,
    DateTime? end,
    @Default(<AffectedBooking>[]) List<AffectedBooking> affected,

    /// 完成後：被取消的預約
    @Default(<AffectedBooking>[]) List<AffectedBooking> cancelled,
    @Default(false) bool isBusy,
    AppErrorCode? error,
  }) = _NewTimeOffState;
}

/// M10 新增請假（/merchant/time-off/new，docs/08 §2、docs/09 §3.8）
@riverpod
class NewTimeOffViewModel extends _$NewTimeOffViewModel {
  TimeOffRepository get _repository => ref.read(timeOffRepositoryProvider);

  @override
  Future<NewTimeOffState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    final today = shopToday(ref.read(clockProvider)(), shop.timezone);
    return NewTimeOffState(
      shopId: shop.id,
      timezone: shop.timezone,
      draft: TimeOffDraft(allDay: true, startDate: today, endDate: today),
    );
  }

  NewTimeOffState? get _current => state.value;

  void _set(NewTimeOffState next) {
    if (ref.mounted) state = AsyncData(next);
  }

  void updateDraft(TimeOffDraft draft) {
    final current = _current;
    if (current == null) return;
    // 開始日改到結束日之後時，結束日跟著移動
    final fixed = draft.endDate.isBefore(draft.startDate)
        ? draft.copyWith(endDate: draft.startDate)
        : draft;
    _set(current.copyWith(draft: fixed, error: null));
  }

  /// [下一步]：計算期間並預覽受影響的預約
  Future<TimeOffNext> next() async {
    final current = _current;
    if (current == null || current.isBusy) return TimeOffNext.failed;
    final range = timeOffRange(
      current.draft,
      current.timezone,
      ref.read(clockProvider)(),
    );
    if (range == null) return TimeOffNext.invalidRange;
    _set(current.copyWith(isBusy: true, error: null));
    try {
      final affected = await _repository.preview(range.start, range.end);
      _set(
        current.copyWith(
          start: range.start,
          end: range.end,
          affected: affected,
          step: affected.isEmpty ? TimeOffStep.form : TimeOffStep.review,
          isBusy: false,
        ),
      );
      return affected.isEmpty ? TimeOffNext.noneAffected : TimeOffNext.review;
    } on AppException catch (e) {
      _set(current.copyWith(isBusy: false, error: e.code));
      return TimeOffNext.failed;
    }
  }

  /// 回到表單修改期間
  void backToForm() {
    final current = _current;
    if (current != null) {
      _set(current.copyWith(step: TimeOffStep.form, error: null));
    }
  }

  /// 建立請假。有受影響的預約時 [message] 必填（給客人的訊息）。成功回傳 true
  Future<bool> create({String? reason, String? message}) async {
    final current = _current;
    final start = current?.start;
    final end = current?.end;
    if (current == null || start == null || end == null || current.isBusy) {
      return false;
    }
    final text = message?.trim() ?? '';
    if (current.affected.isNotEmpty && text.isEmpty) {
      _set(current.copyWith(error: AppErrorCode.reasonRequired));
      return false;
    }
    _set(current.copyWith(isBusy: true, error: null));
    try {
      final trimmedReason = reason?.trim() ?? '';
      final result = await _repository.create(
        start,
        end,
        reason: trimmedReason.isEmpty ? null : trimmedReason,
        messageToCustomers: text.isEmpty ? null : text,
      );
      final ids = result.cancelledBookingIds.toSet();
      _set(
        current.copyWith(
          isBusy: false,
          step: ids.isEmpty ? current.step : TimeOffStep.done,
          cancelled: [
            for (final b in current.affected)
              if (ids.contains(b.id)) b,
          ],
        ),
      );
      ref.invalidate(timeOffListViewModelProvider);
      return true;
    } on AppException catch (e) {
      _set(current.copyWith(isBusy: false, error: e.code));
      return false;
    }
  }

  /// 完成畫面的 [傳訊息]：這位客人與自己店的對話 id
  Future<String?> conversationWith(String customerId) async {
    final current = _current;
    if (current == null) return null;
    try {
      final conversation = await ref
          .read(chatRepositoryProvider)
          .findConversation(shopId: current.shopId, customerId: customerId);
      if (conversation == null) {
        throw const AppException(AppErrorCode.notFound);
      }
      return conversation.id;
    } on AppException catch (e) {
      _set((_current ?? current).copyWith(error: e.code));
      return null;
    }
  }
}
