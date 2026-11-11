import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../l10n/app_localizations.dart';
import 'settings_view_model.dart';

/// S07 設定（/settings）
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final error = ref.watch(settingsViewModelProvider);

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
          ListTile(
            key: const Key('settings.logout'),
            leading: const Icon(Icons.logout),
            title: Text(l10n.logoutButton),
            onTap: () => _confirmSignOut(context, ref),
          ),
        ],
      ),
    );
  }
}
