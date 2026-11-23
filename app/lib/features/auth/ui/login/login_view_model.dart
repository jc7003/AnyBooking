import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/telemetry/telemetry.dart';
import '../../data/auth_repository.dart';

part 'login_view_model.freezed.dart';
part 'login_view_model.g.dart';

enum LoginMode { signIn, signUp }

/// 欄位檢查結果（由 View 顯示對應文字）
enum LoginFieldError { emailInvalid, passwordTooShort }

@freezed
abstract class LoginState with _$LoginState {
  const factory LoginState({
    @Default(LoginMode.signIn) LoginMode mode,
    @Default(false) bool isSubmitting,
    LoginFieldError? emailError,
    LoginFieldError? passwordError,

    /// 送出後伺服器回傳的錯誤
    AppErrorCode? error,

    /// 需要輸入驗證碼的 Email：View 看到後前往 S02a，再呼叫 [LoginViewModel.verificationOpened]
    String? verifyEmail,

    /// 是否顯示 Google 登入按鈕
    @Default(false) bool googleAvailable,
  }) = _LoginState;
}

/// S02 登入／註冊。登入成功後由路由依登入狀態自動導向，ViewModel 不處理導航。
@riverpod
class LoginViewModel extends _$LoginViewModel {
  static const minPasswordLength = 6;

  @override
  LoginState build() => LoginState(
    googleAvailable: ref.read(authRepositoryProvider).isGoogleSignInAvailable,
  );

  void toggleMode() {
    state = LoginState(
      mode: state.mode == LoginMode.signIn
          ? LoginMode.signUp
          : LoginMode.signIn,
      googleAvailable: state.googleAvailable,
    );
  }

  Future<void> signInWithGoogle() async {
    if (state.isSubmitting) return;
    state = state.copyWith(
      isSubmitting: true,
      emailError: null,
      passwordError: null,
      error: null,
    );
    try {
      // 使用者取消時回傳 false：回到原畫面，不顯示錯誤
      final signedIn = await ref
          .read(authRepositoryProvider)
          .signInWithGoogle();
      if (signedIn) {
        ref.read(telemetryProvider).logEvent(AnalyticsEvent.login, {
          'method': 'google',
        });
      }
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false);
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false, error: e.code);
    }
  }

  Future<void> submit({required String email, required String password}) async {
    if (state.isSubmitting) return;

    final trimmedEmail = email.trim();
    final emailError = isValidEmail(trimmedEmail)
        ? null
        : LoginFieldError.emailInvalid;
    final passwordError = password.length >= minPasswordLength
        ? null
        : LoginFieldError.passwordTooShort;
    if (emailError != null || passwordError != null) {
      state = state.copyWith(
        emailError: emailError,
        passwordError: passwordError,
        error: null,
      );
      return;
    }

    state = state.copyWith(
      isSubmitting: true,
      emailError: null,
      passwordError: null,
      error: null,
    );

    final repository = ref.read(authRepositoryProvider);
    try {
      var needsVerification = false;
      if (state.mode == LoginMode.signIn) {
        needsVerification = await _signIn(trimmedEmail, password);
      } else {
        final result = await repository.signUp(
          email: trimmedEmail,
          password: password,
        );
        needsVerification = result == SignUpResult.confirmationRequired;
      }
      if (!ref.mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        verifyEmail: needsVerification ? trimmedEmail : null,
        // 從 S02a 返回時是登入模式，驗證完也可以直接登入
        mode: needsVerification ? LoginMode.signIn : state.mode,
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false, error: e.code);
    }
  }

  /// 登入；Email 尚未驗證時重新寄送驗證碼（舊的可能已過期）並回傳 true
  Future<bool> _signIn(String email, String password) async {
    final repository = ref.read(authRepositoryProvider);
    try {
      await repository.signIn(email: email, password: password);
      ref.read(telemetryProvider).logEvent(AnalyticsEvent.login, {
        'method': 'email',
      });
      return false;
    } on AppException catch (e) {
      if (e.code != AppErrorCode.emailNotConfirmed) rethrow;
    }
    try {
      await repository.resendSignUpCode(email);
    } on AppException catch (e) {
      // 剛寄過（頻率限制）：沿用信箱裡的驗證碼
      if (e.code != AppErrorCode.tooManyRequests) rethrow;
    }
    return true;
  }

  /// View 已前往 S02a
  void verificationOpened() => state = state.copyWith(verifyEmail: null);

  /// Email 格式檢查（S02、S02b 共用）
  static bool isValidEmail(String email) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
}
