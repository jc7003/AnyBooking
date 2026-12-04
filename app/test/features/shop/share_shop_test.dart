import 'package:anybooking/app/app.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/launch/share_gateway.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/features/shop/ui/share/share_shop_view.dart';
import 'package:anybooking/features/shop/ui/share/share_shop_view_model.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_share_gateway.dart';
import '../../helpers/fake_shop_repository.dart';

/// M11 分享店家（docs/09 §3.14）
void main() {
  late FakeShopRepository shops;
  late FakeShareGateway gateway;

  setUp(() {
    // testShop 的分享碼是 abcd1234
    shops = FakeShopRepository(shop: testShop(published: true));
    gateway = FakeShareGateway();
  });

  List<Override> overrides() => [
    authRepositoryProvider.overrideWithValue(
      FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
    ),
    shopRepositoryProvider.overrideWithValue(shops),
    shareGatewayProvider.overrideWithValue(gateway),
  ];

  group('ShareShopViewModel', () {
    late ProviderContainer container;

    Future<ShareShopState> load() {
      container = ProviderContainer(
        overrides: overrides(),
        retry: (_, _) => null,
      );
      addTearDown(container.dispose);
      container.listen(shareShopViewModelProvider, (_, _) {});
      return container.read(shareShopViewModelProvider.future);
    }

    ShareShopViewModel viewModel() =>
        container.read(shareShopViewModelProvider.notifier);

    test('builds the share link from the share code', () async {
      final state = await load();
      expect(state.link, 'https://anybooking.page/s/abcd1234');
      expect(state.shop.name, '小明理髮');
    });

    test('no shop: load fails with not found', () async {
      shops.shop = null;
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

    test('shares and saves images named after the share code', () async {
      await load();
      final png = Uint8List.fromList([1, 2, 3]);
      await viewModel().shareLink('hello');
      await viewModel().shareImage(png);
      expect(await viewModel().saveImage(png), isTrue);
      gateway.saveSucceeds = false;
      expect(await viewModel().saveImage(png), isFalse);
      expect(gateway.calls, [
        'text:hello',
        'image:anybooking-abcd1234.png',
        'save:anybooking-abcd1234',
        'save:anybooking-abcd1234',
      ]);
    });
  });

  group('ShareShopView', () {
    Future<void> pump(WidgetTester tester) async {
      // 手機尺寸（直式），所有按鈕都在畫面內
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides(),
          child: MaterialApp(
            locale: appLocale,
            supportedLocales: const [appLocale],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const ShareShopView(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the qr card and shares the link with the shop name', (
      tester,
    ) async {
      await pump(tester);
      expect(find.byKey(const Key('shareShop.qr')), findsOneWidget);
      expect(find.byKey(const Key('shareShop.unpublished')), findsNothing);
      await tester.tap(find.byKey(const Key('shareShop.shareLink')));
      await tester.pump();
      expect(gateway.calls, [
        'text:在 AnyBooking 預約 小明理髮：https://anybooking.page/s/abcd1234',
      ]);
    });

    testWidgets('copies the link to the clipboard', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      await pump(tester);
      await tester.tap(find.byKey(const Key('shareShop.copy')));
      await tester.pump();
      expect(copied, 'https://anybooking.page/s/abcd1234');
      expect(find.text('已複製連結'), findsOneWidget);
    });

    testWidgets('unpublished shop shows a warning but can still share', (
      tester,
    ) async {
      shops.shop = testShop();
      await pump(tester);
      expect(find.byKey(const Key('shareShop.unpublished')), findsOneWidget);
      expect(find.byKey(const Key('shareShop.shareLink')), findsOneWidget);
    });

    testWidgets('saving the card image reports the result', (tester) async {
      await pump(tester);
      // 轉成圖片需要真的非同步，用 runAsync
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('shareShop.saveImage')));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pumpAndSettle();
      expect(gateway.calls, ['save:anybooking-abcd1234']);
      expect(find.text('已儲存到相簿'), findsOneWidget);
    });
  });
}
