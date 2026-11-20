import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../booking/data/booking_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/safety_repository.dart';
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

    /// 店家：這位客人已被自己封鎖
    @Default(false) bool isBlocked,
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

    var blocked = false;
    if (asMerchant) {
      try {
        blocked = await ref
            .read(safetyRepositoryProvider)
            .isBlocked(
              shopId: conversation.shopId,
              customerId: conversation.customerId,
            );
      } on AppException catch (e) {
        debugPrint('block status failed: $e');
      }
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
      isBlocked: blocked,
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
      // 系統訊息可能代表對話狀態改變（例如對方刪除帳號）：重新讀取對話
      if (newer.any((m) => m.isSystem)) await _reloadConversation();
      if (newer.isNotEmpty) await _markRead();
    } on AppException catch (e) {
      debugPrint('chat refresh failed: $e');
    }
  }

  Future<void> _reloadConversation() async {
    final conversation = await _repository.fetchConversation(conversationId);
    final current = state.value;
    if (!ref.mounted || conversation == null || current == null) return;
    state = AsyncData(current.copyWith(conversation: conversation));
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

  /// 店家：封鎖／解除封鎖這位客人（docs/08 §1.6）。成功回傳 true
  Future<bool> setBlocked(bool blocked) async {
    final current = state.value;
    if (current == null || !current.asMerchant) return false;
    final safety = ref.read(safetyRepositoryProvider);
    final c = current.conversation;
    try {
      if (blocked) {
        await safety.block(shopId: c.shopId, customerId: c.customerId);
      } else {
        await safety.unblock(shopId: c.shopId, customerId: c.customerId);
      }
      if (ref.mounted) {
        state = AsyncData(
          (state.value ?? current).copyWith(isBlocked: blocked, error: null),
        );
      }
      return true;
    } on AppException catch (e) {
      _showError(current, e.code);
      return false;
    }
  }

  /// 移除對話（docs/08 §1.8）。成功回傳 true，畫面接著回到對話列表
  Future<bool> hide() async {
    final current = state.value;
    if (current == null) return false;
    try {
      await _repository.hide(conversationId);
      // Realtime 也會通知，這裡直接讓列表重新查詢，回到列表時就看不到這個對話
      ref.invalidate(conversationsViewModelProvider);
      return true;
    } on AppException catch (e) {
      _showError(current, e.code);
      return false;
    }
  }

  /// 檢舉對方（客人 → 店家；店家 → 客人）。成功回傳 true
  Future<bool> reportCounterpart(String reason) {
    final current = state.value;
    if (current == null) return Future.value(false);
    final c = current.conversation;
    return current.asMerchant
        ? _report(ReportTarget.user, c.customerId, reason)
        : _report(ReportTarget.shop, c.shopId, reason);
  }

  /// 檢舉單則訊息
  Future<bool> reportMessage(int messageId, String reason) =>
      _report(ReportTarget.message, '$messageId', reason);

  Future<bool> _report(ReportTarget target, String id, String reason) async {
    final current = state.value;
    if (current == null) return false;
    try {
      await ref
          .read(safetyRepositoryProvider)
          .report(
            reporterId: current.myUserId,
            target: target,
            targetId: id,
            reason: reason,
          );
      return true;
    } on AppException catch (e) {
      _showError(current, e.code);
      return false;
    }
  }

  void _showError(ChatRoomState fallback, AppErrorCode code) {
    if (!ref.mounted) return;
    state = AsyncData((state.value ?? fallback).copyWith(error: code));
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
