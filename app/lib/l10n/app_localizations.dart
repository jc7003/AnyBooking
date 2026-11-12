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
  /// **'請先到信箱點擊驗證連結'**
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

  /// No description provided for @signUpConfirmationSent.
  ///
  /// In zh, this message translates to:
  /// **'已寄出驗證信，請到信箱點擊連結後再登入'**
  String get signUpConfirmationSent;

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
