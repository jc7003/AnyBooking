import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../features/profile/domain/profile.dart';

import '../features/auth/data/auth_repository.dart';
import '../features/auth/ui/delete_account/delete_account_view.dart';
import '../features/auth/ui/login/login_view.dart';
import '../features/auth/ui/reset_password/reset_password_view.dart';
import '../features/auth/ui/verify_email/verify_email_view.dart';
import '../features/booking/domain/booking_draft.dart';
import '../features/explore/ui/share_link/share_link_view.dart';
import '../features/shop/ui/share/share_shop_view.dart';
import '../features/booking/ui/confirm/confirm_booking_view.dart';
import '../features/booking/ui/detail/booking_detail_view.dart';
import '../features/booking/ui/merchant/detail/merchant_booking_detail_view.dart';
import '../features/booking/ui/merchant/list/merchant_bookings_view.dart';
import '../features/booking/ui/merchant/today/today_view.dart';
import '../features/booking/ui/my_bookings/my_bookings_view.dart';
import '../features/booking/ui/slot_picker/slot_picker_view.dart';
import '../features/booking/ui/submitted/booking_submitted_view.dart';
import '../features/explore/ui/home/home_view.dart';
import '../features/explore/ui/search/search_view.dart';
import '../features/explore/ui/shop_page/shop_page_view.dart';
import '../features/mode/data/app_mode_repository.dart';
import '../features/calendar_sync/ui/settings/calendar_settings_view.dart';
import '../features/notifications/ui/settings/notification_settings_view.dart';
import '../features/profile/ui/edit/profile_edit_view.dart';
import '../features/chat/ui/blocks/blocks_view.dart';
import '../features/chat/ui/chat_room/chat_room_view.dart';
import '../features/chat/ui/conversations/conversations_view.dart';
import '../features/notifications/ui/notification_center/notifications_view.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/ui/onboarding/onboarding_profile_view.dart';
import '../features/settings/ui/settings/settings_view.dart';
import '../features/shop/ui/hours/business_hours_view.dart';
import '../features/shop/ui/profile/shop_profile_view.dart';
import '../features/shop/ui/rules/rules_view.dart';
import '../features/shop/ui/services/services_view.dart';
import '../features/shop/ui/setup/merchant_setup_view.dart';
import '../features/time_off/ui/list/time_off_list_view.dart';
import '../features/time_off/ui/new/new_time_off_view.dart';
import 'app_shell.dart';
import 'pending_route.dart';
import 'routes.dart';
import 'splash/splash_view.dart';

export 'routes.dart';

