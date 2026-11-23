import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'firebase_telemetry.dart';

part 'telemetry.g.dart';

/// 事件分析的事件（docs/02 §9）。參數不可含個人資料或 ID
enum AnalyticsEvent {
  signUp('sign_up'),
  login('login'),
  bookingCreated('booking_created'),
  bookingConfirmed('booking_confirmed'),
  bookingCancelled('booking_cancelled'),
  shopPublished('shop_published'),
  accountDeleted('account_deleted');

  const AnalyticsEvent(this.eventName);

  /// 送到 Analytics 的事件名稱
  final String eventName;
}

/// 當機回報與事件分析（docs/02 §9）。
///
/// 所有方法都不會拋出例外、也不需要等待：記錄失敗不能影響 App 的操作。
abstract interface class Telemetry {
  void logEvent(AnalyticsEvent event, [Map<String, String> parameters]);

  /// 登入後設定 Supabase 使用者 UUID；登出時傳 null
  void setUserId(String? userId);

  /// 非 prod 環境的「傳送測試當機」（S07）
  void testCrash();
}

/// Firebase 沒有初始化（例如缺少 google-services.json）或在測試中：什麼都不做
class NoopTelemetry implements Telemetry {
  const NoopTelemetry();

  @override
  void logEvent(
    AnalyticsEvent event, [
    Map<String, String> parameters = const {},
  ]) {}

  @override
  void setUserId(String? userId) {}

  @override
  void testCrash() {}
}

@Riverpod(keepAlive: true)
Telemetry telemetry(Ref ref) =>
    TelemetrySetup.ready ? FirebaseTelemetry() : const NoopTelemetry();
