import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../data/explore_repository.dart';

part 'share_link_view_model.g.dart';

/// 分享碼：8 碼小寫英數（docs/03 shops.share_code）
final _shareCodePattern = RegExp(r'^[a-z0-9]{8}$');

/// 分享連結 /s/:shareCode（docs/09 §4.3）：以分享碼找出已公開的店家，回傳店家 id。
/// 格式不符、不存在或未公開 → NOT_FOUND。
@riverpod
class ShareLinkViewModel extends _$ShareLinkViewModel {
  @override
  Future<String> build(String shareCode) async {
    if (!_shareCodePattern.hasMatch(shareCode)) {
      throw const AppException(AppErrorCode.notFound);
    }
    final shop = await ref
        .read(exploreRepositoryProvider)
        .fetchShopByShareCode(shareCode);
    if (shop == null) throw const AppException(AppErrorCode.notFound);
    return shop.id;
  }
}