part 'router.g.dart';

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
    redirect: (context, state) => appRedirect(
      location: state.matchedLocation,
      // 分享連結被登入流程導走時先記下，進入主畫面後由 PushHandler 開啟
      defer: (location) => ref.read(pendingRouteProvider).target = location,
      loggedIn: ref.read(authRepositoryProvider).currentUser != null,
      profile: ref.read(myProfileProvider),
      // 模式讀取中或失敗時視為客人模式
      mode: ref.read(currentAppModeProvider).value ?? AppMode.customer,
    ),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashView()),
      GoRoute(
        path: Routes.login,
        builder: (_, _) => const LoginView(),
        routes: [
          GoRoute(
            path: 'verify',
            builder: (_, state) => VerifyEmailView(
              email: state.uri.queryParameters['email'] ?? '',
            ),
          ),
          GoRoute(
            path: 'reset-password',
            builder: (_, state) => ResetPasswordView(
              initialEmail: state.uri.queryParameters['email'] ?? '',
            ),
          ),
        ],
      ),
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
      GoRoute(
        path: Routes.merchantBlocks,
        builder: (_, _) => const BlocksView(),
      ),
      GoRoute(
        path: Routes.merchantShare,
        builder: (_, _) => const ShareShopView(),
      ),
      GoRoute(
        path: Routes.merchantTimeOff,
        builder: (_, _) => const TimeOffListView(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const NewTimeOffView()),
        ],
      ),
      GoRoute(path: Routes.search, builder: (_, _) => const SearchView()),
      // S06：全螢幕（不在「對話」分頁內），輸入時不顯示底部導覽列
      GoRoute(
        path: '/chats/:conversationId',
        builder: (_, state) => ChatRoomView(
          conversationId: state.pathParameters['conversationId']!,
        ),
      ),
      GoRoute(
        path: Routes.settingsCalendar,
        builder: (_, _) => const CalendarSettingsView(),
      ),
      GoRoute(
        path: Routes.settingsProfile,
        builder: (_, _) => const ProfileEditView(),
      ),
      GoRoute(
        path: Routes.settingsNotifications,
        builder: (_, _) => const NotificationSettingsView(),
      ),
      GoRoute(
        path: Routes.settingsDeleteAccount,
        builder: (_, _) => const DeleteAccountView(),
      ),
      GoRoute(
        path: Routes.notifications,
        builder: (_, _) => const NotificationsView(),
      ),
      // M04：「今日」與「預約」兩個分頁都會開啟，所以放在分頁外（全螢幕）
      GoRoute(
        path: '/merchant/bookings/:id',
        builder: (_, state) =>
            MerchantBookingDetailView(bookingId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/s/:shareCode',
        builder: (_, state) =>
            ShareLinkView(shareCode: state.pathParameters['shareCode']!),
      ),
      GoRoute(
        path: '/shops/:shopId',
        builder: (_, state) =>
            ShopPageView(shopId: state.pathParameters['shopId']!),
      ),
      GoRoute(
        path: '/shops/:shopId/book',
        builder: (_, state) => SlotPickerView(
          shopId: state.pathParameters['shopId']!,
          // 沒帶服務時畫面會顯示「此服務目前無法預約」
          serviceId: state.uri.queryParameters['service'] ?? '',
        ),
      ),
      GoRoute(
        path: '/shops/:shopId/book/confirm',
        // 選好的時段由 C04 以 extra 傳入；直接開啟網址（沒有 extra）時回到店家頁
        redirect: (_, state) => state.extra is BookingDraft
            ? null
            : Routes.shop(state.pathParameters['shopId']!),
        builder: (_, state) =>
            ConfirmBookingView(draft: state.extra! as BookingDraft),
      ),
      GoRoute(
        path: '/bookings/:id/submitted',
        builder: (_, state) =>
            BookingSubmittedView(bookingId: state.pathParameters['id']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        // 分頁順序與 AppShell 的對應一致；「對話」「設定」兩種模式共用
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.home, builder: (_, _) => const HomeView()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.bookings,
                builder: (_, _) => const MyBookingsView(),
                routes: [
                  // C08：在「我的預約」分頁內開啟，保留底部導覽列
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => BookingDetailView(
                      bookingId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.chats,
                builder: (_, _) => const ConversationsView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                builder: (_, _) => const SettingsView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.merchantToday,
                builder: (_, _) => const TodayView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.merchantBookings,
                builder: (_, _) => const MerchantBookingsView(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// 導向規則：
/// - 未登入 → /login（S02a 輸入驗證碼、S02b 忘記密碼除外）
/// - 已登入、個人資料讀取中或失敗 → /（S01 顯示讀取中／重試）
/// - 已登入、名稱為空 → /onboarding/profile（S03）
/// - 已登入、資料完整，但在 / 、/login（含 S02a、S02b）、/onboarding → 目前模式的首頁
/// - 客人模式的分頁（首頁、我的預約）與店家模式的分頁（今日、預約）
///   依目前模式互相導向；共用的對話、設定與店家設定畫面不受影響
/// - 分享連結 `/s/:shareCode` 因上述原因被導走時，呼叫 [defer] 記下，完成後再開啟（docs/09 §4.3）
@visibleForTesting
String? appRedirect({
  required String location,
  required void Function(String location) defer,
  required bool loggedIn,
  required AsyncValue<Profile?> profile,
  required AppMode mode,
}) {
  const loggedOutRoutes = {
    Routes.login,
    Routes.loginVerify,
    Routes.loginResetPassword,
  };
  // 登入流程要把使用者導走時，分享連結先記下來
  String away(String target) {
    if (location.startsWith(Routes.shareLinkPrefix)) defer(location);
    return target;
  }

  if (!loggedIn) {
    return loggedOutRoutes.contains(location) ? null : away(Routes.login);
  }

  final current = profile.value;
  if (current == null) {
    return location == Routes.splash ? null : away(Routes.splash);
  }

  if (current.needsOnboarding) {
    return location == Routes.onboardingProfile
        ? null
        : away(Routes.onboardingProfile);
  }

  final modeHome = mode == AppMode.merchant
      ? Routes.merchantToday
      : Routes.home;
  const entryRoutes = {
    Routes.splash,
    Routes.login,
    Routes.loginVerify,
    Routes.loginResetPassword,
    Routes.onboardingProfile,
  };
  if (entryRoutes.contains(location)) return modeHome;

  const customerTabs = {Routes.home, Routes.bookings};
  const merchantTabs = {Routes.merchantToday, Routes.merchantBookings};
  final otherModeTabs = mode == AppMode.merchant ? customerTabs : merchantTabs;
  return otherModeTabs.contains(location) ? modeHome : null;
}
