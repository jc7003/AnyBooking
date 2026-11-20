import 'dart:async';
import 'dart:io';

import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/error/error_messages.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('zh'));

  // docs/06-backend-functions.md §1 的錯誤碼表，需與文件一致
  const spec = {
    'NOT_AUTHENTICATED': '請重新登入',
    'NOT_ALLOWED': '你沒有權限執行此操作',
    'NOT_FOUND': '找不到資料',
    'SERVICE_NOT_AVAILABLE': '此服務目前無法預約',
    'INVALID_SLOT': '時段不正確',
    'OUT_OF_WINDOW': '此日期尚未開放預約',
    'CUTOFF_PASSED': '已超過此時段的預約截止時間',
    'SLOT_UNAVAILABLE': '此時段已被預約，請選擇其他時段',
    'DAILY_LIMIT_REACHED': '你已達此店家當日的預約上限',
    'BLOCKED': '目前無法預約此店家',
    'INVALID_STATE': '此預約狀態已變更，請重新整理',
    'REASON_REQUIRED': '請填寫原因',
    'INVALID_INPUT': '輸入資料不正確',
    'REAUTH_REQUIRED': '驗證已逾時，請重新取得驗證碼',
  };

  group('backend error codes', () {
    for (final MapEntry(key: code, value: text) in spec.entries) {
      test('$code maps to "$text"', () {
        final errorCode = AppErrorCode.fromBackendCode(code);
        expect(errorCode, isNot(AppErrorCode.unknown));
        expect(errorCode.message(l10n), text);
      });
    }

    test('every backend code in the enum is listed in the spec', () {
      final enumCodes = AppErrorCode.values
          .map((e) => e.backendCode)
          .whereType<String>()
          .toSet();
      expect(enumCodes, spec.keys.toSet());
    });

    test('unrecognised code maps to unknown', () {
      expect(
        AppErrorCode.fromBackendCode('SOMETHING_NEW'),
        AppErrorCode.unknown,
      );
    });
  });

  group('AppException.from', () {
    test('P0001 PostgrestException uses message as error code', () {
      final e = AppException.from(
        const PostgrestException(message: 'SLOT_UNAVAILABLE', code: 'P0001'),
      );
      expect(e.code, AppErrorCode.slotUnavailable);
    });

    test('other PostgrestException is unknown', () {
      final e = AppException.from(
        const PostgrestException(message: 'permission denied', code: '42501'),
      );
      expect(e.code, AppErrorCode.unknown);
    });

    test('network failures map to network', () {
      expect(
        AppException.from(const SocketException('offline')).code,
        AppErrorCode.network,
      );
      expect(
        AppException.from(TimeoutException('slow')).code,
        AppErrorCode.network,
      );
    });

    test('edge function errors use the error code in the body', () {
      expect(
        AppException.from(
          const FunctionException(
            status: 403,
            details: {'error': 'REAUTH_REQUIRED'},
          ),
        ).code,
        AppErrorCode.reauthRequired,
      );
      expect(
        AppException.from(const FunctionException(status: 401)).code,
        AppErrorCode.notAuthenticated,
      );
      expect(
        AppException.from(const FunctionException(status: 500)).code,
        AppErrorCode.unknown,
      );
      expect(
        AppException.from(const FunctionsFetchException(details: 'offline'))
            .code,
        AppErrorCode.network,
      );
    });

    test('AppException passes through unchanged', () {
      const original = AppException(AppErrorCode.blocked);
      expect(AppException.from(original), same(original));
    });

    test('anything else is unknown and keeps the cause', () {
      final cause = StateError('boom');
      final e = AppException.from(cause);
      expect(e.code, AppErrorCode.unknown);
      expect(e.cause, same(cause));
    });
  });

  group('auth errors (docs/06 §1)', () {
    const cases = {
      'invalid_credentials': ('Email 或密碼錯誤', AppErrorCode.invalidCredentials),
      'user_already_exists': (
        '此 Email 已經註冊，請直接登入',
        AppErrorCode.emailAlreadyRegistered,
      ),
      'email_exists': (
        '此 Email 已經註冊，請直接登入',
        AppErrorCode.emailAlreadyRegistered,
      ),
      'email_not_confirmed': (
        '此 Email 尚未完成驗證，請輸入寄到信箱的驗證碼',
        AppErrorCode.emailNotConfirmed,
      ),
      'otp_expired': ('驗證碼錯誤或已過期，請重新輸入或重新寄送', AppErrorCode.otpInvalid),
      'same_password': ('新密碼不能與目前的密碼相同', AppErrorCode.samePassword),
      'over_email_send_rate_limit': (
        '操作太頻繁，請稍後再試',
        AppErrorCode.tooManyRequests,
      ),
      'over_request_rate_limit': ('操作太頻繁，請稍後再試', AppErrorCode.tooManyRequests),
    };
    for (final MapEntry(key: code, value: (text, expected)) in cases.entries) {
      test('$code maps to "$text"', () {
        final e = AppException.from(
          AuthApiException('x', statusCode: '400', code: code),
        );
        expect(e.code, expected);
        expect(e.code.message(l10n), text);
      });
    }

    test('weak password', () {
      final e = AppException.from(
        AuthWeakPasswordException(
          message: 'x',
          statusCode: '422',
          reasons: const ['length'],
        ),
      );
      expect(e.code, AppErrorCode.weakPassword);
      expect(e.code.message(l10n), '密碼至少需要 6 個字元');
    });

    test('retryable fetch failure is a network error', () {
      expect(
        AppException.from(AuthRetryableFetchException(message: 'offline')).code,
        AppErrorCode.network,
      );
    });

    test('any other 429 is tooManyRequests', () {
      expect(
        AppException.from(
          AuthApiException('x', statusCode: '429', code: 'something_new'),
        ).code,
        AppErrorCode.tooManyRequests,
      );
    });

    test('unrecognised auth code is unknown', () {
      expect(
        AppException.from(AuthApiException('x', code: 'something_new')).code,
        AppErrorCode.unknown,
      );
    });
  });

  test('every error code has a non-empty message', () {
    for (final code in AppErrorCode.values) {
      expect(code.message(l10n), isNotEmpty, reason: code.name);
    }
  });
}
