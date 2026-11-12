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

  @override
  String get retry => '重試';

  @override
  String get onboardingTitle => '建立個人資料';

  @override
  String get onboardingIntro => '店家會看到你的名稱，方便確認預約。';

  @override
  String get profileNameLabel => '名稱';

  @override
  String get profileNameRequired => '請輸入名稱';

  @override
  String get profilePhoneLabel => '電話（選填）';

  @override
  String get onboardingSubmit => '完成';

  @override
  String get settingsProfile => '個人資料';

  @override
  String get settingsNotifications => '通知';

  @override
  String get settingsCalendarSync => '行事曆同步';

  @override
  String get settingsSwitchToMerchant => '切換為店家';

  @override
  String get settingsPrivacyPolicy => '隱私權政策';

  @override
  String get settingsDeleteAccount => '刪除帳號';

  @override
  String get next => '下一步';

  @override
  String get back => '上一步';

  @override
  String get setupTitle => '建立店家';

  @override
  String setupStepLabel(int current, int total) {
    return '步驟 $current/$total';
  }

  @override
  String get setupNameTitle => '店名';

  @override
  String get setupNameIntro => '客人會在搜尋與店家頁看到這個名稱。';

  @override
  String get shopNameLabel => '店名';

  @override
  String get shopNameRequired => '請輸入店名';

  @override
  String get setupServicesTitle => '服務項目';

  @override
  String get setupHoursTitle => '營業時間';

  @override
  String get setupRulesTitle => '預約規則';

  @override
  String get setupRulesSkip => '跳過，使用預設值';

  @override
  String get setupPublishTitle => '公開店家';

  @override
  String get setupPublishIntro => '公開後，客人就可以搜尋並預約你的店。';

  @override
  String get setupPublishNeedService => '至少 1 個上架中的服務';

  @override
  String get setupPublishNeedHours => '至少 1 個營業時段';

  @override
  String get setupPublishButton => '公開';

  @override
  String get setupPublishLater => '稍後再公開';

  @override
  String get save => '儲存';

  @override
  String get saved => '已儲存';

  @override
  String get shopProfileTitle => '店家資料';

  @override
  String get shopDescriptionLabel => '介紹（選填）';

  @override
  String get shopAddressLabel => '地址（選填）';

  @override
  String get shopPhoneLabel => '電話（選填）';

  @override
  String get shopCoverAdd => '新增封面照';

  @override
  String get shopCoverChange => '更換封面照';

  @override
  String get shopPublishedLabel => '公開店家';

  @override
  String get shopPublishedHint => '公開後，客人就可以搜尋並預約你的店';

  @override
  String get shopPublishBlocked => '公開前還需要：';

  @override
  String get merchantManagement => '店家管理';

  @override
  String get settingsSwitchToCustomer => '切換為客人';

  @override
  String get merchantServicesTitle => '服務項目';

  @override
  String get merchantHoursTitle => '營業時間';

  @override
  String get merchantRulesTitle => '預約規則';

  @override
  String get delete => '刪除';

  @override
  String get servicesEmpty => '還沒有服務項目';

  @override
  String get servicesAdd => '新增服務';

  @override
  String get serviceEditTitle => '編輯服務';

  @override
  String get serviceNewTitle => '新增服務';

  @override
  String get serviceNameLabel => '名稱';

  @override
  String get serviceNameRequired => '請輸入名稱';

  @override
  String get serviceDurationLabel => '時長';

  @override
  String get servicePriceLabel => '價格（選填）';

  @override
  String get servicePriceInvalid => '請輸入 0 以上的整數';

  @override
  String get serviceDescriptionLabel => '說明（選填）';

  @override
  String get serviceActiveLabel => '上架';

  @override
  String get serviceActiveHint => '下架的服務不會出現在客人端，已成立的預約不受影響';

  @override
  String get serviceInactive => '已下架';

  @override
  String serviceDeleteConfirm(String name) {
    return '確定要刪除「$name」嗎？';
  }

  @override
  String get serviceReorderHint => '長按拖曳可調整順序';

  @override
  String durationMinutes(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String durationHours(int hours) {
    return '$hours 小時';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours 小時 $minutes 分鐘';
  }

  @override
  String priceTwd(int price) {
    return 'NT\$$price';
  }

  @override
  String get weekday1 => '週一';

  @override
  String get weekday2 => '週二';

  @override
  String get weekday3 => '週三';

  @override
  String get weekday4 => '週四';

  @override
  String get weekday5 => '週五';

  @override
  String get weekday6 => '週六';

  @override
  String get weekday7 => '週日';

  @override
  String get hoursClosed => '公休';

  @override
  String get hoursAddRange => '新增時段';

  @override
  String get hoursCopyToOtherDays => '套用到其他天';

  @override
  String hoursCopyDialogTitle(String day) {
    return '把$day的時段套用到：';
  }

  @override
  String get hoursCopyApply => '套用';

  @override
  String get hoursOverlap => '時段重疊';

  @override
  String get hoursInvalidRange => '結束時間需晚於開始時間';

  @override
  String get hoursUnsaved => '有尚未儲存的變更';

  @override
  String get hoursRangeTo => '至';
}
