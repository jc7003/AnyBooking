import 'dart:async';

import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/notifications/data/device_repository.dart';
import 'package:anybooking/features/notifications/data/push_messaging.dart';
import 'package:anybooking/features/notifications/domain/push_message.dart';

/// 測試用的 FCM：token、權限與收到的推播都由測試控制
class FakePushMessaging implements PushMessaging {
  FakePushMessaging({this.token = 'token-1', this.granted = true});

  String? token;
  bool granted;
  PushMessage? initialMessage;
  final calls = <String>[];

  final refreshes = StreamController<String>.broadcast();
  final foreground = StreamController<PushMessage>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();

  @override
  String get platform => 'android';

  @override
  Future<bool> requestPermission() async {
    calls.add('requestPermission');
    asked = true;
    return granted;
  }

  /// 尚未詢問過權限（S11）
  bool asked = true;

  @override
  Future<PushPermission> permissionStatus() async => granted
      ? PushPermission.granted
      : asked
      ? PushPermission.denied
      : PushPermission.notDetermined;

  @override
  Future<void> openSystemSettings() async => calls.add('openSystemSettings');

  @override
  Future<String?> getToken() async => token;

  @override
  Stream<String> get onTokenRefresh => refreshes.stream;

  @override
  Future<void> deleteToken() async => calls.add('deleteToken');

  @override
  Stream<PushMessage> get onForegroundMessage => foreground.stream;

  @override
  Stream<PushMessage> get onMessageOpenedApp => opened.stream;

  @override
  Future<PushMessage?> getInitialMessage() async {
    final message = initialMessage;
    initialMessage = null;
    return message;
  }
}

class FakeDeviceRepository implements DeviceRepository {
  final calls = <String>[];
  AppException? nextError;

  @override
  Future<void> register(String token, {required String platform}) async {
    calls.add('register $token $platform');
    _throwIfNeeded();
  }

  @override
  Future<void> unregister(String token) async {
    calls.add('unregister $token');
    _throwIfNeeded();
  }

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }
}
