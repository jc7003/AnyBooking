import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../l10n/app_localizations.dart';
import 'settings_view_model.dart';

/// S07 設定（/settings）。目前只有登出可用，其他項目在之後的任務實作：
/// 個人資料、通知（M5）、行事曆同步（M6）、切換為店家（M3.1 先進入 M01，M3.6 完成切換）、
/// 隱私權政策（M8.1）、刪除帳號（M8.4）。
class SettingsView extends ConsumerWidget {
  const SettingsView({super.key});

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.logoutConfirmTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.logoutButton),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await ref.read(settingsViewModelProvider.notifier).signOut();
    }
  }

  void _comingSoon(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.comingSoon)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final error = ref.watch(settingsViewModelProvider);

    Widget item(IconData icon, String title, {Key? key, VoidCallback? onTap}) =>
        ListTile(
          key: key,
          leading: Icon(icon),
          title: Text(title),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap ?? () => _comingSoon(context),
        );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navSettings)),
      body: ListView(
        children: [
          if (error != null)
            ListTile(
              title: Text(
                error.message(l10n),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          item(Icons.person_outline, l10n.settingsProfile),
          item(Icons.notifications_outlined, l10n.settingsNotifications),
          item(Icons.event_outlined, l10n.settingsCalendarSync),
          item(
            Icons.storefront_outlined,
            l10n.settingsSwitchToMerchant,
            key: const Key('settings.switchToMerchant'),
            onTap: () => context.push(Routes.merchantSetup),
          ),
          item(Icons.privacy_tip_outlined, l10n.settingsPrivacyPolicy),
          const Divider(),
          ListTile(
            key: const Key('settings.logout'),
            leading: const Icon(Icons.logout),
            title: Text(l10n.logoutButton),
            onTap: () => _confirmSignOut(context, ref),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_outline,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              l10n.settingsDeleteAccount,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onTap: () => _comingSoon(context),
          ),
        ],
      ),
    );
  }
}
