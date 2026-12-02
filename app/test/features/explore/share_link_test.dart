import 'package:anybooking/app/app.dart';
import 'package:anybooking/app/pending_route.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/explore/data/explore_repository.dart';
import 'package:anybooking/features/explore/ui/share_link/share_link_view.dart';
import 'package:anybooking/features/explore/ui/share_link/share_link_view_model.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_explore_repository.dart';
import '../../helpers/fake_shop_repository.dart';

void main() {
  late FakeExploreRepository repository;

  setUp(() {
    // testShop 的分享碼是 abcd1234
    repository = FakeExploreRepository(shops: [testShop(published: true)]);
  });

  group('ShareLinkViewModel', () {
    late ProviderContainer container;
    setUp(() {
      container = ProviderContainer(
        overrides: [exploreRepositoryProvider.overrideWithValue(repository)],
        retry: (_, _) => null,
      );
    });
    tearDown(() => container.dispose());

    Future<String> resolve(String code) {
      container.listen(shareLinkViewModelProvider(code), (_, _) {});
      return container.read(shareLinkViewModelProvider(code).future);
    }

    Matcher throwsCode(AppErrorCode code) =>
        throwsA(isA<AppException>().having((e) => e.code, 'code', code));

    test('a published shop resolves to its id', () async {
      expect(await resolve('abcd1234'), 'shop-1');
    });

    test('an unknown code is not found', () async {
      await expectLater(resolve('zzzz9999'), throwsCode(AppErrorCode.notFound));
    });

    test('an unpublished shop is not found', () async {
      repository.shops = [testShop()];
      await expectLater(resolve('abcd1234'), throwsCode(AppErrorCode.notFound));
    });

    test('a malformed code is not found without querying', () async {
      repository.nextError = const AppException(AppErrorCode.unknown);
      await expectLater(resolve('ABCD'), throwsCode(AppErrorCode.notFound));
      expect(repository.nextError, isNotNull); // 沒有呼叫 repository
    });
  });

  group('ShareLinkView', () {
    late ProviderContainer container;

    Future<void> pump(WidgetTester tester, String code) async {
      container = ProviderContainer(
        overrides: [exploreRepositoryProvider.overrideWithValue(repository)],
        retry: (_, _) => null,
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '/s/$code',
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const Text('home')),
          GoRoute(
            path: '/s/:shareCode',
            builder: (_, state) =>
                ShareLinkView(shareCode: state.pathParameters['shareCode']!),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            locale: appLocale,
            supportedLocales: const [appLocale],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('found: goes home and leaves the shop page to open', (
      tester,
    ) async {
      await pump(tester, 'abcd1234');
      expect(find.text('home'), findsOneWidget);
      expect(container.read(pendingRouteProvider).target, '/shops/shop-1');
    });

    testWidgets('not found: explains and offers a way home', (tester) async {
      await pump(tester, 'zzzz9999');
      expect(find.text('找不到這家店'), findsOneWidget);
      expect(container.read(pendingRouteProvider).target, isNull);
      await tester.tap(find.byKey(const Key('shareLink.home')));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  });
}
