import 'dart:async';

import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';

/// 測試用：在記憶體中模擬登入，不連 Supabase。
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? signedInAs}) : _user = signedInAs;

  AuthUser? _user;
  final _changes = StreamController<AuthUser?>.broadcast();

  /// 設定後，下一次操作會丟出這個錯誤
  AppException? nextError;

  /// 註冊結果
  SignUpResult signUpResult = SignUpResult.signedIn;

  final calls = <String>[];

  bool googleAvailable = true;

  /// Google 登入時使用者是否取消
  bool googleCancels = false;

  @override
  bool get isGoogleSignInAvailable => googleAvailable;

  @override
  Future<bool> signInWithGoogle() async {
    calls.add('google');
    _throwIfNeeded();
    if (googleCancels) return false;
    _setUser(const AuthUser(id: 'google-user', email: 'g@test.dev'));
    return true;
  }

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> authStateChanges() => _changes.stream;

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  void _setUser(AuthUser? user) {
    _user = user;
    _changes.add(user);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn:$email');
    _throwIfNeeded();
    _setUser(AuthUser(id: 'user-1', email: email));
  }

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
  }) async {
    calls.add('signUp:$email');
    _throwIfNeeded();
    if (signUpResult == SignUpResult.signedIn) {
      _setUser(AuthUser(id: 'user-1', email: email));
    }
    return signUpResult;
  }

  /// 正確的驗證碼
  String validCode = '123456';

  @override
  Future<void> verifySignUpCode({
    required String email,
    required String code,
  }) async {
    calls.add('verify:$email:$code');
    _throwIfNeeded();
    if (code != validCode) throw const AppException(AppErrorCode.otpInvalid);
    _setUser(AuthUser(id: 'user-1', email: email));
  }

  @override
  Future<void> sendPasswordResetCode(String email) async {
    calls.add('sendReset:$email');
    _throwIfNeeded();
  }

  /// 重設密碼成功後的密碼
  String? newPassword;

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    calls.add('reset:$email:$code');
    _throwIfNeeded();
    if (code != validCode) throw const AppException(AppErrorCode.otpInvalid);
    _setUser(AuthUser(id: 'user-1', email: email));
    this.newPassword = newPassword;
  }

  @override
  Future<void> sendReauthCode() async {
    calls.add('sendReauth');
    _throwIfNeeded();
  }

  @override
  Future<void> verifyReauthCode(String code) async {
    calls.add('verifyReauth:$code');
    _throwIfNeeded();
    if (code != validCode) throw const AppException(AppErrorCode.otpInvalid);
  }

  /// 設定後，刪除帳號時丟出這個錯誤（驗證碼驗證之後才發生的失敗）
  AppException? deleteError;

  @override
  Future<void> deleteAccount() async {
    calls.add('deleteAccount');
    if (deleteError case final error?) {
      deleteError = null;
      throw error;
    }
    _setUser(null);
  }

  /// 設定後，重新寄送驗證碼時丟出這個錯誤
  AppException? resendError;

  @override
  Future<void> resendSignUpCode(String email) async {
    calls.add('resend:$email');
    _throwIfNeeded();
    if (resendError case final error?) throw error;
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    _throwIfNeeded();
    _setUser(null);
  }
}
