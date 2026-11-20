import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/chat_message.dart';
import '../domain/conversation.dart';

part 'chat_repository.g.dart';

/// 對話與訊息（docs/08 §1）。讀取靠 RLS（只看得到自己參與的對話）；
/// 發送、已讀、建立對話一律經由 RPC（docs/06 §5）。
abstract interface class ChatRepository {
  /// 有訊息的對話，依最後訊息新到舊。
  /// [shopId] 有值 → 這家店的對話（店家模式）；否則 → [customerId] 當客人的對話
  Future<List<Conversation>> fetchConversations({
    required String customerId,
    String? shopId,
  });

  Future<Conversation?> fetchConversation(String conversationId);

  /// 店家查詢某位客人的對話（M04 傳訊息）
  Future<Conversation?> findConversation({
    required String shopId,
    required String customerId,
  });

  /// 依舊到新排列。[beforeId]：載入更早的訊息；[afterId]：只取較新的訊息
  Future<List<ChatMessage>> fetchMessages(
    String conversationId, {
    int? beforeId,
    int? afterId,
    int limit = 50,
  });

  Future<ChatMessage> send(String conversationId, String body);

  Future<void> markRead(String conversationId);

  /// 移除對話（docs/08 §1.8）：一般只隱藏自己這一方；對方已刪除帳號時永久刪除
  Future<HideConversationResult> hide(String conversationId);

  /// 客人開啟與店家的對話（曾經預約過才可以，否則 NOT_ALLOWED）
  Future<Conversation> getOrCreate(String shopId);

  /// 這個對話有新訊息（Realtime，只是提示）
  Stream<void> watchMessages(String conversationId);

  /// 自己參與的對話有變化（新訊息、已讀）。參數同 [fetchConversations]
  Stream<void> watchConversations({required String customerId, String? shopId});
}

class SupabaseChatRepository implements ChatRepository {
  SupabaseChatRepository(this._client);

  final SupabaseClient _client;

  static const _conversationColumns =
      'id, shop_id, customer_id, last_message_at, last_message_preview, '
      'customer_last_read_at, merchant_last_read_at, party_deleted_at, '
      'customer_hidden_at, merchant_hidden_at, '
      'shops(id, name, timezone)';
  static const _messageColumns =
      'id, conversation_id, sender_id, kind, body, booking_id, created_at';

  @override
  Future<List<Conversation>> fetchConversations({
    required String customerId,
    String? shopId,
  }) => _guard(() async {
    final base = _client.from('conversations').select(_conversationColumns);
    final filtered = shopId != null
        ? base.eq('shop_id', shopId)
        : base.eq('customer_id', customerId);
    final rows = await filtered
        .not('last_message_at', 'is', null)
        .order('last_message_at', ascending: false);
    return rows.map(Conversation.fromJson).toList();
  });

  @override
  Future<Conversation?> fetchConversation(String conversationId) =>
      _guard(() async {
        final row = await _client
            .from('conversations')
            .select(_conversationColumns)
            .eq('id', conversationId)
            .maybeSingle();
        return row == null ? null : Conversation.fromJson(row);
      });

  @override
  Future<Conversation?> findConversation({
    required String shopId,
    required String customerId,
  }) => _guard(() async {
    final row = await _client
        .from('conversations')
        .select(_conversationColumns)
        .eq('shop_id', shopId)
        .eq('customer_id', customerId)
        .maybeSingle();
    return row == null ? null : Conversation.fromJson(row);
  });

  @override
  Future<List<ChatMessage>> fetchMessages(
    String conversationId, {
    int? beforeId,
    int? afterId,
    int limit = 50,
  }) => _guard(() async {
    var query = _client
        .from('messages')
        .select(_messageColumns)
        .eq('conversation_id', conversationId);
    if (beforeId != null) query = query.lt('id', beforeId);
    if (afterId != null) query = query.gt('id', afterId);
    final rows = await query.order('id', ascending: false).limit(limit);
    return rows.map(ChatMessage.fromJson).toList().reversed.toList();
  });

  @override
  Future<ChatMessage> send(String conversationId, String body) =>
      _guard(() async {
        final row = await _client.rpc<Map<String, dynamic>>(
          'send_message',
          params: {'p_conversation_id': conversationId, 'p_body': body},
        );
        return ChatMessage.fromJson(row);
      });

  @override
  Future<void> markRead(String conversationId) => _guard(
    () => _client.rpc<void>(
      'mark_conversation_read',
      params: {'p_conversation_id': conversationId},
    ),
  );

  @override
  Future<HideConversationResult> hide(String conversationId) =>
      _guard(() async {
        final result = await _client.rpc<String>(
          'hide_conversation',
          params: {'p_conversation_id': conversationId},
        );
        return result == 'deleted'
            ? HideConversationResult.deleted
            : HideConversationResult.hidden;
      });

  @override
  Future<Conversation> getOrCreate(String shopId) => _guard(() async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'get_or_create_conversation',
      params: {'p_shop_id': shopId},
    );
    // RPC 回傳的對話沒有店家資料，再查一次
    return await fetchConversation(row['id'] as String) ??
        Conversation.fromJson(row);
  });

  @override
  Stream<void> watchMessages(String conversationId) =>
      _watch('messages', 'conversation_id', conversationId);

  @override
  Stream<void> watchConversations({
    required String customerId,
    String? shopId,
  }) => shopId != null
      ? _watch('conversations', 'shop_id', shopId)
      : _watch('conversations', 'customer_id', customerId);

  /// 有人收聽時才訂閱 channel，沒人收聽時移除
  Stream<void> _watch(String table, String column, String value) {
    RealtimeChannel? channel;
    late final StreamController<void> controller;
    var subscribedOnce = false;

    controller = StreamController<void>(
      onListen: () {
        channel = _client
            .channel('$table:$column:$value')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: table,
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: column,
                value: value,
              ),
              callback: (_) => controller.add(null),
            )
            .subscribe((status, _) {
              if (status != RealtimeSubscribeStatus.subscribed) return;
              // 斷線後重新連上：中間可能漏掉事件，當作有變化
              if (subscribedOnce) controller.add(null);
              subscribedOnce = true;
            });
      },
      onCancel: () async {
        final current = channel;
        if (current != null) await _client.removeChannel(current);
      },
    );
    return controller.stream;
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

@Riverpod(keepAlive: true)
ChatRepository chatRepository(Ref ref) =>
    SupabaseChatRepository(ref.watch(supabaseClientProvider));
