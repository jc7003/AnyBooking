import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../features/profile/domain/profile.dart';

import '../core/widgets/placeholder_screen.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/ui/login/login_view.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/ui/onboarding/onboarding_profile_view.dart';
import '../features/settings/ui/settings/settings_view.dart';
import '../features/shop/ui/hours/business_hours_view.dart';
import '../features/shop/ui/profile/shop_profile_view.dart';
import '../features/shop/ui/rules/rules_view.dart';
import '../features/shop/ui/services/services_view.dart';
import '../features/shop/ui/setup/merchant_setup_view.dart';
import '../l10n/app_localizations.dart';
import 'customer_shell.dart';
import 'splash/splash_view.dart';

part 'router.g.dart';

/// 路由路徑以 docs/09-screens.md 為準。
abstract final class Routes {
  static const splash = '/';
  static const login = '/login';
  static const onboardingProfile = '/onboarding/profile';
  static const home = '/home';
  static const bookings = '/bookings';
  static const chats = '/chats';
  static const settings = '/settings';
  static const merchantSetup = '/merchant/setup';
  static const merchantProfile = '/merchant/profile';
  static const merchantServices = '/merchant/services';
  static const merchantHours = '/merchant/hours';
  static const merchantRules = '/merchant/rules';
}

@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  // 登入狀態或個人資料改變時讓路由重新判斷 redirect（不重建 router，保留導航狀態）
  final refresh = ValueNotifier(0);
  ref.listen(authUserProvider, (_, _) => refresh.value++);
  ref.listen(myProfileProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) => _redirect(
      location: state.matchedLocation,
      loggedIn: ref.read(authRepositoryProvider).currentUser != null,
      profile: ref.read(myProfileProvider),
    ),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashView()),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginView()),
      GoRoute(
        path: Routes.onboardingProfile,
        builder: (_, _) => const OnboardingProfileView(),
      ),
      GoRoute(
        path: Routes.merchantSetup,
        // 店家模式（M3.6）完成前，結束後回到設定頁
        builder: (context, _) =>
            MerchantSetupView(onCompleted: () => context.go(Routes.settings)),
      ),
      GoRoute(
        path: Routes.merchantProfile,
        builder: (_, _) => const ShopProfileView(),
      ),
      GoRoute(
        path: Routes.merchantServices,
        builder: (_, _) => const ServicesView(),
      ),
      GoRoute(
        path: Routes.merchantHours,
        builder: (_, _) => const BusinessHoursView(),
      ),
      GoRoute(path: Routes.merchantRules, builder: (_, _) => const RulesView()),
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

/// 導向規則：
/// - 未登入 → /login
/// - 已登入、個人資料讀取中或失敗 → /（S01 顯示讀取中／重試）
/// - 已登入、名稱為空 → /onboarding/profile（S03）
/// - 已登入、資料完整，但在 / 、/login、/onboarding → /home
String? _redirect({
  required String location,
  required bool loggedIn,
  required AsyncValue<Profile?> profile,
}) {
  if (!loggedIn) return location == Routes.login ? null : Routes.login;

  final current = profile.value;
  if (current == null) return location == Routes.splash ? null : Routes.splash;

  if (current.needsOnboarding) {
    return location == Routes.onboardingProfile
        ? null
        : Routes.onboardingProfile;
  }
  const entryRoutes = {Routes.splash, Routes.login, Routes.onboardingProfile};
  return entryRoutes.contains(location) ? Routes.home : null;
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
