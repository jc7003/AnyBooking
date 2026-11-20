import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/ui/reset_password/reset_password_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repository;
  late ProviderContainer container;
  var now = DateTime.utc(2026, 11, 20, 10);

  final provider = resetPasswordViewModelProvider;
  ResetPasswordViewModel viewModel() => container.read(provider.notifier);
  ResetPasswordState state() => container.read(provider);

  setUp(() {
    now = DateTime.utc(2026, 11, 20, 10);
    repository = FakeAuthRepository();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    container.listen(provider, (_, _) {});
  });
  tearDown(() => container.dispose());

  test('invalid email is rejected without calling the server', () async {
    await viewModel().sendCode('not-an-email');
    expect(state().emailInvalid, isTrue);
    expect(repository.calls, isEmpty);
  });

  test('sending the code moves to step 2 with a 60s resend cooldown', () async {
    await viewModel().sendCode(' a@test.dev ');
    expect(repository.calls, ['sendReset:a@test.dev']);
    expect(state().step, ResetPasswordStep.code);
    expect(state().email, 'a@test.dev');
    expect(state().resendAvailableAt, now.add(const Duration(seconds: 60)));
  });

  test('rate limit on sending stays on step 1 with the error', () async {
    repository.nextError = const AppException(AppErrorCode.tooManyRequests);
    await viewModel().sendCode('a@test.dev');
    expect(state().step, ResetPasswordStep.email);
    expect(state().error, AppErrorCode.tooManyRequests);
  });

  test('resend waits for the cooldown', () async {
    await viewModel().sendCode('a@test.dev');
    await viewModel().resend();
    expect(repository.calls, ['sendReset:a@test.dev']);

    now = now.add(const Duration(seconds: 60));
    await viewModel().resend();
    expect(repository.calls.last, 'sendReset:a@test.dev');
    expect(repository.calls, hasLength(2));
    expect(state().resent, isTrue);
  });

  test('short new password is rejected without calling the server', () async {
    await viewModel().sendCode('a@test.dev');
    final result = await viewModel().submit(code: '123456', newPassword: '123');
    expect(result, AppErrorCode.weakPassword);
    expect(state().passwordTooShort, isTrue);
    expect(repository.calls.where((c) => c.startsWith('reset')), isEmpty);
  });

  test('correct code resets the password and signs in', () async {
    await viewModel().sendCode('a@test.dev');
    final result = await viewModel().submit(
      code: '123456',
      newPassword: 'newpass456',
    );
    expect(result, isNull);
    expect(repository.calls.last, 'reset:a@test.dev:123456');
    expect(repository.newPassword, 'newpass456');
    expect(repository.currentUser?.email, 'a@test.dev');
  });

  test('wrong code shows otpInvalid', () async {
    await viewModel().sendCode('a@test.dev');
    final result = await viewModel().submit(
      code: '000000',
      newPassword: 'newpass456',
    );
    expect(result, AppErrorCode.otpInvalid);
    expect(state().error, AppErrorCode.otpInvalid);
    expect(repository.currentUser, isNull);
  });

  test('edit email goes back to step 1 keeping the email', () async {
    await viewModel().sendCode('a@test.dev');
    viewModel().editEmail();
    expect(state().step, ResetPasswordStep.email);
    expect(state().email, 'a@test.dev');
  });
}
