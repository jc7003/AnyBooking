import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/service.dart';

part 'service_repository.g.dart';

/// 店家的服務項目。RLS：擁有者可新增／修改／刪除自己店家的服務（docs/03 §7）。
abstract interface class ServiceRepository {
  /// 全部服務（含下架），依排序
  Future<List<Service>> fetchAll(String shopId);

  /// [draft] 必須已通過驗證（[ServiceDraft.isValid]）
  Future<Service> create(
    String shopId,
    ServiceDraft draft, {
    required int sortOrder,
  });

  Future<Service> update(ServiceDraft draft);

  /// 已成立的預約不受影響（bookings.service_id 會設為 null，預約保留快照）
  Future<void> delete(String serviceId);

  /// 依 [serviceIds] 的順序重新編排 sort_order（1, 2, 3 …）
  Future<void> reorder(List<String> serviceIds);
}

class SupabaseServiceRepository implements ServiceRepository {
  SupabaseServiceRepository(this._client);

  final SupabaseClient _client;

  static const _columns =
      'id, shop_id, name, description, duration_minutes, price, '
      'is_active, sort_order';

  static Map<String, dynamic> _fields(ServiceDraft draft) => {
    'name': draft.name.trim(),
    'description': draft.trimmedDescription,
    'duration_minutes': draft.durationMinutes,
    'price': draft.price,
    'is_active': draft.isActive,
  };

  @override
  Future<List<Service>> fetchAll(String shopId) => _guard(() async {
    final rows = await _client
        .from('services')
        .select(_columns)
        .eq('shop_id', shopId)
        .order('sort_order')
        .order('created_at');
    return rows.map(Service.fromJson).toList();
  });

  @override
  Future<Service> create(
    String shopId,
    ServiceDraft draft, {
    required int sortOrder,
  }) => _guard(() async {
    final row = await _client
        .from('services')
        .insert({..._fields(draft), 'shop_id': shopId, 'sort_order': sortOrder})
        .select(_columns)
        .single();
    return Service.fromJson(row);
  });

  @override
  Future<Service> update(ServiceDraft draft) => _guard(() async {
    final row = await _client
        .from('services')
        .update(_fields(draft))
        .eq('id', draft.id!)
        .select(_columns)
        .single();
    return Service.fromJson(row);
  });

  @override
  Future<void> delete(String serviceId) => _guard(() async {
    await _client.from('services').delete().eq('id', serviceId);
  });

  @override
  Future<void> reorder(List<String> serviceIds) => _guard(() async {
    // 一筆一筆更新；中途失敗時畫面會重新讀取，順序最多只是部分更新
    await Future.wait([
      for (var i = 0; i < serviceIds.length; i++)
        _client
            .from('services')
            .update({'sort_order': i + 1})
            .eq('id', serviceIds[i]),
    ]);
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
ServiceRepository serviceRepository(Ref ref) =>
    SupabaseServiceRepository(ref.watch(supabaseClientProvider));
