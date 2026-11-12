import '../../shop/domain/business_hours.dart';
import 'booking.dart';

/// M02 今日行程的一列（docs/09 §3.2）
sealed class TimelineItem {
  const TimelineItem(this.startMinute);

  /// 店家時區當天 0 點起的分鐘數
  final int startMinute;
}

class TimelineBooking extends TimelineItem {
  const TimelineBooking(super.startMinute, this.booking);

  final Booking booking;
}

/// 營業時段之間的休息（例如午休）
class TimelineBreak extends TimelineItem {
  const TimelineBreak(super.startMinute, this.endMinute);

  final int endMinute;
}

/// 當天的預約（已確認、已完成）加上營業時段之間的休息，依時間排序
List<TimelineItem> buildDayTimeline({
  required Iterable<Booking> bookings,
  required List<HourRange> hours,
  required DateTime Function(DateTime) toShopTime,
}) {
  final sortedHours = [...hours]..sort((a, b) => a.open.compareTo(b.open));
  final items = <TimelineItem>[
    for (final b in bookings)
      if (b.status == BookingStatus.confirmed ||
          b.status == BookingStatus.completed)
        TimelineBooking(_minuteOfDay(toShopTime(b.startsAt)), b),
    for (var i = 0; i + 1 < sortedHours.length; i++)
      if (sortedHours[i].close < sortedHours[i + 1].open)
        TimelineBreak(sortedHours[i].close, sortedHours[i + 1].open),
  ];
  // 同一時間：休息排在預約前面
  items.sort((a, b) {
    final byTime = a.startMinute.compareTo(b.startMinute);
    if (byTime != 0) return byTime;
    return (a is TimelineBreak ? 0 : 1) - (b is TimelineBreak ? 0 : 1);
  });
  return items;
}

int _minuteOfDay(DateTime t) => t.hour * 60 + t.minute;
