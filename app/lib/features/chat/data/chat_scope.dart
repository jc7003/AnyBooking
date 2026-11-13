import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../auth/data/auth_repository.dart';
import '../../mode/data/app_mode_repository.dart';
import '../../shop/data/shop_repository.dart';
import 'chat_repository.dart';

part 'chat_scope.g.dart';

/// 「對話」分頁依目前模式顯示的範圍（docs/09 §3.6）
class ChatScope {
  const ChatScope({required this.userId, this.shopId});

  final String userId;

  /// 店家模式時為自己的店
  final String? shopId;

  bool get asMerchant => shopId != null;

  @override
  bool operator ==(Object other) =>
      other is ChatScope && other.userId == userId && other.shopId == shopId;

  @override
  int get hashCode => Object.hash(userId, shopId);
}

/// 目前的對話範圍；未登入為 null
@riverpod
Future<ChatScope?> chatScope(Ref ref) async {
  final user = await ref.watch(authUserProvider.future);
  if (user == null) return null;
  final mode = await ref.watch(currentAppModeProvider.future);
  if (mode == AppMode.merchant) {
    final shop = await ref.watch(myShopProvider.future);
    if (shop != null) return ChatScope(userId: user.id, shopId: shop.id);
  }
  return ChatScope(userId: user.id);
}

/// 目前範圍內的對話有變化時遞增（畫面用 ref.listen 收到後重新查詢）
@riverpod
Stream<int> conversationChanges(Ref ref) async* {
  final scope = await ref.watch(chatScopeProvider.future);
  if (scope == null) return;
  var count = 0;
  final changes = ref
      .read(chatRepositoryProvider)
      .watchConversations(customerId: scope.userId, shopId: scope.shopId);
  await for (final _ in changes) {
    if (!ref.mounted) return;
    yield ++count;
  }
}
