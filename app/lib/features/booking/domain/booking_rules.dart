import 'booking.dart';

/// 客人可以取消：待確認或已確認，且尚未開始（docs/04 §2 T5、T6）
bool canCustomerCancel(Booking b, DateTime now) =>
    b.status.isActive && now.isBefore(b.startsAt);

/// 可以重新預約同一服務：已結束的預約，且服務還在（docs/09 §2.3）
bool canBookAgain(Booking b) =>
    b.serviceId != null &&
    const {
      BookingStatus.rejected,
      BookingStatus.expired,
      BookingStatus.cancelled,
      BookingStatus.completed,
    }.contains(b.status);

/// 即將到來：有效狀態且尚未結束，依開始時間由近到遠
List<Booking> upcomingBookings(Iterable<Booking> all, DateTime now) =>
    all.where((b) => b.status.isActive && b.endsAt.isAfter(now)).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

/// 過去：其他全部，依開始時間由新到舊
List<Booking> pastBookings(Iterable<Booking> all, DateTime now) =>
    all.where((b) => !(b.status.isActive && b.endsAt.isAfter(now))).toList()
      ..sort((a, b) => b.startsAt.compareTo(a.startsAt));

// ── 店家（docs/04 §2）────────────────────────────────────────

/// T2、T3：待確認且尚未逾時，可以確認或拒絕
bool canMerchantRespond(Booking b, DateTime now) =>
    b.status == BookingStatus.pending &&
    b.expiresAt != null &&
    now.isBefore(b.expiresAt!);

/// T7：已確認且尚未開始，可以取消（原因必填）
bool canMerchantCancel(Booking b, DateTime now) =>
    b.status == BookingStatus.confirmed && now.isBefore(b.startsAt);

/// T9：已確認或已完成，開始後～結束後 48 小時內可以標記未到場
bool canMarkNoShow(Booking b, DateTime now) =>
    (b.status == BookingStatus.confirmed ||
        b.status == BookingStatus.completed) &&
    !now.isBefore(b.startsAt) &&
    now.isBefore(b.endsAt.add(const Duration(hours: 48)));

/// 待確認：尚未逾時的，依期限由近到遠
List<Booking> pendingForMerchant(Iterable<Booking> all, DateTime now) =>
    all.where((b) => canMerchantRespond(b, now)).toList()
      ..sort((a, b) => a.expiresAt!.compareTo(b.expiresAt!));

/// M03 的三個分頁：待確認／即將到來（已確認且未結束）／過去（其餘，由新到舊）
({List<Booking> pending, List<Booking> upcoming, List<Booking> past})
splitForMerchant(Iterable<Booking> all, DateTime now) {
  final pending = pendingForMerchant(all, now);
  final upcoming =
      all
          .where(
            (b) => b.status == BookingStatus.confirmed && b.endsAt.isAfter(now),
          )
          .toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  final shown = {...pending, ...upcoming};
  final past = all.where((b) => !shown.contains(b)).toList()
    ..sort((a, b) => b.startsAt.compareTo(a.startsAt));
  return (pending: pending, upcoming: upcoming, past: past);
}
