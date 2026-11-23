import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_error_code.dart';

/// Repository 對外拋出的唯一例外型別。ViewModel 只需要處理這一種。
class AppException implements Exception {
  const AppException(this.code, {this.cause});

  final AppErrorCode code;

  /// 原始錯誤，方便除錯；不要顯示給使用者。
  final Object? cause;

  /// 業務規則錯誤：RPC 以 `raise exception using errcode = 'P0001', message = '<錯誤碼>'` 拋出。
  static const businessRuleErrcode = 'P0001';

  /// Supabase Auth 錯誤碼 → [AppErrorCode]
  static const _authCodes = {
    'invalid_credentials': AppErrorCode.invalidCredentials,
    'user_already_exists': AppErrorCode.emailAlreadyRegistered,
    'email_exists': AppErrorCode.emailAlreadyRegistered,
    'weak_password': AppErrorCode.weakPassword,
    'email_not_confirmed': AppErrorCode.emailNotConfirmed,
    'otp_expired': AppErrorCode.otpInvalid,
    'same_password': AppErrorCode.samePassword,
    'over_email_send_rate_limit': AppErrorCode.tooManyRequests,
    'over_request_rate_limit': AppErrorCode.tooManyRequests,
  };

  /// 轉成 [AppErrorCode.unknown] 的原始錯誤要回報到哪裡（Crashlytics，docs/02 §9）；
  /// 啟動時設定，測試中為 null
  static void Function(Object error, StackTrace stack)? onUnknown;

  /// 把 Supabase／網路等任何錯誤轉成 [AppException]。
  factory AppException.from(Object error) {
    final result = _map(error);
    if (result.code == AppErrorCode.unknown && error is! AppException) {
      onUnknown?.call(error, StackTrace.current);
    }
    return result;
  }

  static AppException _map(Object error) {
    return switch (error) {
      AppException() => error,
      PostgrestException(code: businessRuleErrcode, :final message) =>
        AppException(AppErrorCode.fromBackendCode(message), cause: error),
      AuthRetryableFetchException() => AppException(
        AppErrorCode.network,
        cause: error,
      ),
      AuthWeakPasswordException() => AppException(
        AppErrorCode.weakPassword,
        cause: error,
      ),
      // 頻率限制（HTTP 429，例如重新寄送驗證碼太頻繁）
      AuthException(statusCode: '429') => AppException(
        AppErrorCode.tooManyRequests,
        cause: error,
      ),
      AuthException(:final code) => AppException(
        _authCodes[code] ?? AppErrorCode.unknown,
        cause: error,
      ),
      // Storage：權限不足、檔案太大或格式不允許
      StorageException(statusCode: '403') => AppException(
        AppErrorCode.notAllowed,
        cause: error,
      ),
      StorageException(statusCode: '413' || '415') => AppException(
        AppErrorCode.invalidInput,
        cause: error,
      ),
      // Edge Function：送不出去 → 網路；有回應 → body 的 {"error": "<錯誤碼>"}
      FunctionsFetchException() => AppException(
        AppErrorCode.network,
        cause: error,
      ),
      FunctionException(status: 401) => AppException(
        AppErrorCode.notAuthenticated,
        cause: error,
      ),
      FunctionException(:final details) => AppException(switch (details) {
        {'error': final String code} => AppErrorCode.fromBackendCode(code),
        _ => AppErrorCode.unknown,
      }, cause: error),
      SocketException() ||
      TimeoutException() => AppException(AppErrorCode.network, cause: error),
      _ => AppException(AppErrorCode.unknown, cause: error),
    };
  }

  @override
  String toString() => 'AppException(${code.name}, cause: $cause)';
}
