import 'dart:typed_data';

import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/shop/data/shop_repository.dart';
import 'package:anybooking/features/shop/domain/shop.dart';

/// 測試用：在記憶體中保存自己的店家。
class FakeShopRepository implements ShopRepository {
  FakeShopRepository({this.shop});

  Shop? shop;
  ShopSetupProgress progress = const ShopSetupProgress(
    activeServiceCount: 0,
    businessHourCount: 0,
  );

  /// 設定後，下一次操作會丟出這個錯誤
  AppException? nextError;
  final calls = <String>[];

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<Shop?> fetchMine(String ownerId) async {
    calls.add('fetchMine');
    _throwIfNeeded();
    return shop;
  }

  @override
  Future<Shop> create(String ownerId, {required String name}) async {
    calls.add('create:$name');
    _throwIfNeeded();
    final created = Shop(
      id: 'shop-1',
      ownerId: ownerId,
      name: name,
      shareCode: 'abcd1234',
      timezone: 'Asia/Taipei',
      isPublished: false,
    );
    shop = created;
    return created;
  }

  @override
  Future<ShopSetupProgress> fetchSetupProgress(String shopId) async {
    calls.add('progress');
    _throwIfNeeded();
    return progress;
  }

  @override
  Future<Shop> setPublished(String shopId, {required bool published}) async {
    calls.add('publish:$published');
    _throwIfNeeded();
    final updated = shop!.copyWith(isPublished: published);
    shop = updated;
    return updated;
  }

  @override
  Future<Shop> updateProfile(
    String shopId, {
    required String name,
    String? description,
    String? address,
    String? phone,
  }) async {
    calls.add('updateProfile:$name:$description:$address:$phone');
    _throwIfNeeded();
    final updated = shop!.copyWith(
      name: name,
      description: description,
      address: address,
      phone: phone,
    );
    shop = updated;
    return updated;
  }

  @override
  Future<Shop> uploadCover(
    Shop shop, {
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    calls.add('uploadCover:${bytes.length}:$fileExtension');
    _throwIfNeeded();
    final updated = shop.copyWith(coverPath: '${shop.id}/new.$fileExtension');
    this.shop = updated;
    return updated;
  }

  @override
  String coverUrl(String path) => 'https://test/$path';
}

/// 測試用店家
Shop testShop({bool published = false}) => Shop(
  id: 'shop-1',
  ownerId: 'u1',
  name: '小明理髮',
  shareCode: 'abcd1234',
  timezone: 'Asia/Taipei',
  isPublished: published,
);
