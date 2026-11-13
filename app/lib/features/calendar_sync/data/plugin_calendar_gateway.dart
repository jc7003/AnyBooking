import 'package:device_calendar_plus/device_calendar_plus.dart';

import '../domain/calendar_event_data.dart';
import '../domain/calendar_gateway.dart';

/// [CalendarGateway] 的實作：device_calendar_plus（docs/11 Q14）
class PluginCalendarGateway implements CalendarGateway {
  PluginCalendarGateway([DeviceCalendar? plugin])
    : _plugin = plugin ?? DeviceCalendar.instance;

  final DeviceCalendar _plugin;

  static CalendarPermission _map(CalendarPermissionStatus status) =>
      status == CalendarPermissionStatus.granted
      ? CalendarPermission.granted
      : CalendarPermission.denied;

  @override
  Future<CalendarPermission> permission() async =>
      _map(await _plugin.hasPermissions());

  /// 需要完整權限：判斷事件是否還在、更新、刪除都要讀取行事曆
  @override
  Future<CalendarPermission> requestPermission() async =>
      _map(await _plugin.requestPermissions());

  @override
  Future<void> openSettings() => _plugin.openAppSettings();

  @override
  Future<List<DeviceCalendarInfo>> writableCalendars() async => [
    for (final c in await _plugin.listCalendars())
      if (!c.readOnly)
        DeviceCalendarInfo(
          id: c.id,
          name: c.name,
          accountName: c.accountName,
          isPrimary: c.isPrimary,
        ),
  ];

  @override
  Future<String> createEvent(CalendarEventData event, {String? calendarId}) =>
      _plugin.createEvent(
        calendarId: calendarId,
        title: event.title,
        // 外掛回傳的時間是手機當地時間；事件是「時間點」，用當地時間傳入不會改變時刻
        startDate: event.startsAt.toLocal(),
        endDate: event.endsAt.toLocal(),
        description: event.description,
        location: event.location,
        reminders: event.reminders.isEmpty ? null : event.reminders,
      );

  @override
  Future<void> updateEvent(String eventId, CalendarEventData event) =>
      _plugin.updateEvent(
        instanceId: eventId,
        title: event.title,
        startDate: event.startsAt.toLocal(),
        endDate: event.endsAt.toLocal(),
        description: _patch(event.description),
        location: _patch(event.location),
      );

  static Patch<String> _patch(String? value) =>
      value == null ? const Patch.clear() : Patch.set(value);

  @override
  Future<void> deleteEvent(String eventId) async {
    try {
      await _plugin.deleteEvent(instanceId: eventId);
    } on DeviceCalendarException catch (e) {
      if (e.errorCode != DeviceCalendarError.notFound) rethrow;
    }
  }

  /// 使用者在行事曆 App 刪除後，Android 可能暫時保留為「已取消」狀態
  @override
  Future<bool> eventExists(String eventId) async {
    final event = await _plugin.getEvent(eventId);
    return event != null && event.status != EventStatus.canceled;
  }
}
