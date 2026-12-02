import 'dart:async';

import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/explore/data/explore_repository.dart';
import 'package:anybooking/features/shop/domain/service.dart';
import 'package:anybooking/features/shop/domain/shop.dart';

/// 測試用：已公開的店家與服務。
class FakeExploreRepository implements ExploreRepository {
  FakeExploreRepository({List<Shop>? shops, List<Service>? services})
    : shops = [...?shops],
      services = [...?services];

  List<Shop> shops;
  List<Service> services;
  AppException? nextError;
  final searches = <String>[];

  /// 設定後，搜尋會等到這個 completer 完成才回傳（測試回應順序）
  final pendingSearches = <String, Completer<void>>{};

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<List<Shop>> searchShops(String query, {int limit = 30}) async {
    searches.add(query);
    await pendingSearches[query]?.future;
    _throwIfNeeded();
    return [
      for (final s in shops)
        if (s.isPublished && s.name.toLowerCase().contains(query.toLowerCase()))
          s,
    ];
  }

  @override
  Future<Shop?> fetchShop(String shopId) async {
    _throwIfNeeded();
    for (final s in shops) {
      if (s.id == shopId && s.isPublished) return s;
    }
    return null;
  }

  @override
  Future<Shop?> fetchShopByShareCode(String shareCode) async {
    _throwIfNeeded();
    for (final s in shops) {
      if (s.shareCode == shareCode && s.isPublished) return s;
    }
    return null;
  }

  @override
  Future<List<Service>> fetchActiveServices(String shopId) async {
    _throwIfNeeded();
    return [
      for (final s in services)
        if (s.shopId == shopId && s.isActive) s,
    ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  @override
  String coverUrl(String path) => 'https://cdn.test/$path';
}
