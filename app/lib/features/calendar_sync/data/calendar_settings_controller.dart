import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/calendar_gateway.dart';
import 'calendar_sync_controller.dart';

part 'calendar_settings_controller.g.dart';

enum CalendarEnableResult { enabled, permissionDenied }

/// 行事曆同步的偏好與權限（docs/07 §3.1）：首次詢問與設定頁使用。
/// 只碰本機偏好與行事曆權限，不依賴登入狀態，畫面可以直接使用。
@Riverpod(keepAlive: true)
class CalendarSettingsController extends _$CalendarSettingsController {
  @override
  void build() {}

  CalendarGateway get _calendar => ref.read(calendarGatewayProvider);

  /// 還沒問過使用者要不要自動同步（未設定時才詢問）
  Future<bool> needsFirstAsk() async =>
      await ref.read(calendarPreferencesProvider).autoSync() == null;

  /// 首次詢問選「自動加入」或設定頁打開開關：要求權限，允許後開始同步
  Future<CalendarEnableResult> enableAutoSync() async {
    final granted =
        await _calendar.permission() == CalendarPermission.granted ||
        await _calendar.requestPermission() == CalendarPermission.granted;
    await ref.read(calendarPreferencesProvider).setAutoSync(granted);
    if (!granted) return CalendarEnableResult.permissionDenied;
    unawaited(ref.read(calendarSyncControllerProvider.notifier).sync());
    return CalendarEnableResult.enabled;
  }

  /// 首次詢問選「不用了」或設定頁關閉開關
  Future<void> disableAutoSync() =>
      ref.read(calendarPreferencesProvider).setAutoSync(false);

  /// 拒絕權限後的 [前往設定]
  Future<void> openSystemSettings() => _calendar.openSettings();
}
