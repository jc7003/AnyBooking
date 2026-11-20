import 'dart:async';

import 'package:anybooking/core/error/app_error_code.dart';
import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/chat/data/chat_repository.dart';
import 'package:anybooking/features/chat/domain/chat_message.dart';
import 'package:anybooking/features/chat/domain/conversation.dart';

/// 測試用：在記憶體中保存對話與訊息。[me] 是目前登入者（發送者）
class FakeChatRepository implements ChatRepository {
  FakeChatRepository({
    List<Conversation>? conversations,
    List<ChatMessage>? messages,
    this.me = 'u1',
  }) : conversations = [...?conversations],
       messages = [...?messages];

  List<Conversation> conversations;
  List<ChatMessage> messages;
  String me;
  DateTime now = DateTime.utc(2026, 11, 12, 1);

  /// 曾經預約過的店（getOrCreate 用）
  Set<String> bookedShops = {};
  AppException? nextError;
  final calls = <String>[];

  final _messageChanges = StreamController<String>.broadcast();
  final _conversationChanges = StreamController<void>.broadcast();

  /// 模擬對方刪除帳號：對話關閉並寫入系統訊息（含 Realtime 事件，docs/08 §1.6.1）
  void closeByDeletedParty(String conversationId) {
    conversations = [
      for (final c in conversations)
        c.id == conversationId
            ? c.copyWith(partyDeletedAt: DateTime.utc(2026, 11, 20, 4))
            : c,
    ];
    messages.add(
      testMessage(
        _nextId(),
        conversationId: conversationId,
        body: '對方已刪除帳號，無法再傳送訊息',
        senderId: null,
      ),
    );
    _messageChanges.add(conversationId);
    _conversationChanges.add(null);
  }

  /// 模擬對方傳來訊息（含 Realtime 事件）
  void receive(String conversationId, String body, {String sender = 'other'}) {
    messages.add(
      testMessage(
        _nextId(),
        conversationId: conversationId,
        body: body,
        senderId: sender,
      ),
    );
    _messageChanges.add(conversationId);
    _conversationChanges.add(null);
  }

  void emitConversations() => _conversationChanges.add(null);

  int _nextId() => messages.isEmpty
      ? 1
      : messages.map((m) => m.id).reduce((a, b) => a > b ? a : b) + 1;

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<List<Conversation>> fetchConversations({
    required String customerId,
    String? shopId,
  }) async {
    calls.add('fetchConversations');
    _throwIfNeeded();
    return conversations
        .where(
          (c) =>
              (shopId != null
                  ? c.shopId == shopId
                  : c.customerId == customerId) &&
              c.lastMessageAt != null,
        )
        .toList()
      ..sort((a, b) => b.lastMessageAt!.compareTo(a.lastMessageAt!));
  }

  @override
  Future<Conversation?> fetchConversation(String conversationId) async {
    _throwIfNeeded();
    return conversations.where((c) => c.id == conversationId).firstOrNull;
  }

  @override
  Future<Conversation?> findConversation({
    required String shopId,
    required String customerId,
  }) async {
    _throwIfNeeded();
    return conversations
        .where((c) => c.shopId == shopId && c.customerId == customerId)
        .firstOrNull;
  }

  @override
  Future<List<ChatMessage>> fetchMessages(
    String conversationId, {
    int? beforeId,
    int? afterId,
    int limit = 50,
  }) async {
    calls.add('fetchMessages:${beforeId ?? '-'}:${afterId ?? '-'}');
    _throwIfNeeded();
    final matching =
        messages
            .where(
              (m) =>
                  m.conversationId == conversationId &&
                  (beforeId == null || m.id < beforeId) &&
                  (afterId == null || m.id > afterId),
            )
            .toList()
          ..sort((a, b) => a.id.compareTo(b.id));
    return matching.length <= limit
        ? matching
        : matching.sublist(matching.length - limit);
  }

  @override
  Future<ChatMessage> send(String conversationId, String body) async {
    calls.add('send:$body');
    _throwIfNeeded();
    final message = testMessage(
      _nextId(),
      conversationId: conversationId,
      body: body.trim(),
      senderId: me,
    );
    messages.add(message);
    return message;
  }

  @override
  Future<void> markRead(String conversationId) async {
    calls.add('markRead:$conversationId');
    _throwIfNeeded();
  }

  @override
  Future<HideConversationResult> hide(String conversationId) async {
    calls.add('hide:$conversationId');
    _throwIfNeeded();
    final c = conversations.firstWhere((c) => c.id == conversationId);
    if (c.isPartyDeleted) {
      conversations.remove(c);
      messages.removeWhere((m) => m.conversationId == conversationId);
      return HideConversationResult.deleted;
    }
    final asMerchant = c.customerId != me;
    conversations[conversations.indexOf(c)] = asMerchant
        ? c.copyWith(merchantHiddenAt: now, merchantLastReadAt: now)
        : c.copyWith(customerHiddenAt: now, customerLastReadAt: now);
    return HideConversationResult.hidden;
  }

  @override
  Future<Conversation> getOrCreate(String shopId) async {
    calls.add('getOrCreate:$shopId');
    _throwIfNeeded();
    final existing = conversations
        .where((c) => c.shopId == shopId && c.customerId == me)
        .firstOrNull;
    if (existing != null) return existing;
    if (!bookedShops.contains(shopId)) {
      throw const AppException(AppErrorCode.notAllowed);
    }
    final created = Conversation(
      id: 'conv-$shopId',
      shopId: shopId,
      customerId: me,
    );
    conversations.add(created);
    return created;
  }

  @override
  Stream<void> watchMessages(String conversationId) =>
      _messageChanges.stream.where((id) => id == conversationId);

  @override
  Stream<void> watchConversations({
    required String customerId,
    String? shopId,
  }) => _conversationChanges.stream;
}

/// 測試用對話：店家 shop-1（小明理髮）與客人 u2
Conversation testConversation(
  String id, {
  String shopId = 'shop-1',
  String customerId = 'u2',
  DateTime? lastMessageAt,
  String? preview,
  DateTime? customerReadAt,
  DateTime? merchantReadAt,
  DateTime? partyDeletedAt,
}) => Conversation(
  id: id,
  shopId: shopId,
  customerId: customerId,
  lastMessageAt: lastMessageAt,
  lastMessagePreview: preview,
  customerLastReadAt: customerReadAt,
  merchantLastReadAt: merchantReadAt,
  partyDeletedAt: partyDeletedAt,
  shop: ConversationShop(id: shopId, name: '小明理髮', timezone: 'Asia/Taipei'),
);

ChatMessage testMessage(
  int id, {
  String conversationId = 'c1',
  String body = '你好',
  String? senderId = 'u2',
  String? bookingId,
  DateTime? createdAt,
}) => ChatMessage(
  id: id,
  conversationId: conversationId,
  senderId: senderId,
  kind: senderId == null ? MessageKind.system : MessageKind.text,
  body: body,
  bookingId: bookingId,
  createdAt: createdAt ?? DateTime.utc(2026, 11, 12, 1, id),
);
