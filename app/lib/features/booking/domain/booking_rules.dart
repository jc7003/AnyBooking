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
