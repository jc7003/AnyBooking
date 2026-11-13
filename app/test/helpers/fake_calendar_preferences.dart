import 'package:anybooking/features/calendar_sync/data/calendar_preferences.dart';
import 'package:anybooking/features/calendar_sync/domain/calendar_sync_entry.dart';

class FakeCalendarPreferences implements CalendarPreferences {
  FakeCalendarPreferences({this.auto, this.calendar});

  bool? auto;
  String? calendar;
  Map<String, CalendarSyncEntry> map = {};

  @override
  Future<bool?> autoSync() async => auto;
  @override
  Future<void> setAutoSync(bool value) async => auto = value;
  @override
  Future<String?> calendarId() async => calendar;
  @override
  Future<void> setCalendarId(String? id) async => calendar = id;
  @override
  Future<Map<String, CalendarSyncEntry>> entries() async => {...map};
  @override
  Future<void> saveEntries(Map<String, CalendarSyncEntry> entries) async =>
      map = {...entries};
}
