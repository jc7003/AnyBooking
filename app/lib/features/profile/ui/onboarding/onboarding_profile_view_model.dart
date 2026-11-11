import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/profile_repository.dart';

part 'onboarding_profile_view_model.freezed.dart';
part 'onboarding_profile_view_model.g.dart';

@freezed
abstract class OnboardingProfileState with _$OnboardingProfileState {
  const factory OnboardingProfileState({
    @Default(false) bool isSubmitting,
    @Default(false) bool nameMissing,
    AppErrorCode? error,
  }) = _OnboardingProfileState;
}

/// S03 建立個人資料。儲存後重新讀取 profile，路由會自動導向首頁。
@riverpod
class OnboardingProfileViewModel extends _$OnboardingProfileViewModel {
  @override
  OnboardingProfileState build() => const OnboardingProfileState();

  Future<void> submit({required String name, required String phone}) async {
    if (state.isSubmitting) return;
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      state = state.copyWith(nameMissing: true, error: null);
      return;
    }
    final userId = ref.read(authRepositoryProvider).currentUser?.id;
    if (userId == null) {
      state = state.copyWith(error: AppErrorCode.notAuthenticated);
      return;
    }

    state = state.copyWith(isSubmitting: true, nameMissing: false, error: null);
    try {
      final trimmedPhone = phone.trim();
      await ref
          .read(profileRepositoryProvider)
          .updateMine(
            userId,
            displayName: trimmedName,
            phone: trimmedPhone.isEmpty ? null : trimmedPhone,
          );
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false);
      ref.invalidate(myProfileProvider);
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false, error: e.code);
    }
  }
}
