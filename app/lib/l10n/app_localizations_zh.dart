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
  String get navToday => '今日';

  @override
  String get navMerchantBookings => '預約';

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
  String get errorEmailNotConfirmed => '此 Email 尚未完成驗證，請輸入寄到信箱的驗證碼';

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

  @override
  String get weekdayShort1 => '一';

  @override
  String get weekdayShort2 => '二';

  @override
  String get weekdayShort3 => '三';

  @override
  String get weekdayShort4 => '四';

  @override
  String get weekdayShort5 => '五';

  @override
  String get weekdayShort6 => '六';

  @override
  String get weekdayShort7 => '日';

  @override
  String get dayToday => '當天';

  @override
  String get dayTomorrow => '隔天';

  @override
  String get dayAfterTomorrow => '後天';

  @override
  String get noLimit => '不限制';

  @override
  String get ruleWindowLabel => '可預約範圍';

  @override
  String get ruleLeadTimeLabel => '最晚下單時間';

  @override
  String get ruleConfirmLabel => '確認期限';

  @override
  String get ruleDailyLimitLabel => '每位客人每日上限';

  @override
  String get ruleBufferLabel => '時段間緩衝';

  @override
  String get rulesFooter => '修改規則不會影響已成立的預約';

  @override
  String ruleMonths(int months) {
    return '$months 個月';
  }

  @override
  String ruleHours(int hours) {
    return '$hours 小時';
  }

  @override
  String ruleTimes(int count) {
    return '$count 次';
  }

  @override
  String ruleLeadBefore(String duration) {
    return '開始前 $duration';
  }

  @override
  String ruleLeadPrevDay(String time) {
    return '前一天 $time';
  }

  @override
  String get ruleLeadModeBefore => '開始前';

  @override
  String get ruleLeadModePrevDay => '前一天';

  @override
  String get ruleLeadPrevDayTimeLabel => '前一天幾點前';

  @override
  String ruleLeadExample(String slot, String deadline) {
    return '例：$slot 的時段，客人最晚要在 $deadline 前預約';
  }

  @override
  String get ruleLeadNoLimitExample => '例：客人可以預約到時段開始前';

  @override
  String ruleConfirmExample(String ordered, String deadline) {
    return '例：客人 $ordered 下單，你需在$deadline 前確認；若預約時間更早，則需在預約開始前確認';
  }

  @override
  String get ruleDailyLimitExample => '以預約的服務日期計算，待確認與已確認都會計入';

  @override
  String ruleBufferExample(String next) {
    return '例：30 分鐘的服務 10:00 開始，下一個可預約時間為 $next（緩衝結束後對齊整點或半點）';
  }

  @override
  String ruleWindowExample(String today, String end) {
    return '例：今天是 $today，客人最遠可以預約到 $end';
  }

  @override
  String get searchTitle => '搜尋店家';

  @override
  String get searchHint => '輸入店名';

  @override
  String get searchPrompt => '輸入店名搜尋店家';

  @override
  String get searchNoResults => '找不到符合的店家';

  @override
  String get shopServicesHeader => '服務項目';

  @override
  String get shopNoServices => '目前沒有可預約的服務';

  @override
  String slotServiceTitle(String service, String duration) {
    return '$service（$duration）';
  }

  @override
  String get slotPickDate => '請選擇日期';

  @override
  String get periodMorning => '上午';

  @override
  String get periodAfternoon => '下午';

  @override
  String get periodEvening => '晚上';

  @override
  String get dayFull => '此日已額滿';

  @override
  String get dayCutoff => '今日已截止線上預約，如需協助請傳訊息給店家';

  @override
  String get dayClosed => '公休';

  @override
  String get dayOutOfWindow => '尚未開放預約';

  @override
  String get dayLimitReached => '你已預約此店家當天的時段';

  @override
  String get dayBlocked => '目前無法預約此店家';

  @override
  String get confirmTitle => '確認預約';

  @override
  String get confirmShop => '店家';

  @override
  String get confirmService => '服務';

  @override
  String get confirmTime => '時間';

  @override
  String get confirmPrice => '價格';

  @override
  String get confirmNoteLabel => '備註（選填）';

  @override
  String confirmRuleHint(String deadline) {
    return '店家將於 $deadline 前確認，逾時未確認將自動取消';
  }

  @override
  String get confirmSubmit => '送出預約';

  @override
  String get confirmBackToSlots => '重新選擇時段';

  @override
  String get submittedTitle => '預約已送出';

  @override
  String submittedWaiting(String deadline) {
    return '等待店家確認，期限 $deadline';
  }

  @override
  String get submittedViewBooking => '查看預約';

  @override
  String get submittedBackHome => '回首頁';

  @override
  String get statusPending => '待確認';

  @override
  String get statusConfirmed => '已確認';

  @override
  String get statusRejected => '未成立';

  @override
  String get statusExpired => '已逾時';

  @override
  String get statusCancelled => '已取消';

  @override
  String get statusCompleted => '已完成';

  @override
  String get statusNoShow => '未到場';

  @override
  String get remainingUnderMinute => '不到 1 分鐘';

  @override
  String remainingMinutes(int minutes) {
    return '$minutes 分';
  }

  @override
  String remainingHoursMinutes(int hours, int minutes) {
    return '$hours 小時 $minutes 分';
  }

  @override
  String get bookingsUpcoming => '即將到來';

  @override
  String get bookingsPast => '過去';

  @override
  String get bookingsUpcomingEmpty => '目前沒有即將到來的預約';

  @override
  String get bookingsPastEmpty => '還沒有過去的預約';

  @override
  String get bookingDetailTitle => '預約詳情';

  @override
  String bookingPendingDetail(String remaining, String deadline) {
    return '等待店家確認，剩 $remaining（期限 $deadline）';
  }

  @override
  String get bookingRejectedDetail => '店家無法接受此預約';

  @override
  String bookingRejectedWithReason(String reason) {
    return '店家無法接受此預約：$reason';
  }

  @override
  String get bookingExpiredDetail => '店家未於期限內回應，時段已釋放';

  @override
  String get bookingCancelledByMe => '你已取消此預約';

  @override
  String get bookingCancelledByShop => '店家已取消預約';

  @override
  String bookingCancelledByShopWithReason(String reason) {
    return '店家已取消預約：$reason';
  }

  @override
  String get bookingOpenMap => '地圖導航';

  @override
  String get bookingRebook => '重新預約';

  @override
  String get bookingBookAgain => '再次預約';

  @override
  String get bookingCancel => '取消預約';

  @override
  String get bookingCancelTitle => '確定要取消預約嗎？';

  @override
  String get bookingCancelReasonOptional => '原因（選填）';

  @override
  String get bookingCancelKeep => '不取消';

  @override
  String get bookingCancelConfirm => '確定取消';

  @override
  String get customerUnknown => '客人';

  @override
  String get dialogBack => '返回';

  @override
  String todayTitle(String date) {
    return '今日 $date';
  }

  @override
  String todayPendingHeader(int count) {
    return '待確認 ($count)';
  }

  @override
  String get todayPendingEmpty => '目前沒有待確認的預約';

  @override
  String get todayScheduleHeader => '今日行程';

  @override
  String get todayScheduleEmpty => '今天沒有行程';

  @override
  String todayRemaining(String remaining) {
    return '剩 $remaining';
  }

  @override
  String todayBreak(String until) {
    return '休息（至 $until）';
  }

  @override
  String get merchantConfirm => '確認';

  @override
  String get merchantReject => '拒絕';

  @override
  String get merchantRejectTitle => '拒絕這筆預約？';

  @override
  String get merchantReasonOptional => '原因（選填，會告訴客人）';

  @override
  String get merchantCancelTitle => '取消這筆預約？';

  @override
  String get merchantReasonRequired => '原因（必填，會告訴客人）';

  @override
  String get merchantMarkNoShow => '標記未到場';

  @override
  String get merchantNoShowConfirm => '確定要把這筆預約標記為未到場嗎？';

  @override
  String get merchantNoNote => '沒有備註';

  @override
  String merchantPendingDetail(String remaining, String deadline) {
    return '請在 $deadline 前確認（剩 $remaining），逾時將自動取消';
  }

  @override
  String merchantReasonLabel(String reason) {
    return '原因：$reason';
  }

  @override
  String get merchantBookingsPending => '待確認';

  @override
  String get merchantBookingsFilterDate => '依日期篩選';

  @override
  String get pushView => '查看';

  @override
  String get notificationsTitle => '通知';

  @override
  String get notificationsMarkAllRead => '全部標為已讀';

  @override
  String get notificationsEmpty => '目前沒有通知';

  @override
  String get notificationsLoadMore => '載入更多';

  @override
  String calendarEventCustomerTitle(String service, String shop) {
    return '$service @ $shop';
  }

  @override
  String calendarEventMerchantTitle(String service, String customer) {
    return '$service - $customer';
  }

  @override
  String calendarEventPhone(String phone) {
    return '電話：$phone';
  }

  @override
  String calendarEventNote(String note) {
    return '客人備註：$note';
  }

  @override
  String get calendarAskTitle => '加入行事曆';

  @override
  String get calendarAskMessage => '預約確認後，要自動加入手機行事曆嗎？';

  @override
  String get calendarAskYes => '自動加入';

  @override
  String get calendarAskNo => '不用了';

  @override
  String get calendarPermissionDenied => '需要行事曆權限才能自動加入，可以到系統設定開啟';

  @override
  String get calendarOpenSettings => '前往設定';

  @override
  String get calendarAutoSync => '自動加入手機行事曆';

  @override
  String get calendarAutoSyncHint => '已確認的預約會加入行事曆，改期或取消時一併更新';

  @override
  String get calendarTarget => '寫入的行事曆';

  @override
  String get calendarDeviceDefault => '裝置預設行事曆';

  @override
  String get calendarTargetHint => '只影響之後新增的事件';

  @override
  String get calendarNoPermission => '尚未允許行事曆權限';

  @override
  String get calendarLimitations =>
      '・自動同步在開啟 App 時執行。店家確認後，若一直沒有開啟 App，會在下次開啟時才加入行事曆；推播通知仍會告訴你預約已確認。\n・在行事曆 App 中刪除的預約，不會再被自動加回來。\n・同一支手機上，自己的預約與自己店家的預約都會同步。';

  @override
  String get bookingAddToCalendar => '加入行事曆';

  @override
  String get bookingAddedToCalendar => '已加入行事曆';

  @override
  String get chatsEmpty => '目前沒有對話';

  @override
  String get chatShopUnknown => '店家';

  @override
  String get chatUnreadLabel => '未讀';

  @override
  String get chatInputHint => '輸入訊息…';

  @override
  String get chatSend => '送出';

  @override
  String get chatBlocked => '目前無法傳送訊息給此店家';

  @override
  String get chatViewBooking => '查看預約';

  @override
  String get chatSendMessage => '傳訊息';

  @override
  String get chatMenuShopInfo => '店家資訊';

  @override
  String get chatMenuReportShop => '檢舉店家';

  @override
  String get chatMenuReportCustomer => '檢舉客人';

  @override
  String get chatMenuBlock => '封鎖此客人';

  @override
  String get chatMenuUnblock => '解除封鎖';

  @override
  String get chatReportMessage => '檢舉此訊息';

  @override
  String get chatBlockedBanner => '已封鎖此客人';

  @override
  String get reportTitle => '檢舉';

  @override
  String get reportReasonHarassment => '騷擾或不當言論';

  @override
  String get reportReasonScam => '詐騙或垃圾訊息';

  @override
  String get reportReasonOther => '其他';

  @override
  String get reportDetailLabel => '補充說明（選填）';

  @override
  String get reportSubmit => '送出檢舉';

  @override
  String get reportDone => '已收到檢舉，我們會盡快處理';

  @override
  String get blockConfirmTitle => '封鎖此客人？';

  @override
  String get blockConfirmMessage => '封鎖後，此客人將無法預約你的店，也無法傳送訊息給你。既有的預約不會自動取消。';

  @override
  String get blockConfirm => '封鎖';

  @override
  String get blocksTitle => '封鎖名單';

  @override
  String get blocksEmpty => '沒有封鎖的客人';

  @override
  String blockedOn(String date) {
    return '封鎖於 $date';
  }

  @override
  String get unblockConfirmTitle => '解除封鎖？';

  @override
  String unblockConfirmMessage(String name) {
    return '解除後，$name 可以再次預約與傳送訊息。';
  }

  @override
  String get timeOffTitle => '請假';

  @override
  String get timeOffEmpty => '目前沒有請假';

  @override
  String get timeOffAdd => '新增請假';

  @override
  String get timeOffDeleteTitle => '刪除請假？';

  @override
  String get timeOffDeleteMessage => '刪除後時段會恢復可預約，但已取消的預約不會恢復。';

  @override
  String get timeOffDelete => '刪除';

  @override
  String get timeOffAllDay => '整天';

  @override
  String get timeOffStartDate => '開始日期';

  @override
  String get timeOffEndDate => '結束日期';

  @override
  String get timeOffDate => '日期';

  @override
  String get timeOffStartTime => '開始時間';

  @override
  String get timeOffEndTime => '結束時間';

  @override
  String get timeOffReasonLabel => '原因（選填，只有自己看得到）';

  @override
  String get timeOffNext => '下一步';

  @override
  String get timeOffInvalidRange => '結束時間必須晚於開始時間，且不能早於現在';

  @override
  String get timeOffConfirmTitle => '確定請假？';

  @override
  String timeOffConfirmMessage(String range) {
    return '$range 將不開放預約。';
  }

  @override
  String get timeOffCreated => '已新增請假';

  @override
  String timeOffAffectedTitle(int count) {
    return '以下 $count 筆預約將被取消';
  }

  @override
  String get timeOffMessageLabel => '給客人的訊息';

  @override
  String get timeOffMessageRequired => '請填寫給客人的訊息';

  @override
  String get timeOffDefaultMessage =>
      '很抱歉，店家當天臨時休息，您的預約已取消。歡迎重新預約其他時段，有任何問題可以直接傳訊息給我。';

  @override
  String get timeOffCancelAndCreate => '取消這些預約並請假';

  @override
  String get timeOffBack => '修改期間';

  @override
  String get timeOffDoneTitle => '已請假';

  @override
  String timeOffNotified(int count) {
    return '已通知 $count 位客人';
  }

  @override
  String get timeOffDone => '完成';

  @override
  String get errorOtpInvalid => '驗證碼錯誤或已過期，請重新輸入或重新寄送';

  @override
  String get errorTooManyRequests => '操作太頻繁，請稍後再試';

  @override
  String get verifyEmailTitle => '輸入驗證碼';

  @override
  String verifyEmailSentTo(String email) {
    return '驗證碼已寄到 $email，請輸入信中的 6 位數字。沒收到的話，請看看垃圾郵件匣。';
  }

  @override
  String get verifyEmailCodeLabel => '驗證碼';

  @override
  String get verifyEmailButton => '驗證';

  @override
  String get verifyEmailResend => '重新寄送驗證碼';

  @override
  String verifyEmailResendIn(int seconds) {
    return '重新寄送驗證碼（$seconds 秒）';
  }

  @override
  String get verifyEmailResent => '已重新寄送驗證碼';

  @override
  String get verifyEmailBack => '返回登入';

  @override
  String get profileAvatarChange => '更換大頭貼';

  @override
  String get profileAvatarRemove => '移除大頭貼';

  @override
  String get profileEmailLabel => '登入 Email';

  @override
  String get notificationSettingsPush => '推播通知';

  @override
  String get notificationSettingsOn => '已開啟';

  @override
  String get notificationSettingsOff => '已關閉';

  @override
  String get notificationSettingsNotDetermined => '尚未設定';

  @override
  String get notificationSettingsOffHint => '推播關閉時，預約狀態變更與新訊息不會通知你。';

  @override
  String get notificationSettingsEnable => '開啟通知';

  @override
  String get notificationSettingsOpenSystem => '前往系統設定';

  @override
  String get notificationSettingsTypesTitle => '會收到的通知';

  @override
  String get notificationSettingsTypes =>
      '・預約狀態變更（新預約、確認、拒絕、取消、失效）\n・預約提醒\n・新訊息';

  @override
  String get notificationSettingsCenterHint => '關閉推播仍可以在通知中心（鈴鐺）查看所有通知。';

  @override
  String get errorSamePassword => '新密碼不能與目前的密碼相同';

  @override
  String get resetPasswordTitle => '忘記密碼';

  @override
  String get resetPasswordIntro => '輸入註冊時使用的 Email，我們會寄 6 位數驗證碼給你，用來設定新密碼。';

  @override
  String get resetPasswordSend => '寄送驗證碼';

  @override
  String resetPasswordSentTo(String email) {
    return '如果 $email 已註冊，驗證碼已寄出。請輸入信中的 6 位數字並設定新密碼。沒收到的話，請看看垃圾郵件匣。';
  }

  @override
  String get resetPasswordNewLabel => '新密碼（至少 6 個字元）';

  @override
  String get resetPasswordSubmit => '重設密碼';

  @override
  String get resetPasswordEditEmail => '修改 Email';

  @override
  String get resetPasswordDone => '密碼已更新';

  @override
  String get loginForgotPassword => '忘記密碼？';

  @override
  String get errorReauthRequired => '驗證已逾時，請重新取得驗證碼';

  @override
  String get deleteAccountWarningTitle => '刪除帳號後無法復原';

  @override
  String get deleteAccountWarning =>
      '・你的名稱、電話、大頭貼會被刪除\n・尚未到來的預約會取消並通知對方，之後從對方的預約列表移除\n・與你的對話會保留給對方，但對方無法再傳訊息給你\n・如果你有店家，店家頁會停止公開，客人無法再預約\n・過去的預約與對話會保留給對方，顯示為「已刪除的使用者」';

  @override
  String deleteAccountCodeHint(String email) {
    return '為了確認是你本人，我們會寄 6 位數驗證碼到 $email，輸入正確的驗證碼後才能刪除。';
  }

  @override
  String get deleteAccountButton => '永久刪除帳號';

  @override
  String get deleteAccountConfirmTitle => '確定要永久刪除帳號嗎？';

  @override
  String get deleteAccountConfirmBody => '此操作無法復原。';

  @override
  String get deleteAccountDone => '帳號已刪除';

  @override
  String get chatPartyDeletedBanner => '對方已刪除帳號，無法再傳送訊息。過去的訊息會保留。';

  @override
  String get chatPartyDeletedHint => '無法傳送訊息';

  @override
  String get chatMenuHide => '移除對話';

  @override
  String get chatHideTitle => '移除對話？';

  @override
  String get chatHideMessage => '移除後這個對話會從你的列表隱藏，對方傳來新訊息時會再出現。';

  @override
  String get chatHideDeletedMessage => '對方已刪除帳號，移除後對話紀錄會永久刪除，無法復原。';

  @override
  String get chatHideConfirm => '移除';

  @override
  String get chatHidden => '已移除對話';

  @override
  String get settingsTestCrash => '傳送測試當機（開發版）';

  @override
  String get settingsTerms => '服務條款';

  @override
  String get shareLinkNotFoundTitle => '找不到這家店';

  @override
  String get shareLinkNotFoundMessage => '連結可能有誤，或店家目前沒有開放預約。';

  @override
  String get shareLinkGoHome => '回到首頁';

  @override
  String get shareShopTitle => '分享店家';

  @override
  String get shareShopUnpublished => '店家尚未公開，客人打開連結會看到「找不到這家店」';

  @override
  String get shareShopCardCaption => '掃描 QR Code，在 AnyBooking 預約';

  @override
  String get shareShopCopy => '複製';

  @override
  String get shareShopCopied => '已複製連結';

  @override
  String get shareShopShareLink => '分享連結';

  @override
  String get shareShopShareImage => '分享圖片';

  @override
  String get shareShopSaveImage => '儲存圖片';

  @override
  String get shareShopSaved => '已儲存到相簿';

  @override
  String get shareShopSaveFailed => '無法儲存圖片';

  @override
  String shareShopMessage(String name, String link) {
    return '在 AnyBooking 預約 $name：$link';
  }
}
