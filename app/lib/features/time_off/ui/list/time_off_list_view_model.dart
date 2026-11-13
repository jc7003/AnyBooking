import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/time/clock.dart';
import '../../../shop/data/shop_repository.dart';
import '../../data/time_off_repository.dart';
import '../../domain/time_off.dart';

part 'time_off_list_view_model.freezed.dart';
part 'time_off_list_view_model.g.dart';

@freezed
abstract class TimeOffListState with _$TimeOffListState {
  const factory TimeOffListState({
    required String timezone,
    required List<TimeOff> items,
    AppErrorCode? error,
  }) = _TimeOffListState;
}

/// 只能刪除尚未開始的請假（RLS 同樣限制）
bool canDeleteTimeOff(TimeOff t, DateTime now) => t.startsAt.isAfter(now);

/// M09 請假列表（/merchant/time-off，docs/09 §3.8）
@riverpod
class TimeOffListViewModel extends _$TimeOffListViewModel {
  @override
  Future<TimeOffListState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    final items = await ref
        .read(timeOffRepositoryProvider)
        .fetchUpcoming(shop.id, now: ref.read(clockProvider)());
    return TimeOffListState(timezone: shop.timezone, items: items);
  }

  Future<void> delete(String timeOffId) async {
    final current = state.value;
    if (current == null) return;
    try {
      await ref.read(timeOffRepositoryProvider).delete(timeOffId);
      if (!ref.mounted) return;
      state = AsyncData(
        current.copyWith(
          items: [
            for (final t in current.items)
              if (t.id != timeOffId) t,
          ],
          error: null,
        ),
      );
    } on AppException catch (e) {
      if (ref.mounted) state = AsyncData(current.copyWith(error: e.code));
    }
  }
}
