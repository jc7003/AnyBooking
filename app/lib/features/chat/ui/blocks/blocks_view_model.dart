import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../booking/data/booking_repository.dart';
import '../../../shop/data/shop_repository.dart';
import '../../data/safety_repository.dart';

part 'blocks_view_model.freezed.dart';
part 'blocks_view_model.g.dart';

/// 封鎖名單的一列
class BlockedCustomer {
  const BlockedCustomer({
    required this.customerId,
    required this.name,
    required this.blockedAt,
  });

  final String customerId;

  /// 查不到或空字串時為 null（畫面顯示「客人」）
  final String? name;
  final DateTime blockedAt;
}

@freezed
abstract class BlocksState with _$BlocksState {
  const factory BlocksState({
    required String shopId,
    required String timezone,
    required List<BlockedCustomer> customers,
    AppErrorCode? error,
  }) = _BlocksState;
}

/// M12 封鎖名單（/merchant/blocks，docs/09 §3.7）
@riverpod
class BlocksViewModel extends _$BlocksViewModel {
  @override
  Future<BlocksState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    final blocks = await ref
        .read(safetyRepositoryProvider)
        .fetchBlocks(shop.id);
    final names = await ref
        .read(bookingRepositoryProvider)
        .fetchCustomerNames(blocks.map((b) => b.customerId));
    return BlocksState(
      shopId: shop.id,
      timezone: shop.timezone,
      customers: [
        for (final b in blocks)
          BlockedCustomer(
            customerId: b.customerId,
            name: switch (names[b.customerId]) {
              final n? when n.isNotEmpty => n,
              _ => null,
            },
            blockedAt: b.createdAt,
          ),
      ],
    );
  }

  /// 解除封鎖；成功後從列表移除
  Future<void> unblock(String customerId) async {
    final current = state.value;
    if (current == null) return;
    try {
      await ref
          .read(safetyRepositoryProvider)
          .unblock(shopId: current.shopId, customerId: customerId);
      if (!ref.mounted) return;
      state = AsyncData(
        current.copyWith(
          customers: [
            for (final c in current.customers)
              if (c.customerId != customerId) c,
          ],
          error: null,
        ),
      );
    } on AppException catch (e) {
      if (ref.mounted) state = AsyncData(current.copyWith(error: e.code));
    }
  }
}
