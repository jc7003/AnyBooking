import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/push_messaging.dart';
import 'notification_settings_view_model.dart';

/// S11 通知設定（/settings/notifications）
class NotificationSettingsView extends ConsumerStatefulWidget {
  const NotificationSettingsView({super.key});

  @override
  ConsumerState<NotificationSettingsView> createState() =>
      _NotificationSettingsViewState();
}

class _NotificationSettingsViewState
    extends ConsumerState<NotificationSettingsView> {
  /// 從系統設定頁回來時重新讀取權限
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () =>
          ref.read(notificationSettingsViewModelProvider.notifier).refresh(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(notificationSettingsViewModelProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsNotifications)),
      body: switch (async) {
        AsyncData(:final value) => _Body(
          permission: value,
          onEnable: ref
              .read(notificationSettingsViewModelProvider.notifier)
              .enable,
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(notificationSettingsViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.permission, required this.onEnable});

  final PushPermission permission;
  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final granted = permission == PushPermission.granted;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          key: const Key('notificationSettings.status'),
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            granted
                ? Icons.notifications_active_outlined
                : Icons.notifications_off_outlined,
            color: granted
                ? theme.colorScheme.primary
                : theme.colorScheme.error,
          ),
          title: Text(l10n.notificationSettingsPush),
          subtitle: Text(switch (permission) {
            PushPermission.granted => l10n.notificationSettingsOn,
            PushPermission.denied => l10n.notificationSettingsOff,
            PushPermission.notDetermined =>
              l10n.notificationSettingsNotDetermined,
          }),
        ),
        if (!granted) ...[
          Text(l10n.notificationSettingsOffHint),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('notificationSettings.enable'),
            onPressed: onEnable,
            child: Text(
              permission == PushPermission.notDetermined
                  ? l10n.notificationSettingsEnable
                  : l10n.notificationSettingsOpenSystem,
            ),
          ),
        ],
        const Divider(height: 32),
        Text(
          l10n.notificationSettingsTypesTitle,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Text(l10n.notificationSettingsTypes),
        const SizedBox(height: 16),
        Text(
          l10n.notificationSettingsCenterHint,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
