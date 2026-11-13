import 'calendar_event_data.dart';

enum CalendarPermission { granted, denied }

/// 手機上可寫入的行事曆
class DeviceCalendarInfo {
  const DeviceCalendarInfo({
    required this.id,
    required this.name,
    this.accountName,
    this.isPrimary = false,
  });

  final String id;
  final String name;
  final String? accountName;
  final bool isPrimary;
}

/// 手機行事曆的存取（實作：device_calendar_plus；測試用假的實作）
abstract interface class CalendarGateway {
  /// 目前的權限，不跳出詢問
  Future<CalendarPermission> permission();

  /// 要求權限（第一次會跳出系統詢問）
  Future<CalendarPermission> requestPermission();

  Future<void> openSettings();

  /// 可寫入的行事曆
  Future<List<DeviceCalendarInfo>> writableCalendars();

  /// 建立事件，回傳事件 id。[calendarId] 為 null 時寫入預設行事曆
  Future<String> createEvent(CalendarEventData event, {String? calendarId});

  Future<void> updateEvent(String eventId, CalendarEventData event);

  /// 事件不存在時不視為錯誤
  Future<void> deleteEvent(String eventId);

  /// 事件是否還在（使用者可能在行事曆 App 手動刪除）
  Future<bool> eventExists(String eventId);
}
