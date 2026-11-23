import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/telemetry/telemetry.dart';
import '../../../../core/time/clock.dart';
import '../../data/auth_repository.dart';

part 'verify_email_view_model.freezed.dart';
part 'verify_email_view_model.g.dart';

@freezed
abstract class VerifyEmailState with _$VerifyEmailState {
  const factory VerifyEmailState({
    @Default(false) bool isSubmitting,
    @Default(false) bool isResending,

    /// 這個時間之後才能再按 [重新寄送驗證碼]
    required DateTime resendAvailableAt,

    /// 剛重新寄出驗證碼（顯示「已重新寄送」）
    @Default(false) bool resent,
    AppErrorCode? error,
  }) = _VerifyEmailState;
}

/// S02a 輸入驗證碼（docs/09 §3.9）。驗證成功即登入，由路由依登入狀態導向。
@riverpod
class VerifyEmailViewModel extends _$VerifyEmailViewModel {
  static const codeLength = 6;
  static const resendCooldown = Duration(seconds: 60);

  static final _codePattern = RegExp('^[0-9]{$codeLength}\$');

  /// 驗證碼格式是否正確（6 位數字）
  static bool isComplete(String code) => _codePattern.hasMatch(code);

  DateTime _now() => ref.read(clockProvider)();

  @override
  VerifyEmailState build(String email) =>
      // 進入畫面前剛寄出驗證碼，先等冷卻時間
      VerifyEmailState(resendAvailableAt: _now().add(resendCooldown));

  Future<void> submit(String code) async {
    if (state.isSubmitting || !isComplete(code)) return;
    state = state.copyWith(isSubmitting: true, error: null, resent: false);
    try {
      await ref
          .read(authRepositoryProvider)
          .verifySignUpCode(email: email, code: code);
      ref.read(telemetryProvider).logEvent(AnalyticsEvent.signUp, {
        'method': 'email',
      });
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false);
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false, error: e.code);
    }
  }

  Future<void> resend() async {
    if (state.isResending || _now().isBefore(state.resendAvailableAt)) return;
    state = state.copyWith(isResending: true, error: null, resent: false);
    try {
      await ref.read(authRepositoryProvider).resendSignUpCode(email);
      if (!ref.mounted) return;
      state = state.copyWith(
        isResending: false,
        resent: true,
        resendAvailableAt: _now().add(resendCooldown),
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isResending: false,
        error: e.code,
        // 寄送太頻繁：重新等待冷卻時間
        resendAvailableAt: e.code == AppErrorCode.tooManyRequests
            ? _now().add(resendCooldown)
            : state.resendAvailableAt,
      );
    }
  }
}
