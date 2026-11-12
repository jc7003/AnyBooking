import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/shop/data/service_repository.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/features/shop/domain/service.dart';
import 'package:anybooking/features/shop/ui/services/services_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_service_repository.dart';
import '../../helpers/fake_shop_repository.dart';

void main() {
  late FakeServiceRepository services;
  late ProviderContainer container;

  setUp(() {
    services = FakeServiceRepository([
      testService('a', sortOrder: 1),
      testService('b', sortOrder: 2),
      testService('c', sortOrder: 3),
    ]);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        shopRepositoryProvider.overrideWithValue(
          FakeShopRepository(shop: testShop()),
        ),
        serviceRepositoryProvider.overrideWithValue(services),
      ],
      retry: (_, _) => null,
    );
    container.listen(servicesViewModelProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  ServicesViewModel viewModel() =>
      container.read(servicesViewModelProvider.notifier);
  Future<ServicesState> load() =>
      container.read(servicesViewModelProvider.future);
  ServicesState state() =>
      container.read(servicesViewModelProvider).requireValue;
  List<String> ids() => [for (final s in state().services) s.id];

  group('ServiceDraft validation', () {
    test('name is required', () {
      expect(const ServiceDraft(name: '  ').nameMissing, isTrue);
      expect(const ServiceDraft(name: '剪髮').isValid, isTrue);
    });

    test('price must be blank or a non-negative integer', () {
      expect(
        const ServiceDraft(name: 'a', priceText: '').priceInvalid,
        isFalse,
      );
      expect(
        const ServiceDraft(name: 'a', priceText: '0').priceInvalid,
        isFalse,
      );
      expect(
        const ServiceDraft(name: 'a', priceText: '-1').priceInvalid,
        isTrue,
      );
      expect(
        const ServiceDraft(name: 'a', priceText: '4.5').priceInvalid,
        isTrue,
      );
      expect(const ServiceDraft(name: 'a', priceText: 'abc').isValid, isFalse);
      expect(const ServiceDraft(name: 'a', priceText: ' 400 ').price, 400);
      expect(const ServiceDraft(name: 'a').price, isNull);
    });

    test('duration must be a multiple of 30 up to 480', () {
      expect(serviceDurationOptions.first, 30);
      expect(serviceDurationOptions.last, 480);
      expect(serviceDurationOptions, hasLength(16));
      expect(
        const ServiceDraft(name: 'a', durationMinutes: 45).isValid,
        isFalse,
      );
      expect(
        const ServiceDraft(name: 'a', durationMinutes: 510).isValid,
        isFalse,
      );
    });
  });

  test('loads services in sort order', () async {
    await load();
    expect(ids(), ['a', 'b', 'c']);
  });

  test('new service is appended after the last sort order', () async {
    await load();
    final ok = await viewModel().save(
      const ServiceDraft(name: ' 洗髮 ', durationMinutes: 30, priceText: '200'),
    );
    expect(ok, isTrue);
    expect(services.calls, contains('create:洗髮:4'));
    expect(state().services.last.name, '洗髮');
    expect(state().services.last.price, 200);
  });

  test('invalid draft is not saved', () async {
    await load();
    final ok = await viewModel().save(const ServiceDraft(name: ''));
    expect(ok, isFalse);
    expect(services.calls, isNot(contains(startsWith('create'))));
  });

  test('editing replaces the service in place', () async {
    await load();
    final draft = ServiceDraft.fromService(state().services[1])
        .copyWith(name: '改名', isActive: false);
    expect(await viewModel().save(draft), isTrue);
    expect(ids(), ['a', 'b', 'c']);
    expect(state().services[1].name, '改名');
    expect(state().services[1].isActive, isFalse);
  });

  test('save failure keeps the sheet open with the error', () async {
    await load();
    services.nextError = const AppException(AppErrorCode.network);
    final ok = await viewModel().save(const ServiceDraft(name: 'x'));
    expect(ok, isFalse);
    expect(state().error, AppErrorCode.network);
    expect(state().isBusy, isFalse);
  });

  test('delete removes the service', () async {
    await load();
    expect(await viewModel().delete('b'), isTrue);
    expect(ids(), ['a', 'c']);
  });

  group('reorder', () {
    test('moving down renumbers sort orders', () async {
      await load();
      await viewModel().reorder(0, 2);
      expect(ids(), ['b', 'c', 'a']);
      expect([for (final s in state().services) s.sortOrder], [1, 2, 3]);
      expect(services.calls, contains('reorder:b,c,a'));
    });

    test('moving up', () async {
      await load();
      await viewModel().reorder(2, 0);
      expect(ids(), ['c', 'a', 'b']);
    });

    test('same position does nothing', () async {
      await load();
      await viewModel().reorder(1, 1);
      expect(services.calls, isNot(contains(startsWith('reorder'))));
    });

    test('failure reloads the saved order and shows the error', () async {
      await load();
      services.nextError = const AppException(AppErrorCode.network);
      await viewModel().reorder(0, 2);
      expect(ids(), ['a', 'b', 'c']);
      expect(state().error, AppErrorCode.network);
    });
  });
}
