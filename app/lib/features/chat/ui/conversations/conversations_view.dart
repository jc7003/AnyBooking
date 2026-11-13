import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/time/shop_time.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/chat_scope.dart';
import 'conversations_view_model.dart';

/// S05 對話列表（/chats）
class ConversationsView extends ConsumerWidget {
  const ConversationsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(conversationsViewModelProvider);
    final asMerchant = ref.watch(chatScopeProvider).value?.asMerchant ?? false;
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navChats)),
      body: switch (async) {
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(conversationsViewModelProvider.future),
          child: value.isEmpty
              ? ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(48),
                      child: Text(l10n.chatsEmpty, textAlign: TextAlign.center),
                    ),
                  ],
                )
              : ListView.separated(
                  itemCount: value.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = value[index];
                    final c = item.conversation;
                    final title =
                        item.title ??
                        (asMerchant
                            ? l10n.customerUnknown
                            : l10n.chatShopUnknown);
                    return _ConversationTile(
                      key: Key('conversation.${c.id}'),
                      title: title,
                      preview: c.lastMessagePreview ?? '',
                      time: c.lastMessageAt == null
                          ? ''
                          : _timeText(c.lastMessageAt!, c.timezone, now, l10n),
                      unread: item.unread,
                      onTap: () => context.push(Routes.chat(c.id)),
                    );
                  },
                ),
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(conversationsViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  /// 今天顯示 HH:mm，其他日子顯示 M/d（E）（店家時區）
  static String _timeText(
    DateTime at,
    String timezone,
    DateTime now,
    AppLocalizations l10n,
  ) {
    final local = inShopTime(at, timezone);
    return dateOnly(local) == shopToday(now, timezone)
        ? hm(local)
        : dateWithWeekday(local, l10n);
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    super.key,
    required this.title,
    required this.preview,
    required this.time,
    required this.unread,
    required this.onTap,
  });

  final String title;
  final String preview;
  final String time;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final bold = unread ? const TextStyle(fontWeight: FontWeight.bold) : null;
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(child: Text(title.characters.first)),
      title: Text(title, style: bold),
      subtitle: Text(
        preview,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: bold,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(time, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          if (unread)
            Semantics(
              label: l10n.chatUnreadLabel,
              child: Container(
                key: const Key('conversation.unread'),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
