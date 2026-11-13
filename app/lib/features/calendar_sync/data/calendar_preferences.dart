import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/calendar_sync_entry.dart';

/// 行事曆偏好與對照表，存在手機本地（docs/07 §3.1、§3.2）
abstract interface class CalendarPreferences {
  /// null = 還沒問過
  Future<bool?> autoSync();
  Future<void> setAutoSync(bool value);

  /// null = 裝置預設行事曆
  Future<String?> calendarId();
  Future<void> setCalendarId(String? id);

  Future<Map<String, CalendarSyncEntry>> entries();
  Future<void> saveEntries(Map<String, CalendarSyncEntry> entries);
}

class SharedPrefsCalendarPreferences implements CalendarPreferences {
  SharedPrefsCalendarPreferences([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  static const _autoSyncKey = 'calendar_auto_sync';
  static const _calendarIdKey = 'calendar_id';
  static const _mapKey = 'calendar_sync_map';

  @override
  Future<bool?> autoSync() => _prefs.getBool(_autoSyncKey);

  @override
  Future<void> setAutoSync(bool value) => _prefs.setBool(_autoSyncKey, value);

  @override
  Future<String?> calendarId() => _prefs.getString(_calendarIdKey);

  @override
  Future<void> setCalendarId(String? id) => id == null
      ? _prefs.remove(_calendarIdKey)
      : _prefs.setString(_calendarIdKey, id);

  @override
  Future<Map<String, CalendarSyncEntry>> entries() async {
    final raw = await _prefs.getString(_mapKey);
    if (raw == null) return {};
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final MapEntry(:key, :value) in json.entries)
          key: CalendarSyncEntry.fromJson(value as Map<String, dynamic>),
      };
    } on FormatException {
      return {};
    }
  }

  @override
  Future<void> saveEntries(Map<String, CalendarSyncEntry> entries) =>
      _prefs.setString(
        _mapKey,
        jsonEncode({
          for (final MapEntry(:key, :value) in entries.entries)
            key: value.toJson(),
        }),
      );
}
