import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';

import '../../../booking/data/booking_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/chat_scope.dart';
import '../../domain/conversation.dart';

part 'conversations_view_model.g.dart';

/// 對話列表的一列
class ConversationItem {
  const ConversationItem({
    required this.conversation,
    required this.title,
    required this.unread,
  });

  final Conversation conversation;

  /// 對方名稱；null＝查不到（畫面顯示「客人」或「店家」）
  final String? title;
  final bool unread;
}

/// S05 對話列表（docs/09 §3.6）：依目前模式列出對話，對話有變化時重新查詢
@riverpod
class ConversationsViewModel extends _$ConversationsViewModel {
  @override
  Future<List<ConversationItem>> build() async {
    ref.listen(conversationChangesProvider, (_, next) {
      if (next.hasValue) ref.invalidateSelf();
    });
    final scope = await ref.watch(chatScopeProvider.future);
    if (scope == null) return const [];

    final conversations = [
      for (final c
          in await ref
              .read(chatRepositoryProvider)
              .fetchConversations(
                customerId: scope.userId,
                shopId: scope.shopId,
              ))
        // 自己移除的對話，在有新訊息前不顯示（docs/08 §1.8）
        if (!c.isHiddenFor(asMerchant: scope.asMerchant)) c,
    ];
    final names = scope.asMerchant
        ? await ref
              .read(bookingRepositoryProvider)
              .fetchCustomerNames(conversations.map((c) => c.customerId))
        : const <String, String>{};
    return [
      for (final c in conversations)
        ConversationItem(
          conversation: c,
          title: scope.asMerchant
              ? _nonEmpty(names[c.customerId])
              : c.shop?.name,
          unread: c.isUnreadFor(asMerchant: scope.asMerchant),
        ),
    ];
  }

  /// 移除對話（S05 長按）。成功時先從列表拿掉，再重新查詢；失敗回傳錯誤碼
  Future<AppErrorCode?> hide(String conversationId) async {
    try {
      await ref.read(chatRepositoryProvider).hide(conversationId);
    } on AppException catch (e) {
      return e.code;
    }
    if (!ref.mounted) return null;
    final current = state.value;
    if (current != null) {
      state = AsyncData([
        for (final i in current)
          if (i.conversation.id != conversationId) i,
      ]);
    }
    ref.invalidateSelf();
    return null;
  }

  static String? _nonEmpty(String? s) => s == null || s.isEmpty ? null : s;
}

/// 底部導覽列「對話」的未讀對話數
@riverpod
int unreadConversationCount(Ref ref) =>
    ref
        .watch(conversationsViewModelProvider)
        .value
        ?.where((i) => i.unread)
        .length ??
    0;
