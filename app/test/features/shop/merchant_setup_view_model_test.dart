import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/features/shop/domain/shop.dart';
import 'package:anybooking/features/shop/ui/setup/merchant_setup_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_telemetry.dart';
import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_shop_repository.dart';

void main() {
  late FakeTelemetry telemetry;
  late FakeShopRepository shops;
  late ProviderContainer container;

  void createContainer() {
    telemetry = FakeTelemetry();
    container = ProviderContainer(
      overrides: [
        telemetryProvider.overrideWithValue(telemetry),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        shopRepositoryProvider.overrideWithValue(shops),
      ],
    );
    // Riverpod 3 會暫停沒人監聽的 provider；測試中手動監聽
    container.listen(merchantSetupViewModelProvider, (_, _) {});
    container.listen(myShopProvider, (_, _) {});
  }

  MerchantSetupViewModel viewModel() =>
      container.read(merchantSetupViewModelProvider.notifier);
  Future<MerchantSetupState> load() =>
      container.read(merchantSetupViewModelProvider.future);
  MerchantSetupState state() =>
      container.read(merchantSetupViewModelProvider).requireValue;

  tearDown(() => container.dispose());

  group('entry', () {
    test('without a shop starts at the name step', () async {
      shops = FakeShopRepository();
      createContainer();
      final s = await load();
      expect(s.step, SetupStep.name);
      expect(s.completed, isFalse);
    });

    test('with an unpublished shop resumes at services', () async {
      shops = FakeShopRepository(shop: testShop());
      createContainer();
      final s = await load();
      expect(s.step, SetupStep.services);
      expect(s.shop?.id, 'shop-1');
      expect(s.completed, isFalse);
    });

    test('with a published shop is already completed', () async {
      shops = FakeShopRepository(shop: testShop(published: true));
      createContainer();
      expect((await load()).completed, isTrue);
    });
  });

  group('name step', () {
    setUp(() {
      shops = FakeShopRepository();
      createContainer();
    });

    test('blank name is rejected without creating a shop', () async {
      await load();
      await viewModel().submitName('   ');
      expect(state().nameMissing, isTrue);
      expect(shops.calls, isNot(contains(startsWith('create'))));
    });

    test('creates the shop with a trimmed name and moves on', () async {
      await load();
      await viewModel().submitName(' 小明理髮 ');
      expect(shops.calls, contains('create:小明理髮'));
      expect(state().step, SetupStep.services);
      expect(state().shop?.name, '小明理髮');
      // myShop 重新讀取後拿到新建立的店家
      expect((await container.read(myShopProvider.future))?.id, 'shop-1');
    });

    test('create failure shows the error and stays on the step', () async {
      await load();
      shops.nextError = const AppException(AppErrorCode.network);
      await viewModel().submitName('小明理髮');
      expect(state().error, AppErrorCode.network);
      expect(state().step, SetupStep.name);
      expect(state().isSubmitting, isFalse);
    });
  });

  group('navigation and publish', () {
    setUp(() {
      shops = FakeShopRepository(shop: testShop());
      createContainer();
    });

    Future<void> goToPublish() async {
      await load();
      await viewModel().next(); // hours
      await viewModel().next(); // rules
      await viewModel().next(); // publish
    }

    test('back cannot return to the name step', () async {
      await load();
      viewModel().back();
      expect(state().step, SetupStep.services);
      await viewModel().next();
      viewModel().back();
      expect(state().step, SetupStep.services);
    });

    test('entering publish loads the progress', () async {
      shops.progress = const ShopSetupProgress(
        activeServiceCount: 1,
        businessHourCount: 0,
      );
      await goToPublish();
      expect(state().step, SetupStep.publish);
      expect(state().progress?.hasActiveService, isTrue);
      expect(state().progress?.canPublish, isFalse);
    });

    test('cannot publish without services and hours', () async {
      await goToPublish();
      await viewModel().publish();
      expect(shops.calls, isNot(contains('publish:true')));
      expect(state().completed, isFalse);
      expect(telemetry.events, isEmpty);
    });

    test('publishes when requirements are met', () async {
      shops.progress = const ShopSetupProgress(
        activeServiceCount: 2,
        businessHourCount: 3,
      );
      await goToPublish();
      await viewModel().publish();
      expect(shops.calls, contains('publish:true'));
      expect(state().completed, isTrue);
      expect(telemetry.events, ['shop_published']);
      expect(state().shop?.isPublished, isTrue);
    });

    test('publish later completes without publishing', () async {
      await goToPublish();
      viewModel().publishLater();
      expect(state().completed, isTrue);
      expect(shops.calls, isNot(contains('publish:true')));
    });
  });

  test('ShopSetupProgress.canPublish needs both a service and hours', () {
    const none = ShopSetupProgress(activeServiceCount: 0, businessHourCount: 0);
    const onlyService = ShopSetupProgress(
      activeServiceCount: 1,
      businessHourCount: 0,
    );
    const onlyHours = ShopSetupProgress(
      activeServiceCount: 0,
      businessHourCount: 1,
    );
    const both = ShopSetupProgress(activeServiceCount: 1, businessHourCount: 1);
    expect(none.canPublish, isFalse);
    expect(onlyService.canPublish, isFalse);
    expect(onlyHours.canPublish, isFalse);
    expect(both.canPublish, isTrue);
  });
}
