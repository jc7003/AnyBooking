import 'dart:typed_data';

import 'package:anybooking/core/telemetry/telemetry.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/features/shop/domain/shop.dart';
import 'package:anybooking/features/shop/ui/profile/shop_profile_view_model.dart';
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
      // Riverpod 3 預設會自動重試讀取失敗的 provider；測試中關閉才能直接拿到錯誤
      retry: (_, _) => null,
    );
    container.listen(shopProfileViewModelProvider, (_, _) {});
  }

  ShopProfileViewModel viewModel() =>
      container.read(shopProfileViewModelProvider.notifier);
  Future<ShopProfileState> load() =>
      container.read(shopProfileViewModelProvider.future);
  ShopProfileState state() =>
      container.read(shopProfileViewModelProvider).requireValue;

  tearDown(() => container.dispose());

  test('without a shop the screen shows NOT_FOUND', () async {
    shops = FakeShopRepository();
    createContainer();
    await expectLater(
      load(),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          AppErrorCode.notFound,
        ),
      ),
    );
  });

  group('with a shop', () {
    setUp(() {
      shops = FakeShopRepository(shop: testShop());
      createContainer();
    });

    test('save trims fields and stores blanks as null', () async {
      await load();
      await viewModel().save(
        name: ' 新店名 ',
        description: '  ',
        address: ' 台北市 ',
        phone: '',
      );
      expect(shops.calls, contains('updateProfile:新店名:null:台北市:null'));
      expect(state().shop.name, '新店名');
      expect(state().savedCount, 1);
    });

    test('blank name is rejected without saving', () async {
      await load();
      await viewModel().save(
        name: ' ',
        description: '',
        address: '',
        phone: '',
      );
      expect(state().nameMissing, isTrue);
      expect(shops.calls, isNot(contains(startsWith('updateProfile'))));
    });

    test('save failure shows the error', () async {
      await load();
      shops.nextError = const AppException(AppErrorCode.network);
      await viewModel().save(
        name: 'A',
        description: '',
        address: '',
        phone: '',
      );
      expect(state().error, AppErrorCode.network);
      expect(state().isSaving, isFalse);
      expect(state().savedCount, 0);
    });

    test('uploading a cover updates the cover path', () async {
      await load();
      await viewModel().uploadCover(Uint8List(10), 'jpg');
      expect(shops.calls, contains('uploadCover:10:jpg'));
      expect(state().shop.coverPath, 'shop-1/new.jpg');
      expect(state().isUploading, isFalse);
    });

    test('upload failure shows the error', () async {
      await load();
      shops.nextError = const AppException(AppErrorCode.invalidInput);
      await viewModel().uploadCover(Uint8List(10), 'heic');
      expect(state().error, AppErrorCode.invalidInput);
      expect(state().shop.coverPath, isNull);
    });

    test('publishing is blocked until requirements are met', () async {
      await load();
      shops.progress = const ShopSetupProgress(
        activeServiceCount: 1,
        businessHourCount: 0,
      );
      await viewModel().setPublished(true);
      expect(state().shop.isPublished, isFalse);
      expect(state().publishBlockedBy?.hasBusinessHours, isFalse);
      expect(shops.calls, isNot(contains('publish:true')));
      expect(telemetry.events, isEmpty);
    });

    test('publishes when requirements are met', () async {
      await load();
      shops.progress = const ShopSetupProgress(
        activeServiceCount: 1,
        businessHourCount: 1,
      );
      await viewModel().setPublished(true);
      expect(state().shop.isPublished, isTrue);
      expect(state().publishBlockedBy, isNull);
      expect(telemetry.events, ['shop_published']);
    });
  });

  test('unpublishing needs no checks', () async {
    shops = FakeShopRepository(shop: testShop(published: true));
    createContainer();
    await load();
    await viewModel().setPublished(false);
    expect(shops.calls, isNot(contains('progress')));
    expect(state().shop.isPublished, isFalse);
  });
}
