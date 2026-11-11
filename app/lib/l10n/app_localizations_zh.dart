// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'AnyBooking';

  @override
  String get navHome => '首頁';

  @override
  String get navMyBookings => '我的預約';

  @override
  String get navChats => '對話';

  @override
  String get navSettings => '設定';

  @override
  String get comingSoon => '建置中';

  @override
  String get errorNotAuthenticated => '請重新登入';

  @override
  String get errorNotAllowed => '你沒有權限執行此操作';

  @override
  String get errorNotFound => '找不到資料';

  @override
  String get errorServiceNotAvailable => '此服務目前無法預約';

  @override
  String get errorInvalidSlot => '時段不正確';

  @override
  String get errorOutOfWindow => '此日期尚未開放預約';

  @override
  String get errorCutoffPassed => '已超過此時段的預約截止時間';

  @override
  String get errorSlotUnavailable => '此時段已被預約，請選擇其他時段';

  @override
  String get errorDailyLimitReached => '你已達此店家當日的預約上限';

  @override
  String get errorBlocked => '目前無法預約此店家';

  @override
  String get errorInvalidState => '此預約狀態已變更，請重新整理';

  @override
  String get errorReasonRequired => '請填寫原因';

  @override
  String get errorInvalidInput => '輸入資料不正確';

  @override
  String get errorNetwork => '網路連線異常，請檢查網路後再試一次';

  @override
  String get errorUnknown => '發生錯誤，請稍後再試';

  @override
  String get errorInvalidCredentials => 'Email 或密碼錯誤';

  @override
  String get errorEmailAlreadyRegistered => '此 Email 已經註冊，請直接登入';

  @override
  String get errorWeakPassword => '密碼至少需要 6 個字元';

  @override
  String get errorEmailNotConfirmed => '請先到信箱點擊驗證連結';

  @override
  String get loginTitle => '登入';

  @override
  String get signUpTitle => '註冊';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => '密碼';

  @override
  String get loginButton => '登入';

  @override
  String get signUpButton => '註冊';

  @override
  String get switchToSignUp => '還沒有帳號？註冊';

  @override
  String get switchToSignIn => '已經有帳號？登入';

  @override
  String get emailInvalid => '請輸入正確的 Email';

  @override
  String get passwordTooShort => '密碼至少需要 6 個字元';

  @override
  String get signUpConfirmationSent => '已寄出驗證信，請到信箱點擊連結後再登入';

  @override
  String get logoutButton => '登出';

  @override
  String get logoutConfirmTitle => '確定要登出嗎？';

  @override
  String get cancel => '取消';

  @override
  String get loginOr => '或';

  @override
  String get loginWithGoogle => '使用 Google 登入';
}
