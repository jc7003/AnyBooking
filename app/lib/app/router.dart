import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../features/profile/domain/profile.dart';

import '../core/widgets/placeholder_screen.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/ui/login/login_view.dart';
import '../features/mode/data/app_mode_repository.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/ui/onboarding/onboarding_profile_view.dart';
import '../features/settings/ui/settings/settings_view.dart';
import '../features/shop/ui/hours/business_hours_view.dart';
import '../features/shop/ui/profile/shop_profile_view.dart';
import '../features/shop/ui/rules/rules_view.dart';
import '../features/shop/ui/services/services_view.dart';
import '../features/shop/ui/setup/merchant_setup_view.dart';
import '../l10n/app_localizations.dart';
import 'app_shell.dart';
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
  static const merchantToday = '/merchant/today';
  static const merchantBookings = '/merchant/bookings';
  static const merchantSetup = '/merchant/setup';
  static const merchantProfile = '/merchant/profile';
  static const merchantServices = '/merchant/services';
  static const merchantHours = '/merchant/hours';
  static const merchantRules = '/merchant/rules';
}

@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  // 登入狀態、個人資料或模式改變時讓路由重新判斷 redirect（不重建 router，保留導航狀態）
  final refresh = ValueNotifier(0);
  ref.listen(authUserProvider, (_, _) => refresh.value++);
  ref.listen(myProfileProvider, (_, _) => refresh.value++);
  ref.listen(currentAppModeProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) => _redirect(
      location: state.matchedLocation,
      loggedIn: ref.read(authRepositoryProvider).currentUser != null,
      profile: ref.read(myProfileProvider),
      // 模式讀取中或失敗時視為客人模式
      mode: ref.read(currentAppModeProvider).value ?? AppMode.customer,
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
        // 完成或稍後再公開：切換為店家模式並前往「今日」（docs/09 §3.3）
        builder: (context, _) => MerchantSetupView(
          onCompleted: () async {
            await ref
                .read(currentAppModeProvider.notifier)
                .setMode(AppMode.merchant);
            if (context.mounted) context.go(Routes.merchantToday);
          },
        ),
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
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        // 分頁順序與 AppShell 的對應一致；「對話」「設定」兩種模式共用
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
          // M02、M03 在 M4 之後實作
          _placeholderBranch(Routes.merchantToday, (l10n) => l10n.navToday),
          _placeholderBranch(
            Routes.merchantBookings,
            (l10n) => l10n.navMerchantBookings,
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
/// - 已登入、資料完整，但在 / 、/login、/onboarding → 目前模式的首頁
/// - 客人模式的分頁（首頁、我的預約）與店家模式的分頁（今日、預約）
///   依目前模式互相導向；共用的對話、設定與店家設定畫面不受影響
String? _redirect({
  required String location,
  required bool loggedIn,
  required AsyncValue<Profile?> profile,
  required AppMode mode,
}) {
  if (!loggedIn) return location == Routes.login ? null : Routes.login;

  final current = profile.value;
  if (current == null) return location == Routes.splash ? null : Routes.splash;

  if (current.needsOnboarding) {
    return location == Routes.onboardingProfile
        ? null
        : Routes.onboardingProfile;
  }

  final modeHome = mode == AppMode.merchant
      ? Routes.merchantToday
      : Routes.home;
  const entryRoutes = {Routes.splash, Routes.login, Routes.onboardingProfile};
  if (entryRoutes.contains(location)) return modeHome;

  const customerTabs = {Routes.home, Routes.bookings};
  const merchantTabs = {Routes.merchantToday, Routes.merchantBookings};
  final otherModeTabs = mode == AppMode.merchant ? customerTabs : merchantTabs;
  return otherModeTabs.contains(location) ? modeHome : null;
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
