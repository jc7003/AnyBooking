import 'dart:typed_data';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_error_code.dart';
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

  /// M05 店家資料
  Future<Shop> updateProfile(
    String shopId, {
    required String name,
    String? description,
    String? address,
    String? phone,
  });

  /// 上傳封面照到 `shop-covers/<shopId>/<時間戳>.<副檔名>`，更新 cover_path 後刪除舊檔
  Future<Shop> uploadCover(
    Shop shop, {
    required Uint8List bytes,
    required String fileExtension,
  });

  /// 封面的公開網址（bucket 為公開，docs/03 §7.2）
  String coverUrl(String path);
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

  @override
  Future<Shop> updateProfile(
    String shopId, {
    required String name,
    String? description,
    String? address,
    String? phone,
  }) => _guard(() async {
    final row = await _client
        .from('shops')
        .update({
          'name': name,
          'description': description,
          'address': address,
          'phone': phone,
        })
        .eq('id', shopId)
        .select(_columns)
        .single();
    return Shop.fromJson(row);
  });

  static const _coverBucket = 'shop-covers';

  static const _contentTypes = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };

  @override
  Future<Shop> uploadCover(
    Shop shop, {
    required Uint8List bytes,
    required String fileExtension,
  }) => _guard(() async {
    final ext = fileExtension.toLowerCase();
    final contentType = _contentTypes[ext];
    // bucket 也會擋，先在 App 端檢查可以給出明確的錯誤
    if (contentType == null) {
      throw const AppException(AppErrorCode.invalidInput);
    }
    // 每次用新檔名，避免手機快取到舊圖
    final path = '${shop.id}/${DateTime.now().millisecondsSinceEpoch}.$ext';
    final storage = _client.storage.from(_coverBucket);
    await storage.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType),
    );

    final row = await _client
        .from('shops')
        .update({'cover_path': path})
        .eq('id', shop.id)
        .select(_columns)
        .single();

    // 舊檔刪除失敗不影響結果（只是多佔一點空間）
    final oldPath = shop.coverPath;
    if (oldPath != null && oldPath != path) {
      try {
        await storage.remove([oldPath]);
      } catch (_) {}
    }
    return Shop.fromJson(row);
  });

  @override
  String coverUrl(String path) =>
      _client.storage.from(_coverBucket).getPublicUrl(path);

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

/// ViewModel 進入店家設定畫面時使用：直接查詢自己的店家（不依賴快取）。
/// 未登入 → NOT_AUTHENTICATED；沒有店家 → NOT_FOUND。
Future<Shop> fetchMyShopOrThrow(Ref ref) async {
  final userId = ref.read(authRepositoryProvider).currentUser?.id;
  if (userId == null) throw const AppException(AppErrorCode.notAuthenticated);
  final shop = await ref.read(shopRepositoryProvider).fetchMine(userId);
  if (shop == null) throw const AppException(AppErrorCode.notFound);
  return shop;
}
