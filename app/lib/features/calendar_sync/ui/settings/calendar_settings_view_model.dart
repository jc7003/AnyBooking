import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/calendar_settings_controller.dart';
import '../../data/calendar_sync_controller.dart';
import '../../domain/calendar_gateway.dart';

part 'calendar_settings_view_model.freezed.dart';
part 'calendar_settings_view_model.g.dart';

@freezed
abstract class CalendarSettingsState with _$CalendarSettingsState {
  const factory CalendarSettingsState({
    required bool autoSync,
    required bool hasPermission,

    /// 可寫入的行事曆；沒有權限時為空
    @Default(<DeviceCalendarInfo>[]) List<DeviceCalendarInfo> calendars,

    /// 選擇的行事曆；null＝裝置預設行事曆
    String? calendarId,
  }) = _CalendarSettingsState;

  const CalendarSettingsState._();

  /// 目前選擇的行事曆（已不存在時視為預設）
  DeviceCalendarInfo? get selectedCalendar =>
      calendars.where((c) => c.id == calendarId).firstOrNull;
}

/// S08 行事曆同步設定（docs/07 §3.1、§3.4、§3.5）
@riverpod
class CalendarSettingsViewModel extends _$CalendarSettingsViewModel {
  @override
  Future<CalendarSettingsState> build() async {
    final prefs = ref.read(calendarPreferencesProvider);
    final calendar = ref.read(calendarGatewayProvider);
    final granted = await calendar.permission() == CalendarPermission.granted;
    return CalendarSettingsState(
      autoSync: await prefs.autoSync() ?? false,
      hasPermission: granted,
      calendars: granted ? await calendar.writableCalendars() : const [],
      calendarId: await prefs.calendarId(),
    );
  }

  CalendarSettingsController get _settings =>
      ref.read(calendarSettingsControllerProvider.notifier);

  /// 開關。打開時要求權限；被拒絕回傳 permissionDenied（開關維持關閉）
  Future<CalendarEnableResult> setAutoSync(bool on) async {
    var result = CalendarEnableResult.enabled;
    if (on) {
      result = await _settings.enableAutoSync();
    } else {
      await _settings.disableAutoSync();
    }
    ref.invalidateSelf();
    await future;
    return result;
  }

  /// 選擇寫入的行事曆（null＝裝置預設）；只影響之後新增的事件
  Future<void> selectCalendar(String? calendarId) async {
    await ref.read(calendarPreferencesProvider).setCalendarId(calendarId);
    final current = state.value;
    if (current != null) {
      state = AsyncData(current.copyWith(calendarId: calendarId));
    }
  }

  Future<void> openSystemSettings() => _settings.openSystemSettings();
}
