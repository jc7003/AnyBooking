import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('zh')];

  /// No description provided for @appTitle.
  ///
  /// In zh, this message translates to:
  /// **'AnyBooking'**
  String get appTitle;

  /// No description provided for @navHome.
  ///
  /// In zh, this message translates to:
  /// **'首頁'**
  String get navHome;

  /// No description provided for @navMyBookings.
  ///
  /// In zh, this message translates to:
  /// **'我的預約'**
  String get navMyBookings;

  /// No description provided for @navChats.
  ///
  /// In zh, this message translates to:
  /// **'對話'**
  String get navChats;

  /// No description provided for @navSettings.
  ///
  /// In zh, this message translates to:
  /// **'設定'**
  String get navSettings;

  /// No description provided for @navToday.
  ///
  /// In zh, this message translates to:
  /// **'今日'**
  String get navToday;

  /// No description provided for @navMerchantBookings.
  ///
  /// In zh, this message translates to:
  /// **'預約'**
  String get navMerchantBookings;

  /// No description provided for @comingSoon.
  ///
  /// In zh, this message translates to:
  /// **'建置中'**
  String get comingSoon;

  /// No description provided for @errorNotAuthenticated.
  ///
  /// In zh, this message translates to:
  /// **'請重新登入'**
  String get errorNotAuthenticated;

  /// No description provided for @errorNotAllowed.
  ///
  /// In zh, this message translates to:
  /// **'你沒有權限執行此操作'**
  String get errorNotAllowed;

  /// No description provided for @errorNotFound.
  ///
  /// In zh, this message translates to:
  /// **'找不到資料'**
  String get errorNotFound;

  /// No description provided for @errorServiceNotAvailable.
  ///
  /// In zh, this message translates to:
  /// **'此服務目前無法預約'**
  String get errorServiceNotAvailable;

  /// No description provided for @errorInvalidSlot.
  ///
  /// In zh, this message translates to:
  /// **'時段不正確'**
  String get errorInvalidSlot;

  /// No description provided for @errorOutOfWindow.
  ///
  /// In zh, this message translates to:
  /// **'此日期尚未開放預約'**
  String get errorOutOfWindow;

  /// No description provided for @errorCutoffPassed.
  ///
  /// In zh, this message translates to:
  /// **'已超過此時段的預約截止時間'**
  String get errorCutoffPassed;

  /// No description provided for @errorSlotUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'此時段已被預約，請選擇其他時段'**
  String get errorSlotUnavailable;

  /// No description provided for @errorDailyLimitReached.
  ///
  /// In zh, this message translates to:
  /// **'你已達此店家當日的預約上限'**
  String get errorDailyLimitReached;

  /// No description provided for @errorBlocked.
  ///
  /// In zh, this message translates to:
  /// **'目前無法預約此店家'**
  String get errorBlocked;

  /// No description provided for @errorInvalidState.
  ///
  /// In zh, this message translates to:
  /// **'此預約狀態已變更，請重新整理'**
  String get errorInvalidState;

  /// No description provided for @errorReasonRequired.
  ///
  /// In zh, this message translates to:
  /// **'請填寫原因'**
  String get errorReasonRequired;

  /// No description provided for @errorInvalidInput.
  ///
  /// In zh, this message translates to:
  /// **'輸入資料不正確'**
  String get errorInvalidInput;

  /// No description provided for @errorNetwork.
  ///
  /// In zh, this message translates to:
  /// **'網路連線異常，請檢查網路後再試一次'**
  String get errorNetwork;

  /// No description provided for @errorUnknown.
  ///
  /// In zh, this message translates to:
  /// **'發生錯誤，請稍後再試'**
  String get errorUnknown;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In zh, this message translates to:
  /// **'Email 或密碼錯誤'**
  String get errorInvalidCredentials;

  /// No description provided for @errorEmailAlreadyRegistered.
  ///
  /// In zh, this message translates to:
  /// **'此 Email 已經註冊，請直接登入'**
  String get errorEmailAlreadyRegistered;

  /// No description provided for @errorWeakPassword.
  ///
  /// In zh, this message translates to:
  /// **'密碼至少需要 6 個字元'**
  String get errorWeakPassword;

  /// No description provided for @errorEmailNotConfirmed.
  ///
  /// In zh, this message translates to:
  /// **'此 Email 尚未完成驗證，請輸入寄到信箱的驗證碼'**
  String get errorEmailNotConfirmed;

  /// No description provided for @loginTitle.
  ///
  /// In zh, this message translates to:
  /// **'登入'**
  String get loginTitle;

  /// No description provided for @signUpTitle.
  ///
  /// In zh, this message translates to:
  /// **'註冊'**
  String get signUpTitle;

  /// No description provided for @emailLabel.
  ///
  /// In zh, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In zh, this message translates to:
  /// **'密碼'**
  String get passwordLabel;

  /// No description provided for @loginButton.
  ///
  /// In zh, this message translates to:
  /// **'登入'**
  String get loginButton;

  /// No description provided for @signUpButton.
  ///
  /// In zh, this message translates to:
  /// **'註冊'**
  String get signUpButton;

  /// No description provided for @switchToSignUp.
  ///
  /// In zh, this message translates to:
  /// **'還沒有帳號？註冊'**
  String get switchToSignUp;

  /// No description provided for @switchToSignIn.
  ///
  /// In zh, this message translates to:
  /// **'已經有帳號？登入'**
  String get switchToSignIn;

  /// No description provided for @emailInvalid.
  ///
  /// In zh, this message translates to:
  /// **'請輸入正確的 Email'**
  String get emailInvalid;

  /// No description provided for @passwordTooShort.
  ///
  /// In zh, this message translates to:
  /// **'密碼至少需要 6 個字元'**
  String get passwordTooShort;

  /// No description provided for @logoutButton.
  ///
  /// In zh, this message translates to:
  /// **'登出'**
  String get logoutButton;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'確定要登出嗎？'**
  String get logoutConfirmTitle;

  /// No description provided for @cancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @loginOr.
  ///
  /// In zh, this message translates to:
  /// **'或'**
  String get loginOr;

  /// No description provided for @loginWithGoogle.
  ///
  /// In zh, this message translates to:
  /// **'使用 Google 登入'**
  String get loginWithGoogle;

  /// No description provided for @retry.
  ///
  /// In zh, this message translates to:
  /// **'重試'**
  String get retry;

  /// No description provided for @onboardingTitle.
  ///
  /// In zh, this message translates to:
  /// **'建立個人資料'**
  String get onboardingTitle;

  /// No description provided for @onboardingIntro.
  ///
  /// In zh, this message translates to:
  /// **'店家會看到你的名稱，方便確認預約。'**
  String get onboardingIntro;

  /// No description provided for @profileNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'名稱'**
  String get profileNameLabel;

  /// No description provided for @profileNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'請輸入名稱'**
  String get profileNameRequired;

  /// No description provided for @profilePhoneLabel.
  ///
  /// In zh, this message translates to:
  /// **'電話（選填）'**
  String get profilePhoneLabel;

  /// No description provided for @onboardingSubmit.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get onboardingSubmit;

  /// No description provided for @settingsProfile.
  ///
  /// In zh, this message translates to:
  /// **'個人資料'**
  String get settingsProfile;

  /// No description provided for @settingsNotifications.
  ///
  /// In zh, this message translates to:
  /// **'通知'**
  String get settingsNotifications;

  /// No description provided for @settingsCalendarSync.
  ///
  /// In zh, this message translates to:
  /// **'行事曆同步'**
  String get settingsCalendarSync;

  /// No description provided for @settingsSwitchToMerchant.
  ///
  /// In zh, this message translates to:
  /// **'切換為店家'**
  String get settingsSwitchToMerchant;

  /// No description provided for @settingsPrivacyPolicy.
  ///
  /// In zh, this message translates to:
  /// **'隱私權政策'**
  String get settingsPrivacyPolicy;

  /// No description provided for @settingsDeleteAccount.
  ///
  /// In zh, this message translates to:
  /// **'刪除帳號'**
  String get settingsDeleteAccount;

  /// No description provided for @next.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get next;

  /// No description provided for @back.
  ///
  /// In zh, this message translates to:
  /// **'上一步'**
  String get back;

  /// No description provided for @setupTitle.
  ///
  /// In zh, this message translates to:
  /// **'建立店家'**
  String get setupTitle;

  /// No description provided for @setupStepLabel.
  ///
  /// In zh, this message translates to:
  /// **'步驟 {current}/{total}'**
  String setupStepLabel(int current, int total);

  /// No description provided for @setupNameTitle.
  ///
  /// In zh, this message translates to:
  /// **'店名'**
  String get setupNameTitle;

  /// No description provided for @setupNameIntro.
  ///
  /// In zh, this message translates to:
  /// **'客人會在搜尋與店家頁看到這個名稱。'**
  String get setupNameIntro;

  /// No description provided for @shopNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'店名'**
  String get shopNameLabel;

  /// No description provided for @shopNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'請輸入店名'**
  String get shopNameRequired;

  /// No description provided for @setupServicesTitle.
  ///
  /// In zh, this message translates to:
  /// **'服務項目'**
  String get setupServicesTitle;

  /// No description provided for @setupHoursTitle.
  ///
  /// In zh, this message translates to:
  /// **'營業時間'**
  String get setupHoursTitle;

  /// No description provided for @setupRulesTitle.
  ///
  /// In zh, this message translates to:
  /// **'預約規則'**
  String get setupRulesTitle;

  /// No description provided for @setupRulesSkip.
  ///
  /// In zh, this message translates to:
  /// **'跳過，使用預設值'**
  String get setupRulesSkip;

  /// No description provided for @setupPublishTitle.
  ///
  /// In zh, this message translates to:
  /// **'公開店家'**
  String get setupPublishTitle;

  /// No description provided for @setupPublishIntro.
  ///
  /// In zh, this message translates to:
  /// **'公開後，客人就可以搜尋並預約你的店。'**
  String get setupPublishIntro;

  /// No description provided for @setupPublishNeedService.
  ///
  /// In zh, this message translates to:
  /// **'至少 1 個上架中的服務'**
  String get setupPublishNeedService;

  /// No description provided for @setupPublishNeedHours.
  ///
  /// In zh, this message translates to:
  /// **'至少 1 個營業時段'**
  String get setupPublishNeedHours;

  /// No description provided for @setupPublishButton.
  ///
  /// In zh, this message translates to:
  /// **'公開'**
  String get setupPublishButton;

  /// No description provided for @setupPublishLater.
  ///
  /// In zh, this message translates to:
  /// **'稍後再公開'**
  String get setupPublishLater;

  /// No description provided for @save.
  ///
  /// In zh, this message translates to:
  /// **'儲存'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In zh, this message translates to:
  /// **'已儲存'**
  String get saved;

  /// No description provided for @shopProfileTitle.
  ///
  /// In zh, this message translates to:
  /// **'店家資料'**
  String get shopProfileTitle;

  /// No description provided for @shopDescriptionLabel.
  ///
  /// In zh, this message translates to:
  /// **'介紹（選填）'**
  String get shopDescriptionLabel;

  /// No description provided for @shopAddressLabel.
  ///
  /// In zh, this message translates to:
  /// **'地址（選填）'**
  String get shopAddressLabel;

  /// No description provided for @shopPhoneLabel.
  ///
  /// In zh, this message translates to:
  /// **'電話（選填）'**
  String get shopPhoneLabel;

  /// No description provided for @shopCoverAdd.
  ///
  /// In zh, this message translates to:
  /// **'新增封面照'**
  String get shopCoverAdd;

  /// No description provided for @shopCoverChange.
  ///
  /// In zh, this message translates to:
  /// **'更換封面照'**
  String get shopCoverChange;

  /// No description provided for @shopPublishedLabel.
  ///
  /// In zh, this message translates to:
  /// **'公開店家'**
  String get shopPublishedLabel;

  /// No description provided for @shopPublishedHint.
  ///
  /// In zh, this message translates to:
  /// **'公開後，客人就可以搜尋並預約你的店'**
  String get shopPublishedHint;

  /// No description provided for @shopPublishBlocked.
  ///
  /// In zh, this message translates to:
  /// **'公開前還需要：'**
  String get shopPublishBlocked;

  /// No description provided for @merchantManagement.
  ///
  /// In zh, this message translates to:
  /// **'店家管理'**
  String get merchantManagement;

  /// No description provided for @settingsSwitchToCustomer.
  ///
  /// In zh, this message translates to:
  /// **'切換為客人'**
  String get settingsSwitchToCustomer;

  /// No description provided for @merchantServicesTitle.
  ///
  /// In zh, this message translates to:
  /// **'服務項目'**
  String get merchantServicesTitle;

  /// No description provided for @merchantHoursTitle.
  ///
  /// In zh, this message translates to:
  /// **'營業時間'**
  String get merchantHoursTitle;

  /// No description provided for @merchantRulesTitle.
  ///
  /// In zh, this message translates to:
  /// **'預約規則'**
  String get merchantRulesTitle;

  /// No description provided for @delete.
  ///
  /// In zh, this message translates to:
  /// **'刪除'**
  String get delete;

  /// No description provided for @servicesEmpty.
  ///
  /// In zh, this message translates to:
  /// **'還沒有服務項目'**
  String get servicesEmpty;

  /// No description provided for @servicesAdd.
  ///
  /// In zh, this message translates to:
  /// **'新增服務'**
  String get servicesAdd;

  /// No description provided for @serviceEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'編輯服務'**
  String get serviceEditTitle;

  /// No description provided for @serviceNewTitle.
  ///
  /// In zh, this message translates to:
  /// **'新增服務'**
  String get serviceNewTitle;

  /// No description provided for @serviceNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'名稱'**
  String get serviceNameLabel;

  /// No description provided for @serviceNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'請輸入名稱'**
  String get serviceNameRequired;

  /// No description provided for @serviceDurationLabel.
  ///
  /// In zh, this message translates to:
  /// **'時長'**
  String get serviceDurationLabel;

  /// No description provided for @servicePriceLabel.
  ///
  /// In zh, this message translates to:
  /// **'價格（選填）'**
  String get servicePriceLabel;

  /// No description provided for @servicePriceInvalid.
  ///
  /// In zh, this message translates to:
  /// **'請輸入 0 以上的整數'**
  String get servicePriceInvalid;

  /// No description provided for @serviceDescriptionLabel.
  ///
  /// In zh, this message translates to:
  /// **'說明（選填）'**
  String get serviceDescriptionLabel;

  /// No description provided for @serviceActiveLabel.
  ///
  /// In zh, this message translates to:
  /// **'上架'**
  String get serviceActiveLabel;

  /// No description provided for @serviceActiveHint.
  ///
  /// In zh, this message translates to:
  /// **'下架的服務不會出現在客人端，已成立的預約不受影響'**
  String get serviceActiveHint;

  /// No description provided for @serviceInactive.
  ///
  /// In zh, this message translates to:
  /// **'已下架'**
  String get serviceInactive;

  /// No description provided for @serviceDeleteConfirm.
  ///
  /// In zh, this message translates to:
  /// **'確定要刪除「{name}」嗎？'**
  String serviceDeleteConfirm(String name);

  /// No description provided for @serviceReorderHint.
  ///
  /// In zh, this message translates to:
  /// **'長按拖曳可調整順序'**
  String get serviceReorderHint;

  /// No description provided for @durationMinutes.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分鐘'**
  String durationMinutes(int minutes);

  /// No description provided for @durationHours.
  ///
  /// In zh, this message translates to:
  /// **'{hours} 小時'**
  String durationHours(int hours);

  /// No description provided for @durationHoursMinutes.
  ///
  /// In zh, this message translates to:
  /// **'{hours} 小時 {minutes} 分鐘'**
  String durationHoursMinutes(int hours, int minutes);

  /// No description provided for @priceTwd.
  ///
  /// In zh, this message translates to:
  /// **'NT\${price}'**
  String priceTwd(int price);

  /// No description provided for @weekday1.
  ///
  /// In zh, this message translates to:
  /// **'週一'**
  String get weekday1;

  /// No description provided for @weekday2.
  ///
  /// In zh, this message translates to:
  /// **'週二'**
  String get weekday2;

  /// No description provided for @weekday3.
  ///
  /// In zh, this message translates to:
  /// **'週三'**
  String get weekday3;

  /// No description provided for @weekday4.
  ///
  /// In zh, this message translates to:
  /// **'週四'**
  String get weekday4;

  /// No description provided for @weekday5.
  ///
  /// In zh, this message translates to:
  /// **'週五'**
  String get weekday5;

  /// No description provided for @weekday6.
  ///
  /// In zh, this message translates to:
  /// **'週六'**
  String get weekday6;

  /// No description provided for @weekday7.
  ///
  /// In zh, this message translates to:
  /// **'週日'**
  String get weekday7;

  /// No description provided for @hoursClosed.
  ///
  /// In zh, this message translates to:
  /// **'公休'**
  String get hoursClosed;

  /// No description provided for @hoursAddRange.
  ///
  /// In zh, this message translates to:
  /// **'新增時段'**
  String get hoursAddRange;

  /// No description provided for @hoursCopyToOtherDays.
  ///
  /// In zh, this message translates to:
  /// **'套用到其他天'**
  String get hoursCopyToOtherDays;

  /// No description provided for @hoursCopyDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'把{day}的時段套用到：'**
  String hoursCopyDialogTitle(String day);

  /// No description provided for @hoursCopyApply.
  ///
  /// In zh, this message translates to:
  /// **'套用'**
  String get hoursCopyApply;

  /// No description provided for @hoursOverlap.
  ///
  /// In zh, this message translates to:
  /// **'時段重疊'**
  String get hoursOverlap;

  /// No description provided for @hoursInvalidRange.
  ///
  /// In zh, this message translates to:
  /// **'結束時間需晚於開始時間'**
  String get hoursInvalidRange;

  /// No description provided for @hoursUnsaved.
  ///
  /// In zh, this message translates to:
  /// **'有尚未儲存的變更'**
  String get hoursUnsaved;

  /// No description provided for @hoursRangeTo.
  ///
  /// In zh, this message translates to:
  /// **'至'**
  String get hoursRangeTo;

  /// No description provided for @weekdayShort1.
  ///
  /// In zh, this message translates to:
  /// **'一'**
  String get weekdayShort1;

  /// No description provided for @weekdayShort2.
  ///
  /// In zh, this message translates to:
  /// **'二'**
  String get weekdayShort2;

  /// No description provided for @weekdayShort3.
  ///
  /// In zh, this message translates to:
  /// **'三'**
  String get weekdayShort3;

  /// No description provided for @weekdayShort4.
  ///
  /// In zh, this message translates to:
  /// **'四'**
  String get weekdayShort4;

  /// No description provided for @weekdayShort5.
  ///
  /// In zh, this message translates to:
  /// **'五'**
  String get weekdayShort5;

  /// No description provided for @weekdayShort6.
  ///
  /// In zh, this message translates to:
  /// **'六'**
  String get weekdayShort6;

  /// No description provided for @weekdayShort7.
  ///
  /// In zh, this message translates to:
  /// **'日'**
  String get weekdayShort7;

  /// No description provided for @dayToday.
  ///
  /// In zh, this message translates to:
  /// **'當天'**
  String get dayToday;

  /// No description provided for @dayTomorrow.
  ///
  /// In zh, this message translates to:
  /// **'隔天'**
  String get dayTomorrow;

  /// No description provided for @dayAfterTomorrow.
  ///
  /// In zh, this message translates to:
  /// **'後天'**
  String get dayAfterTomorrow;

  /// No description provided for @noLimit.
  ///
  /// In zh, this message translates to:
  /// **'不限制'**
  String get noLimit;

  /// No description provided for @ruleWindowLabel.
  ///
  /// In zh, this message translates to:
  /// **'可預約範圍'**
  String get ruleWindowLabel;

  /// No description provided for @ruleLeadTimeLabel.
  ///
  /// In zh, this message translates to:
  /// **'最晚下單時間'**
  String get ruleLeadTimeLabel;

  /// No description provided for @ruleConfirmLabel.
  ///
  /// In zh, this message translates to:
  /// **'確認期限'**
  String get ruleConfirmLabel;

  /// No description provided for @ruleDailyLimitLabel.
  ///
  /// In zh, this message translates to:
  /// **'每位客人每日上限'**
  String get ruleDailyLimitLabel;

  /// No description provided for @ruleBufferLabel.
  ///
  /// In zh, this message translates to:
  /// **'時段間緩衝'**
  String get ruleBufferLabel;

  /// No description provided for @rulesFooter.
  ///
  /// In zh, this message translates to:
  /// **'修改規則不會影響已成立的預約'**
  String get rulesFooter;

  /// No description provided for @ruleMonths.
  ///
  /// In zh, this message translates to:
  /// **'{months} 個月'**
  String ruleMonths(int months);

  /// No description provided for @ruleHours.
  ///
  /// In zh, this message translates to:
  /// **'{hours} 小時'**
  String ruleHours(int hours);

  /// No description provided for @ruleTimes.
  ///
  /// In zh, this message translates to:
  /// **'{count} 次'**
  String ruleTimes(int count);

  /// No description provided for @ruleLeadBefore.
  ///
  /// In zh, this message translates to:
  /// **'開始前 {duration}'**
  String ruleLeadBefore(String duration);

  /// No description provided for @ruleLeadPrevDay.
  ///
  /// In zh, this message translates to:
  /// **'前一天 {time}'**
  String ruleLeadPrevDay(String time);

  /// No description provided for @ruleLeadModeBefore.
  ///
  /// In zh, this message translates to:
  /// **'開始前'**
  String get ruleLeadModeBefore;

  /// No description provided for @ruleLeadModePrevDay.
  ///
  /// In zh, this message translates to:
  /// **'前一天'**
  String get ruleLeadModePrevDay;

  /// No description provided for @ruleLeadPrevDayTimeLabel.
  ///
  /// In zh, this message translates to:
  /// **'前一天幾點前'**
  String get ruleLeadPrevDayTimeLabel;

  /// No description provided for @ruleLeadExample.
  ///
  /// In zh, this message translates to:
  /// **'例：{slot} 的時段，客人最晚要在 {deadline} 前預約'**
  String ruleLeadExample(String slot, String deadline);

  /// No description provided for @ruleLeadNoLimitExample.
  ///
  /// In zh, this message translates to:
  /// **'例：客人可以預約到時段開始前'**
  String get ruleLeadNoLimitExample;

  /// No description provided for @ruleConfirmExample.
  ///
  /// In zh, this message translates to:
  /// **'例：客人 {ordered} 下單，你需在{deadline} 前確認；若預約時間更早，則需在預約開始前確認'**
  String ruleConfirmExample(String ordered, String deadline);

  /// No description provided for @ruleDailyLimitExample.
  ///
  /// In zh, this message translates to:
  /// **'以預約的服務日期計算，待確認與已確認都會計入'**
  String get ruleDailyLimitExample;

  /// No description provided for @ruleBufferExample.
  ///
  /// In zh, this message translates to:
  /// **'例：30 分鐘的服務 10:00 開始，下一個可預約時間為 {next}（緩衝結束後對齊整點或半點）'**
  String ruleBufferExample(String next);

  /// No description provided for @ruleWindowExample.
  ///
  /// In zh, this message translates to:
  /// **'例：今天是 {today}，客人最遠可以預約到 {end}'**
  String ruleWindowExample(String today, String end);

  /// No description provided for @searchTitle.
  ///
  /// In zh, this message translates to:
  /// **'搜尋店家'**
  String get searchTitle;

  /// No description provided for @searchHint.
  ///
  /// In zh, this message translates to:
  /// **'輸入店名'**
  String get searchHint;

  /// No description provided for @searchPrompt.
  ///
  /// In zh, this message translates to:
  /// **'輸入店名搜尋店家'**
  String get searchPrompt;

  /// No description provided for @searchNoResults.
  ///
  /// In zh, this message translates to:
  /// **'找不到符合的店家'**
  String get searchNoResults;

  /// No description provided for @shopServicesHeader.
  ///
  /// In zh, this message translates to:
  /// **'服務項目'**
  String get shopServicesHeader;

  /// No description provided for @shopNoServices.
  ///
  /// In zh, this message translates to:
  /// **'目前沒有可預約的服務'**
  String get shopNoServices;

  /// No description provided for @slotServiceTitle.
  ///
  /// In zh, this message translates to:
  /// **'{service}（{duration}）'**
  String slotServiceTitle(String service, String duration);

  /// No description provided for @slotPickDate.
  ///
  /// In zh, this message translates to:
  /// **'請選擇日期'**
  String get slotPickDate;

  /// No description provided for @periodMorning.
  ///
  /// In zh, this message translates to:
  /// **'上午'**
  String get periodMorning;

  /// No description provided for @periodAfternoon.
  ///
  /// In zh, this message translates to:
  /// **'下午'**
  String get periodAfternoon;

  /// No description provided for @periodEvening.
  ///
  /// In zh, this message translates to:
  /// **'晚上'**
  String get periodEvening;

  /// No description provided for @dayFull.
  ///
  /// In zh, this message translates to:
  /// **'此日已額滿'**
  String get dayFull;

  /// No description provided for @dayCutoff.
  ///
  /// In zh, this message translates to:
  /// **'今日已截止線上預約，如需協助請傳訊息給店家'**
  String get dayCutoff;

  /// No description provided for @dayClosed.
  ///
  /// In zh, this message translates to:
  /// **'公休'**
  String get dayClosed;

  /// No description provided for @dayOutOfWindow.
  ///
  /// In zh, this message translates to:
  /// **'尚未開放預約'**
  String get dayOutOfWindow;

  /// No description provided for @dayLimitReached.
  ///
  /// In zh, this message translates to:
  /// **'你已預約此店家當天的時段'**
  String get dayLimitReached;

  /// No description provided for @dayBlocked.
  ///
  /// In zh, this message translates to:
  /// **'目前無法預約此店家'**
  String get dayBlocked;

  /// No description provided for @confirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'確認預約'**
  String get confirmTitle;

  /// No description provided for @confirmShop.
  ///
  /// In zh, this message translates to:
  /// **'店家'**
  String get confirmShop;

  /// No description provided for @confirmService.
  ///
  /// In zh, this message translates to:
  /// **'服務'**
  String get confirmService;

  /// No description provided for @confirmTime.
  ///
  /// In zh, this message translates to:
  /// **'時間'**
  String get confirmTime;

  /// No description provided for @confirmPrice.
  ///
  /// In zh, this message translates to:
  /// **'價格'**
  String get confirmPrice;

  /// No description provided for @confirmNoteLabel.
  ///
  /// In zh, this message translates to:
  /// **'備註（選填）'**
  String get confirmNoteLabel;

  /// No description provided for @confirmRuleHint.
  ///
  /// In zh, this message translates to:
  /// **'店家將於 {deadline} 前確認，逾時未確認將自動取消'**
  String confirmRuleHint(String deadline);

  /// No description provided for @confirmSubmit.
  ///
  /// In zh, this message translates to:
  /// **'送出預約'**
  String get confirmSubmit;

  /// No description provided for @confirmBackToSlots.
  ///
  /// In zh, this message translates to:
  /// **'重新選擇時段'**
  String get confirmBackToSlots;

  /// No description provided for @submittedTitle.
  ///
  /// In zh, this message translates to:
  /// **'預約已送出'**
  String get submittedTitle;

  /// No description provided for @submittedWaiting.
  ///
  /// In zh, this message translates to:
  /// **'等待店家確認，期限 {deadline}'**
  String submittedWaiting(String deadline);

  /// No description provided for @submittedViewBooking.
  ///
  /// In zh, this message translates to:
  /// **'查看預約'**
  String get submittedViewBooking;

  /// No description provided for @submittedBackHome.
  ///
  /// In zh, this message translates to:
  /// **'回首頁'**
  String get submittedBackHome;

  /// No description provided for @statusPending.
  ///
  /// In zh, this message translates to:
  /// **'待確認'**
  String get statusPending;

  /// No description provided for @statusConfirmed.
  ///
  /// In zh, this message translates to:
  /// **'已確認'**
  String get statusConfirmed;

  /// No description provided for @statusRejected.
  ///
  /// In zh, this message translates to:
  /// **'未成立'**
  String get statusRejected;

  /// No description provided for @statusExpired.
  ///
  /// In zh, this message translates to:
  /// **'已逾時'**
  String get statusExpired;

  /// No description provided for @statusCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消'**
  String get statusCancelled;

  /// No description provided for @statusCompleted.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get statusCompleted;

  /// No description provided for @statusNoShow.
  ///
  /// In zh, this message translates to:
  /// **'未到場'**
  String get statusNoShow;

  /// No description provided for @remainingUnderMinute.
  ///
  /// In zh, this message translates to:
  /// **'不到 1 分鐘'**
  String get remainingUnderMinute;

  /// No description provided for @remainingMinutes.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分'**
  String remainingMinutes(int minutes);

  /// No description provided for @remainingHoursMinutes.
  ///
  /// In zh, this message translates to:
  /// **'{hours} 小時 {minutes} 分'**
  String remainingHoursMinutes(int hours, int minutes);

  /// No description provided for @bookingsUpcoming.
  ///
  /// In zh, this message translates to:
  /// **'即將到來'**
  String get bookingsUpcoming;

  /// No description provided for @bookingsPast.
  ///
  /// In zh, this message translates to:
  /// **'過去'**
  String get bookingsPast;

  /// No description provided for @bookingsUpcomingEmpty.
  ///
  /// In zh, this message translates to:
  /// **'目前沒有即將到來的預約'**
  String get bookingsUpcomingEmpty;

  /// No description provided for @bookingsPastEmpty.
  ///
  /// In zh, this message translates to:
  /// **'還沒有過去的預約'**
  String get bookingsPastEmpty;

  /// No description provided for @bookingDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'預約詳情'**
  String get bookingDetailTitle;

  /// No description provided for @bookingPendingDetail.
  ///
  /// In zh, this message translates to:
  /// **'等待店家確認，剩 {remaining}（期限 {deadline}）'**
  String bookingPendingDetail(String remaining, String deadline);

  /// No description provided for @bookingRejectedDetail.
  ///
  /// In zh, this message translates to:
  /// **'店家無法接受此預約'**
  String get bookingRejectedDetail;

  /// No description provided for @bookingRejectedWithReason.
  ///
  /// In zh, this message translates to:
  /// **'店家無法接受此預約：{reason}'**
  String bookingRejectedWithReason(String reason);

  /// No description provided for @bookingExpiredDetail.
  ///
  /// In zh, this message translates to:
  /// **'店家未於期限內回應，時段已釋放'**
  String get bookingExpiredDetail;

  /// No description provided for @bookingCancelledByMe.
  ///
  /// In zh, this message translates to:
  /// **'你已取消此預約'**
  String get bookingCancelledByMe;

  /// No description provided for @bookingCancelledByShop.
  ///
  /// In zh, this message translates to:
  /// **'店家已取消預約'**
  String get bookingCancelledByShop;

  /// No description provided for @bookingCancelledByShopWithReason.
  ///
  /// In zh, this message translates to:
  /// **'店家已取消預約：{reason}'**
  String bookingCancelledByShopWithReason(String reason);

  /// No description provided for @bookingOpenMap.
  ///
  /// In zh, this message translates to:
  /// **'地圖導航'**
  String get bookingOpenMap;

  /// No description provided for @bookingRebook.
  ///
  /// In zh, this message translates to:
  /// **'重新預約'**
  String get bookingRebook;

  /// No description provided for @bookingBookAgain.
  ///
  /// In zh, this message translates to:
  /// **'再次預約'**
  String get bookingBookAgain;

  /// No description provided for @bookingCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消預約'**
  String get bookingCancel;

  /// No description provided for @bookingCancelTitle.
  ///
  /// In zh, this message translates to:
  /// **'確定要取消預約嗎？'**
  String get bookingCancelTitle;

  /// No description provided for @bookingCancelReasonOptional.
  ///
  /// In zh, this message translates to:
  /// **'原因（選填）'**
  String get bookingCancelReasonOptional;

  /// No description provided for @bookingCancelKeep.
  ///
  /// In zh, this message translates to:
  /// **'不取消'**
  String get bookingCancelKeep;

  /// No description provided for @bookingCancelConfirm.
  ///
  /// In zh, this message translates to:
  /// **'確定取消'**
  String get bookingCancelConfirm;

  /// No description provided for @customerUnknown.
  ///
  /// In zh, this message translates to:
  /// **'客人'**
  String get customerUnknown;

  /// No description provided for @dialogBack.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get dialogBack;

  /// No description provided for @todayTitle.
  ///
  /// In zh, this message translates to:
  /// **'今日 {date}'**
  String todayTitle(String date);

  /// No description provided for @todayPendingHeader.
  ///
  /// In zh, this message translates to:
  /// **'待確認 ({count})'**
  String todayPendingHeader(int count);

  /// No description provided for @todayPendingEmpty.
  ///
  /// In zh, this message translates to:
  /// **'目前沒有待確認的預約'**
  String get todayPendingEmpty;

  /// No description provided for @todayScheduleHeader.
  ///
  /// In zh, this message translates to:
  /// **'今日行程'**
  String get todayScheduleHeader;

  /// No description provided for @todayScheduleEmpty.
  ///
  /// In zh, this message translates to:
  /// **'今天沒有行程'**
  String get todayScheduleEmpty;

  /// No description provided for @todayRemaining.
  ///
  /// In zh, this message translates to:
  /// **'剩 {remaining}'**
  String todayRemaining(String remaining);

  /// No description provided for @todayBreak.
  ///
  /// In zh, this message translates to:
  /// **'休息（至 {until}）'**
  String todayBreak(String until);

  /// No description provided for @merchantConfirm.
  ///
  /// In zh, this message translates to:
  /// **'確認'**
  String get merchantConfirm;

  /// No description provided for @merchantReject.
  ///
  /// In zh, this message translates to:
  /// **'拒絕'**
  String get merchantReject;

  /// No description provided for @merchantRejectTitle.
  ///
  /// In zh, this message translates to:
  /// **'拒絕這筆預約？'**
  String get merchantRejectTitle;

  /// No description provided for @merchantReasonOptional.
  ///
  /// In zh, this message translates to:
  /// **'原因（選填，會告訴客人）'**
  String get merchantReasonOptional;

  /// No description provided for @merchantCancelTitle.
  ///
  /// In zh, this message translates to:
  /// **'取消這筆預約？'**
  String get merchantCancelTitle;

  /// No description provided for @merchantReasonRequired.
  ///
  /// In zh, this message translates to:
  /// **'原因（必填，會告訴客人）'**
  String get merchantReasonRequired;

  /// No description provided for @merchantMarkNoShow.
  ///
  /// In zh, this message translates to:
  /// **'標記未到場'**
  String get merchantMarkNoShow;

  /// No description provided for @merchantNoShowConfirm.
  ///
  /// In zh, this message translates to:
  /// **'確定要把這筆預約標記為未到場嗎？'**
  String get merchantNoShowConfirm;

  /// No description provided for @merchantNoNote.
  ///
  /// In zh, this message translates to:
  /// **'沒有備註'**
  String get merchantNoNote;

  /// No description provided for @merchantPendingDetail.
  ///
  /// In zh, this message translates to:
  /// **'請在 {deadline} 前確認（剩 {remaining}），逾時將自動取消'**
  String merchantPendingDetail(String remaining, String deadline);

  /// No description provided for @merchantReasonLabel.
  ///
  /// In zh, this message translates to:
  /// **'原因：{reason}'**
  String merchantReasonLabel(String reason);

  /// No description provided for @merchantBookingsPending.
  ///
  /// In zh, this message translates to:
  /// **'待確認'**
  String get merchantBookingsPending;

  /// No description provided for @merchantBookingsFilterDate.
  ///
  /// In zh, this message translates to:
  /// **'依日期篩選'**
  String get merchantBookingsFilterDate;

  /// 前景推播橫幅的按鈕：開啟相關畫面
  ///
  /// In zh, this message translates to:
  /// **'查看'**
  String get pushView;

  /// S04 通知中心標題、鈴鐺的提示文字
  ///
  /// In zh, this message translates to:
  /// **'通知'**
  String get notificationsTitle;

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In zh, this message translates to:
  /// **'全部標為已讀'**
  String get notificationsMarkAllRead;

  /// No description provided for @notificationsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'目前沒有通知'**
  String get notificationsEmpty;

  /// No description provided for @notificationsLoadMore.
  ///
  /// In zh, this message translates to:
  /// **'載入更多'**
  String get notificationsLoadMore;

  /// 客人行事曆事件標題（docs/07 §3.3）
  ///
  /// In zh, this message translates to:
  /// **'{service} @ {shop}'**
  String calendarEventCustomerTitle(String service, String shop);

  /// 店家行事曆事件標題
  ///
  /// In zh, this message translates to:
  /// **'{service} - {customer}'**
  String calendarEventMerchantTitle(String service, String customer);

  /// No description provided for @calendarEventPhone.
  ///
  /// In zh, this message translates to:
  /// **'電話：{phone}'**
  String calendarEventPhone(String phone);

  /// No description provided for @calendarEventNote.
  ///
  /// In zh, this message translates to:
  /// **'客人備註：{note}'**
  String calendarEventNote(String note);

  /// 首次詢問行事曆同步的標題（docs/07 §3.1）
  ///
  /// In zh, this message translates to:
  /// **'加入行事曆'**
  String get calendarAskTitle;

  /// No description provided for @calendarAskMessage.
  ///
  /// In zh, this message translates to:
  /// **'預約確認後，要自動加入手機行事曆嗎？'**
  String get calendarAskMessage;

  /// No description provided for @calendarAskYes.
  ///
  /// In zh, this message translates to:
  /// **'自動加入'**
  String get calendarAskYes;

  /// No description provided for @calendarAskNo.
  ///
  /// In zh, this message translates to:
  /// **'不用了'**
  String get calendarAskNo;

  /// No description provided for @calendarPermissionDenied.
  ///
  /// In zh, this message translates to:
  /// **'需要行事曆權限才能自動加入，可以到系統設定開啟'**
  String get calendarPermissionDenied;

  /// No description provided for @calendarOpenSettings.
  ///
  /// In zh, this message translates to:
  /// **'前往設定'**
  String get calendarOpenSettings;

  /// S08 行事曆同步開關（docs/07 §3）
  ///
  /// In zh, this message translates to:
  /// **'自動加入手機行事曆'**
  String get calendarAutoSync;

  /// No description provided for @calendarAutoSyncHint.
  ///
  /// In zh, this message translates to:
  /// **'已確認的預約會加入行事曆，改期或取消時一併更新'**
  String get calendarAutoSyncHint;

  /// No description provided for @calendarTarget.
  ///
  /// In zh, this message translates to:
  /// **'寫入的行事曆'**
  String get calendarTarget;

  /// No description provided for @calendarDeviceDefault.
  ///
  /// In zh, this message translates to:
  /// **'裝置預設行事曆'**
  String get calendarDeviceDefault;

  /// No description provided for @calendarTargetHint.
  ///
  /// In zh, this message translates to:
  /// **'只影響之後新增的事件'**
  String get calendarTargetHint;

  /// No description provided for @calendarNoPermission.
  ///
  /// In zh, this message translates to:
  /// **'尚未允許行事曆權限'**
  String get calendarNoPermission;

  /// No description provided for @calendarLimitations.
  ///
  /// In zh, this message translates to:
  /// **'・自動同步在開啟 App 時執行。店家確認後，若一直沒有開啟 App，會在下次開啟時才加入行事曆；推播通知仍會告訴你預約已確認。\n・在行事曆 App 中刪除的預約，不會再被自動加回來。\n・同一支手機上，自己的預約與自己店家的預約都會同步。'**
  String get calendarLimitations;

  /// C08 手動加入行事曆按鈕（docs/07 §3.6）
  ///
  /// In zh, this message translates to:
  /// **'加入行事曆'**
  String get bookingAddToCalendar;

  /// No description provided for @bookingAddedToCalendar.
  ///
  /// In zh, this message translates to:
  /// **'已加入行事曆'**
  String get bookingAddedToCalendar;

  /// S05 對話列表沒有對話（docs/09 §3.6）
  ///
  /// In zh, this message translates to:
  /// **'目前沒有對話'**
  String get chatsEmpty;

  /// No description provided for @chatShopUnknown.
  ///
  /// In zh, this message translates to:
  /// **'店家'**
  String get chatShopUnknown;

  /// No description provided for @chatUnreadLabel.
  ///
  /// In zh, this message translates to:
  /// **'未讀'**
  String get chatUnreadLabel;

  /// S06 聊天室輸入框（docs/08 §1.7）
  ///
  /// In zh, this message translates to:
  /// **'輸入訊息…'**
  String get chatInputHint;

  /// No description provided for @chatSend.
  ///
  /// In zh, this message translates to:
  /// **'送出'**
  String get chatSend;

  /// No description provided for @chatBlocked.
  ///
  /// In zh, this message translates to:
  /// **'目前無法傳送訊息給此店家'**
  String get chatBlocked;

  /// No description provided for @chatViewBooking.
  ///
  /// In zh, this message translates to:
  /// **'查看預約'**
  String get chatViewBooking;

  /// C03／C08／M04 開啟對話的按鈕（docs/09 §3.6）
  ///
  /// In zh, this message translates to:
  /// **'傳訊息'**
  String get chatSendMessage;

  /// S06 ⋮ 選單（docs/09 §3.7）
  ///
  /// In zh, this message translates to:
  /// **'店家資訊'**
  String get chatMenuShopInfo;

  /// No description provided for @chatMenuReportShop.
  ///
  /// In zh, this message translates to:
  /// **'檢舉店家'**
  String get chatMenuReportShop;

  /// No description provided for @chatMenuReportCustomer.
  ///
  /// In zh, this message translates to:
  /// **'檢舉客人'**
  String get chatMenuReportCustomer;

  /// No description provided for @chatMenuBlock.
  ///
  /// In zh, this message translates to:
  /// **'封鎖此客人'**
  String get chatMenuBlock;

  /// No description provided for @chatMenuUnblock.
  ///
  /// In zh, this message translates to:
  /// **'解除封鎖'**
  String get chatMenuUnblock;

  /// No description provided for @chatReportMessage.
  ///
  /// In zh, this message translates to:
  /// **'檢舉此訊息'**
  String get chatReportMessage;

  /// No description provided for @chatBlockedBanner.
  ///
  /// In zh, this message translates to:
  /// **'已封鎖此客人'**
  String get chatBlockedBanner;

  /// No description provided for @reportTitle.
  ///
  /// In zh, this message translates to:
  /// **'檢舉'**
  String get reportTitle;

  /// No description provided for @reportReasonHarassment.
  ///
  /// In zh, this message translates to:
  /// **'騷擾或不當言論'**
  String get reportReasonHarassment;

  /// No description provided for @reportReasonScam.
  ///
  /// In zh, this message translates to:
  /// **'詐騙或垃圾訊息'**
  String get reportReasonScam;

  /// No description provided for @reportReasonOther.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get reportReasonOther;

  /// No description provided for @reportDetailLabel.
  ///
  /// In zh, this message translates to:
  /// **'補充說明（選填）'**
  String get reportDetailLabel;

  /// No description provided for @reportSubmit.
  ///
  /// In zh, this message translates to:
  /// **'送出檢舉'**
  String get reportSubmit;

  /// No description provided for @reportDone.
  ///
  /// In zh, this message translates to:
  /// **'已收到檢舉，我們會盡快處理'**
  String get reportDone;

  /// No description provided for @blockConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'封鎖此客人？'**
  String get blockConfirmTitle;

  /// No description provided for @blockConfirmMessage.
  ///
  /// In zh, this message translates to:
  /// **'封鎖後，此客人將無法預約你的店，也無法傳送訊息給你。既有的預約不會自動取消。'**
  String get blockConfirmMessage;

  /// No description provided for @blockConfirm.
  ///
  /// In zh, this message translates to:
  /// **'封鎖'**
  String get blockConfirm;

  /// No description provided for @blocksTitle.
  ///
  /// In zh, this message translates to:
  /// **'封鎖名單'**
  String get blocksTitle;

  /// No description provided for @blocksEmpty.
  ///
  /// In zh, this message translates to:
  /// **'沒有封鎖的客人'**
  String get blocksEmpty;

  /// No description provided for @blockedOn.
  ///
  /// In zh, this message translates to:
  /// **'封鎖於 {date}'**
  String blockedOn(String date);

  /// No description provided for @unblockConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'解除封鎖？'**
  String get unblockConfirmTitle;

  /// No description provided for @unblockConfirmMessage.
  ///
  /// In zh, this message translates to:
  /// **'解除後，{name} 可以再次預約與傳送訊息。'**
  String unblockConfirmMessage(String name);

  /// M09 請假列表（docs/09 §3.8）
  ///
  /// In zh, this message translates to:
  /// **'請假'**
  String get timeOffTitle;

  /// No description provided for @timeOffEmpty.
  ///
  /// In zh, this message translates to:
  /// **'目前沒有請假'**
  String get timeOffEmpty;

  /// No description provided for @timeOffAdd.
  ///
  /// In zh, this message translates to:
  /// **'新增請假'**
  String get timeOffAdd;

  /// No description provided for @timeOffDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'刪除請假？'**
  String get timeOffDeleteTitle;

  /// No description provided for @timeOffDeleteMessage.
  ///
  /// In zh, this message translates to:
  /// **'刪除後時段會恢復可預約，但已取消的預約不會恢復。'**
  String get timeOffDeleteMessage;

  /// No description provided for @timeOffDelete.
  ///
  /// In zh, this message translates to:
  /// **'刪除'**
  String get timeOffDelete;

  /// No description provided for @timeOffAllDay.
  ///
  /// In zh, this message translates to:
  /// **'整天'**
  String get timeOffAllDay;

  /// No description provided for @timeOffStartDate.
  ///
  /// In zh, this message translates to:
  /// **'開始日期'**
  String get timeOffStartDate;

  /// No description provided for @timeOffEndDate.
  ///
  /// In zh, this message translates to:
  /// **'結束日期'**
  String get timeOffEndDate;

  /// No description provided for @timeOffDate.
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get timeOffDate;

  /// No description provided for @timeOffStartTime.
  ///
  /// In zh, this message translates to:
  /// **'開始時間'**
  String get timeOffStartTime;

  /// No description provided for @timeOffEndTime.
  ///
  /// In zh, this message translates to:
  /// **'結束時間'**
  String get timeOffEndTime;

  /// No description provided for @timeOffReasonLabel.
  ///
  /// In zh, this message translates to:
  /// **'原因（選填，只有自己看得到）'**
  String get timeOffReasonLabel;

  /// No description provided for @timeOffNext.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get timeOffNext;

  /// No description provided for @timeOffInvalidRange.
  ///
  /// In zh, this message translates to:
  /// **'結束時間必須晚於開始時間，且不能早於現在'**
  String get timeOffInvalidRange;

  /// No description provided for @timeOffConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'確定請假？'**
  String get timeOffConfirmTitle;

  /// No description provided for @timeOffConfirmMessage.
  ///
  /// In zh, this message translates to:
  /// **'{range} 將不開放預約。'**
  String timeOffConfirmMessage(String range);

  /// No description provided for @timeOffCreated.
  ///
  /// In zh, this message translates to:
  /// **'已新增請假'**
  String get timeOffCreated;

  /// No description provided for @timeOffAffectedTitle.
  ///
  /// In zh, this message translates to:
  /// **'以下 {count} 筆預約將被取消'**
  String timeOffAffectedTitle(int count);

  /// No description provided for @timeOffMessageLabel.
  ///
  /// In zh, this message translates to:
  /// **'給客人的訊息'**
  String get timeOffMessageLabel;

  /// No description provided for @timeOffMessageRequired.
  ///
  /// In zh, this message translates to:
  /// **'請填寫給客人的訊息'**
  String get timeOffMessageRequired;

  /// No description provided for @timeOffDefaultMessage.
  ///
  /// In zh, this message translates to:
  /// **'很抱歉，店家當天臨時休息，您的預約已取消。歡迎重新預約其他時段，有任何問題可以直接傳訊息給我。'**
  String get timeOffDefaultMessage;

  /// No description provided for @timeOffCancelAndCreate.
  ///
  /// In zh, this message translates to:
  /// **'取消這些預約並請假'**
  String get timeOffCancelAndCreate;

  /// No description provided for @timeOffBack.
  ///
  /// In zh, this message translates to:
  /// **'修改期間'**
  String get timeOffBack;

  /// No description provided for @timeOffDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'已請假'**
  String get timeOffDoneTitle;

  /// No description provided for @timeOffNotified.
  ///
  /// In zh, this message translates to:
  /// **'已通知 {count} 位客人'**
  String timeOffNotified(int count);

  /// No description provided for @timeOffDone.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get timeOffDone;

  /// No description provided for @errorOtpInvalid.
  ///
  /// In zh, this message translates to:
  /// **'驗證碼錯誤或已過期，請重新輸入或重新寄送'**
  String get errorOtpInvalid;

  /// No description provided for @errorTooManyRequests.
  ///
  /// In zh, this message translates to:
  /// **'操作太頻繁，請稍後再試'**
  String get errorTooManyRequests;

  /// No description provided for @verifyEmailTitle.
  ///
  /// In zh, this message translates to:
  /// **'輸入驗證碼'**
  String get verifyEmailTitle;

  /// No description provided for @verifyEmailSentTo.
  ///
  /// In zh, this message translates to:
  /// **'驗證碼已寄到 {email}，請輸入信中的 6 位數字。沒收到的話，請看看垃圾郵件匣。'**
  String verifyEmailSentTo(String email);

  /// No description provided for @verifyEmailCodeLabel.
  ///
  /// In zh, this message translates to:
  /// **'驗證碼'**
  String get verifyEmailCodeLabel;

  /// No description provided for @verifyEmailButton.
  ///
  /// In zh, this message translates to:
  /// **'驗證'**
  String get verifyEmailButton;

  /// No description provided for @verifyEmailResend.
  ///
  /// In zh, this message translates to:
  /// **'重新寄送驗證碼'**
  String get verifyEmailResend;

  /// No description provided for @verifyEmailResendIn.
  ///
  /// In zh, this message translates to:
  /// **'重新寄送驗證碼（{seconds} 秒）'**
  String verifyEmailResendIn(int seconds);

  /// No description provided for @verifyEmailResent.
  ///
  /// In zh, this message translates to:
  /// **'已重新寄送驗證碼'**
  String get verifyEmailResent;

  /// No description provided for @verifyEmailBack.
  ///
  /// In zh, this message translates to:
  /// **'返回登入'**
  String get verifyEmailBack;

  /// No description provided for @profileAvatarChange.
  ///
  /// In zh, this message translates to:
  /// **'更換大頭貼'**
  String get profileAvatarChange;

  /// No description provided for @profileAvatarRemove.
  ///
  /// In zh, this message translates to:
  /// **'移除大頭貼'**
  String get profileAvatarRemove;

  /// No description provided for @profileEmailLabel.
  ///
  /// In zh, this message translates to:
  /// **'登入 Email'**
  String get profileEmailLabel;

  /// No description provided for @notificationSettingsPush.
  ///
  /// In zh, this message translates to:
  /// **'推播通知'**
  String get notificationSettingsPush;

  /// No description provided for @notificationSettingsOn.
  ///
  /// In zh, this message translates to:
  /// **'已開啟'**
  String get notificationSettingsOn;

  /// No description provided for @notificationSettingsOff.
  ///
  /// In zh, this message translates to:
  /// **'已關閉'**
  String get notificationSettingsOff;

  /// No description provided for @notificationSettingsNotDetermined.
  ///
  /// In zh, this message translates to:
  /// **'尚未設定'**
  String get notificationSettingsNotDetermined;

  /// No description provided for @notificationSettingsOffHint.
  ///
  /// In zh, this message translates to:
  /// **'推播關閉時，預約狀態變更與新訊息不會通知你。'**
  String get notificationSettingsOffHint;

  /// No description provided for @notificationSettingsEnable.
  ///
  /// In zh, this message translates to:
  /// **'開啟通知'**
  String get notificationSettingsEnable;

  /// No description provided for @notificationSettingsOpenSystem.
  ///
  /// In zh, this message translates to:
  /// **'前往系統設定'**
  String get notificationSettingsOpenSystem;

  /// No description provided for @notificationSettingsTypesTitle.
  ///
  /// In zh, this message translates to:
  /// **'會收到的通知'**
  String get notificationSettingsTypesTitle;

  /// No description provided for @notificationSettingsTypes.
  ///
  /// In zh, this message translates to:
  /// **'・預約狀態變更（新預約、確認、拒絕、取消、失效）\n・預約提醒\n・新訊息'**
  String get notificationSettingsTypes;

  /// No description provided for @notificationSettingsCenterHint.
  ///
  /// In zh, this message translates to:
  /// **'關閉推播仍可以在通知中心（鈴鐺）查看所有通知。'**
  String get notificationSettingsCenterHint;

  /// No description provided for @errorSamePassword.
  ///
  /// In zh, this message translates to:
  /// **'新密碼不能與目前的密碼相同'**
  String get errorSamePassword;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In zh, this message translates to:
  /// **'忘記密碼'**
  String get resetPasswordTitle;

  /// No description provided for @resetPasswordIntro.
  ///
  /// In zh, this message translates to:
  /// **'輸入註冊時使用的 Email，我們會寄 6 位數驗證碼給你，用來設定新密碼。'**
  String get resetPasswordIntro;

  /// No description provided for @resetPasswordSend.
  ///
  /// In zh, this message translates to:
  /// **'寄送驗證碼'**
  String get resetPasswordSend;

  /// No description provided for @resetPasswordSentTo.
  ///
  /// In zh, this message translates to:
  /// **'如果 {email} 已註冊，驗證碼已寄出。請輸入信中的 6 位數字並設定新密碼。沒收到的話，請看看垃圾郵件匣。'**
  String resetPasswordSentTo(String email);

  /// No description provided for @resetPasswordNewLabel.
  ///
  /// In zh, this message translates to:
  /// **'新密碼（至少 6 個字元）'**
  String get resetPasswordNewLabel;

  /// No description provided for @resetPasswordSubmit.
  ///
  /// In zh, this message translates to:
  /// **'重設密碼'**
  String get resetPasswordSubmit;

  /// No description provided for @resetPasswordEditEmail.
  ///
  /// In zh, this message translates to:
  /// **'修改 Email'**
  String get resetPasswordEditEmail;

  /// No description provided for @resetPasswordDone.
  ///
  /// In zh, this message translates to:
  /// **'密碼已更新'**
  String get resetPasswordDone;

  /// No description provided for @loginForgotPassword.
  ///
  /// In zh, this message translates to:
  /// **'忘記密碼？'**
  String get loginForgotPassword;

  /// No description provided for @errorReauthRequired.
  ///
  /// In zh, this message translates to:
  /// **'驗證已逾時，請重新取得驗證碼'**
  String get errorReauthRequired;

  /// No description provided for @deleteAccountWarningTitle.
  ///
  /// In zh, this message translates to:
  /// **'刪除帳號後無法復原'**
  String get deleteAccountWarningTitle;

  /// No description provided for @deleteAccountWarning.
  ///
  /// In zh, this message translates to:
  /// **'・你的名稱、電話、大頭貼會被刪除\n・尚未到來的預約會取消並通知對方，之後從對方的預約列表移除\n・與你的對話會保留給對方，但對方無法再傳訊息給你\n・如果你有店家，店家頁會停止公開，客人無法再預約\n・過去的預約與對話會保留給對方，顯示為「已刪除的使用者」'**
  String get deleteAccountWarning;

  /// No description provided for @deleteAccountCodeHint.
  ///
  /// In zh, this message translates to:
  /// **'為了確認是你本人，我們會寄 6 位數驗證碼到 {email}，輸入正確的驗證碼後才能刪除。'**
  String deleteAccountCodeHint(String email);

  /// No description provided for @deleteAccountButton.
  ///
  /// In zh, this message translates to:
  /// **'永久刪除帳號'**
  String get deleteAccountButton;

  /// No description provided for @deleteAccountConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'確定要永久刪除帳號嗎？'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'此操作無法復原。'**
  String get deleteAccountConfirmBody;

  /// No description provided for @deleteAccountDone.
  ///
  /// In zh, this message translates to:
  /// **'帳號已刪除'**
  String get deleteAccountDone;

  /// No description provided for @chatPartyDeletedBanner.
  ///
  /// In zh, this message translates to:
  /// **'對方已刪除帳號，無法再傳送訊息。過去的訊息會保留。'**
  String get chatPartyDeletedBanner;

  /// No description provided for @chatPartyDeletedHint.
  ///
  /// In zh, this message translates to:
  /// **'無法傳送訊息'**
  String get chatPartyDeletedHint;

  /// No description provided for @chatMenuHide.
  ///
  /// In zh, this message translates to:
  /// **'移除對話'**
  String get chatMenuHide;

  /// No description provided for @chatHideTitle.
  ///
  /// In zh, this message translates to:
  /// **'移除對話？'**
  String get chatHideTitle;

  /// No description provided for @chatHideMessage.
  ///
  /// In zh, this message translates to:
  /// **'移除後這個對話會從你的列表隱藏，對方傳來新訊息時會再出現。'**
  String get chatHideMessage;

  /// No description provided for @chatHideDeletedMessage.
  ///
  /// In zh, this message translates to:
  /// **'對方已刪除帳號，移除後對話紀錄會永久刪除，無法復原。'**
  String get chatHideDeletedMessage;

  /// No description provided for @chatHideConfirm.
  ///
  /// In zh, this message translates to:
  /// **'移除'**
  String get chatHideConfirm;

  /// No description provided for @chatHidden.
  ///
  /// In zh, this message translates to:
  /// **'已移除對話'**
  String get chatHidden;

  /// No description provided for @settingsTestCrash.
  ///
  /// In zh, this message translates to:
  /// **'傳送測試當機（開發版）'**
  String get settingsTestCrash;

  /// No description provided for @settingsTerms.
  ///
  /// In zh, this message translates to:
  /// **'服務條款'**
  String get settingsTerms;

  /// No description provided for @shareLinkNotFoundTitle.
  ///
  /// In zh, this message translates to:
  /// **'找不到這家店'**
  String get shareLinkNotFoundTitle;

  /// No description provided for @shareLinkNotFoundMessage.
  ///
  /// In zh, this message translates to:
  /// **'連結可能有誤，或店家目前沒有開放預約。'**
  String get shareLinkNotFoundMessage;

  /// No description provided for @shareLinkGoHome.
  ///
  /// In zh, this message translates to:
  /// **'回到首頁'**
  String get shareLinkGoHome;

  /// No description provided for @shareShopTitle.
  ///
  /// In zh, this message translates to:
  /// **'分享店家'**
  String get shareShopTitle;

  /// No description provided for @shareShopUnpublished.
  ///
  /// In zh, this message translates to:
  /// **'店家尚未公開，客人打開連結會看到「找不到這家店」'**
  String get shareShopUnpublished;

  /// No description provided for @shareShopCardCaption.
  ///
  /// In zh, this message translates to:
  /// **'掃描 QR Code，在 AnyBooking 預約'**
  String get shareShopCardCaption;

  /// No description provided for @shareShopCopy.
  ///
  /// In zh, this message translates to:
  /// **'複製'**
  String get shareShopCopy;

  /// No description provided for @shareShopCopied.
  ///
  /// In zh, this message translates to:
  /// **'已複製連結'**
  String get shareShopCopied;

  /// No description provided for @shareShopShareLink.
  ///
  /// In zh, this message translates to:
  /// **'分享連結'**
  String get shareShopShareLink;

  /// No description provided for @shareShopShareImage.
  ///
  /// In zh, this message translates to:
  /// **'分享圖片'**
  String get shareShopShareImage;

  /// No description provided for @shareShopSaveImage.
  ///
  /// In zh, this message translates to:
  /// **'儲存圖片'**
  String get shareShopSaveImage;

  /// No description provided for @shareShopSaved.
  ///
  /// In zh, this message translates to:
  /// **'已儲存到相簿'**
  String get shareShopSaved;

  /// No description provided for @shareShopSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'無法儲存圖片'**
  String get shareShopSaveFailed;

  /// No description provided for @shareShopMessage.
  ///
  /// In zh, this message translates to:
  /// **'在 AnyBooking 預約 {name}：{link}'**
  String shareShopMessage(String name, String link);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
