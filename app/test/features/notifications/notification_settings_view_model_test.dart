import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/notifications/data/device_repository.dart';
import 'package:anybooking/features/notifications/data/push_messaging.dart';
import 'package:anybooking/features/notifications/ui/settings/notification_settings_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_push.dart';

void main() {
  late FakePushMessaging push;
  late FakeDeviceRepository devices;
  late ProviderContainer container;

  final provider = notificationSettingsViewModelProvider;
  NotificationSettingsViewModel viewModel() =>
      container.read(provider.notifier);
  PushPermission? state() => container.read(provider).value;

  Future<void> start({required bool granted, bool asked = true}) async {
    push = FakePushMessaging(granted: granted)..asked = asked;
    devices = FakeDeviceRepository();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        pushMessagingProvider.overrideWithValue(push),
        deviceRepositoryProvider.overrideWithValue(devices),
      ],
    );
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    push.calls.clear();
    devices.calls.clear();
  }

  tearDown(() => container.dispose());

  test('shows the current permission', () async {
    await start(granted: true);
    expect(state(), PushPermission.granted);
  });

  test(
    'not determined: enable asks and registers the token when allowed',
    () async {
      await start(granted: false, asked: false);
      expect(state(), PushPermission.notDetermined);

      push.granted = true;
      await viewModel().enable();
      expect(state(), PushPermission.granted);
      expect(push.calls, contains('requestPermission'));
      expect(push.calls, isNot(contains('openSystemSettings')));
      expect(devices.calls, contains('register token-1 android'));
    },
  );

  test(
    'not determined: refusing in the dialog does not open settings',
    () async {
      await start(granted: false, asked: false);
      await viewModel().enable();
      expect(state(), PushPermission.denied);
      expect(push.calls, ['requestPermission']);
    },
  );

  test('denied: enable opens the system settings', () async {
    await start(granted: false);
    await viewModel().enable();
    expect(state(), PushPermission.denied);
    expect(push.calls, ['requestPermission', 'openSystemSettings']);
    expect(devices.calls, isEmpty);
  });

  test('turned on in system settings: refresh registers the token', () async {
    await start(granted: false);
    push.granted = true;
    await viewModel().refresh();
    expect(state(), PushPermission.granted);
    expect(devices.calls, contains('register token-1 android'));
  });

  test('refresh while still granted does not register again', () async {
    await start(granted: true);
    await viewModel().refresh();
    expect(devices.calls, isEmpty);
  });
}
