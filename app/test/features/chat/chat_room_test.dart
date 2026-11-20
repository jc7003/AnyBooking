import 'package:anybooking/app/app.dart';
import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/chat/data/chat_repository.dart';
import 'package:anybooking/features/chat/data/safety_repository.dart';
import 'package:anybooking/features/chat/ui/chat_room/chat_room_view.dart';
import 'package:anybooking/features/chat/ui/chat_room/chat_room_view_model.dart';
import 'package:anybooking/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_chat_repository.dart';
import '../../helpers/fake_safety_repository.dart';

void main() {
  late FakeChatRepository chats;
  late FakeSafetyRepository safety;

  /// c1：shop-1（u1 的店）與客人 u2
  setUp(() {
    safety = FakeSafetyRepository();
    chats = FakeChatRepository(
      conversations: [
        testConversation('c1', lastMessageAt: DateTime.utc(2026, 11, 12, 1)),
      ],
      messages: [
        testMessage(
          1,
          body: '已送出 11/13（五）10:00 剪髮的預約',
          senderId: null,
          bookingId: 'b1',
        ),
        testMessage(2, body: '請問可以改時間嗎？'),
      ],
    );
  });

  List<Override> overrides({String me = 'u1'}) => [
    authRepositoryProvider.overrideWithValue(
      FakeAuthRepository(signedInAs: AuthUser(id: me)),
    ),
    bookingRepositoryProvider.overrideWithValue(
      FakeBookingRepository()..names = {'u2': '王小明'},
    ),
    chatRepositoryProvider.overrideWithValue(chats..me = me),
    safetyRepositoryProvider.overrideWithValue(safety),
  ];

  group('ChatRoomViewModel', () {
    late ProviderContainer container;

    ProviderContainer start({String me = 'u1'}) {
      container = ProviderContainer(
        overrides: overrides(me: me),
        retry: (_, _) => null,
      );
      container.listen(chatRoomViewModelProvider('c1'), (_, _) {});
      return container;
    }

    tearDown(() => container.dispose());

    Future<ChatRoomState> state() =>
        container.read(chatRoomViewModelProvider('c1').future);
    ChatRoomViewModel vm() =>
        container.read(chatRoomViewModelProvider('c1').notifier);

    test('the shop owner sees the customer name and is marked read', () async {
      start();
      final s = await state();
      expect(s.asMerchant, isTrue);
      expect(s.title, '王小明');
      expect(s.messages.map((m) => m.id), [1, 2]);
      expect(s.hasMore, isFalse);
      await pumpEventQueue();
      expect(chats.calls, contains('markRead:c1'));
    });

    test('the customer sees the shop name', () async {
      start(me: 'u2');
      final s = await state();
      expect(s.asMerchant, isFalse);
      expect(s.title, '小明理髮');
    });

    test('unknown conversation → NOT_FOUND', () async {
      chats.conversations = [];
      start();
      await expectLater(
        state(),
        throwsA(
          isA<AppException>().having(
            (e) => e.code,
            'code',
            AppErrorCode.notFound,
          ),
        ),
      );
    });

    test('sending appends the message once', () async {
      start();
      await state();
      expect(await vm().send('  可以喔！ '), isTrue);
      final s = await state();
      expect(s.messages.last.body, '可以喔！');
      expect(s.messages.last.senderId, 'u1');
      expect(s.isSending, isFalse);
      // Realtime 也會通知同一則訊息：不重複
      await vm().refresh();
      expect(
        (await state()).messages.where((m) => m.body == '可以喔！'),
        hasLength(1),
      );
    });

    test('blank messages are not sent', () async {
      start();
      await state();
      expect(await vm().send('   '), isFalse);
      expect(chats.calls.where((c) => c.startsWith('send')), isEmpty);
    });

    test('a blocked customer keeps the text and sees BLOCKED', () async {
      start(me: 'u2');
      await state();
      chats.nextError = const AppException(AppErrorCode.blocked);
      expect(await vm().send('為什麼？'), isFalse);
      final s = await state();
      expect(s.error, AppErrorCode.blocked);
      expect(s.isSending, isFalse);
    });

    test('new messages arrive through realtime and are marked read', () async {
      start();
      await state();
      chats.calls.clear();
      chats.receive('c1', '好的，謝謝');
      await pumpEventQueue();
      expect((await state()).messages.last.body, '好的，謝謝');
      expect(chats.calls, contains('fetchMessages:-:2'));
      expect(chats.calls, contains('markRead:c1'));
    });

    test('the owner can block and unblock the customer', () async {
      start();
      expect((await state()).isBlocked, isFalse);
      expect(await vm().setBlocked(true), isTrue);
      expect(safety.blocked.keys, ['u2']);
      expect((await state()).isBlocked, isTrue);
      expect(await vm().setBlocked(false), isTrue);
      expect(safety.blocked, isEmpty);
    });

    test('block status is loaded for the owner', () async {
      safety.blocked = {'u2': DateTime.utc(2026)};
      start();
      expect((await state()).isBlocked, isTrue);
    });

    test('reports target the other side or a message', () async {
      start();
      await state();
      expect(await vm().reportCounterpart('騷擾或不當言論'), isTrue);
      expect(await vm().reportMessage(2, '其他：說明'), isTrue);
      expect(safety.reports, ['u1 user u2 騷擾或不當言論', 'u1 message 2 其他：說明']);
    });

    test('a customer reports the shop', () async {
      start(me: 'u2');
      await state();
      expect(await vm().setBlocked(true), isFalse);
      await vm().reportCounterpart('詐騙或垃圾訊息');
      expect(safety.reports, ['u2 shop shop-1 詐騙或垃圾訊息']);
    });

    test('hide removes the conversation from my list', () async {
      start();
      await state();
      expect(await vm().hide(), isTrue);
      expect(chats.calls, contains('hide:c1'));
      expect(chats.conversations.single.merchantHiddenAt, isNotNull);
    });

    test('hide failure shows the error', () async {
      start();
      await state();
      chats.nextError = const AppException(AppErrorCode.network);
      expect(await vm().hide(), isFalse);
      expect((await state()).error, AppErrorCode.network);
    });

    test('older messages are loaded page by page', () async {
      chats.messages = [
        for (var i = 1; i <= chatPageSize + 5; i++) testMessage(i, body: '#$i'),
      ];
      start();
      var s = await state();
      expect(s.messages, hasLength(chatPageSize));
      expect(s.messages.first.id, 6);
      expect(s.hasMore, isTrue);

      await vm().loadOlder();
      s = await state();
      expect(s.messages.map((m) => m.id).take(6), [1, 2, 3, 4, 5, 6]);
      expect(s.messages, hasLength(chatPageSize + 5));
      expect(s.hasMore, isFalse);
    });
  });

  group('S06 view', () {
    Future<void> pump(WidgetTester tester, {String me = 'u1'}) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides(me: me),
          child: const MaterialApp(
            locale: appLocale,
            supportedLocales: [appLocale],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: ChatRoomView(conversationId: 'c1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows system card, bubbles and sends a message', (
      tester,
    ) async {
      await pump(tester);
      expect(find.widgetWithText(AppBar, '王小明'), findsOneWidget);
      expect(find.byKey(const Key('chat.system.1')), findsOneWidget);
      expect(find.text('查看預約'), findsOneWidget);
      expect(find.text('請問可以改時間嗎？'), findsOneWidget);

      final send = find.byKey(const Key('chat.send'));
      expect(tester.widget<IconButton>(send).onPressed, isNull);
      await tester.enterText(find.byKey(const Key('chat.input')), '可以喔！');
      await tester.pump();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.text('可以喔！'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('chat.input')))
            .controller!
            .text,
        isEmpty,
      );
    });

    testWidgets('conversation closed by a deleted account disables input', (
      tester,
    ) async {
      chats.conversations = [
        testConversation('c1', partyDeletedAt: DateTime.utc(2026, 11, 20, 4)),
      ];
      await pump(tester);
      expect(find.byKey(const Key('chat.partyDeletedBanner')), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(const Key('chat.input'))).enabled,
        isFalse,
      );
      expect(find.text('無法傳送訊息'), findsOneWidget);
      expect(
        tester.widget<IconButton>(find.byKey(const Key('chat.send'))).onPressed,
        isNull,
      );
      // 過去的訊息仍保留
      expect(find.text('請問可以改時間嗎？'), findsOneWidget);
    });

    testWidgets('closes live when the other party deletes the account', (
      tester,
    ) async {
      await pump(tester);
      expect(find.byKey(const Key('chat.partyDeletedBanner')), findsNothing);

      chats.closeByDeletedParty('c1');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat.partyDeletedBanner')), findsOneWidget);
      expect(find.text('對方已刪除帳號，無法再傳送訊息'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(const Key('chat.input'))).enabled,
        isFalse,
      );
    });

    testWidgets('remove from the menu warns when the account was deleted', (
      tester,
    ) async {
      chats.conversations = [
        testConversation('c1', partyDeletedAt: DateTime.utc(2026, 11, 20, 4)),
      ];
      await pump(tester);
      await tester.tap(find.byKey(const Key('chat.menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat.menu.hide')));
      await tester.pumpAndSettle();
      expect(find.text('對方已刪除帳號，移除後對話紀錄會永久刪除，無法復原。'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(chats.calls, isNot(contains('hide:c1')));
    });

    testWidgets('owner blocks from the menu after confirming', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('chat.menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat.menu.block')));
      await tester.pumpAndSettle();
      expect(find.textContaining('既有的預約不會自動取消'), findsOneWidget);
      await tester.tap(find.byKey(const Key('block.confirm')));
      await tester.pumpAndSettle();
      expect(safety.blocked.keys, ['u2']);
      expect(find.byKey(const Key('chat.blockedBanner')), findsOneWidget);
    });

    testWidgets('long press reports a message', (tester) async {
      await pump(tester);
      await tester.longPress(find.text('請問可以改時間嗎？'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat.reportMessage')));
      await tester.pumpAndSettle();
      final submit = find.byKey(const Key('report.submit'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.tap(find.byKey(const Key('report.reason.0')));
      await tester.enterText(find.byKey(const Key('report.detail')), ' 一直騷擾 ');
      await tester.pump();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(safety.reports, ['u1 message 2 騷擾或不當言論：一直騷擾']);
      expect(find.text('已收到檢舉，我們會盡快處理'), findsOneWidget);
    });

    testWidgets('blocked customer keeps the draft and sees the reason', (
      tester,
    ) async {
      await pump(tester, me: 'u2');
      expect(find.widgetWithText(AppBar, '小明理髮'), findsOneWidget);
      chats.nextError = const AppException(AppErrorCode.blocked);
      await tester.enterText(find.byKey(const Key('chat.input')), '為什麼？');
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat.send')));
      await tester.pumpAndSettle();
      expect(find.text('目前無法傳送訊息給此店家'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('chat.input')))
            .controller!
            .text,
        '為什麼？',
      );
    });
  });
}
