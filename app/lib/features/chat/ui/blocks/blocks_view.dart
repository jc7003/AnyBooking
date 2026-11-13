import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/time/shop_time.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import 'blocks_view_model.dart';

/// M12 封鎖名單（/merchant/blocks）
class BlocksView extends ConsumerWidget {
  const BlocksView({super.key});

  Future<void> _unblock(
    BuildContext context,
    WidgetRef ref,
    BlockedCustomer customer,
    String name,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.unblockConfirmTitle),
        content: Text(l10n.unblockConfirmMessage(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('unblock.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.chatMenuUnblock),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref
          .read(blocksViewModelProvider.notifier)
          .unblock(customer.customerId);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(blocksViewModelProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.blocksTitle)),
      body: switch (async) {
        AsyncData(:final value) => ListView(
          children: [
            if (value.error case final error?)
              ListTile(
                title: Text(
                  error.message(l10n),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (value.customers.isEmpty)
              Padding(
                padding: const EdgeInsets.all(48),
                child: Text(l10n.blocksEmpty, textAlign: TextAlign.center),
              ),
            for (final c in value.customers)
              Builder(
                builder: (context) {
                  final name = c.name ?? l10n.customerUnknown;
                  return ListTile(
                    key: Key('block.${c.customerId}'),
                    leading: CircleAvatar(child: Text(name.characters.first)),
                    title: Text(name),
                    subtitle: Text(
                      l10n.blockedOn(
                        dateWithWeekday(
                          inShopTime(c.blockedAt, value.timezone),
                          l10n,
                        ),
                      ),
                    ),
                    trailing: TextButton(
                      key: Key('block.${c.customerId}.unblock'),
                      onPressed: () => _unblock(context, ref, c, name),
                      child: Text(l10n.chatMenuUnblock),
                    ),
                  );
                },
              ),
          ],
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(blocksViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
