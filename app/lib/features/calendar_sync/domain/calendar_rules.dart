import '../../booking/domain/booking.dart';
import 'calendar_sync_entry.dart';

/// 預約詳情是否顯示「加入行事曆」（docs/07 §3.6）：
/// 已確認、尚未結束，且不在對照表中（或已被使用者在行事曆 App 刪除）
bool canAddToCalendar(Booking b, CalendarSyncEntry? entry, DateTime now) =>
    b.status == BookingStatus.confirmed &&
    b.endsAt.isAfter(now) &&
    (entry == null || entry.userRemoved);
