import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/app_notification.dart';

part 'notification_repository.g.dart';

/// 通知中心（docs/07 §2.3）。讀取靠 RLS（只看得到自己的通知）；已讀經由 RPC。
abstract interface class NotificationRepository {
  /// 依新到舊；[beforeId] 為上一頁最後一筆的 id（分頁）
  Future<List<AppNotification>> fetchPage(
    String userId, {
    int? beforeId,
    int limit = 30,
  });

  Future<int> unreadCount(String userId);

  /// 標為已讀；空清單 = 全部
  Future<void> markRead(List<int> ids);

  /// 自己的通知有新增或變更（Realtime，只是提示）
  Stream<void> watch(String userId);
}

class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository(this._client);

  final SupabaseClient _client;

  static const _columns = 'id, type, title, body, data, read_at, created_at';

  @override
  Future<List<AppNotification>> fetchPage(
    String userId, {
    int? beforeId,
    int limit = 30,
  }) => _guard(() async {
    var query = _client
        .from('notifications')
        .select(_columns)
        .eq('user_id', userId);
    if (beforeId != null) query = query.lt('id', beforeId);
    final rows = await query.order('id', ascending: false).limit(limit);
    return rows.map(AppNotification.fromJson).toList();
  });

  @override
  Future<int> unreadCount(String userId) => _guard(() async {
    final response = await _client
        .from('notifications')
        .select('id')
        .eq('user_id', userId)
        .isFilter('read_at', null)
        .count(CountOption.exact);
    return response.count;
  });

  @override
  Future<void> markRead(List<int> ids) => _guard(
    () => _client.rpc<void>('mark_notifications_read', params: {'p_ids': ids}),
  );

  /// 有人收聽時才訂閱 channel，沒人收聽時移除
  @override
  Stream<void> watch(String userId) {
    RealtimeChannel? channel;
    late final StreamController<void> controller;
    var subscribedOnce = false;

    controller = StreamController<void>(
      onListen: () {
        channel = _client
            .channel('notifications:$userId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'notifications',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'user_id',
                value: userId,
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

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

@Riverpod(keepAlive: true)
NotificationRepository notificationRepository(Ref ref) =>
    SupabaseNotificationRepository(ref.watch(supabaseClientProvider));

/// 自己的通知有變化時遞增（畫面用 ref.listen 收到後重新查詢）
@riverpod
Stream<int> notificationChanges(Ref ref) {
  final userId = ref.read(authRepositoryProvider).currentUser?.id;
  if (userId == null) return const Stream.empty();
  var count = 0;
  return ref
      .read(notificationRepositoryProvider)
      .watch(userId)
      .map((_) => ++count);
}

/// 未讀數（鈴鐺徽章）；通知有變化時重新查詢
@riverpod
Future<int> unreadNotificationCount(Ref ref) async {
  ref.listen(notificationChangesProvider, (_, next) {
    if (next.hasValue) ref.invalidateSelf();
  });
  final userId = ref.watch(authUserProvider).value?.id;
  if (userId == null) return 0;
  return ref.read(notificationRepositoryProvider).unreadCount(userId);
}
