import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../../../core/config/env.dart';
import '../../../core/error/app_error_code.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/auth_user.dart';

part 'auth_repository.g.dart';

enum SignUpResult {
  /// 註冊後直接登入（本機環境不需驗證信）
  signedIn,

  /// 需要先輸入寄到信箱的驗證碼（S02a）
  confirmationRequired,
}

/// 登入相關的資料存取。所有錯誤都轉成 [AppException]。
abstract interface class AuthRepository {
  AuthUser? get currentUser;

  /// 登入狀態改變時發出（登入 → 使用者；登出 → null）
  Stream<AuthUser?> authStateChanges();

  Future<void> signIn({required String email, required String password});

  Future<SignUpResult> signUp({
    required String email,
    required String password,
  });

  /// 以信箱收到的驗證碼完成註冊驗證；成功後即登入
  Future<void> verifySignUpCode({required String email, required String code});

  /// 重新寄送註冊驗證碼
  Future<void> resendSignUpCode(String email);

  /// 忘記密碼：寄送重設密碼驗證碼（未註冊的 Email 也不會回錯誤）
  Future<void> sendPasswordResetCode(String email);

  /// 以驗證碼重設密碼：驗證成功即登入，再更新密碼（docs/09 §3.13）
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });

  /// 刪除帳號前的身分驗證：寄 6 位數驗證碼到目前登入帳號的 Email（docs/06 §7）
  Future<void> sendReauthCode();

  /// 以驗證碼重新登入，取得 10 分鐘內可刪除帳號的 session
  Future<void> verifyReauthCode(String code);

  /// 呼叫 Edge Function `delete-account`，成功後在本機登出
  Future<void> deleteAccount();

  /// 是否有設定 Google 登入（env 的 GOOGLE_WEB_CLIENT_ID）
  bool get isGoogleSignInAvailable;

  /// Google 登入。使用者取消時回傳 false，不視為錯誤。
  Future<bool> signInWithGoogle();

  Future<void> signOut();
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client, {required this.googleWebClientId});

  final SupabaseClient _client;

  /// Google 登入用的 Web 用戶端 ID；空字串 = 未設定
  final String googleWebClientId;
  Future<void>? _googleInit;

  GoTrueClient get _auth => _client.auth;

  @override
  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  @override
  Stream<AuthUser?> authStateChanges() =>
      _auth.onAuthStateChange.map((state) => _toAuthUser(state.session?.user));

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() => _auth.signInWithPassword(email: email, password: password));

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
  }) => _guard(() async {
    final response = await _auth.signUp(email: email, password: password);
    return signUpResultOf(response);
  });

  /// 註冊結果判斷（docs/09 §3.9）。雲端環境註冊已存在的 Email 時，Supabase 不寄信也不回錯誤，
  /// 只回傳 `identities` 為空的使用者（避免被拿來探測帳號）；這種情況視為 Email 已註冊。
  @visibleForTesting
  static SignUpResult signUpResultOf(AuthResponse response) {
    if (response.session != null) return SignUpResult.signedIn;
    if (response.user?.identities case final identities?
        when identities.isEmpty) {
      throw const AppException(AppErrorCode.emailAlreadyRegistered);
    }
    return SignUpResult.confirmationRequired;
  }

  @override
  Future<void> verifySignUpCode({
    required String email,
    required String code,
  }) => _guard(
    () => _auth.verifyOTP(email: email, token: code, type: OtpType.signup),
  );

  @override
  Future<void> resendSignUpCode(String email) =>
      _guard(() => _auth.resend(email: email, type: OtpType.signup));

  @override
  Future<void> sendPasswordResetCode(String email) =>
      _guard(() => _auth.resetPasswordForEmail(email));

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) => _guard(() async {
    await _auth.verifyOTP(email: email, token: code, type: OtpType.recovery);
    await _auth.updateUser(UserAttributes(password: newPassword));
  });

  String _currentEmail() {
    final email = _auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      throw const AppException(AppErrorCode.notAuthenticated);
    }
    return email;
  }

  @override
  Future<void> sendReauthCode() => _guard(
    () => _auth.signInWithOtp(email: _currentEmail(), shouldCreateUser: false),
  );

  @override
  Future<void> verifyReauthCode(String code) => _guard(
    () => _auth.verifyOTP(
      email: _currentEmail(),
      token: code,
      type: OtpType.email,
    ),
  );

  @override
  Future<void> deleteAccount() => _guard(() async {
    await _client.functions.invoke('delete-account');
    // 帳號已刪除：本機登出（伺服器上的 session 已失效，不需要再通知伺服器）
    await _auth.signOut(scope: SignOutScope.local);
    if (_googleInit != null) await GoogleSignIn.instance.signOut();
  });

  @override
  bool get isGoogleSignInAvailable => googleWebClientId.isNotEmpty;

  @override
  Future<bool> signInWithGoogle() => _guard(() async {
    final google = GoogleSignIn.instance;
    // initialize 只能呼叫一次；serverClientId 讓 Android 回傳 ID token
    await (_googleInit ??= google.initialize(
      serverClientId: googleWebClientId,
    ));

    final GoogleSignInAccount account;
    try {
      account = await google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }

    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AppException(AppErrorCode.unknown);
    await _auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
    return true;
  });

  @override
  Future<void> signOut() => _guard(() async {
    await _auth.signOut();
    // 下次登入時可以選擇其他 Google 帳號
    if (_googleInit != null) await GoogleSignIn.instance.signOut();
  });

  static AuthUser? _toAuthUser(User? user) =>
      user == null ? null : AuthUser(id: user.id, email: user.email);

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) => SupabaseAuthRepository(
  ref.watch(supabaseClientProvider),
  googleWebClientId: Env.googleWebClientId,
);

/// 目前登入的使用者；登入狀態改變時更新。
@Riverpod(keepAlive: true)
Stream<AuthUser?> authUser(Ref ref) async* {
  final repository = ref.watch(authRepositoryProvider);
  yield repository.currentUser;
  yield* repository.authStateChanges();
}
