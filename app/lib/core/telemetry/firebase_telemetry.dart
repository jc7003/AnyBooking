import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../error/app_exception.dart';
import 'telemetry.dart';

/// 啟動時設定 Crashlytics 與 Analytics（docs/02 §9），在 Firebase 初始化之後呼叫
abstract final class TelemetrySetup {
  /// 設定完成；false 時 [telemetryProvider] 提供不做事的實作
  static bool ready = false;

  /// [firebaseReady]：Firebase 是否初始化成功。失敗時不做任何設定
  static Future<void> initialize({required bool firebaseReady}) async {
    if (!firebaseReady) return;
    try {
      // debug build（flutter run）不收集，避免開發中的錯誤混入
      const collect = !kDebugMode;
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(collect);
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(collect);
      if (collect) {
        // 未處理的錯誤視為當機
        FlutterError.onError = crashlytics.recordFlutterFatalError;
        PlatformDispatcher.instance.onError = (error, stack) {
          unawaited(crashlytics.recordError(error, stack, fatal: true));
          return true;
        };
        // 沒預料到的後端錯誤（AppErrorCode.unknown）記成非當機錯誤
        AppException.onUnknown = (error, stack) => unawaited(
          crashlytics.recordError(error, stack, reason: 'AppErrorCode.unknown'),
        );
      }
      ready = true;
    } catch (e) {
      debugPrint('Telemetry setup failed: $e');
    }
  }
}

class FirebaseTelemetry implements Telemetry {
  FirebaseTelemetry({
    FirebaseAnalytics? analytics,
    FirebaseCrashlytics? crashlytics,
  }) : _analytics = analytics ?? FirebaseAnalytics.instance,
       _crashlytics = crashlytics ?? FirebaseCrashlytics.instance;

  final FirebaseAnalytics _analytics;
  final FirebaseCrashlytics _crashlytics;

  @override
  void logEvent(
    AnalyticsEvent event, [
    Map<String, String> parameters = const {},
  ]) => _quietly(
    () => _analytics.logEvent(
      name: event.eventName,
      parameters: parameters.isEmpty ? null : parameters,
    ),
  );

  @override
  void setUserId(String? userId) => _quietly(() async {
    // Crashlytics 不能設成 null：登出時清成空字串
    await _crashlytics.setUserIdentifier(userId ?? '');
    await _analytics.setUserId(id: userId);
  });

  @override
  void testCrash() => _crashlytics.crash();

  static void _quietly(Future<void> Function() action) {
    unawaited(
      Future.sync(action).catchError((Object e) {
        debugPrint('Telemetry failed: $e');
      }),
    );
  }
}
