import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';

import '../../../../core/config/env.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../mode/data/app_mode_repository.dart';
import 'settings_view_model.dart';

/// S07 設定（/settings）。依模式顯示「切換為店家／切換為客人」；
/// 店家模式另有「店家管理」區塊（docs/09 §3.4）。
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

  Future<void> _switchToMerchant(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(settingsViewModelProvider.notifier)
        .switchToMerchant();
    if (!context.mounted) return;
    switch (result) {
      case MerchantSwitchResult.switched:
        context.go(Routes.merchantToday);
      case MerchantSwitchResult.needsSetup:
        context.push(Routes.merchantSetup);
      case MerchantSwitchResult.failed:
        break;
    }
  }

  Future<void> _switchToCustomer(BuildContext context, WidgetRef ref) async {
    await ref.read(settingsViewModelProvider.notifier).switchToCustomer();
    if (context.mounted) context.go(Routes.home);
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
    final merchant =
        ref.watch(currentAppModeProvider).value == AppMode.merchant;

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
          item(
            Icons.person_outline,
            l10n.settingsProfile,
            key: const Key('settings.profile'),
            onTap: () => context.push(Routes.settingsProfile),
          ),
          item(
            Icons.notifications_outlined,
            l10n.settingsNotifications,
            key: const Key('settings.notifications'),
            onTap: () => context.push(Routes.settingsNotifications),
          ),
          item(
            Icons.event_outlined,
            l10n.settingsCalendarSync,
            key: const Key('settings.calendar'),
            onTap: () => context.push(Routes.settingsCalendar),
          ),
          if (merchant)
            item(
              Icons.person_outline,
              l10n.settingsSwitchToCustomer,
              key: const Key('settings.switchToCustomer'),
              onTap: () => _switchToCustomer(context, ref),
            )
          else
            item(
              Icons.storefront_outlined,
              l10n.settingsSwitchToMerchant,
              key: const Key('settings.switchToMerchant'),
              onTap: () => _switchToMerchant(context, ref),
            ),
          item(
            Icons.privacy_tip_outlined,
            l10n.settingsPrivacyPolicy,
            key: const Key('settings.privacy'),
            onTap: () => ref
                .read(settingsViewModelProvider.notifier)
                .openPrivacyPolicy(),
          ),
          item(
            Icons.description_outlined,
            l10n.settingsTerms,
            key: const Key('settings.terms'),
            onTap: () =>
                ref.read(settingsViewModelProvider.notifier).openTerms(),
          ),
          if (merchant) ...[
            const Divider(),
            ListTile(
              title: Text(
                l10n.merchantManagement,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            item(
              Icons.qr_code_2,
              l10n.shareShopTitle,
              key: const Key('settings.merchantShare'),
              onTap: () => context.push(Routes.merchantShare),
            ),
            item(
              Icons.storefront_outlined,
              l10n.shopProfileTitle,
              key: const Key('settings.merchantProfile'),
              onTap: () => context.push(Routes.merchantProfile),
            ),
            item(
              Icons.content_cut,
              l10n.merchantServicesTitle,
              key: const Key('settings.merchantServices'),
              onTap: () => context.push(Routes.merchantServices),
            ),
            item(
              Icons.schedule,
              l10n.merchantHoursTitle,
              key: const Key('settings.merchantHours'),
              onTap: () => context.push(Routes.merchantHours),
            ),
            item(
              Icons.rule,
              l10n.merchantRulesTitle,
              key: const Key('settings.merchantRules'),
              onTap: () => context.push(Routes.merchantRules),
            ),
            item(
              Icons.event_busy,
              l10n.timeOffTitle,
              key: const Key('settings.merchantTimeOff'),
              onTap: () => context.push(Routes.merchantTimeOff),
            ),
            item(
              Icons.block,
              l10n.blocksTitle,
              key: const Key('settings.merchantBlocks'),
              onTap: () => context.push(Routes.merchantBlocks),
            ),
          ],
          const Divider(),
          ListTile(
            key: const Key('settings.logout'),
            leading: const Icon(Icons.logout),
            title: Text(l10n.logoutButton),
            onTap: () => _confirmSignOut(context, ref),
          ),
          ListTile(
            key: const Key('settings.deleteAccount'),
            leading: Icon(
              Icons.delete_outline,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              l10n.settingsDeleteAccount,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onTap: () => context.push(Routes.settingsDeleteAccount),
          ),
          // 只在非 prod 顯示：用 release build 確認 Crashlytics 有收到
          if (!Env.isProd)
            ListTile(
              key: const Key('settings.testCrash'),
              leading: const Icon(Icons.bug_report_outlined),
              title: Text(l10n.settingsTestCrash),
              onTap: () =>
                  ref.read(settingsViewModelProvider.notifier).sendTestCrash(),
            ),
        ],
      ),
    );
  }
}
