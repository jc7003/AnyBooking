import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/launch/external_links.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/settings/ui/settings/settings_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anybooking/features/mode/data/app_mode_repository.dart';
import 'package:anybooking/features/notifications/data/device_repository.dart';
import 'package:anybooking/features/notifications/data/push_messaging.dart';
import 'package:anybooking/features/notifications/data/push_registration.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';

import '../../helpers/fake_app_mode_repository.dart';
import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_external_links.dart';
import '../../helpers/fake_push.dart';
import '../../helpers/fake_shop_repository.dart';

void main() {
  late FakeAuthRepository repository;
  late FakeShopRepository shops;
  late FakeAppModeRepository modes;
  late FakeDeviceRepository devices;
  late FakeExternalLinks links;
  late ProviderContainer container;

  setUp(() {
    links = FakeExternalLinks();
    devices = FakeDeviceRepository();
    repository = FakeAuthRepository(signedInAs: const AuthUser(id: 'u1'));
    shops = FakeShopRepository();
    modes = FakeAppModeRepository();
    container = ProviderContainer(
      overrides: [
        externalLinksProvider.overrideWithValue(links),
        authRepositoryProvider.overrideWithValue(repository),
        shopRepositoryProvider.overrideWithValue(shops),
        appModeRepositoryProvider.overrideWithValue(modes),
        pushMessagingProvider.overrideWithValue(FakePushMessaging()),
        deviceRepositoryProvider.overrideWithValue(devices),
      ],
      retry: (_, _) => null,
    );
    container.listen(settingsViewModelProvider, (_, _) {});
    // App 中由路由監聽；測試中手動監聽，避免被暫停
    container.listen(currentAppModeProvider, (_, _) {});
  });

  SettingsViewModel viewModel() =>
      container.read(settingsViewModelProvider.notifier);
  Future<AppMode> mode() => container.read(currentAppModeProvider.future);
  tearDown(() => container.dispose());

  test('signOut signs the user out', () async {
    await container.read(settingsViewModelProvider.notifier).signOut();
    expect(repository.calls, ['signOut']);
    expect(repository.currentUser, isNull);
    expect(container.read(settingsViewModelProvider), isNull);
  });

  test('signOut removes the push token before signing out', () async {
    container.listen(pushRegistrationProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    await container.read(settingsViewModelProvider.notifier).signOut();
    expect(devices.calls, ['register token-1 android', 'unregister token-1']);
    expect(repository.currentUser, isNull);
  });

  test('signOut failure is exposed as an error', () async {
    repository.nextError = const AppException(AppErrorCode.network);
    await container.read(settingsViewModelProvider.notifier).signOut();
    expect(container.read(settingsViewModelProvider), AppErrorCode.network);
    expect(repository.currentUser, isNotNull);
  });

  group('mode switch', () {
    test('defaults to customer mode', () async {
      shops.shop = testShop();
      expect(await mode(), AppMode.customer);
    });

    test('without a shop the user is sent to merchant setup', () async {
      expect(
        await viewModel().switchToMerchant(),
        MerchantSwitchResult.needsSetup,
      );
      expect(await mode(), AppMode.customer);
      expect(modes.stored, isEmpty);
    });

    test('with a shop switches to merchant mode and remembers it', () async {
      shops.shop = testShop();
      expect(
        await viewModel().switchToMerchant(),
        MerchantSwitchResult.switched,
      );
      expect(await mode(), AppMode.merchant);
      expect(modes.stored['u1'], AppMode.merchant);
    });

    test('switching back to customer mode', () async {
      shops.shop = testShop();
      await viewModel().switchToMerchant();
      await viewModel().switchToCustomer();
      expect(await mode(), AppMode.customer);
      expect(modes.stored['u1'], AppMode.customer);
    });

    test('a stored merchant mode is ignored without a shop', () async {
      modes.stored['u1'] = AppMode.merchant;
      expect(await mode(), AppMode.customer);
    });

    test('shop lookup failure shows the error', () async {
      shops.nextError = const AppException(AppErrorCode.network);
      expect(await viewModel().switchToMerchant(), MerchantSwitchResult.failed);
      expect(container.read(settingsViewModelProvider), AppErrorCode.network);
    });
  });

  test('privacy policy and terms open the website (docs/09 §4)', () async {
    await viewModel().openPrivacyPolicy();
    await viewModel().openTerms();
    expect(links.opened, [
      'https://anybooking.page/privacy',
      'https://anybooking.page/terms',
    ]);
  });
}
