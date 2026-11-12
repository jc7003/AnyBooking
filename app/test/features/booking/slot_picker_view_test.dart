import 'package:anybooking/app/app.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/booking/data/slot_repository.dart';
import 'package:anybooking/features/booking/domain/slots.dart';
import 'package:anybooking/features/booking/ui/slot_picker/slot_picker_view.dart';
import 'package:anybooking/features/explore/data/explore_repository.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_explore_repository.dart';
import '../../helpers/fake_service_repository.dart';
import '../../helpers/fake_shop_repository.dart';
import '../../helpers/fake_slot_repository.dart';

void main() {
  final nov13 = DateTime(2026, 11, 13);

  Future<void> pump(WidgetTester tester, FakeSlotRepository slots) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          slotRepositoryProvider.overrideWithValue(slots),
          exploreRepositoryProvider.overrideWithValue(
            FakeExploreRepository(
              shops: [testShop(published: true)],
              services: [testService('a')],
            ),
          ),
          clockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 12, 1)),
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
          home: SlotPickerView(shopId: 'shop-1', serviceId: 'a'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the calendar and grouped slots in shop time', (
    tester,
  ) async {
    final slots = FakeSlotRepository()
      ..statuses[nov13] = DayStatus.open
      ..slots[nov13] = [taipeiSlot(nov13, 10), taipeiSlot(nov13, 13, 30)];
    await pump(tester, slots);

    expect(find.text('服務a（1 小時） · NT\$500'), findsOneWidget);
    expect(find.text('2026年11月'), findsOneWidget);
    expect(find.text('11/13（五）'), findsOneWidget);
    expect(find.text('上午'), findsOneWidget);
    expect(find.text('下午'), findsOneWidget);
    expect(find.byKey(const Key('slot.10:00')), findsOneWidget);
    expect(find.byKey(const Key('slot.13:30')), findsOneWidget);
  });

  testWidgets('limit reached: slots are shown but tapping explains why', (
    tester,
  ) async {
    final slots = FakeSlotRepository()
      ..statuses[nov13] = DayStatus.limitReached
      ..slots[nov13] = [taipeiSlot(nov13, 10)];
    await pump(tester, slots);

    expect(find.text('你已預約此店家當天的時段'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('slot.10:00')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot.10:00')));
    await tester.pump();
    expect(find.text('你已預約此店家當天的時段'), findsNWidgets(2));
  });

  testWidgets('blocked customers only see the message', (tester) async {
    final slots = FakeSlotRepository()..statuses[nov13] = DayStatus.blocked;
    await pump(tester, slots);
    expect(find.text('目前無法預約此店家'), findsOneWidget);
    expect(find.text('2026年11月'), findsNothing);
  });
}
