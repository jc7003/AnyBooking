import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/open_route.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/app_notification.dart';
import '../../domain/push_route.dart';
import 'notifications_view_model.dart';

/// S04 通知中心（/notifications）
class NotificationsView extends ConsumerWidget {
  const NotificationsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(notificationsViewModelProvider);
    final viewModel = ref.read(notificationsViewModelProvider.notifier);

    Future<void> open(AppNotification n) async {
      final target = resolvePushRoute(await viewModel.open(n));
      if (target != null && context.mounted) {
        openAppRoute(GoRouter.of(context), target);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notificationsTitle),
        actions: [
          if (async.value?.hasUnread ?? false)
            TextButton(
              key: const Key('notifications.markAllRead'),
              onPressed: viewModel.markAllRead,
              child: Text(l10n.notificationsMarkAllRead),
            ),
        ],
      ),
      body: switch (async) {
        // 重新查詢時保留原本的畫面
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(notificationsViewModelProvider.future),
          child: value.items.isEmpty
              ? ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(child: Text(l10n.notificationsEmpty)),
                    ),
                  ],
                )
              : ListView(
                  children: [
                    for (final n in value.items)
                      _NotificationTile(notification: n, onTap: () => open(n)),
                    if (value.error case final error?)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          error.message(l10n),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    if (value.hasMore)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: value.isLoadingMore
                            ? const Center(child: ButtonSpinner())
                            : OutlinedButton(
                                key: const Key('notifications.loadMore'),
                                onPressed: viewModel.loadMore,
                                child: Text(l10n.notificationsLoadMore),
                              ),
                      ),
                  ],
                ),
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(notificationsViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final unread = notification.isUnread;
    return ListTile(
      key: Key('notification.${notification.id}'),
      leading: Icon(
        Icons.circle,
        size: 10,
        color: unread ? theme.colorScheme.primary : Colors.transparent,
      ),
      minLeadingWidth: 10,
      title: Text(
        notification.title,
        style: unread ? const TextStyle(fontWeight: FontWeight.bold) : null,
      ),
      // 通知時間與店家無關，以手機時間顯示
      subtitle: Text(
        '${notification.body}\n'
        '${dateTimeText(notification.createdAt.toLocal(), l10n)}',
      ),
      isThreeLine: true,
      onTap: onTap,
    );
  }
}
