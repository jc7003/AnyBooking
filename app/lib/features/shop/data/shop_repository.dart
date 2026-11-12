import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/shop.dart';

part 'shop_repository.g.dart';

/// 自己的店家。RLS：擁有者可讀寫自己的店（含未公開），見 docs/03 §7。
abstract interface class ShopRepository {
  /// 自己的店家；還沒建立時為 null
  Future<Shop?> fetchMine(String ownerId);

  /// 建立店家（未公開）。預設規則與 share_code 由資料庫 trigger 產生。
  Future<Shop> create(String ownerId, {required String name});

  /// 公開前的檢查項目
  Future<ShopSetupProgress> fetchSetupProgress(String shopId);

  Future<Shop> setPublished(String shopId, {required bool published});
}

class SupabaseShopRepository implements ShopRepository {
  SupabaseShopRepository(this._client);

  final SupabaseClient _client;

  static const _columns =
      'id, owner_id, name, description, address, phone, cover_path, '
      'share_code, timezone, is_published';

  @override
  Future<Shop?> fetchMine(String ownerId) => _guard(() async {
    final row = await _client
        .from('shops')
        .select(_columns)
        .eq('owner_id', ownerId)
        .maybeSingle();
    return row == null ? null : Shop.fromJson(row);
  });

  @override
  Future<Shop> create(String ownerId, {required String name}) =>
      _guard(() async {
        final row = await _client
            .from('shops')
            .insert({'owner_id': ownerId, 'name': name})
            .select(_columns)
            .single();
        return Shop.fromJson(row);
      });

  @override
  Future<ShopSetupProgress> fetchSetupProgress(String shopId) =>
      _guard(() async {
        // count 只回傳數量，不下載資料列
        final services = await _client
            .from('services')
            .select('id')
            .eq('shop_id', shopId)
            .eq('is_active', true)
            .count(CountOption.exact);
        final hours = await _client
            .from('business_hours')
            .select('id')
            .eq('shop_id', shopId)
            .count(CountOption.exact);
        return ShopSetupProgress(
          activeServiceCount: services.count,
          businessHourCount: hours.count,
        );
      });

  @override
  Future<Shop> setPublished(String shopId, {required bool published}) =>
      _guard(() async {
        final row = await _client
            .from('shops')
            .update({'is_published': published})
            .eq('id', shopId)
            .select(_columns)
            .single();
        return Shop.fromJson(row);
      });

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

@Riverpod(keepAlive: true)
ShopRepository shopRepository(Ref ref) =>
    SupabaseShopRepository(ref.watch(supabaseClientProvider));

/// 目前登入者的店家；未登入或沒有店家時為 null。登入者改變時自動重新讀取。
@Riverpod(keepAlive: true)
Future<Shop?> myShop(Ref ref) async {
  final user = await ref.watch(authUserProvider.future);
  if (user == null) return null;
  return ref.read(shopRepositoryProvider).fetchMine(user.id);
}
