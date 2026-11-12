import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/notification_repository.dart';
import '../../domain/app_notification.dart';

part 'notifications_view_model.freezed.dart';
part 'notifications_view_model.g.dart';

const notificationPageSize = 30;

@freezed
abstract class NotificationsState with _$NotificationsState {
  const NotificationsState._();

  const factory NotificationsState({
    required List<AppNotification> items,
    required bool hasMore,
    @Default(false) bool isLoadingMore,
    AppErrorCode? error,
  }) = _NotificationsState;

  bool get hasUnread => items.any((n) => n.isUnread);
}

/// S04 通知中心（docs/07 §2.3）：依時間倒序、分頁、全部標為已讀、點擊後標為已讀並導航
@riverpod
class NotificationsViewModel extends _$NotificationsViewModel {
  @override
  Future<NotificationsState> build() async {
    // 有新通知時重新查詢第一頁
    ref.listen(notificationChangesProvider, (_, next) {
      if (next.hasValue) ref.invalidateSelf();
    });
    final items = await _repository.fetchPage(
      _userId,
      limit: notificationPageSize,
    );
    return NotificationsState(
      items: items,
      hasMore: items.length == notificationPageSize,
    );
  }

  NotificationRepository get _repository =>
      ref.read(notificationRepositoryProvider);

  String get _userId {
    final id = ref.read(authRepositoryProvider).currentUser?.id;
    if (id == null) throw const AppException(AppErrorCode.notAuthenticated);
    return id;
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;
    state = AsyncData(current.copyWith(isLoadingMore: true, error: null));
    try {
      final page = await _repository.fetchPage(
        _userId,
        beforeId: current.items.last.id,
        limit: notificationPageSize,
      );
      if (!ref.mounted) return;
      state = AsyncData(
        current.copyWith(
          items: [...current.items, ...page],
          hasMore: page.length == notificationPageSize,
          isLoadingMore: false,
        ),
      );
    } on AppException catch (e) {
      if (ref.mounted) {
        state = AsyncData(
          current.copyWith(isLoadingMore: false, error: e.code),
        );
      }
    }
  }

  Future<void> markAllRead() async {
    final current = state.value;
    if (current == null || !current.hasUnread) return;
    try {
      await _repository.markRead(const []);
      if (!ref.mounted) return;
      final now = DateTime.now();
      state = AsyncData(
        current.copyWith(
          items: [
            for (final n in current.items)
              n.isUnread ? n.copyWith(readAt: now) : n,
          ],
          error: null,
        ),
      );
      ref.invalidate(unreadNotificationCountProvider);
    } on AppException catch (e) {
      if (ref.mounted) state = AsyncData(current.copyWith(error: e.code));
    }
  }

  /// 點擊通知：未讀時標為已讀（失敗不影響導航），回傳要開啟的路由
  Future<String?> open(AppNotification notification) async {
    if (notification.isUnread) {
      final current = state.value;
      if (current != null) {
        final now = DateTime.now();
        state = AsyncData(
          current.copyWith(
            items: [
              for (final n in current.items)
                n.id == notification.id ? n.copyWith(readAt: now) : n,
            ],
          ),
        );
      }
      try {
        await _repository.markRead([notification.id]);
        if (ref.mounted) ref.invalidate(unreadNotificationCountProvider);
      } on AppException {
        // 下次重新查詢時仍會顯示為未讀
      }
    }
    return notification.route;
  }
}
