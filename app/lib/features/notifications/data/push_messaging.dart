import 'dart:async';
import 'dart:io';

import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/push_message.dart';

part 'push_messaging.g.dart';

/// 這支手機的推播權限（S11，docs/07 §2.4）
enum PushPermission {
  granted,
  denied,

  /// 從未詢問過（iOS；Android 13 以上未詢問時也可能回報為 denied）
  notDetermined,
}

/// FCM 的包裝（docs/07 §2）。測試與沒有 Firebase 設定的環境使用 [NoopPushMessaging]。
abstract interface class PushMessaging {
  /// `ios` 或 `android`（register_device 的 p_platform）
  String get platform;

  /// 要求通知權限；回傳是否允許
  Future<bool> requestPermission();

  /// 目前的通知權限，不跳出詢問
  Future<PushPermission> permissionStatus();

  /// 開啟本 App 的系統設定頁（使用者在「通知」開啟權限）
  Future<void> openSystemSettings();

  Future<String?> getToken();

  Stream<String> get onTokenRefresh;

  /// 刪除本機 token（登出時）
  Future<void> deleteToken();

  /// App 在前景時收到的推播
  Stream<PushMessage> get onForegroundMessage;

  /// App 在背景時，使用者點擊系統通知
  Stream<PushMessage> get onMessageOpenedApp;

  /// App 關閉時點擊系統通知啟動（冷啟動）
  Future<PushMessage?> getInitialMessage();
}

/// Firebase 是否初始化成功；在 bootstrap 設定
abstract final class PushSetup {
  static bool firebaseReady = false;

  /// 初始化失敗（例如缺少 google-services.json）時不中斷啟動，只是收不到推播
  static Future<void> initialize() async {
    try {
      await Firebase.initializeApp();
      firebaseReady = true;
    } catch (e) {
      debugPrint('Firebase initialize failed: $e');
    }
  }
}

// firebase_messaging 17 把 token API 標為 deprecated，改推 register()／onRegistered
// （回傳 Firebase Installation ID 的 direct-send 新機制）。send-push 以 FCM HTTP v1
// 的 `token` 欄位發送，目前沿用仍可運作的 token API；改用新機制時兩端要一起改。
// ignore_for_file: deprecated_member_use

class FirebasePushMessaging implements PushMessaging {
  FirebasePushMessaging(this._messaging);

  final FirebaseMessaging _messaging;

  @override
  String get platform => Platform.isIOS ? 'ios' : 'android';

  @override
  Future<bool> requestPermission() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<PushPermission> permissionStatus() async =>
      switch ((await _messaging.getNotificationSettings())
          .authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional => PushPermission.granted,
        AuthorizationStatus.notDetermined => PushPermission.notDetermined,
        AuthorizationStatus.denied ||
        AuthorizationStatus.deniedPermanently => PushPermission.denied,
      };

  /// 沿用 device_calendar_plus 的「開啟本 App 設定頁」，不另外加套件（docs/07 §2.4）
  @override
  Future<void> openSystemSettings() =>
      DeviceCalendar.instance.openAppSettings();

  @override
  Future<String?> getToken() => _messaging.getToken();

  @override
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  @override
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Stream<PushMessage> get onForegroundMessage =>
      FirebaseMessaging.onMessage.map(_toMessage);

  @override
  Stream<PushMessage> get onMessageOpenedApp =>
      FirebaseMessaging.onMessageOpenedApp.map(_toMessage);

  @override
  Future<PushMessage?> getInitialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : _toMessage(message);
  }

  static PushMessage _toMessage(RemoteMessage m) => PushMessage(
    title: m.notification?.title,
    body: m.notification?.body,
    route: m.data['route'] as String?,
    type: m.data['type'] as String?,
  );
}

class NoopPushMessaging implements PushMessaging {
  const NoopPushMessaging();

  @override
  String get platform => 'android';
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<PushPermission> permissionStatus() async => PushPermission.denied;
  @override
  Future<void> openSystemSettings() async {}
  @override
  Future<String?> getToken() async => null;
  @override
  Stream<String> get onTokenRefresh => const Stream.empty();
  @override
  Future<void> deleteToken() async {}
  @override
  Stream<PushMessage> get onForegroundMessage => const Stream.empty();
  @override
  Stream<PushMessage> get onMessageOpenedApp => const Stream.empty();
  @override
  Future<PushMessage?> getInitialMessage() async => null;
}

@Riverpod(keepAlive: true)
PushMessaging pushMessaging(Ref ref) => PushSetup.firebaseReady
    ? FirebasePushMessaging(FirebaseMessaging.instance)
    : const NoopPushMessaging();
