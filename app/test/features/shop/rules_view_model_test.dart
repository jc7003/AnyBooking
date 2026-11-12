import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/features/shop/data/shop_settings_repository.dart';
import 'package:anybooking/features/shop/domain/shop_settings.dart';
import 'package:anybooking/features/shop/ui/rules/rules_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_shop_repository.dart';

class FakeShopSettingsRepository implements ShopSettingsRepository {
  FakeShopSettingsRepository(this.stored);

  ShopSettings stored;
  AppException? nextError;
  var updateCount = 0;

  @override
  Future<ShopSettings> fetch(String shopId) async => stored;

  @override
  Future<ShopSettings> update(ShopSettings settings) async {
    updateCount++;
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
    return stored = settings;
  }
}

/// 預設值（docs/01 §2.3）
const defaults = ShopSettings(
  shopId: 'shop-1',
  bookingWindowMonths: 3,
  bufferMinutes: 10,
  leadTimeMode: LeadTimeMode.minutesBefore,
  leadTimeMinutes: 120,
  leadTimePrevDayAt: '21:00:00',
  confirmTimeoutHours: 12,
  dailyLimitPerCustomer: 1,
);

void main() {
  late FakeShopSettingsRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = FakeShopSettingsRepository(defaults);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        shopRepositoryProvider.overrideWithValue(
          FakeShopRepository(shop: testShop()),
        ),
        shopSettingsRepositoryProvider.overrideWithValue(repository),
      ],
      retry: (_, _) => null,
    );
    container.listen(rulesViewModelProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  RulesViewModel viewModel() => container.read(rulesViewModelProvider.notifier);
  RulesState state() => container.read(rulesViewModelProvider).requireValue;

  test('loads the shop settings', () async {
    final s = await container.read(rulesViewModelProvider.future);
    expect(s.settings, defaults);
  });

  test('saving updates the settings', () async {
    await container.read(rulesViewModelProvider.future);
    final ok = await viewModel().saveSettings(
      defaults.copyWith(
        leadTimeMode: LeadTimeMode.previousDayAt,
        dailyLimitPerCustomer: null,
      ),
    );
    expect(ok, isTrue);
    expect(state().settings.leadTimeMode, LeadTimeMode.previousDayAt);
    expect(state().settings.dailyLimitPerCustomer, isNull);
    expect(repository.updateCount, 1);
  });

  test('unchanged settings are not written', () async {
    await container.read(rulesViewModelProvider.future);
    expect(await viewModel().saveSettings(defaults), isTrue);
    expect(repository.updateCount, 0);
  });

  test('failure keeps the old settings and shows the error', () async {
    await container.read(rulesViewModelProvider.future);
    repository.nextError = const AppException(AppErrorCode.network);
    final ok = await viewModel().saveSettings(
      defaults.copyWith(bufferMinutes: 30),
    );
    expect(ok, isFalse);
    expect(state().settings.bufferMinutes, 10);
    expect(state().error, AppErrorCode.network);
    expect(state().isSaving, isFalse);
  });
}
