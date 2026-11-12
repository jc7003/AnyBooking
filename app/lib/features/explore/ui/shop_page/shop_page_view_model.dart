import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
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
  }) = _ShopPageState;
}

/// C03 店家頁：店家資料與上架中的服務。不存在或未公開 → NOT_FOUND。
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
    );
  }
}
