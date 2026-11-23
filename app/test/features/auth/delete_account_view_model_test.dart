import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/auth/ui/delete_account/delete_account_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_telemetry.dart';
import '../../helpers/fake_auth_repository.dart';

void main() {
  late FakeTelemetry telemetry;
  late FakeAuthRepository repository;
  late ProviderContainer container;
  var now = DateTime.utc(2026, 11, 20, 10);

  final provider = deleteAccountViewModelProvider;
  DeleteAccountViewModel viewModel() => container.read(provider.notifier);
  DeleteAccountState state() => container.read(provider);

  setUp(() {
    now = DateTime.utc(2026, 11, 20, 10);
    repository = FakeAuthRepository(
      signedInAs: const AuthUser(id: 'u1', email: 'u1@test.dev'),
    );
    telemetry = FakeTelemetry();
    container = ProviderContainer(
      overrides: [
        telemetryProvider.overrideWithValue(telemetry),
        authRepositoryProvider.overrideWithValue(repository),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    container.listen(provider, (_, _) {});
  });
  tearDown(() => container.dispose());

  test('shows the login email', () {
    expect(state().email, 'u1@test.dev');
    expect(state().codeSent, isFalse);
  });

  test('sending the code starts a 60s cooldown', () async {
    await viewModel().sendCode();
    expect(repository.calls, ['sendReauth']);
    expect(state().codeSent, isTrue);
    expect(state().resendAvailableAt, now.add(const Duration(seconds: 60)));

    await viewModel().sendCode();
    expect(repository.calls, ['sendReauth'], reason: 'cooldown');
  });

  test('deletion needs a complete code', () async {
    await viewModel().sendCode();
    expect(await viewModel().deleteAccount('123'), isFalse);
    expect(repository.calls, ['sendReauth']);
  });

  test('wrong code shows otpInvalid and keeps the account', () async {
    await viewModel().sendCode();
    expect(await viewModel().deleteAccount('000000'), isFalse);
    expect(state().error, AppErrorCode.otpInvalid);
    expect(repository.calls, isNot(contains('deleteAccount')));
    expect(repository.currentUser, isNotNull);
  });

  test('correct code verifies, deletes and signs out', () async {
    await viewModel().sendCode();
    expect(await viewModel().deleteAccount('123456'), isTrue);
    expect(repository.calls, [
      'sendReauth',
      'verifyReauth:123456',
      'deleteAccount',
    ]);
    expect(repository.currentUser, isNull);
    expect(telemetry.events, ['account_deleted']);
  });

  test(
    'network failure after verifying retries without verifying again',
    () async {
      await viewModel().sendCode();
      repository.deleteError = const AppException(AppErrorCode.network);
      expect(await viewModel().deleteAccount('123456'), isFalse);
      expect(state().error, AppErrorCode.network);
      expect(state().codeVerified, isTrue);

      expect(await viewModel().deleteAccount(''), isTrue);
      expect(
        repository.calls.where((c) => c.startsWith('verifyReauth')),
        hasLength(1),
      );
    },
  );

  test('REAUTH_REQUIRED asks for a new code', () async {
    await viewModel().sendCode();
    repository.deleteError = const AppException(AppErrorCode.reauthRequired);
    expect(await viewModel().deleteAccount('123456'), isFalse);
    expect(state().error, AppErrorCode.reauthRequired);
    expect(state().codeVerified, isFalse);
  });
}
