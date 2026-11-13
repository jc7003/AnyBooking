import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../chat/data/chat_repository.dart';
import '../../../shop/domain/service.dart';
import '../../../shop/domain/shop.dart';
import '../../data/explore_repository.dart';

part 'shop_page_view_model.freezed.dart';
part 'shop_page_view_model.g.dart';

@freezed
abstract class ShopPageState with _$ShopPageState {
  const factory ShopPageState({
    required Shop shop,
    required List<Service> services,
    String? coverUrl,

    /// 與這家店的對話；沒有預約紀錄（沒有對話）時為 null，不顯示「傳訊息」
    String? conversationId,
  }) = _ShopPageState;
}

/// C03 店家頁：店家資料與上架中的服務。不存在或未公開 → NOT_FOUND。
/// 有預約紀錄時顯示「傳訊息」（docs/09 §2）。
@riverpod
class ShopPageViewModel extends _$ShopPageViewModel {
  @override
  Future<ShopPageState> build(String shopId) async {
    final repository = ref.read(exploreRepositoryProvider);
    final shop = await repository.fetchShop(shopId);
    if (shop == null) throw const AppException(AppErrorCode.notFound);
    final services = await repository.fetchActiveServices(shopId);
    final cover = shop.coverPath;
    return ShopPageState(
      shop: shop,
      services: services,
      coverUrl: cover == null ? null : repository.coverUrl(cover),
      conversationId: await _conversationId(shopId),
    );
  }

  /// 有預約紀錄時 create_booking 已經建立對話；查不到或查詢失敗都不顯示按鈕
  Future<String?> _conversationId(String shopId) async {
    final userId = ref.read(authRepositoryProvider).currentUser?.id;
    if (userId == null) return null;
    try {
      final conversation = await ref
          .read(chatRepositoryProvider)
          .findConversation(shopId: shopId, customerId: userId);
      return conversation?.id;
    } on AppException {
      return null;
    }
  }
}
