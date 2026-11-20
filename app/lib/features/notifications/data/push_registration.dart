import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../auth/data/auth_repository.dart';
import 'device_repository.dart';
import 'push_messaging.dart';

part 'push_registration.g.dart';

/// 推播 token 管理（docs/07 §2.1）：
/// 登入後要求權限 → 取得 token → register_device；token 更新時再註冊一次；
/// 登出前由 [unregister] 移除。推播失敗不影響 App 其他功能，所以錯誤只記錄不拋出。
@Riverpod(keepAlive: true)
class PushRegistration extends _$PushRegistration {
  StreamSubscription<String>? _refresh;
  String? _token;

  @override
  void build() {
    ref.listen(authUserProvider, (previous, next) {
      final user = next.value;
      if (user != null && previous?.value?.id != user.id) {
        unawaited(_register());
      }
    }, fireImmediately: true);
    ref.onDispose(() => _refresh?.cancel());
  }

  /// 權限從關閉變成開啟後重新註冊（S11，docs/07 §2.4）
  Future<void> refresh() => _register();

  Future<void> _register() async {
    final messaging = ref.read(pushMessagingProvider);
    try {
      // 不允許通知就不註冊：仍可在 App 內的通知中心看到通知
      if (!await messaging.requestPermission()) return;
      final token = await messaging.getToken();
      if (token == null) return;
      await _save(token);
      _refresh ??= messaging.onTokenRefresh.listen((t) => unawaited(_save(t)));
    } catch (e) {
      debugPrint('push registration failed: $e');
    }
  }

  Future<void> _save(String token) async {
    _token = token;
    final messaging = ref.read(pushMessagingProvider);
    try {
      await ref
          .read(deviceRepositoryProvider)
          .register(token, platform: messaging.platform);
    } catch (e) {
      debugPrint('register_device failed: $e');
    }
  }

  /// 登出「之前」呼叫（RPC 需要登入）：移除伺服器上的 token 並刪除本機 token
  Future<void> unregister() async {
    // 不等待取消完成：取消後就不會再收到 token 更新
    unawaited(_refresh?.cancel());
    _refresh = null;
    final token = _token;
    _token = null;
    if (token == null) return;
    try {
      await ref.read(deviceRepositoryProvider).unregister(token);
      await ref.read(pushMessagingProvider).deleteToken();
    } catch (e) {
      debugPrint('push unregister failed: $e');
    }
  }
}
