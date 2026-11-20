import '../../l10n/app_localizations.dart';
import 'app_error_code.dart';

/// 錯誤種類 → 顯示給使用者的中文訊息（文字集中在 app_zh.arb）。
extension AppErrorCodeMessage on AppErrorCode {
  String message(AppLocalizations l10n) => switch (this) {
    AppErrorCode.notAuthenticated => l10n.errorNotAuthenticated,
    AppErrorCode.notAllowed => l10n.errorNotAllowed,
    AppErrorCode.notFound => l10n.errorNotFound,
    AppErrorCode.serviceNotAvailable => l10n.errorServiceNotAvailable,
    AppErrorCode.invalidSlot => l10n.errorInvalidSlot,
    AppErrorCode.outOfWindow => l10n.errorOutOfWindow,
    AppErrorCode.cutoffPassed => l10n.errorCutoffPassed,
    AppErrorCode.slotUnavailable => l10n.errorSlotUnavailable,
    AppErrorCode.dailyLimitReached => l10n.errorDailyLimitReached,
    AppErrorCode.blocked => l10n.errorBlocked,
    AppErrorCode.invalidState => l10n.errorInvalidState,
    AppErrorCode.reasonRequired => l10n.errorReasonRequired,
    AppErrorCode.invalidInput => l10n.errorInvalidInput,
    AppErrorCode.reauthRequired => l10n.errorReauthRequired,
    AppErrorCode.invalidCredentials => l10n.errorInvalidCredentials,
    AppErrorCode.emailAlreadyRegistered => l10n.errorEmailAlreadyRegistered,
    AppErrorCode.weakPassword => l10n.errorWeakPassword,
    AppErrorCode.emailNotConfirmed => l10n.errorEmailNotConfirmed,
    AppErrorCode.otpInvalid => l10n.errorOtpInvalid,
    AppErrorCode.samePassword => l10n.errorSamePassword,
    AppErrorCode.tooManyRequests => l10n.errorTooManyRequests,
    AppErrorCode.network => l10n.errorNetwork,
    AppErrorCode.unknown => l10n.errorUnknown,
  };
}
