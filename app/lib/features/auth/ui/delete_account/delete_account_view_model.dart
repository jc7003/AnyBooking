import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/telemetry/telemetry.dart';
import '../../../../core/time/clock.dart';
import '../../data/auth_repository.dart';
import '../verify_email/verify_email_view_model.dart';

part 'delete_account_view_model.freezed.dart';
part 'delete_account_view_model.g.dart';

@freezed
abstract class DeleteAccountState with _$DeleteAccountState {
  const factory DeleteAccountState({
    /// 目前登入帳號的 Email（驗證碼寄到這裡）
    String? email,

    /// 已寄出驗證碼：顯示輸入框與 [永久刪除帳號]
    @Default(false) bool codeSent,
    @Default(false) bool isSending,
    DateTime? resendAvailableAt,

    /// 驗證碼已驗證過：重試時直接呼叫刪除，不再驗證（伺服器接受 10 分鐘內的驗證）
    @Default(false) bool codeVerified,
    @Default(false) bool isDeleting,
    AppErrorCode? error,
  }) = _DeleteAccountState;
}

/// S09 刪除帳號（docs/09 §3.10）。成功後已登出，由路由回到 S02。
@riverpod
class DeleteAccountViewModel extends _$DeleteAccountViewModel {
  static const resendCooldown = VerifyEmailViewModel.resendCooldown;

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  DateTime _now() => ref.read(clockProvider)();

  @override
  DeleteAccountState build() =>
      DeleteAccountState(email: _repository.currentUser?.email);

  bool canSend() {
    final at = state.resendAvailableAt;
    return !state.isSending &&
        !state.isDeleting &&
        (at == null || !_now().isBefore(at));
  }

  Future<void> sendCode() async {
    if (!canSend()) return;
    state = state.copyWith(isSending: true, error: null);
    try {
      await _repository.sendReauthCode();
      if (!ref.mounted) return;
      state = state.copyWith(
        isSending: false,
        codeSent: true,
        // 新的驗證碼要重新驗證
        codeVerified: false,
        resendAvailableAt: _now().add(resendCooldown),
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSending: false,
        error: e.code,
        resendAvailableAt: e.code == AppErrorCode.tooManyRequests
            ? _now().add(resendCooldown)
            : state.resendAvailableAt,
      );
    }
  }

  /// 驗證驗證碼並刪除帳號。回傳是否成功；成功時已登出，畫面會被路由帶離。
  Future<bool> deleteAccount(String code) async {
    if (state.isDeleting) return false;
    if (!state.codeVerified && !VerifyEmailViewModel.isComplete(code)) {
      return false;
    }
    state = state.copyWith(isDeleting: true, error: null);
    try {
      if (!state.codeVerified) {
        await _repository.verifyReauthCode(code);
        if (ref.mounted) state = state.copyWith(codeVerified: true);
      }
      await _repository.deleteAccount();
      ref.read(telemetryProvider).logEvent(AnalyticsEvent.accountDeleted);
      if (ref.mounted) state = state.copyWith(isDeleting: false);
      return true;
    } on AppException catch (e) {
      if (ref.mounted) {
        state = state.copyWith(
          isDeleting: false,
          error: e.code,
          // 驗證已超過 10 分鐘：需要重新取得驗證碼
          codeVerified: e.code == AppErrorCode.reauthRequired
              ? false
              : state.codeVerified,
        );
      }
      return false;
    }
  }
}
