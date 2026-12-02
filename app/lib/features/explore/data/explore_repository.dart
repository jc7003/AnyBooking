import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../../shop/domain/service.dart';
import '../../shop/domain/shop.dart';

part 'explore_repository.g.dart';

/// 客人瀏覽店家（C02 搜尋、C03 店家頁）。
/// 只是讀取：RLS 開放已公開的店家與其上架中的服務（docs/03 §7）。
abstract interface class ExploreRepository {
  /// 依店名搜尋已公開的店家（部分符合、不分大小寫），最多 [limit] 筆
  Future<List<Shop>> searchShops(String query, {int limit = 30});

  /// 已公開的店家；不存在或未公開時為 null
  Future<Shop?> fetchShop(String shopId);

  /// 以分享碼查詢已公開的店家（分享連結 /s/:shareCode，docs/09 §4.3）；不存在或未公開時為 null
  Future<Shop?> fetchShopByShareCode(String shareCode);

  /// 上架中的服務，依店家排序
  Future<List<Service>> fetchActiveServices(String shopId);

  /// 封面的公開網址
  String coverUrl(String path);
}

class SupabaseExploreRepository implements ExploreRepository {
  SupabaseExploreRepository(this._client);

  final SupabaseClient _client;

  static const _shopColumns =
      'id, owner_id, name, description, address, phone, cover_path, '
      'share_code, timezone, is_published';
  static const _serviceColumns =
      'id, shop_id, name, description, duration_minutes, price, '
      'is_active, sort_order';

  @override
  Future<List<Shop>> searchShops(String query, {int limit = 30}) =>
      _guard(() async {
        final rows = await _client
            .from('shops')
            .select(_shopColumns)
            .eq('is_published', true)
            .ilike('name', '%${escapeLikePattern(query.trim())}%')
            .order('name')
            .limit(limit);
        return rows.map(Shop.fromJson).toList();
      });

  @override
  Future<Shop?> fetchShop(String shopId) => _guard(() async {
    final row = await _client
        .from('shops')
        .select(_shopColumns)
        .eq('id', shopId)
        // 店家本人也讀得到自己未公開的店，這裡只要公開的
        .eq('is_published', true)
        .maybeSingle();
    return row == null ? null : Shop.fromJson(row);
  });

  @override
  Future<Shop?> fetchShopByShareCode(String shareCode) => _guard(() async {
    final row = await _client
        .from('shops')
        .select(_shopColumns)
        .eq('share_code', shareCode)
        // 店家本人也讀得到自己未公開的店，這裡只要公開的
        .eq('is_published', true)
        .maybeSingle();
    return row == null ? null : Shop.fromJson(row);
  });

  @override
  Future<List<Service>> fetchActiveServices(String shopId) => _guard(() async {
    final rows = await _client
        .from('services')
        .select(_serviceColumns)
        .eq('shop_id', shopId)
        .eq('is_active', true)
        .order('sort_order')
        .order('created_at');
    return rows.map(Service.fromJson).toList();
  });

  @override
  String coverUrl(String path) =>
      _client.storage.from('shop-covers').getPublicUrl(path);

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

/// LIKE 的特殊字元（`%`、`_`、`\`）視為一般文字
String escapeLikePattern(String text) =>
    text.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}');

@Riverpod(keepAlive: true)
ExploreRepository exploreRepository(Ref ref) =>
    SupabaseExploreRepository(ref.watch(supabaseClientProvider));
