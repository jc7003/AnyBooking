import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/core/time/clock.dart';
import 'package:anybooking/features/auth/data/auth_repository.dart';
import 'package:anybooking/features/auth/domain/auth_user.dart';
import 'package:anybooking/features/booking/data/booking_repository.dart';
import 'package:anybooking/features/chat/data/chat_repository.dart';
import 'package:anybooking/features/chat/ui/conversations/conversations_view_model.dart';
import 'package:anybooking/features/mode/data/app_mode_repository.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_app_mode_repository.dart';
import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_booking_repository.dart';
import '../../helpers/fake_chat_repository.dart';
import '../../helpers/fake_shop_repository.dart';

final t1 = DateTime.utc(2026, 11, 12, 1);
final t2 = DateTime.utc(2026, 11, 12, 2);

void main() {
  late FakeChatRepository chats;
  late FakeAppModeRepository modes;
  late ProviderContainer container;

  setUp(() {
    // u1 是 shop-1 的老闆，也在 shop-9 當客人
    chats = FakeChatRepository(
      conversations: [
        // 自己店的對話：客人 u2 傳來訊息（未讀）、客人 u3 已讀
        testConversation('s-u2', lastMessageAt: t2, preview: '請問有空位嗎'),
        testConversation(
          's-u3',
          customerId: 'u3',
          lastMessageAt: t1,
          preview: '謝謝',
          merchantReadAt: t1,
        ),
        // 還沒有訊息的對話不列出
        testConversation('s-u4', customerId: 'u4'),
        // 自己當客人的對話
        testConversation(
          'c-9',
          shopId: 'shop-9',
          customerId: 'u1',
          lastMessageAt: t1,
          preview: '店家已確認預約',
        ),
      ],
    );
    modes = FakeAppModeRepository();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInAs: const AuthUser(id: 'u1')),
        ),
        appModeRepositoryProvider.overrideWithValue(modes),
        shopRepositoryProvider.overrideWithValue(
          FakeShopRepository(shop: testShop(published: true)),
        ),
        bookingRepositoryProvider.overrideWithValue(
          FakeBookingRepository()..names = {'u2': '王小明', 'u3': ''},
        ),
        chatRepositoryProvider.overrideWithValue(chats),
        clockProvider.overrideWithValue(() => t2),
      ],
      retry: (_, _) => null,
    );
    container.listen(conversationsViewModelProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  Future<List<ConversationItem>> items() =>
      container.read(conversationsViewModelProvider.future);

  test('customer mode lists conversations as a customer', () async {
    final list = await items();
    expect(list.map((i) => i.conversation.id), ['c-9']);
    expect(list.single.title, '小明理髮');
    expect(list.single.unread, isTrue);
    expect(container.read(unreadConversationCountProvider), 1);
  });

  test('merchant mode lists the shop conversations, newest first', () async {
    modes.stored['u1'] = AppMode.merchant;
    final list = await items();
    expect(list.map((i) => i.conversation.id), ['s-u2', 's-u3']);
    expect(list.map((i) => i.title), ['王小明', null]);
    expect(list.map((i) => i.unread), [true, false]);
    expect(container.read(unreadConversationCountProvider), 1);
  });

  test('a conversation change reloads the list', () async {
    await items();
    chats.receive('c-9', '明天見');
    chats.conversations = [
      for (final c in chats.conversations)
        c.id == 'c-9' ? c.copyWith(lastMessagePreview: '明天見') : c,
    ];
    chats.emitConversations();
    await pumpEventQueue();
    expect((await items()).single.conversation.lastMessagePreview, '明天見');
  });

  group('hide (docs/08 §1.8)', () {
    ConversationsViewModel vm() =>
        container.read(conversationsViewModelProvider.notifier);

    test('hides only my side and marks it read', () async {
      await items();
      expect(await vm().hide('c-9'), isNull);
      expect(chats.calls, contains('hide:c-9'));
      expect(await items(), isEmpty);
      expect(container.read(unreadConversationCountProvider), 0);
      final c = chats.conversations.firstWhere((c) => c.id == 'c-9');
      expect(c.customerHiddenAt, isNotNull);
      expect(c.merchantHiddenAt, isNull);
    });

    test('reappears when a new message arrives after hiding', () async {
      await items();
      await vm().hide('c-9');
      chats.conversations = [
        for (final c in chats.conversations)
          c.id == 'c-9'
              ? c.copyWith(lastMessageAt: t2, lastMessagePreview: '在嗎')
              : c,
      ];
      chats.emitConversations();
      await pumpEventQueue();
      final list = await items();
      expect(list.map((i) => i.conversation.id), ['c-9']);
      expect(list.single.unread, isTrue);
    });

    test('a conversation with a deleted account is removed for good', () async {
      modes.stored['u1'] = AppMode.merchant;
      chats.conversations = [
        for (final c in chats.conversations)
          c.id == 's-u3' ? c.copyWith(partyDeletedAt: t2) : c,
      ];
      await items();
      expect(await vm().hide('s-u3'), isNull);
      expect(chats.conversations.map((c) => c.id), isNot(contains('s-u3')));
      expect((await items()).map((i) => i.conversation.id), ['s-u2']);
    });

    test('a failure keeps the conversation and returns the error', () async {
      await items();
      chats.nextError = const AppException(AppErrorCode.network);
      expect(await vm().hide('c-9'), AppErrorCode.network);
      expect((await items()).map((i) => i.conversation.id), ['c-9']);
    });
  });
}
