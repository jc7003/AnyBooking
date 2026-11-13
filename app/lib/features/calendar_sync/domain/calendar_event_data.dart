/// 要寫入手機行事曆的事件內容（docs/07 §3.3）
class CalendarEventData {
  const CalendarEventData({
    required this.title,
    required this.startsAt,
    required this.endsAt,
    this.location,
    this.description,
    this.reminders = const [],
  });

  final String title;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? location;
  final String? description;

  /// 開始前多久提醒
  final List<Duration> reminders;
}

/// 一筆要同步的預約
class CalendarSyncTarget {
  const CalendarSyncTarget({required this.bookingId, required this.event});

  final String bookingId;
  final CalendarEventData event;
}
