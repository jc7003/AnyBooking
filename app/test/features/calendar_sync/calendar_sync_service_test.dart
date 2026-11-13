import 'package:anybooking/features/calendar_sync/domain/calendar_event_data.dart';
import 'package:anybooking/features/calendar_sync/domain/calendar_sync_entry.dart';
import 'package:anybooking/features/calendar_sync/domain/calendar_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_calendar_gateway.dart';

final now = DateTime.utc(2026, 11, 13, 2);

CalendarSyncTarget target(String id, {int day = 14, int hour = 6}) =>
    CalendarSyncTarget(
      bookingId: id,
      event: CalendarEventData(
        title: '剪髮 @ 阿哲理髮',
        startsAt: DateTime.utc(2026, 11, day, hour),
        endsAt: DateTime.utc(2026, 11, day, hour, 30),
      ),
    );

void main() {
  late FakeCalendarGateway calendar;
  late CalendarSyncService service;

  setUp(() {
    calendar = FakeCalendarGateway();
    service = CalendarSyncService(calendar);
  });

  Future<Map<String, CalendarSyncEntry>> sync(
    List<CalendarSyncTarget> targets, {
    Map<String, CalendarSyncEntry> entries = const {},
    bool autoSync = true,
    String? calendarId,
    DateTime? at,
  }) => service.sync(
    targets: targets,
    entries: entries,
    autoSync: autoSync,
    calendarId: calendarId,
    now: at ?? now,
  );

  test('adds confirmed bookings when auto sync is on', () async {
    final map = await sync([target('b1')], calendarId: 'c2');
    expect(map['b1']!.eventId, 'e1');
    expect(calendar.events['e1']!.title, '剪髮 @ 阿哲理髮');
    expect(calendar.eventCalendars['e1'], 'c2');
  });

  test('does not add new bookings when auto sync is off', () async {
    final map = await sync([target('b1')], autoSync: false);
    expect(map, isEmpty);
    expect(calendar.events, isEmpty);
  });

  test('does nothing without calendar permission', () async {
    calendar.granted = false;
    final map = await sync([target('b1')]);
    expect(map, isEmpty);
    expect(calendar.calls, isEmpty);
  });

  test('running again does not duplicate events', () async {
    final first = await sync([target('b1')]);
    final second = await sync([target('b1')], entries: first);
    expect(second, first);
    expect(calendar.events, hasLength(1));
  });

  test('updates the event when the booking moves', () async {
    final first = await sync([target('b1')]);
    final moved = await sync([target('b1', hour: 8)], entries: first);
    expect(calendar.calls.last, 'update e1');
    expect(calendar.events['e1']!.startsAt, DateTime.utc(2026, 11, 14, 8));
    expect(moved['b1']!.startsAt, DateTime.utc(2026, 11, 14, 8));
  });

  test('cancelled booking: deletes the event and the entry', () async {
    final first = await sync([target('b1')]);
    final after = await sync([], entries: first);
    expect(calendar.calls.last, 'delete e1');
    expect(after, isEmpty);
  });

  test('finished booking: keeps the event, removes the entry', () async {
    final first = await sync([target('b1')]);
    final after = await sync(
      [],
      entries: first,
      at: DateTime.utc(2026, 11, 14, 7),
    );
    expect(calendar.events, contains('e1'));
    expect(after, isEmpty);
  });

  test('event deleted by the user is never added back', () async {
    final first = await sync([target('b1')]);
    calendar.userDeletes('e1');

    final second = await sync([target('b1')], entries: first);
    expect(second['b1']!.userRemoved, isTrue);
    final third = await sync([target('b1')], entries: second);
    expect(third['b1']!.userRemoved, isTrue);
    expect(calendar.events, isEmpty);
    expect(calendar.calls.where((c) => c.startsWith('create')), hasLength(1));

    // 之後取消：不需要刪除，只移除對照表
    final cancelled = await sync([], entries: third);
    expect(cancelled, isEmpty);
    expect(calendar.calls.where((c) => c.startsWith('delete')), isEmpty);
  });

  test(
    'manually added events are kept in sync even with auto sync off',
    () async {
      final entry = await service.addManually(
        target('b1'),
        calendarId: null,
        now: now,
      );
      expect(entry!.manual, isTrue);

      final moved = await sync(
        [target('b1', hour: 9)],
        entries: {'b1': entry},
        autoSync: false,
      );
      expect(calendar.calls.last, 'update e1');
      expect(moved['b1']!.manual, isTrue);

      final cancelled = await sync([], entries: moved, autoSync: false);
      expect(calendar.calls.last, 'delete e1');
      expect(cancelled, isEmpty);
    },
  );

  test('manual add asks for permission and returns null when denied', () async {
    calendar
      ..granted = false
      ..grantOnRequest = false;
    final entry = await service.addManually(
      target('b1'),
      calendarId: null,
      now: now,
    );
    expect(entry, isNull);
    expect(calendar.calls, ['requestPermission']);
  });
}
