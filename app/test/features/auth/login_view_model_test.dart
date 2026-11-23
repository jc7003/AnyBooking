import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/ui/login/login_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_telemetry.dart';
import '../../helpers/fake_auth_repository.dart';

void main() {
  late FakeTelemetry telemetry;
  late FakeAuthRepository repository;
  late ProviderContainer container;

  LoginViewModel viewModel() => container.read(loginViewModelProvider.notifier);
  LoginState state() => container.read(loginViewModelProvider);

  setUp(() {
    repository = FakeAuthRepository();
    telemetry = FakeTelemetry();
    container = ProviderContainer(
      overrides: [
        telemetryProvider.overrideWithValue(telemetry),
        authRepositoryProvider.overrideWithValue(repository),
      ],
    );
    // 保持 autoDispose 的 ViewModel 存活
    container.listen(loginViewModelProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  test('starts in sign-in mode with no errors', () {
    expect(state(), const LoginState(googleAvailable: true));
  });

  test('google button hidden when not configured', () {
    repository.googleAvailable = false;
    container.invalidate(loginViewModelProvider);
    expect(state().googleAvailable, isFalse);
  });

  test('google sign-in signs the user in', () async {
    await viewModel().signInWithGoogle();
    expect(repository.calls, ['google']);
    expect(repository.currentUser?.id, 'google-user');
    expect(state().isSubmitting, isFalse);
    expect(state().error, isNull);
    expect(telemetry.events, ['login{method: google}']);
  });

  test('cancelling google sign-in shows no error', () async {
    repository.googleCancels = true;
    await viewModel().signInWithGoogle();
    expect(repository.currentUser, isNull);
    expect(telemetry.events, isEmpty);
    expect(state().error, isNull);
    expect(state().isSubmitting, isFalse);
  });

  test('google sign-in failure shows the error', () async {
    repository.nextError = const AppException(AppErrorCode.network);
    await viewModel().signInWithGoogle();
    expect(state().error, AppErrorCode.network);
  });

  test(
    'invalid email and short password are rejected without calling the server',
    () async {
      await viewModel().submit(email: 'not-an-email', password: '123');
      expect(state().emailError, LoginFieldError.emailInvalid);
      expect(state().passwordError, LoginFieldError.passwordTooShort);
      expect(repository.calls, isEmpty);
    },
  );

  test('signs in with trimmed email', () async {
    await viewModel().submit(email: '  a@test.dev ', password: 'password123');
    expect(repository.calls, ['signIn:a@test.dev']);
    expect(telemetry.events, ['login{method: email}']);
    expect(repository.currentUser?.email, 'a@test.dev');
    expect(state().isSubmitting, isFalse);
    expect(state().error, isNull);
  });

  test('wrong password shows invalidCredentials', () async {
    repository.nextError = const AppException(AppErrorCode.invalidCredentials);
    await viewModel().submit(email: 'a@test.dev', password: 'wrongpass');
    expect(state().error, AppErrorCode.invalidCredentials);
    expect(state().isSubmitting, isFalse);
    expect(repository.currentUser, isNull);
    expect(telemetry.events, isEmpty);
  });

  test('toggleMode switches to sign-up and clears errors', () async {
    repository.nextError = const AppException(AppErrorCode.network);
    await viewModel().submit(email: 'a@test.dev', password: 'password123');
    viewModel().toggleMode();
    expect(state().mode, LoginMode.signUp);
    expect(state().error, isNull);
    expect(state().googleAvailable, isTrue);
  });

  test(
    'sign-up that needs verification opens S02a and returns to sign-in',
    () async {
      repository.signUpResult = SignUpResult.confirmationRequired;
      viewModel().toggleMode();
      await viewModel().submit(
        email: ' new@test.dev ',
        password: 'password123',
      );
      expect(repository.calls, ['signUp:new@test.dev']);
      expect(state().verifyEmail, 'new@test.dev');
      expect(state().mode, LoginMode.signIn);
      expect(repository.currentUser, isNull);

      viewModel().verificationOpened();
      expect(state().verifyEmail, isNull);
    },
  );

  test(
    'sign-in with an unverified email resends the code and opens S02a',
    () async {
      repository.nextError = const AppException(AppErrorCode.emailNotConfirmed);
      await viewModel().submit(email: 'new@test.dev', password: 'password123');
      expect(repository.calls, ['signIn:new@test.dev', 'resend:new@test.dev']);
      expect(state().verifyEmail, 'new@test.dev');
      expect(state().error, isNull);
      expect(state().isSubmitting, isFalse);
    },
  );

  test('rate-limited resend still opens S02a (a code was just sent)', () async {
    repository
      ..nextError = const AppException(AppErrorCode.emailNotConfirmed)
      ..resendError = const AppException(AppErrorCode.tooManyRequests);
    await viewModel().submit(email: 'new@test.dev', password: 'password123');
    expect(state().verifyEmail, 'new@test.dev');
    expect(state().error, isNull);
  });

  test('other resend failure shows the error and stays on S02', () async {
    repository
      ..nextError = const AppException(AppErrorCode.emailNotConfirmed)
      ..resendError = const AppException(AppErrorCode.network);
    await viewModel().submit(email: 'new@test.dev', password: 'password123');
    expect(state().verifyEmail, isNull);
    expect(state().error, AppErrorCode.network);
  });

  test('sign-up with an existing email shows emailAlreadyRegistered', () async {
    repository.nextError = const AppException(
      AppErrorCode.emailAlreadyRegistered,
    );
    viewModel().toggleMode();
    await viewModel().submit(email: 'a@test.dev', password: 'password123');
    expect(state().error, AppErrorCode.emailAlreadyRegistered);
    expect(state().mode, LoginMode.signUp);
  });
}
