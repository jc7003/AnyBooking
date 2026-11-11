import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/widgets/placeholder_screen.dart';
import '../l10n/app_localizations.dart';
import 'customer_shell.dart';

part 'router.g.dart';

/// 路由路徑以 docs/09-screens.md 為準。
abstract final class Routes {
  static const splash = '/';
  static const home = '/home';
  static const bookings = '/bookings';
  static const chats = '/chats';
  static const settings = '/settings';
}

@riverpod
GoRouter router(Ref ref) {
  return GoRouter(
    initialLocation: Routes.splash,
    routes: [
      // S01 啟動頁：登入流程完成前先直接導向首頁（M2.10 改為依登入狀態導向）
      GoRoute(path: Routes.splash, redirect: (_, _) => Routes.home),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            CustomerShell(navigationShell: shell),
        branches: [
          _branch(Routes.home, (l10n) => l10n.navHome),
          _branch(Routes.bookings, (l10n) => l10n.navMyBookings),
          _branch(Routes.chats, (l10n) => l10n.navChats),
          _branch(Routes.settings, (l10n) => l10n.navSettings),
        ],
      ),
    ],
  );
}

StatefulShellBranch _branch(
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
