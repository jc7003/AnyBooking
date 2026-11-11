import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/widgets/placeholder_screen.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/ui/login/login_view.dart';
import '../features/settings/ui/settings/settings_view.dart';
import '../l10n/app_localizations.dart';
import 'customer_shell.dart';

part 'router.g.dart';

/// 路由路徑以 docs/09-screens.md 為準。
abstract final class Routes {
  static const splash = '/';
  static const login = '/login';
  static const home = '/home';
  static const bookings = '/bookings';
  static const chats = '/chats';
  static const settings = '/settings';
}

@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  // 登入狀態改變時讓路由重新判斷 redirect（不重建整個 router，保留導航狀態）
  final refresh = ValueNotifier(0);
  ref.listen(authUserProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = ref.read(authRepositoryProvider).currentUser != null;
      final location = state.matchedLocation;
      // S01：依登入狀態導向
      if (location == Routes.splash) {
        return loggedIn ? Routes.home : Routes.login;
      }
      if (!loggedIn) return location == Routes.login ? null : Routes.login;
      if (location == Routes.login) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, redirect: (_, _) => null),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginView()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            CustomerShell(navigationShell: shell),
        branches: [
          _placeholderBranch(Routes.home, (l10n) => l10n.navHome),
          _placeholderBranch(Routes.bookings, (l10n) => l10n.navMyBookings),
          _placeholderBranch(Routes.chats, (l10n) => l10n.navChats),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                builder: (_, _) => const SettingsView(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

StatefulShellBranch _placeholderBranch(
  String path,
  String Function(AppLocalizations l10n) title,
) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        builder: (context, _) =>
            PlaceholderScreen(title: title(AppLocalizations.of(context))),
      ),
    ],
  );
}
