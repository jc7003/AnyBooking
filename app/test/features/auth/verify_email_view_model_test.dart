import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/ui/verify_email/verify_email_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_telemetry.dart';
import '../../helpers/fake_auth_repository.dart';

void main() {
  late FakeTelemetry telemetry;
  const email = 'new@test.dev';
  late FakeAuthRepository repository;
  late ProviderContainer container;
  var now = DateTime.utc(2026, 11, 16, 10);

  final provider = verifyEmailViewModelProvider(email);
  VerifyEmailViewModel viewModel() => container.read(provider.notifier);
  VerifyEmailState state() => container.read(provider);

  setUp(() {
    now = DateTime.utc(2026, 11, 16, 10);
    repository = FakeAuthRepository();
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

  test('resend waits 60 seconds after entering (code was just sent)', () {
    expect(state().resendAvailableAt, now.add(const Duration(seconds: 60)));
  });

  test('isComplete accepts exactly 6 digits', () {
    expect(VerifyEmailViewModel.isComplete('123456'), isTrue);
    expect(VerifyEmailViewModel.isComplete('12345'), isFalse);
    expect(VerifyEmailViewModel.isComplete('1234567'), isFalse);
    expect(VerifyEmailViewModel.isComplete('12a456'), isFalse);
  });

  test('correct code verifies and signs in', () async {
    await viewModel().submit('123456');
    expect(repository.calls, ['verify:$email:123456']);
    expect(telemetry.events, ['sign_up{method: email}']);
    expect(repository.currentUser?.email, email);
    expect(state().isSubmitting, isFalse);
    expect(state().error, isNull);
  });

  test('incomplete code is not sent', () async {
    await viewModel().submit('123');
    expect(repository.calls, isEmpty);
  });

  test('wrong or expired code shows otpInvalid', () async {
    await viewModel().submit('000000');
    expect(state().error, AppErrorCode.otpInvalid);
    expect(repository.currentUser, isNull);
    expect(telemetry.events, isEmpty);
  });

  test('resend is ignored during the cooldown', () async {
    await viewModel().resend();
    expect(repository.calls, isEmpty);
  });

  test('resend after the cooldown sends and restarts the cooldown', () async {
    now = now.add(const Duration(seconds: 60));
    await viewModel().resend();
    expect(repository.calls, ['resend:$email']);
    expect(state().resent, isTrue);
    expect(state().resendAvailableAt, now.add(const Duration(seconds: 60)));
  });

  test(
    'rate-limited resend shows the error and restarts the cooldown',
    () async {
      now = now.add(const Duration(seconds: 61));
      repository.nextError = const AppException(AppErrorCode.tooManyRequests);
      await viewModel().resend();
      expect(state().error, AppErrorCode.tooManyRequests);
      expect(state().resent, isFalse);
      expect(state().resendAvailableAt, now.add(const Duration(seconds: 60)));
    },
  );

  test('a new submit clears the resent notice', () async {
    now = now.add(const Duration(seconds: 60));
    await viewModel().resend();
    await viewModel().submit('000000');
    expect(state().resent, isFalse);
    expect(state().error, AppErrorCode.otpInvalid);
  });
}
