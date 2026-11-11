import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/profile/data/profile_repository.dart';
import 'package:anybooking/features/profile/domain/profile.dart';
import 'package:anybooking/features/profile/ui/onboarding/onboarding_profile_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_profile_repository.dart';

void main() {
  late FakeProfileRepository profiles;
  late ProviderContainer container;

  OnboardingProfileViewModel viewModel() =>
      container.read(onboardingProfileViewModelProvider.notifier);
  OnboardingProfileState state() =>
      container.read(onboardingProfileViewModelProvider);

  setUp(() {
    profiles = FakeProfileRepository(displayName: '');
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        profileRepositoryProvider.overrideWithValue(profiles),
      ],
    );
    container.listen(onboardingProfileViewModelProvider, (_, _) {});
    // Riverpod 3 會暫停沒人監聽的 provider；App 中由路由監聽，測試中手動監聽
    container.listen(myProfileProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  test('Profile.needsOnboarding is true only for blank names', () {
    expect(const Profile(id: 'a', displayName: '').needsOnboarding, isTrue);
    expect(const Profile(id: 'a', displayName: '  ').needsOnboarding, isTrue);
    expect(
      const Profile(id: 'a', displayName: 'Owen').needsOnboarding,
      isFalse,
    );
  });

  test('blank name is rejected without saving', () async {
    await viewModel().submit(name: '   ', phone: '');
    expect(state().nameMissing, isTrue);
    expect(profiles.calls.where((c) => c.startsWith('update')), isEmpty);
  });

  test('saves trimmed name; empty phone is stored as null', () async {
    await viewModel().submit(name: ' 王小明 ', phone: '  ');
    expect(profiles.calls, contains('update:王小明:null'));
    expect(state().isSubmitting, isFalse);
    expect(state().error, isNull);
  });

  test('saves phone when provided and refreshes my profile', () async {
    expect(
      (await container.read(myProfileProvider.future))?.needsOnboarding,
      isTrue,
    );
    await viewModel().submit(name: 'Owen', phone: ' 0912345678 ');
    expect(profiles.calls, contains('update:Owen:0912345678'));
    final refreshed = await container.read(myProfileProvider.future);
    expect(refreshed?.displayName, 'Owen');
    expect(refreshed?.needsOnboarding, isFalse);
  });

  test('save failure shows the error', () async {
    profiles.nextError = const AppException(AppErrorCode.network);
    await viewModel().submit(name: 'Owen', phone: '');
    expect(state().error, AppErrorCode.network);
    expect(state().isSubmitting, isFalse);
  });
}
