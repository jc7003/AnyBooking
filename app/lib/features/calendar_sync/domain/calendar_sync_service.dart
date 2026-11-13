import 'calendar_event_data.dart';
import 'calendar_gateway.dart';
import 'calendar_sync_entry.dart';

/// 同步邏輯（docs/07 §3.2）。只依賴 [CalendarGateway]，以假的實作做單元測試。
///
/// [entries] 是目前的對照表（booking_id → entry），回傳更新後的對照表，
/// 由呼叫端存回手機本地。
class CalendarSyncService {
  const CalendarSyncService(this._calendar);

  final CalendarGateway _calendar;

  /// [targets]：自己的（以及自己店的）已確認、尚未結束的預約
  Future<Map<String, CalendarSyncEntry>> sync({
    required List<CalendarSyncTarget> targets,
    required Map<String, CalendarSyncEntry> entries,
    required bool autoSync,
    required String? calendarId,
    required DateTime now,
  }) async {
    if (await _calendar.permission() != CalendarPermission.granted) {
      return entries;
    }
    final result = {...entries};
    final targetIds = {for (final t in targets) t.bookingId};

    for (final target in targets) {
      final entry = result[target.bookingId];
      final event = target.event;
      if (entry == null) {
        // 未啟用自動同步時不新增，只處理對照表中手動加入的事件
        if (!autoSync) continue;
        final eventId = await _calendar.createEvent(
          event,
          calendarId: calendarId,
        );
        result[target.bookingId] = CalendarSyncEntry(
          eventId: eventId,
          startsAt: event.startsAt,
          endsAt: event.endsAt,
          syncedAt: now,
        );
      } else if (entry.userRemoved) {
        continue;
      } else if (!await _calendar.eventExists(entry.eventId)) {
        // 使用者手動刪除：記下來，之後不再新增
        result[target.bookingId] = entry.copyWith(userRemoved: true);
      } else if (!entry.startsAt.isAtSameMomentAs(event.startsAt) ||
          !entry.endsAt.isAtSameMomentAs(event.endsAt)) {
        // 改期
        await _calendar.updateEvent(entry.eventId, event);
        result[target.bookingId] = entry.copyWith(
          startsAt: event.startsAt,
          endsAt: event.endsAt,
          syncedAt: now,
        );
      }
    }

    for (final bookingId in entries.keys) {
      if (targetIds.contains(bookingId)) continue;
      final entry = entries[bookingId]!;
      // 已結束的預約：保留行事曆事件，只移除對照表
      // 尚未結束（取消等）：刪除行事曆事件
      if (entry.endsAt.isAfter(now) && !entry.userRemoved) {
        await _calendar.deleteEvent(entry.eventId);
      }
      result.remove(bookingId);
    }
    return result;
  }

  /// 預約詳情的手動加入（docs/07 §3.6）。沒有權限時回傳 null
  Future<CalendarSyncEntry?> addManually(
    CalendarSyncTarget target, {
    required String? calendarId,
    required DateTime now,
  }) async {
    if (await _calendar.permission() != CalendarPermission.granted &&
        await _calendar.requestPermission() != CalendarPermission.granted) {
      return null;
    }
    final eventId = await _calendar.createEvent(
      target.event,
      calendarId: calendarId,
    );
    return CalendarSyncEntry(
      eventId: eventId,
      startsAt: target.event.startsAt,
      endsAt: target.event.endsAt,
      syncedAt: now,
      manual: true,
    );
  }
}
