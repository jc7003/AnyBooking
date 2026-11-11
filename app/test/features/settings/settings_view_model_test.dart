import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/settings/ui/settings/settings_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = FakeAuthRepository(signedInAs: const AuthUser(id: 'u1'));
    container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    container.listen(settingsViewModelProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  test('signOut signs the user out', () async {
    await container.read(settingsViewModelProvider.notifier).signOut();
    expect(repository.calls, ['signOut']);
    expect(repository.currentUser, isNull);
    expect(container.read(settingsViewModelProvider), isNull);
  });

  test('signOut failure is exposed as an error', () async {
    repository.nextError = const AppException(AppErrorCode.network);
    await container.read(settingsViewModelProvider.notifier).signOut();
    expect(container.read(settingsViewModelProvider), AppErrorCode.network);
    expect(repository.currentUser, isNotNull);
  });
}
