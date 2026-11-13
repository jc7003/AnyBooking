import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/chat/data/safety_repository.dart';

/// 測試用：在記憶體中保存封鎖名單與檢舉
class FakeSafetyRepository implements SafetyRepository {
  FakeSafetyRepository({Map<String, DateTime>? blocked})
    : blocked = {...?blocked};

  /// 客人 id → 封鎖時間（只有一家店）
  Map<String, DateTime> blocked;
  final reports = <String>[];
  AppException? nextError;

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<List<ShopBlock>> fetchBlocks(String shopId) async {
    _throwIfNeeded();
    return [
      for (final e in blocked.entries)
        ShopBlock(customerId: e.key, createdAt: e.value),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<bool> isBlocked({
    required String shopId,
    required String customerId,
  }) async {
    _throwIfNeeded();
    return blocked.containsKey(customerId);
  }

  @override
  Future<void> block({
    required String shopId,
    required String customerId,
  }) async {
    _throwIfNeeded();
    blocked[customerId] = DateTime.utc(2026, 11, 12, 3);
  }

  @override
  Future<void> unblock({
    required String shopId,
    required String customerId,
  }) async {
    _throwIfNeeded();
    blocked.remove(customerId);
  }

  @override
  Future<void> report({
    required String reporterId,
    required ReportTarget target,
    required String targetId,
    required String reason,
  }) async {
    _throwIfNeeded();
    reports.add('$reporterId ${target.name} $targetId $reason');
  }
}
