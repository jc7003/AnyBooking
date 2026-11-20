/// App 內統一的錯誤種類。
///
/// 前 14 個對應後端（RPC、Edge Function）的錯誤碼（docs/06-backend-functions.md §1），
/// 其餘（登入錯誤、[network]、[unknown]）為 App 端自行判斷。
enum AppErrorCode {
  notAuthenticated('NOT_AUTHENTICATED'),
  notAllowed('NOT_ALLOWED'),
  notFound('NOT_FOUND'),
  serviceNotAvailable('SERVICE_NOT_AVAILABLE'),
  invalidSlot('INVALID_SLOT'),
  outOfWindow('OUT_OF_WINDOW'),
  cutoffPassed('CUTOFF_PASSED'),
  slotUnavailable('SLOT_UNAVAILABLE'),
  dailyLimitReached('DAILY_LIMIT_REACHED'),
  blocked('BLOCKED'),
  invalidState('INVALID_STATE'),
  reasonRequired('REASON_REQUIRED'),
  invalidInput('INVALID_INPUT'),
  reauthRequired('REAUTH_REQUIRED'),
  // 登入／註冊（Supabase Auth 的錯誤，docs/06 §1）
  invalidCredentials(null),
  emailAlreadyRegistered(null),
  weakPassword(null),
  emailNotConfirmed(null),
  otpInvalid(null),
  samePassword(null),
  tooManyRequests(null),

  network(null),
  unknown(null);

  const AppErrorCode(this.backendCode);

  /// 後端回傳的錯誤碼字串；App 端自行判斷的種類為 null。
  final String? backendCode;

  /// 後端錯誤碼 → [AppErrorCode]；不認得的一律為 [unknown]。
  static AppErrorCode fromBackendCode(String code) {
    final normalized = code.trim();
    for (final value in values) {
      if (value.backendCode == normalized) return value;
    }
    return unknown;
  }
}
