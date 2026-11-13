import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../booking/data/booking_repository.dart';
import '../../data/chat_repository.dart';
import '../../domain/chat_message.dart';
import '../../domain/conversation.dart';
import '../conversations/conversations_view_model.dart';

part 'chat_room_view_model.freezed.dart';
part 'chat_room_view_model.g.dart';

/// 一次載入的訊息數
const chatPageSize = 50;

@freezed
abstract class ChatRoomState with _$ChatRoomState {
  const factory ChatRoomState({
    required Conversation conversation,

    /// 自己是這個對話的店家（否則是客人）
    required bool asMerchant,
    required String myUserId,

    /// 對方名稱；null＝查不到（畫面顯示「客人」或「店家」）
    String? title,

    /// 舊到新
    @Default(<ChatMessage>[]) List<ChatMessage> messages,
    @Default(false) bool hasMore,
    @Default(false) bool isLoadingMore,
    @Default(false) bool isSending,
    AppErrorCode? error,
  }) = _ChatRoomState;
}

/// 這個對話有新訊息時遞增（Realtime）
@riverpod
Stream<int> chatMessageChanges(Ref ref, String conversationId) {
  var count = 0;
  return ref
      .read(chatRepositoryProvider)
      .watchMessages(conversationId)
      .map((_) => ++count);
}

/// S06 聊天室（docs/08 §1、docs/09 §3.6）
@riverpod
class ChatRoomViewModel extends _$ChatRoomViewModel {
  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  @override
  Future<ChatRoomState> build(String conversationId) async {
    ref.listen(chatMessageChangesProvider(conversationId), (_, next) {
      if (next.hasValue) unawaited(refresh());
    });

    final userId = ref.read(authRepositoryProvider).currentUser?.id;
    if (userId == null) throw const AppException(AppErrorCode.notAuthenticated);
    final conversation = await _repository.fetchConversation(conversationId);
    if (conversation == null) throw const AppException(AppErrorCode.notFound);

    final asMerchant = conversation.customerId != userId;
    final String? title;
    if (asMerchant) {
      final names = await ref
          .read(bookingRepositoryProvider)
          .fetchCustomerNames([conversation.customerId]);
      final name = names[conversation.customerId];
      title = name == null || name.isEmpty ? null : name;
    } else {
      title = conversation.shop?.name;
    }

    final messages = await _repository.fetchMessages(
      conversationId,
      limit: chatPageSize,
    );
    unawaited(_markRead());
    return ChatRoomState(
      conversation: conversation,
      asMerchant: asMerchant,
      myUserId: userId,
      title: title,
      messages: messages,
      hasMore: messages.length >= chatPageSize,
    );
  }

  /// 取得較新的訊息（Realtime、回到前景）並標為已讀
  Future<void> refresh() async {
    final current = state.value;
    if (current == null) return;
    try {
      final newer = await _repository.fetchMessages(
        conversationId,
        afterId: current.messages.lastOrNull?.id,
        limit: chatPageSize,
      );
      _merge(newer);
      if (newer.isNotEmpty) await _markRead();
    } on AppException catch (e) {
      debugPrint('chat refresh failed: $e');
    }
  }

  /// 捲到最上方時載入更早的訊息
  Future<void> loadOlder() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;
    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      final older = await _repository.fetchMessages(
        conversationId,
        beforeId: current.messages.firstOrNull?.id,
        limit: chatPageSize,
      );
      final latest = state.value ?? current;
      if (!ref.mounted) return;
      state = AsyncData(
        latest.copyWith(
          messages: [...older, ...latest.messages],
          hasMore: older.length >= chatPageSize,
          isLoadingMore: false,
        ),
      );
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = AsyncData(
        (state.value ?? current).copyWith(isLoadingMore: false, error: e.code),
      );
    }
  }

  /// 傳送訊息。成功回傳 true（畫面清空輸入框）；失敗保留輸入並顯示錯誤
  Future<bool> send(String body) async {
    final current = state.value;
    final text = body.trim();
    if (current == null || current.isSending || text.isEmpty) return false;
    state = AsyncData(current.copyWith(isSending: true, error: null));
    try {
      final message = await _repository.send(conversationId, text);
      if (!ref.mounted) return true;
      _merge([message]);
      state = AsyncData(state.value!.copyWith(isSending: false));
      ref.invalidate(conversationsViewModelProvider);
      return true;
    } on AppException catch (e) {
      if (ref.mounted) {
        state = AsyncData(
          (state.value ?? current).copyWith(isSending: false, error: e.code),
        );
      }
      return false;
    }
  }

  /// 加入新訊息（以 id 去重，依 id 排序）
  void _merge(List<ChatMessage> incoming) {
    final current = state.value;
    if (current == null || incoming.isEmpty || !ref.mounted) return;
    final known = {for (final m in current.messages) m.id};
    final added = incoming.where((m) => !known.contains(m.id)).toList();
    if (added.isEmpty) return;
    state = AsyncData(
      current.copyWith(
        messages: [...current.messages, ...added]
          ..sort((a, b) => a.id.compareTo(b.id)),
      ),
    );
  }

  Future<void> _markRead() async {
    try {
      await _repository.markRead(conversationId);
      if (ref.mounted) ref.invalidate(conversationsViewModelProvider);
    } on AppException catch (e) {
      debugPrint('mark conversation read failed: $e');
    }
  }
}
