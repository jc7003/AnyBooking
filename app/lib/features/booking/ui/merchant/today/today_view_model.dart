import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../../core/error/app_error_code.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/time/clock.dart';
import '../../../../../core/time/shop_time.dart';
import '../../../../shop/data/business_hours_repository.dart';
import '../../../../shop/data/shop_repository.dart';
import '../../../../shop/domain/shop.dart';
import '../../../data/booking_realtime.dart';
import '../../../data/booking_repository.dart';
import '../../../domain/booking.dart';
import '../../../domain/booking_rules.dart';
import '../../../domain/day_timeline.dart';
import '../merchant_refresh.dart';

part 'today_view_model.freezed.dart';
part 'today_view_model.g.dart';

@freezed
abstract class TodayState with _$TodayState {
  const factory TodayState({
    required Shop shop,

    /// 店家時區的今天
    required DateTime today,

    /// 待確認（所有日期），依期限排序
    required List<Booking> pending,
    required List<TimelineItem> timeline,

    /// 客人 id → 名稱
    required Map<String, String> customerNames,

    /// 正在確認／拒絕的預約
    @Default({}) Set<String> busyIds,
    AppErrorCode? error,
  }) = _TodayState;
}

/// M02 今日：待確認（依期限排序、倒數）＋今日行程時間軸（docs/09 §3.2）
@riverpod
class TodayViewModel extends _$TodayViewModel {
  @override
  Future<TodayState> build() {
    // 新預約、客人取消等變化時重新查詢（docs/02 §3.1）
    ref.listen(shopBookingChangesProvider, (_, next) {
      if (next.hasValue) refresh();
    });
    return _load();
  }

  BookingRepository get _bookings => ref.read(bookingRepositoryProvider);

  Future<TodayState> _load() async {
    final shop = await fetchMyShopOrThrow(ref);
    final now = ref.read(clockProvider)();
    final today = shopToday(now, shop.timezone);
    final dayStart = shopDayStart(today, shop.timezone);
    final dayEnd = shopDayStart(
      today.add(const Duration(days: 1)),
      shop.timezone,
    );

    final pending = await _bookings.fetchForShop(
      shop.id,
      statuses: [BookingStatus.pending],
    );
    final todays = await _bookings.fetchForShop(
      shop.id,
      statuses: [BookingStatus.confirmed, BookingStatus.completed],
      from: dayStart,
      to: dayEnd,
    );
    final hours = await ref
        .read(businessHoursRepositoryProvider)
        .fetch(shop.id);
    final names = await _bookings.fetchCustomerNames([
      for (final b in [...pending, ...todays]) b.customerId,
    ]);

    return TodayState(
      shop: shop,
      today: today,
      pending: pendingForMerchant(pending, now),
      timeline: buildDayTimeline(
        bookings: todays,
        hours: hours.of(today.weekday),
        toShopTime: (t) => inShopTime(t, shop.timezone),
      ),
      customerNames: names,
    );
  }

  /// 下拉、回到前景時重新查詢
  Future<void> refresh() async {
    try {
      final next = await _load();
      if (ref.mounted) state = AsyncData(next);
    } on AppException catch (e) {
      final current = state.value;
      if (ref.mounted && current != null) {
        state = AsyncData(current.copyWith(error: e.code));
      }
    }
  }

  Future<bool> confirm(String bookingId) =>
      _run(bookingId, () => _bookings.confirm(bookingId));

  Future<bool> reject(String bookingId, String reason) {
    final trimmed = reason.trim();
    return _run(
      bookingId,
      () =>
          _bookings.reject(bookingId, reason: trimmed.isEmpty ? null : trimmed),
    );
  }

  /// 成功或失敗都重新查詢（INVALID_STATE 代表別人或系統已改變狀態）
  Future<bool> _run(String bookingId, Future<Booking> Function() action) async {
    final current = state.value;
    if (current == null || current.busyIds.contains(bookingId)) return false;
    state = AsyncData(
      current.copyWith(busyIds: {...current.busyIds, bookingId}, error: null),
    );
    AppErrorCode? error;
    try {
      await action();
    } on AppException catch (e) {
      error = e.code;
    }
    if (!ref.mounted) return error == null;
    invalidateMerchantBookings(ref, today: false);
    try {
      final next = await _load();
      if (ref.mounted) state = AsyncData(next.copyWith(error: error));
    } on AppException catch (e) {
      if (ref.mounted) {
        state = AsyncData(
          current.copyWith(
            busyIds: {...current.busyIds}..remove(bookingId),
            error: error ?? e.code,
          ),
        );
      }
    }
    return error == null;
  }
}
