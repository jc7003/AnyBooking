/// 路由路徑以 docs/09-screens.md 為準。
abstract final class Routes {
  static const splash = '/';
  static const login = '/login';

  /// S02a 輸入驗證碼（Email 以 query 傳入）
  static const loginVerify = '/login/verify';
  static String verifyEmail(String email) =>
      Uri(path: loginVerify, queryParameters: {'email': email}).toString();

  /// S02b 忘記密碼（S02 已輸入的 Email 以 query 傳入）
  static const loginResetPassword = '/login/reset-password';
  static String resetPassword(String email) => Uri(
    path: loginResetPassword,
    queryParameters: email.isEmpty ? null : {'email': email},
  ).toString();
  static const onboardingProfile = '/onboarding/profile';
  static const home = '/home';
  static const search = '/search';
  static const notifications = '/notifications';
  static const bookings = '/bookings';
  static const chats = '/chats';
  static const settings = '/settings';
  static const settingsCalendar = '/settings/calendar';
  static const settingsProfile = '/settings/profile';
  static const settingsNotifications = '/settings/notifications';
  static const settingsDeleteAccount = '/settings/delete-account';
  static const merchantToday = '/merchant/today';
  static const merchantBookings = '/merchant/bookings';
  static const merchantSetup = '/merchant/setup';
  static const merchantProfile = '/merchant/profile';
  static const merchantServices = '/merchant/services';
  static const merchantHours = '/merchant/hours';
  static const merchantRules = '/merchant/rules';
  static const merchantBlocks = '/merchant/blocks';
  static const merchantTimeOff = '/merchant/time-off';
  static const merchantTimeOffNew = '/merchant/time-off/new';

  /// M11 分享店家
  static const merchantShare = '/merchant/share';

  /// C03 店家頁
  static String shop(String shopId) => '/shops/$shopId';

  /// 店家分享連結（`https://anybooking.page/s/<shareCode>`，docs/09 §4.3）
  static const shareLinkPrefix = '/s/';
  static String shareLink(String shareCode) => '$shareLinkPrefix$shareCode';

  /// C04 選擇時段
  static String bookSlot(String shopId, {required String serviceId}) => Uri(
    path: '/shops/$shopId/book',
    queryParameters: {'service': serviceId},
  ).toString();

  /// C05 確認預約（選好的時段以 GoRouter extra 傳入）
  static String bookConfirm(String shopId) => '/shops/$shopId/book/confirm';

  /// C06 預約已送出
  static String bookingSubmitted(String bookingId) =>
      '/bookings/$bookingId/submitted';

  /// C08 預約詳情（客人）
  static String bookingDetail(String bookingId) => '/bookings/$bookingId';

  /// S06 聊天室
  static String chat(String conversationId) => '/chats/$conversationId';

  /// M04 預約詳情（店家）
  static String merchantBookingDetail(String bookingId) =>
      '/merchant/bookings/$bookingId';
}
