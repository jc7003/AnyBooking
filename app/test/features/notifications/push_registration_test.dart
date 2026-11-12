import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/notifications/data/device_repository.dart';
import 'package:anybooking/features/notifications/data/push_messaging.dart';
import 'package:anybooking/features/notifications/data/push_registration.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_push.dart';

void main() {
  late FakeAuthRepository auth;
  late FakePushMessaging messaging;
  late FakeDeviceRepository devices;
  late ProviderContainer container;

  ProviderContainer start({AuthUser? user}) {
    auth = FakeAuthRepository(signedInAs: user);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        pushMessagingProvider.overrideWithValue(messaging),
        deviceRepositoryProvider.overrideWithValue(devices),
      ],
    );
    container.listen(pushRegistrationProvider, (_, _) {});
    return container;
  }

  setUp(() {
    messaging = FakePushMessaging();
    devices = FakeDeviceRepository();
  });
  tearDown(() => container.dispose());

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('registers the token after login', () async {
    start(user: const AuthUser(id: 'u1'));
    await settle();
    expect(messaging.calls, ['requestPermission']);
    expect(devices.calls, ['register token-1 android']);
  });

  test(
    'does nothing while logged out, registers when the user signs in',
    () async {
      start();
      await settle();
      expect(devices.calls, isEmpty);

      await auth.signIn(email: 'a@test.dev', password: 'password123');
      await settle();
      expect(devices.calls, ['register token-1 android']);
    },
  );

  test('skips registration when notifications are not allowed', () async {
    messaging.granted = false;
    start(user: const AuthUser(id: 'u1'));
    await settle();
    expect(devices.calls, isEmpty);
  });

  test('registers again when the token is refreshed', () async {
    start(user: const AuthUser(id: 'u1'));
    await settle();
    messaging.refreshes.add('token-2');
    await settle();
    expect(devices.calls, [
      'register token-1 android',
      'register token-2 android',
    ]);
  });

  test('a failed registration does not throw', () async {
    devices.nextError = const AppException(AppErrorCode.network);
    start(user: const AuthUser(id: 'u1'));
    await settle();
    expect(devices.calls, ['register token-1 android']);
  });

  test('unregister removes the server token and the local token', () async {
    start(user: const AuthUser(id: 'u1'));
    await settle();
    await container.read(pushRegistrationProvider.notifier).unregister();
    expect(devices.calls.last, 'unregister token-1');
    expect(messaging.calls.last, 'deleteToken');

    // 登出後 token 更新不再註冊
    messaging.refreshes.add('token-3');
    await settle();
    expect(devices.calls.where((c) => c.startsWith('register')), hasLength(1));
  });

  test('unregister without a registered token does nothing', () async {
    messaging.granted = false;
    start(user: const AuthUser(id: 'u1'));
    await settle();
    await container.read(pushRegistrationProvider.notifier).unregister();
    expect(devices.calls, isEmpty);
  });
}
