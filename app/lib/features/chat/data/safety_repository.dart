import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';

part 'safety_repository.g.dart';

/// 被封鎖的客人（shop_blocks）
class ShopBlock {
  const ShopBlock({required this.customerId, required this.createdAt});

  final String customerId;
  final DateTime createdAt;
}

/// 檢舉對象（reports.target_type，docs/03 §5）
enum ReportTarget { user, shop, message }

/// 封鎖與檢舉（docs/08 §1.6、docs/09 §3.7）。
/// shop_blocks 由店家擁有者直接寫入；reports 只能寫自己的檢舉（RLS）。
abstract interface class SafetyRepository {
  /// 依封鎖時間新到舊
  Future<List<ShopBlock>> fetchBlocks(String shopId);

  Future<bool> isBlocked({required String shopId, required String customerId});

  Future<void> block({required String shopId, required String customerId});

  Future<void> unblock({required String shopId, required String customerId});

  Future<void> report({
    required String reporterId,
    required ReportTarget target,
    required String targetId,
    required String reason,
  });
}

class SupabaseSafetyRepository implements SafetyRepository {
  SupabaseSafetyRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ShopBlock>> fetchBlocks(String shopId) => _guard(() async {
    final rows = await _client
        .from('shop_blocks')
        .select('customer_id, created_at')
        .eq('shop_id', shopId)
        .order('created_at', ascending: false);
    return [
      for (final r in rows)
        ShopBlock(
          customerId: r['customer_id'] as String,
          createdAt: DateTime.parse(r['created_at'] as String),
        ),
    ];
  });

  @override
  Future<bool> isBlocked({
    required String shopId,
    required String customerId,
  }) => _guard(() async {
    final row = await _client
        .from('shop_blocks')
        .select('customer_id')
        .eq('shop_id', shopId)
        .eq('customer_id', customerId)
        .maybeSingle();
    return row != null;
  });

  @override
  Future<void> block({required String shopId, required String customerId}) =>
      _guard(
        () => _client.from('shop_blocks').upsert({
          'shop_id': shopId,
          'customer_id': customerId,
        }, ignoreDuplicates: true),
      );

  @override
  Future<void> unblock({required String shopId, required String customerId}) =>
      _guard(
        () => _client
            .from('shop_blocks')
            .delete()
            .eq('shop_id', shopId)
            .eq('customer_id', customerId),
      );

  @override
  Future<void> report({
    required String reporterId,
    required ReportTarget target,
    required String targetId,
    required String reason,
  }) => _guard(
    () => _client.from('reports').insert({
      'reporter_id': reporterId,
      'target_type': target.name,
      'target_id': targetId,
      'reason': reason,
    }),
  );

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

@Riverpod(keepAlive: true)
SafetyRepository safetyRepository(Ref ref) =>
    SupabaseSafetyRepository(ref.watch(supabaseClientProvider));
