import 'package:anybooking/features/calendar_sync/domain/calendar_event_data.dart';
import 'package:anybooking/features/calendar_sync/domain/calendar_gateway.dart';

/// 記憶體中的手機行事曆
class FakeCalendarGateway implements CalendarGateway {
  FakeCalendarGateway({this.granted = true, this.grantOnRequest = true});

  bool granted;
  bool grantOnRequest;
  final events = <String, CalendarEventData>{};
  final eventCalendars = <String, String?>{};
  final calls = <String>[];
  var calendars = const [
    DeviceCalendarInfo(id: 'c1', name: '個人', isPrimary: true),
    DeviceCalendarInfo(id: 'c2', name: '工作'),
  ];
  var _next = 0;

  /// 模擬使用者在行事曆 App 手動刪除
  void userDeletes(String eventId) => events.remove(eventId);

  @override
  Future<CalendarPermission> permission() async =>
      granted ? CalendarPermission.granted : CalendarPermission.denied;

  @override
  Future<CalendarPermission> requestPermission() async {
    calls.add('requestPermission');
    if (grantOnRequest) granted = true;
    return permission();
  }

  @override
  Future<void> openSettings() async => calls.add('openSettings');

  @override
  Future<List<DeviceCalendarInfo>> writableCalendars() async => calendars;

  @override
  Future<String> createEvent(
    CalendarEventData event, {
    String? calendarId,
  }) async {
    final id = 'e${++_next}';
    events[id] = event;
    eventCalendars[id] = calendarId;
    calls.add('create $id');
    return id;
  }

  @override
  Future<void> updateEvent(String eventId, CalendarEventData event) async {
    calls.add('update $eventId');
    events[eventId] = event;
  }

  @override
  Future<void> deleteEvent(String eventId) async {
    calls.add('delete $eventId');
    events.remove(eventId);
  }

  @override
  Future<bool> eventExists(String eventId) async => events.containsKey(eventId);
}
