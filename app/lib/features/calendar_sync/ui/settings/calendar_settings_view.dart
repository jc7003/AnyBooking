import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/calendar_settings_controller.dart';
import '../calendar_ask.dart';
import 'calendar_settings_view_model.dart';

/// S08 行事曆同步設定（/settings/calendar）
class CalendarSettingsView extends ConsumerStatefulWidget {
  const CalendarSettingsView({super.key});

  @override
  ConsumerState<CalendarSettingsView> createState() =>
      _CalendarSettingsViewState();
}

class _CalendarSettingsViewState extends ConsumerState<CalendarSettingsView> {
  late final AppLifecycleListener _lifecycle;

  CalendarSettingsViewModel get _viewModel =>
      ref.read(calendarSettingsViewModelProvider.notifier);

  @override
  void initState() {
    super.initState();
    // 從系統設定回來時，重新讀取權限與行事曆
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(calendarSettingsViewModelProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _toggle(bool on) async {
    final result = await _viewModel.setAutoSync(on);
    if (result == CalendarEnableResult.permissionDenied && mounted) {
      showCalendarPermissionDenied(context, ref);
    }
  }

  Future<void> _pickCalendar(CalendarSettingsState state) async {
    final l10n = AppLocalizations.of(context);
    // 對話框回傳 (選擇,)；直接關閉時為 null
    final picked = await showDialog<(String?,)>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.calendarTarget),
        children: [
          RadioGroup<String?>(
            groupValue: state.selectedCalendar?.id,
            onChanged: (id) => Navigator.of(context).pop((id,)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile<String?>(
                  value: null,
                  title: Text(l10n.calendarDeviceDefault),
                ),
                for (final c in state.calendars)
                  RadioListTile<String?>(
                    key: Key('calendar.${c.id}'),
                    value: c.id,
                    title: Text(c.name),
                    subtitle: c.accountName == null
                        ? null
                        : Text(c.accountName!),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked != null) await _viewModel.selectCalendar(picked.$1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(calendarSettingsViewModelProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsCalendarSync)),
      body: switch (async) {
        AsyncValue(:final value?) => ListView(
          children: [
            SwitchListTile(
              key: const Key('calendar.autoSync'),
              title: Text(l10n.calendarAutoSync),
              subtitle: Text(l10n.calendarAutoSyncHint),
              value: value.autoSync && value.hasPermission,
              onChanged: _toggle,
            ),
            if (!value.hasPermission)
              ListTile(
                key: const Key('calendar.noPermission'),
                leading: Icon(
                  Icons.warning_amber_outlined,
                  color: theme.colorScheme.error,
                ),
                title: Text(l10n.calendarNoPermission),
                trailing: TextButton(
                  onPressed: _viewModel.openSystemSettings,
                  child: Text(l10n.calendarOpenSettings),
                ),
              )
            else
              ListTile(
                key: const Key('calendar.target'),
                title: Text(l10n.calendarTarget),
                subtitle: Text(
                  '${value.selectedCalendar?.name ?? l10n.calendarDeviceDefault}'
                  '\n${l10n.calendarTargetHint}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickCalendar(value),
              ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l10n.calendarLimitations,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(calendarSettingsViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
