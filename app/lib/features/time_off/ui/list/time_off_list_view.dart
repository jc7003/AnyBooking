import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/time_off.dart';
import '../../domain/time_off_range.dart';
import 'time_off_list_view_model.dart';

/// M09 請假列表（/merchant/time-off）
class TimeOffListView extends ConsumerWidget {
  const TimeOffListView({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, TimeOff t) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.timeOffDeleteTitle),
        content: Text(l10n.timeOffDeleteMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('timeOff.deleteConfirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.timeOffDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(timeOffListViewModelProvider.notifier).delete(t.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(timeOffListViewModelProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.timeOffTitle)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('timeOff.add'),
        onPressed: () => context.push(Routes.merchantTimeOffNew),
        icon: const Icon(Icons.add),
        label: Text(l10n.timeOffAdd),
      ),
      body: switch (async) {
        AsyncData(:final value) => RefreshIndicator(
          onRefresh: () => ref.refresh(timeOffListViewModelProvider.future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              if (value.error case final error?)
                ListTile(
                  title: Text(
                    error.message(l10n),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (value.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(48),
                  child: Text(l10n.timeOffEmpty, textAlign: TextAlign.center),
                ),
              for (final t in value.items)
                ListTile(
                  key: Key('timeOff.${t.id}'),
                  leading: const Icon(Icons.event_busy),
                  title: Text(
                    timeOffRangeText(
                      t.startsAt,
                      t.endsAt,
                      value.timezone,
                      l10n,
                    ),
                  ),
                  subtitle: t.reason == null ? null : Text(t.reason!),
                  trailing: canDeleteTimeOff(t, now)
                      ? IconButton(
                          key: Key('timeOff.${t.id}.delete'),
                          tooltip: l10n.timeOffDelete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(context, ref, t),
                        )
                      : null,
                ),
            ],
          ),
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(timeOffListViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
