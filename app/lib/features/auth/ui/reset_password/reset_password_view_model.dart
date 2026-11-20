import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/time/clock.dart';
import '../../data/auth_repository.dart';
import '../login/login_view_model.dart';
import '../verify_email/verify_email_view_model.dart';

part 'reset_password_view_model.freezed.dart';
part 'reset_password_view_model.g.dart';

enum ResetPasswordStep { email, code }

@freezed
abstract class ResetPasswordState with _$ResetPasswordState {
  const factory ResetPasswordState({
    @Default(ResetPasswordStep.email) ResetPasswordStep step,

    /// 驗證碼寄到的 Email（步驟 2 顯示）
    @Default('') String email,
    @Default(false) bool isSending,
    @Default(false) bool isSubmitting,
    DateTime? resendAvailableAt,

    /// 剛重新寄出驗證碼
    @Default(false) bool resent,
    @Default(false) bool emailInvalid,
    @Default(false) bool passwordTooShort,
    AppErrorCode? error,
  }) = _ResetPasswordState;
}

/// S02b 忘記密碼（docs/09 §3.13）。重設成功即登入，由路由導向首頁。
@riverpod
class ResetPasswordViewModel extends _$ResetPasswordViewModel {
  static const resendCooldown = VerifyEmailViewModel.resendCooldown;

  DateTime _now() => ref.read(clockProvider)();

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  ResetPasswordState build() => const ResetPasswordState();

  bool canResend() {
    final at = state.resendAvailableAt;
    return !state.isSending && (at == null || !_now().isBefore(at));
  }

  /// 步驟 1：寄送驗證碼
  Future<void> sendCode(String email) async {
    if (state.isSending) return;
    final trimmed = email.trim();
    if (!LoginViewModel.isValidEmail(trimmed)) {
      state = state.copyWith(emailInvalid: true, error: null);
      return;
    }
    await _send(trimmed, resent: false);
  }

  /// 步驟 2：重新寄送（60 秒冷卻）
  Future<void> resend() async {
    if (!canResend()) return;
    await _send(state.email, resent: true);
  }

  Future<void> _send(String email, {required bool resent}) async {
    state = state.copyWith(
      isSending: true,
      emailInvalid: false,
      error: null,
      resent: false,
    );
    try {
      await _repository.sendPasswordResetCode(email);
      if (!ref.mounted) return;
      state = state.copyWith(
        step: ResetPasswordStep.code,
        email: email,
        isSending: false,
        resent: resent,
        resendAvailableAt: _now().add(resendCooldown),
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isSending: false, error: e.code);
    }
  }

  /// [修改 Email]：回到步驟 1
  void editEmail() => state = ResetPasswordState(email: state.email);

  /// 步驟 2：驗證碼 + 新密碼。回傳 null 表示成功；失敗回傳錯誤。
  /// 驗證成功就會登入、路由會離開此畫面，所以結果以回傳值交給 View 顯示。
  Future<AppErrorCode?> submit({
    required String code,
    required String newPassword,
  }) async {
    if (state.isSubmitting || !VerifyEmailViewModel.isComplete(code)) {
      return null;
    }
    if (newPassword.length < LoginViewModel.minPasswordLength) {
      state = state.copyWith(passwordTooShort: true, error: null);
      return AppErrorCode.weakPassword;
    }
    state = state.copyWith(
      isSubmitting: true,
      passwordTooShort: false,
      error: null,
      resent: false,
    );
    try {
      await _repository.resetPassword(
        email: state.email,
        code: code,
        newPassword: newPassword,
      );
      if (ref.mounted) state = state.copyWith(isSubmitting: false);
      return null;
    } on AppException catch (e) {
      if (ref.mounted) {
        state = state.copyWith(isSubmitting: false, error: e.code);
      }
      return e.code;
    }
  }
}
