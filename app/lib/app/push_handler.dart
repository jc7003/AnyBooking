import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/data/auth_repository.dart';
import '../features/notifications/data/push_messaging.dart';
import '../features/notifications/domain/push_message.dart';
import '../features/notifications/domain/push_route.dart';
import '../l10n/app_localizations.dart';
import 'open_route.dart';
import 'pending_route.dart';
import 'router.dart';

/// 收到推播時的行為（docs/07 §2.2）：
/// - 前景：App 內橫幅（SnackBar），按「查看」開啟相關畫面（已經在該畫面時不顯示）
/// - 背景點擊通知、冷啟動點擊通知：開啟 `data.route`
/// 冷啟動時路由還在啟動頁／登入頁，先記下目的地（[pendingRouteProvider]），進入主畫面後再開啟。
/// 分享連結（docs/09 §4.3）也用同一個機制開啟。
class PushHandler extends ConsumerStatefulWidget {
  const PushHandler({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushHandler> createState() => _PushHandlerState();
}

class _PushHandlerState extends ConsumerState<PushHandler> {
  final _subscriptions = <StreamSubscription<PushMessage>>[];

  late final GoRouter _router;

  static const _entryRoutes = {
    Routes.splash,
    Routes.login,
    Routes.loginVerify,
    Routes.loginResetPassword,
    Routes.onboardingProfile,
  };

  @override
  void initState() {
    super.initState();
    _router = ref.read(routerProvider);
    final messaging = ref.read(pushMessagingProvider);
    _subscriptions
      ..add(messaging.onForegroundMessage.listen(_showBanner))
      ..add(messaging.onMessageOpenedApp.listen((m) => _open(m.route)));
    unawaited(
      messaging.getInitialMessage().then((m) {
        if (m != null && mounted) _open(m.route);
      }),
    );
    _router.routerDelegate.addListener(_flush);
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    _router.routerDelegate.removeListener(_flush);
    super.dispose();
  }

  void _open(String? route) {
    final target = resolvePushRoute(route);
    if (target == null) return;
    ref.read(pendingRouteProvider).target = target;
    _flush();
  }

  /// 已登入且離開啟動流程後才開啟（否則 redirect 會把目的地蓋掉）
  void _flush() {
    final pending = ref.read(pendingRouteProvider);
    final target = pending.target;
    if (target == null) return;
    if (ref.read(authRepositoryProvider).currentUser == null) return;
    final configuration = _router.routerDelegate.currentConfiguration;
    if (configuration.isEmpty ||
        _entryRoutes.contains(configuration.uri.path)) {
      return;
    }
    pending.target = null;
    // 不在 router 通知監聽者的過程中導航
    scheduleMicrotask(() {
      if (mounted) openAppRoute(_router, target);
    });
  }

  void _showBanner(PushMessage message) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final route = resolvePushRoute(message.route);
    // 正在看的畫面（例如同一個聊天室）收到推播：畫面會自己更新，不顯示橫幅
    if (route != null && route == _currentPath()) return;
    final text = [
      message.title,
      message.body,
    ].whereType<String>().where((s) => s.isNotEmpty).join('\n');
    if (text.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          action: route == null
              ? null
              : SnackBarAction(
                  label: l10n.pushView,
                  onPressed: () => _open(route),
                ),
        ),
      );
  }

  String? _currentPath() {
    final configuration = _router.routerDelegate.currentConfiguration;
    return configuration.isEmpty ? null : configuration.uri.path;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
