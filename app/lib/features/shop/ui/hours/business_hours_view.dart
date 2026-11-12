import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/business_hours.dart';
import 'business_hours_view_model.dart';

/// 星期幾的顯示文字（ISO：1=週一 … 7=週日）
String weekdayLabel(int weekday, AppLocalizations l10n) => switch (weekday) {
  1 => l10n.weekday1,
  2 => l10n.weekday2,
  3 => l10n.weekday3,
  4 => l10n.weekday4,
  5 => l10n.weekday5,
  6 => l10n.weekday6,
  _ => l10n.weekday7,
};

/// M07 營業時間（/merchant/hours）
class BusinessHoursView extends StatelessWidget {
  const BusinessHoursView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).merchantHoursTitle),
      ),
      body: const SafeArea(child: BusinessHoursEditor()),
    );
  }
}

/// 整週的時段編輯與「儲存」按鈕；M07 與 M01 引導流程共用
class BusinessHoursEditor extends ConsumerWidget {
  const BusinessHoursEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    ref.listen(businessHoursViewModelProvider, (previous, next) {
      final before = previous?.value?.savedCount ?? 0;
      if ((next.value?.savedCount ?? 0) > before) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.saved)));
      }
    });
    final async = ref.watch(businessHoursViewModelProvider);
    final viewModel = ref.read(businessHoursViewModelProvider.notifier);

    return switch (async) {
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                for (final day in weekdays)
                  _DayCard(
                    weekday: day,
                    ranges: value.draft.of(day),
                    issue: value.draft.issueOf(day),
                    enabled: !value.isSaving,
                    viewModel: viewModel,
                  ),
              ],
            ),
          ),
          if (value.error case final error?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                error.message(l10n),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (value.isDirty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      l10n.hoursUnsaved,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                FilledButton.tonal(
                  key: const Key('hours.save'),
                  onPressed: value.canSave ? viewModel.save : null,
                  child: value.isSaving
                      ? const ButtonSpinner()
                      : Text(l10n.save),
                ),
              ],
            ),
          ),
        ],
      ),
      AsyncError(:final error) => LoadErrorView(
        error: error,
        onRetry: () => ref.invalidate(businessHoursViewModelProvider),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.weekday,
    required this.ranges,
    required this.issue,
    required this.enabled,
    required this.viewModel,
  });

  final int weekday;
  final List<HourRange> ranges;
  final DayHoursIssue? issue;
  final bool enabled;
  final BusinessHoursViewModel viewModel;

  Future<void> _copy(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final targets = await showDialog<Set<int>>(
      context: context,
      builder: (_) => _CopyDaysDialog(
        title: l10n.hoursCopyDialogTitle(weekdayLabel(weekday, l10n)),
        source: weekday,
      ),
    );
    if (targets != null && targets.isNotEmpty) {
      viewModel.copyDay(weekday, targets);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  weekdayLabel(weekday, l10n),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(width: 12),
                if (ranges.isEmpty)
                  Text(l10n.hoursClosed, style: theme.textTheme.bodyMedium),
                const Spacer(),
                IconButton(
                  tooltip: l10n.hoursCopyToOtherDays,
                  onPressed: enabled && ranges.isNotEmpty
                      ? () => _copy(context)
                      : null,
                  icon: const Icon(Icons.copy_all_outlined),
                ),
              ],
            ),
            for (var i = 0; i < ranges.length; i++)
              Row(
                children: [
                  _TimeDropdown(
                    value: ranges[i].open,
                    // 開始時間不能是 24:00
                    options: timeOptions.where((m) => m < minutesPerDay),
                    onChanged: enabled
                        ? (m) => viewModel.updateRange(weekday, i, open: m)
                        : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(l10n.hoursRangeTo),
                  ),
                  _TimeDropdown(
                    value: ranges[i].close,
                    options: timeOptions.where((m) => m > 0),
                    onChanged: enabled
                        ? (m) => viewModel.updateRange(weekday, i, close: m)
                        : null,
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: enabled
                        ? () => viewModel.removeRange(weekday, i)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                ],
              ),
            if (issue != null)
              Text(switch (issue!) {
                DayHoursIssue.overlap => l10n.hoursOverlap,
                DayHoursIssue.invalidRange => l10n.hoursInvalidRange,
              }, style: TextStyle(color: theme.colorScheme.error)),
            TextButton.icon(
              key: Key('hours.add.$weekday'),
              onPressed: enabled ? () => viewModel.addRange(weekday) : null,
              icon: const Icon(Icons.add),
              label: Text(l10n.hoursAddRange),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeDropdown extends StatelessWidget {
  const _TimeDropdown({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final int value;
  final Iterable<int> options;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final items = {...options, value}.toList()..sort();
    return DropdownButton<int>(
      value: value,
      menuMaxHeight: 320,
      items: [
        for (final m in items)
          DropdownMenuItem(value: m, child: Text(formatMinutes(m))),
      ],
      onChanged: onChanged == null
          ? null
          : (m) => m == null ? null : onChanged!(m),
    );
  }
}

class _CopyDaysDialog extends StatefulWidget {
  const _CopyDaysDialog({required this.title, required this.source});

  final String title;
  final int source;

  @override
  State<_CopyDaysDialog> createState() => _CopyDaysDialogState();
}

class _CopyDaysDialogState extends State<_CopyDaysDialog> {
  final _selected = <int>{};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final day in weekdays)
            if (day != widget.source)
              CheckboxListTile(
                title: Text(weekdayLabel(day, l10n)),
                value: _selected.contains(day),
                onChanged: (checked) => setState(
                  () => checked == true
                      ? _selected.add(day)
                      : _selected.remove(day),
                ),
              ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: Text(l10n.hoursCopyApply),
        ),
      ],
    );
  }
}
