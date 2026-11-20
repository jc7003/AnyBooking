import 'dart:typed_data';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/profile_repository.dart';
import '../../domain/profile.dart';

part 'profile_edit_view_model.freezed.dart';
part 'profile_edit_view_model.g.dart';

@freezed
abstract class ProfileEditState with _$ProfileEditState {
  const factory ProfileEditState({
    required Profile profile,

    /// 登入的 Email（唯讀）
    String? email,
    @Default(false) bool isSaving,
    @Default(false) bool isUploading,
    @Default(false) bool nameMissing,
    AppErrorCode? error,

    /// 每次儲存成功 +1，View 用來顯示「已儲存」
    @Default(0) int savedCount,
  }) = _ProfileEditState;
}

/// S10 個人資料（docs/09 §3.11）：大頭貼、名稱、電話，登入 Email 唯讀。
@riverpod
class ProfileEditViewModel extends _$ProfileEditViewModel {
  @override
  Future<ProfileEditState> build() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) throw const AppException(AppErrorCode.notAuthenticated);
    final profile = await _repository.fetchMine(user.id);
    return ProfileEditState(profile: profile, email: user.email);
  }

  ProfileRepository get _repository => ref.read(profileRepositoryProvider);

  void _emit(ProfileEditState next) {
    if (ref.mounted) state = AsyncData(next);
  }

  String avatarUrl(String path) => _repository.avatarUrl(path);

  Future<void> save({required String name, required String phone}) async {
    final current = state.value;
    if (current == null || current.isSaving) return;
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      _emit(current.copyWith(nameMissing: true, error: null));
      return;
    }
    _emit(current.copyWith(isSaving: true, nameMissing: false, error: null));
    try {
      final trimmedPhone = phone.trim();
      final profile = await _repository.updateMine(
        current.profile.id,
        displayName: trimmedName,
        phone: trimmedPhone.isEmpty ? null : trimmedPhone,
      );
      if (!ref.mounted) return;
      ref.invalidate(myProfileProvider);
      _emit(
        current.copyWith(
          profile: profile,
          isSaving: false,
          savedCount: current.savedCount + 1,
        ),
      );
    } on AppException catch (e) {
      _emit(current.copyWith(isSaving: false, error: e.code));
    }
  }

  /// [bytes] 由 View 從相簿選取（已縮到最長邊 512px）
  Future<void> uploadAvatar(Uint8List bytes, String fileExtension) =>
      _changeAvatar(
        (profile) => _repository.uploadAvatar(
          profile,
          bytes: bytes,
          fileExtension: fileExtension,
        ),
      );

  Future<void> removeAvatar() => _changeAvatar(_repository.removeAvatar);

  Future<void> _changeAvatar(
    Future<Profile> Function(Profile profile) change,
  ) async {
    final current = state.value;
    if (current == null || current.isUploading) return;
    _emit(current.copyWith(isUploading: true, error: null));
    try {
      final profile = await change(current.profile);
      if (!ref.mounted) return;
      ref.invalidate(myProfileProvider);
      // 只更新大頭貼，不覆蓋尚未儲存的名稱／電話輸入
      _emit(
        current.copyWith(
          profile: current.profile.copyWith(avatarPath: profile.avatarPath),
          isUploading: false,
        ),
      );
    } on AppException catch (e) {
      _emit(current.copyWith(isUploading: false, error: e.code));
    }
  }
}
