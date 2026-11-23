import 'package:anybooking/core/telemetry/telemetry.dart';

/// 測試用：記錄送出的事件與使用者 ID
class FakeTelemetry implements Telemetry {
  /// 例如 `login{method: email}`、`booking_created`
  final events = <String>[];
  final userIds = <String?>[];
  var crashed = false;

  @override
  void logEvent(
    AnalyticsEvent event, [
    Map<String, String> parameters = const {},
  ]) => events.add(
    parameters.isEmpty ? event.eventName : '${event.eventName}$parameters',
  );

  @override
  void setUserId(String? userId) => userIds.add(userId);

  @override
  void testCrash() => crashed = true;
}
