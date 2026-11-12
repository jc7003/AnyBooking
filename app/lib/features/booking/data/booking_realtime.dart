import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_client_provider.dart';
import '../../auth/data/auth_repository.dart';
import '../../shop/data/shop_repository.dart';

part 'booking_realtime.g.dart';

/// 預約的即時變更（docs/02 §3.1）。事件只是「有變化」的提示，畫面收到後重新查詢。
/// Realtime 會套用 bookings 的 RLS，所以只會收到自己讀得到的預約。
abstract interface class BookingRealtime {
  /// 客人自己的預約有新增或變更
  Stream<void> watchCustomer(String customerId);

  /// 店家的預約有新增或變更
  Stream<void> watchShop(String shopId);
}

class SupabaseBookingRealtime implements BookingRealtime {
  SupabaseBookingRealtime(this._client);

  final SupabaseClient _client;

  @override
  Stream<void> watchCustomer(String customerId) =>
      _watch('customer_id', customerId);

  @override
  Stream<void> watchShop(String shopId) => _watch('shop_id', shopId);

  /// 有人收聽時才訂閱 channel，沒人收聽時移除
  Stream<void> _watch(String column, String value) {
    RealtimeChannel? channel;
    late final StreamController<void> controller;
    var subscribedOnce = false;

    controller = StreamController<void>(
      onListen: () {
        channel = _client
            .channel('bookings:$column:$value')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'bookings',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: column,
                value: value,
              ),
              callback: (_) => controller.add(null),
            )
            .subscribe((status, _) {
              if (status != RealtimeSubscribeStatus.subscribed) return;
              // 斷線後重新連上：中間可能漏掉事件，當作有變化
              if (subscribedOnce) controller.add(null);
              subscribedOnce = true;
            });
      },
      onCancel: () async {
        final current = channel;
        if (current != null) await _client.removeChannel(current);
      },
    );
    return controller.stream;
  }
}

@Riverpod(keepAlive: true)
BookingRealtime bookingRealtime(Ref ref) =>
    SupabaseBookingRealtime(ref.watch(supabaseClientProvider));

/// 客人自己的預約有變化時遞增（畫面用 ref.listen 收到後重新查詢）
@riverpod
Stream<int> myBookingChanges(Ref ref) {
  final userId = ref.read(authRepositoryProvider).currentUser?.id;
  if (userId == null) return const Stream.empty();
  var count = 0;
  return ref
      .read(bookingRealtimeProvider)
      .watchCustomer(userId)
      .map((_) => ++count);
}

/// 自己店家的預約有變化時遞增
@riverpod
Stream<int> shopBookingChanges(Ref ref) async* {
  final shop = await ref.watch(myShopProvider.future);
  if (shop == null) return;
  var count = 0;
  await for (final _ in ref.read(bookingRealtimeProvider).watchShop(shop.id)) {
    yield ++count;
  }
}
