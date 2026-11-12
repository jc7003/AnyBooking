import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/format/duration_text.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/business_hours.dart'
    show formatMinutes, minutesPerDay, parseMinutes;
import '../../domain/shop_settings.dart';
import 'rule_text.dart';
import 'rules_view_model.dart';

/// M08 預約規則（/merchant/rules）
class RulesView extends StatelessWidget {
  const RulesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).merchantRulesTitle),
      ),
      body: const SafeArea(child: RulesEditor()),
    );
  }
}

/// 規則列表；點選後開啟子設定（含即時範例）。M08 與 M01 引導流程共用
class RulesEditor extends ConsumerWidget {
  const RulesEditor({super.key});

  Future<void> _open(BuildContext context, Widget sheet) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => sheet,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(rulesViewModelProvider);
    // 範例以目前時間計算（店家時區預設 Asia/Taipei，與手機時區相同）
    final text = RuleText(l10n, DateTime.now());

    return switch (async) {
      AsyncData(value: final state) => ListView(
        children: [
          _RuleTile(
            key: const Key('rules.window'),
            title: l10n.ruleWindowLabel,
            value: text.window(state.settings.bookingWindowMonths),
            onTap: () => _open(
              context,
              _OptionsSheet<int>(
                title: l10n.ruleWindowLabel,
                options: RuleOptions.bookingWindowMonths,
                initial: state.settings.bookingWindowMonths,
                label: text.window,
                example: text.windowExample,
                toSettings: (v) =>
                    state.settings.copyWith(bookingWindowMonths: v),
              ),
            ),
          ),
          _RuleTile(
            key: const Key('rules.leadTime'),
            title: l10n.ruleLeadTimeLabel,
            value: text.leadTime(state.settings),
            onTap: () =>
                _open(context, _LeadTimeSheet(initial: state.settings)),
          ),
          _RuleTile(
            key: const Key('rules.confirm'),
            title: l10n.ruleConfirmLabel,
            value: text.confirmTimeout(state.settings.confirmTimeoutHours),
            onTap: () => _open(
              context,
              _OptionsSheet<int>(
                title: l10n.ruleConfirmLabel,
                options: RuleOptions.confirmTimeoutHours,
                initial: state.settings.confirmTimeoutHours,
                label: text.confirmTimeout,
                example: text.confirmTimeoutExample,
                toSettings: (v) =>
                    state.settings.copyWith(confirmTimeoutHours: v),
              ),
            ),
          ),
          _RuleTile(
            key: const Key('rules.dailyLimit'),
            title: l10n.ruleDailyLimitLabel,
            value: text.dailyLimit(state.settings.dailyLimitPerCustomer),
            onTap: () =>
                _open(context, _DailyLimitSheet(initial: state.settings)),
          ),
          _RuleTile(
            key: const Key('rules.buffer'),
            title: l10n.ruleBufferLabel,
            value: text.buffer(state.settings.bufferMinutes),
            onTap: () => _open(
              context,
              _OptionsSheet<int>(
                title: l10n.ruleBufferLabel,
                options: RuleOptions.bufferMinutes,
                initial: state.settings.bufferMinutes,
                label: text.buffer,
                example: text.bufferExample,
                toSettings: (v) => state.settings.copyWith(bufferMinutes: v),
              ),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(
              l10n.rulesFooter,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (state.error case final error?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                error.message(l10n),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      AsyncError(:final error) => LoadErrorView(
        error: error,
        onRetry: () => ref.invalidate(rulesViewModelProvider),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _RuleTile extends StatelessWidget {
  const _RuleTile({
    super.key,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [Text(value), const Icon(Icons.chevron_right)],
    ),
    onTap: onTap,
  );
}

/// 子設定共用外框：標題、內容、即時範例、儲存
class _SheetScaffold extends ConsumerWidget {
  const _SheetScaffold({
    required this.title,
    required this.example,
    required this.children,
    required this.onSave,
  });

  final String title;
  final String example;
  final List<Widget> children;
  final Future<bool> Function(RulesViewModel viewModel) onSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(rulesViewModelProvider).value;
    final busy = state?.isSaving ?? false;
    final theme = Theme.of(context);

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(title, style: theme.textTheme.titleLarge),
        ),
        const SizedBox(height: 8),
        ...children,
        Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(example, key: const Key('rules.example')),
        ),
        if (state?.error case final error?)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Text(
              error.message(l10n),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: FilledButton(
            key: const Key('rules.save'),
            onPressed: busy
                ? null
                : () async {
                    final ok = await onSave(
                      ref.read(rulesViewModelProvider.notifier),
                    );
                    if (ok && context.mounted) Navigator.of(context).pop();
                  },
            child: busy ? const ButtonSpinner() : Text(l10n.save),
          ),
        ),
      ],
    );
  }
}

/// 單選清單（可預約範圍、確認期限、緩衝）
class _OptionsSheet<T> extends StatefulWidget {
  const _OptionsSheet({
    required this.title,
    required this.options,
    required this.initial,
    required this.label,
    required this.example,
    required this.toSettings,
  });

  final String title;
  final List<T> options;
  final T initial;
  final String Function(T value) label;
  final String Function(T value) example;
  final ShopSettings Function(T value) toSettings;

  @override
  State<_OptionsSheet<T>> createState() => _OptionsSheetState<T>();
}

class _OptionsSheetState<T> extends State<_OptionsSheet<T>> {
  late T _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    return _SheetScaffold(
      title: widget.title,
      example: widget.example(_selected),
      onSave: (vm) => vm.saveSettings(widget.toSettings(_selected)),
      children: [
        for (final option in widget.options)
          _ChoiceTile(
            label: widget.label(option),
            selected: option == _selected,
            onTap: () => setState(() => _selected = option),
          ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(label),
    trailing: selected
        ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
        : null,
    selected: selected,
    onTap: onTap,
  );
}

/// 最晚下單：分段控制切換「開始前／前一天」
class _LeadTimeSheet extends StatefulWidget {
  const _LeadTimeSheet({required this.initial});

  final ShopSettings initial;

  @override
  State<_LeadTimeSheet> createState() => _LeadTimeSheetState();
}

class _LeadTimeSheetState extends State<_LeadTimeSheet> {
  late ShopSettings _draft = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = RuleText(l10n, DateTime.now());
    final prevDayMinutes = parseMinutes(_draft.leadTimePrevDayAt);

    return _SheetScaffold(
      title: l10n.ruleLeadTimeLabel,
      example: text.leadTimeExample(_draft),
      onSave: (vm) => vm.saveSettings(_draft),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SegmentedButton<LeadTimeMode>(
            segments: [
              ButtonSegment(
                value: LeadTimeMode.minutesBefore,
                label: Text(l10n.ruleLeadModeBefore),
              ),
              ButtonSegment(
                value: LeadTimeMode.previousDayAt,
                label: Text(l10n.ruleLeadModePrevDay),
              ),
            ],
            selected: {_draft.leadTimeMode},
            onSelectionChanged: (s) =>
                setState(() => _draft = _draft.copyWith(leadTimeMode: s.first)),
          ),
        ),
        if (_draft.leadTimeMode == LeadTimeMode.minutesBefore)
          for (final minutes in RuleOptions.leadTimeMinutes)
            _ChoiceTile(
              label: minutes == 0 ? l10n.noLimit : durationText(minutes, l10n),
              selected: minutes == _draft.leadTimeMinutes,
              onTap: () => setState(
                () => _draft = _draft.copyWith(leadTimeMinutes: minutes),
              ),
            )
        else
          ListTile(
            title: Text(l10n.ruleLeadPrevDayTimeLabel),
            trailing: DropdownButton<int>(
              value: prevDayMinutes,
              menuMaxHeight: 320,
              items: [
                for (var m = 0; m < minutesPerDay; m += 30)
                  DropdownMenuItem(value: m, child: Text(formatMinutes(m))),
                // 既有值不在 30 分鐘格線上時也能顯示
                if (prevDayMinutes % 30 != 0)
                  DropdownMenuItem(
                    value: prevDayMinutes,
                    child: Text(formatMinutes(prevDayMinutes)),
                  ),
              ],
              onChanged: (m) {
                if (m == null) return;
                setState(
                  () => _draft = _draft.copyWith(
                    leadTimePrevDayAt: '${formatMinutes(m)}:00',
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// 每日上限：「不限制」開關 + 數量（1～10）
class _DailyLimitSheet extends StatefulWidget {
  const _DailyLimitSheet({required this.initial});

  final ShopSettings initial;

  @override
  State<_DailyLimitSheet> createState() => _DailyLimitSheetState();
}

class _DailyLimitSheetState extends State<_DailyLimitSheet> {
  late int? _limit = widget.initial.dailyLimitPerCustomer;

  /// 關掉「不限制」時恢復的數量
  late int _lastCount = widget.initial.dailyLimitPerCustomer ?? 1;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final limit = _limit;
    return _SheetScaffold(
      title: l10n.ruleDailyLimitLabel,
      example: RuleText(l10n, DateTime.now()).dailyLimitExample,
      onSave: (vm) => vm.saveSettings(
        widget.initial.copyWith(dailyLimitPerCustomer: _limit),
      ),
      children: [
        SwitchListTile(
          title: Text(l10n.noLimit),
          value: limit == null,
          onChanged: (unlimited) =>
              setState(() => _limit = unlimited ? null : _lastCount),
        ),
        if (limit != null)
          ListTile(
            title: Text(l10n.ruleTimes(limit)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: limit > RuleOptions.dailyLimitMin
                      ? () => setState(() => _limit = _lastCount = limit - 1)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                IconButton(
                  onPressed: limit < RuleOptions.dailyLimitMax
                      ? () => setState(() => _limit = _lastCount = limit + 1)
                      : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
