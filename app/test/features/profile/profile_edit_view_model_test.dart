import 'dart:typed_data';

import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/profile/data/profile_repository.dart';
import 'package:anybooking/features/profile/ui/edit/profile_edit_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_profile_repository.dart';

void main() {
  late FakeProfileRepository profiles;
  late ProviderContainer container;

  ProfileEditViewModel viewModel() =>
      container.read(profileEditViewModelProvider.notifier);
  ProfileEditState state() =>
      container.read(profileEditViewModelProvider).value!;

  setUp(() async {
    profiles = FakeProfileRepository(displayName: '小明');
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(
            signedInAs: const AuthUser(id: 'u1', email: 'u1@test.dev'),
          ),
        ),
        profileRepositoryProvider.overrideWithValue(profiles),
      ],
    );
    container.listen(profileEditViewModelProvider, (_, _) {});
    await container.read(profileEditViewModelProvider.future);
  });
  tearDown(() => container.dispose());

  test('loads the profile and the login email', () {
    expect(state().profile.displayName, '小明');
    expect(state().email, 'u1@test.dev');
  });

  test('empty name is rejected without calling the server', () async {
    await viewModel().save(name: '  ', phone: '');
    expect(state().nameMissing, isTrue);
    expect(profiles.calls.where((c) => c.startsWith('update')), isEmpty);
  });

  test('saves trimmed name and phone; blank phone becomes null', () async {
    await viewModel().save(name: ' 小華 ', phone: ' 0912 ');
    expect(profiles.calls.last, 'update:小華:0912');
    expect(state().savedCount, 1);

    await viewModel().save(name: '小華', phone: '  ');
    expect(profiles.calls.last, 'update:小華:null');
    expect(state().profile.phone, isNull);
  });

  test('save failure shows the error', () async {
    profiles.nextError = const AppException(AppErrorCode.network);
    await viewModel().save(name: '小華', phone: '');
    expect(state().error, AppErrorCode.network);
    expect(state().isSaving, isFalse);
    expect(state().savedCount, 0);
  });

  test('uploading an avatar keeps the unsaved name', () async {
    await viewModel().uploadAvatar(Uint8List(3), 'png');
    expect(profiles.calls.last, 'uploadAvatar:3:png');
    expect(state().profile.avatarPath, 'u1/new.png');
    expect(state().profile.displayName, '小明');
    expect(state().isUploading, isFalse);
  });

  test('removing the avatar clears the path', () async {
    await viewModel().uploadAvatar(Uint8List(3), 'jpg');
    await viewModel().removeAvatar();
    expect(profiles.calls.last, 'removeAvatar');
    expect(state().profile.avatarPath, isNull);
  });

  test('upload failure shows the error', () async {
    profiles.nextError = const AppException(AppErrorCode.invalidInput);
    await viewModel().uploadAvatar(Uint8List(3), 'gif');
    expect(state().error, AppErrorCode.invalidInput);
    expect(state().profile.avatarPath, isNull);
  });
}
