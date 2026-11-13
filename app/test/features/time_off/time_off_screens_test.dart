import 'package:anybooking/app/app.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/chat/data/chat_repository.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/features/time_off/data/time_off_repository.dart';
import 'package:anybooking/features/time_off/domain/time_off.dart';
import 'package:anybooking/features/time_off/ui/list/time_off_list_view.dart';
import 'package:anybooking/features/time_off/ui/new/new_time_off_view.dart';
import 'package:anybooking/features/time_off/ui/new/new_time_off_view_model.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_chat_repository.dart';
import '../../helpers/fake_shop_repository.dart';
import '../../helpers/fake_time_off_repository.dart';

/// 台北 11/12（四）09:00
final now = DateTime.utc(2026, 11, 12, 1);

void main() {
  late FakeTimeOffRepository repository;
  late FakeChatRepository chats;

  setUp(() {
    repository = FakeTimeOffRepository();
    chats = FakeChatRepository(
      conversations: [testConversation('c-u2', customerId: 'u2')],
    );
  });

  List<Override> overrides() => [
    authRepositoryProvider.overrideWithValue(
      FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
    ),
    shopRepositoryProvider.overrideWithValue(
      FakeShopRepository(shop: testShop(published: true)),
    ),
    timeOffRepositoryProvider.overrideWithValue(repository),
    chatRepositoryProvider.overrideWithValue(chats),
    clockProvider.overrideWithValue(() => now),
  ];

  group('NewTimeOffViewModel', () {
    late ProviderContainer container;
    setUp(() {
      container = ProviderContainer(
        overrides: overrides(),
        retry: (_, _) => null,
      );
      container.listen(newTimeOffViewModelProvider, (_, _) {});
    });
    tearDown(() => container.dispose());

    NewTimeOffViewModel vm() =>
        container.read(newTimeOffViewModelProvider.notifier);
    Future<NewTimeOffState> state() =>
        container.read(newTimeOffViewModelProvider.future);

    test('defaults to today, all day', () async {
      final s = await state();
      expect(s.draft.allDay, isTrue);
      expect(s.draft.startDate, DateTime(2026, 11, 12));
      expect(s.step, TimeOffStep.form);
    });

    test(
      'moving the start date past the end date moves the end date',
      () async {
        final s = await state();
        vm().updateDraft(s.draft.copyWith(startDate: DateTime(2026, 11, 15)));
        expect((await state()).draft.endDate, DateTime(2026, 11, 15));
      },
    );

    test('today all day previews from now to midnight', () async {
      await state();
      expect(await vm().next(), TimeOffNext.noneAffected);
      expect(
        repository.calls.single,
        'preview:2026-11-12T01:00:00.000Z~2026-11-12T16:00:00.000Z',
      );
    });

    test('an invalid range is not previewed', () async {
      final s = await state();
      vm().updateDraft(
        s.draft.copyWith(allDay: false, startMinutes: 600, endMinutes: 600),
      );
      expect(await vm().next(), TimeOffNext.invalidRange);
      expect(repository.calls, isEmpty);
    });

    test('no affected bookings: create without a message', () async {
      await state();
      await vm().next();
      expect(await vm().create(reason: ' 家中有事 '), isTrue);
      expect(repository.calls.last, 'create:家中有事:-');
    });

    test('affected bookings: review, message required, then done', () async {
      repository.affected = [
        testAffected('b1'),
        testAffected('b2'),
        testAffected('b3', customerId: 'u3', customerName: ''),
      ];
      await state();
      expect(await vm().next(), TimeOffNext.review);
      expect((await state()).step, TimeOffStep.review);

      expect(await vm().create(message: '  '), isFalse);
      expect((await state()).error, AppErrorCode.reasonRequired);

      expect(await vm().create(message: ' 很抱歉 '), isTrue);
      final s = await state();
      expect(repository.calls.last, 'create:-:很抱歉');
      expect(s.step, TimeOffStep.done);
      expect(s.cancelled.map((b) => b.id), ['b1', 'b2', 'b3']);
    });

    test('back to the form from review', () async {
      repository.affected = [testAffected('b1')];
      await state();
      await vm().next();
      vm().backToForm();
      expect((await state()).step, TimeOffStep.form);
    });

    test('conversation with a notified customer', () async {
      await state();
      expect(await vm().conversationWith('u2'), 'c-u2');
      expect(await vm().conversationWith('u9'), isNull);
      expect((await state()).error, AppErrorCode.notFound);
    });
  });

  group('M09', () {
    Future<void> pump(WidgetTester tester, Widget home) async {
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => home),
          GoRoute(
            path: '/merchant/time-off/new',
            builder: (_, _) => const NewTimeOffView(),
          ),
          GoRoute(
            path: '/chats/:id',
            builder: (_, state) => Text('chat ${state.pathParameters['id']}'),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides(),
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

    testWidgets('lists upcoming time off; only future ones can be deleted', (
      tester,
    ) async {
      repository.items = [
        TimeOff(
          id: 'past',
          startsAt: DateTime.utc(2026, 11, 11, 16),
          endsAt: DateTime.utc(2026, 11, 12, 16),
        ),
        TimeOff(
          id: 'future',
          startsAt: DateTime.utc(2026, 11, 13, 4),
          endsAt: DateTime.utc(2026, 11, 13, 7),
          reason: '家中有事',
        ),
        TimeOff(
          id: 'ended',
          startsAt: DateTime.utc(2026, 11, 10, 16),
          endsAt: DateTime.utc(2026, 11, 11, 16),
        ),
      ];
      await pump(tester, const TimeOffListView());
      expect(find.text('11/12（四）'), findsOneWidget);
      expect(find.text('11/13（五）12:00～15:00'), findsOneWidget);
      expect(find.text('家中有事'), findsOneWidget);
      expect(find.byKey(const Key('timeOff.ended')), findsNothing);
      expect(find.byKey(const Key('timeOff.past.delete')), findsNothing);

      await tester.tap(find.byKey(const Key('timeOff.future.delete')));
      await tester.pumpAndSettle();
      expect(find.textContaining('已取消的預約不會恢復'), findsOneWidget);
      await tester.tap(find.byKey(const Key('timeOff.deleteConfirm')));
      await tester.pumpAndSettle();
      expect(repository.calls, ['delete:future']);
      expect(find.byKey(const Key('timeOff.future')), findsNothing);
    });

    testWidgets('M10 with affected bookings ends on the notified list', (
      tester,
    ) async {
      repository.affected = [
        testAffected('b1'),
        testAffected('b2', customerId: 'u3', customerName: ''),
      ];
      await pump(tester, const TimeOffListView());
      await tester.tap(find.byKey(const Key('timeOff.add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('timeOff.next')));
      await tester.pumpAndSettle();

      expect(find.text('以下 2 筆預約將被取消'), findsOneWidget);
      expect(find.byKey(const Key('timeOff.affected.b1')), findsOneWidget);
      expect(find.textContaining('很抱歉，店家當天臨時休息'), findsOneWidget);
      await tester.tap(find.byKey(const Key('timeOff.cancelAndCreate')));
      await tester.pumpAndSettle();

      expect(find.text('已通知 2 位客人'), findsOneWidget);
      expect(find.text('王小明'), findsOneWidget);
      expect(find.text('客人'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('timeOff.done.u2')),
          matching: find.text('傳訊息'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('chat c-u2'), findsOneWidget);
    });

    testWidgets('M10 without affected bookings confirms and returns', (
      tester,
    ) async {
      await pump(tester, const TimeOffListView());
      await tester.tap(find.byKey(const Key('timeOff.add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('timeOff.next')));
      await tester.pumpAndSettle();
      expect(find.text('11/12（四）09:00～24:00 將不開放預約。'), findsOneWidget);
      await tester.tap(find.byKey(const Key('timeOff.confirm')));
      await tester.pumpAndSettle();
      expect(find.text('已新增請假'), findsOneWidget);
      expect(find.byType(TimeOffListView), findsOneWidget);
      expect(find.text('11/12（四）09:00～24:00'), findsOneWidget);
    });
  });
}
