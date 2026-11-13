import 'package:anybooking/app/app.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/chat/data/safety_repository.dart';
import 'package:anybooking/features/chat/ui/blocks/blocks_view.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_safety_repository.dart';
import '../../helpers/fake_shop_repository.dart';

void main() {
  late FakeSafetyRepository safety;

  setUp(() {
    safety = FakeSafetyRepository(
      blocked: {
        'u2': DateTime.utc(2026, 11, 10, 2),
        'u3': DateTime.utc(2026, 11, 11, 2),
      },
    );
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
          ),
          shopRepositoryProvider.overrideWithValue(
            FakeShopRepository(shop: testShop(published: true)),
          ),
          bookingRepositoryProvider.overrideWithValue(
            FakeBookingRepository()..names = {'u2': '王小明', 'u3': ''},
          ),
          safetyRepositoryProvider.overrideWithValue(safety),
        ],
        child: const MaterialApp(
          locale: appLocale,
          supportedLocales: [appLocale],
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: BlocksView(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lists blocked customers, newest first', (tester) async {
    await pump(tester);
    final tiles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title! as Text).data)
        .toList();
    expect(tiles, ['客人', '王小明']);
    expect(find.text('封鎖於 11/11（三）'), findsOneWidget);
  });

  testWidgets('unblocking asks first and removes the row', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('block.u2.unblock')));
    await tester.pumpAndSettle();
    expect(find.text('解除後，王小明 可以再次預約與傳送訊息。'), findsOneWidget);
    await tester.tap(find.byKey(const Key('unblock.confirm')));
    await tester.pumpAndSettle();
    expect(safety.blocked.keys, ['u3']);
    expect(find.byKey(const Key('block.u2')), findsNothing);
  });

  testWidgets('empty list', (tester) async {
    safety.blocked = {};
    await pump(tester);
    expect(find.text('沒有封鎖的客人'), findsOneWidget);
  });
}
