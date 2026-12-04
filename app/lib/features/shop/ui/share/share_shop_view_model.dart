import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/launch/external_links.dart';
import '../../../../core/launch/share_gateway.dart';
import '../../data/shop_repository.dart';
import '../../domain/shop.dart';

part 'share_shop_view_model.freezed.dart';
part 'share_shop_view_model.g.dart';

@freezed
abstract class ShareShopState with _$ShareShopState {
  const factory ShareShopState({required Shop shop, required String link}) =
      _ShareShopState;
}

/// M11 分享店家（/merchant/share，docs/09 §3.14）
@riverpod
class ShareShopViewModel extends _$ShareShopViewModel {
  @override
  Future<ShareShopState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    return ShareShopState(
      shop: shop,
      link: WebsiteLinks.shareLink(shop.shareCode),
    );
  }

  ShareGateway get _gateway => ref.read(shareGatewayProvider);

  /// [message]：分享選單的文字（含店名與連結，由畫面組成中文）
  Future<void> shareLink(String message) => _gateway.shareText(message);

  Future<void> shareImage(Uint8List png) =>
      _gateway.shareImage(png, fileName: '${_fileName()}.png');

  /// 成功回傳 true
  Future<bool> saveImage(Uint8List png) =>
      _gateway.saveImage(png, name: _fileName());

  /// 檔名用分享碼，不用店名（避免特殊字元）
  String _fileName() => 'anybooking-${state.value?.shop.shareCode ?? 'shop'}';
}
