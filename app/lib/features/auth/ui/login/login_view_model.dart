import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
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

    /// 註冊成功但需要先點驗證信
    @Default(false) bool confirmationSent,
  }) = _LoginState;
}

/// S02 登入／註冊。登入成功後由路由依登入狀態自動導向，ViewModel 不處理導航。
@riverpod
class LoginViewModel extends _$LoginViewModel {
  static const minPasswordLength = 6;

  @override
  LoginState build() => const LoginState();

  void toggleMode() {
    state = LoginState(
      mode: state.mode == LoginMode.signIn
          ? LoginMode.signUp
          : LoginMode.signIn,
    );
  }

  Future<void> submit({required String email, required String password}) async {
    if (state.isSubmitting) return;

    final trimmedEmail = email.trim();
    final emailError = _isValidEmail(trimmedEmail)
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
        confirmationSent: false,
      );
      return;
    }

    state = state.copyWith(
      isSubmitting: true,
      emailError: null,
      passwordError: null,
      error: null,
      confirmationSent: false,
    );

    final repository = ref.read(authRepositoryProvider);
    try {
      var confirmationSent = false;
      if (state.mode == LoginMode.signIn) {
        await repository.signIn(email: trimmedEmail, password: password);
      } else {
        final result = await repository.signUp(
          email: trimmedEmail,
          password: password,
        );
        confirmationSent = result == SignUpResult.confirmationRequired;
      }
      if (!ref.mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        confirmationSent: confirmationSent,
        // 驗證信寄出後切回登入模式，方便驗證完直接登入
        mode: confirmationSent ? LoginMode.signIn : state.mode,
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false, error: e.code);
    }
  }

  static bool _isValidEmail(String email) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
}
