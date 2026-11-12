import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../notifications/ui/bell/notification_bell.dart';

/// C01 首頁（/home）。目前只有搜尋入口；
/// 最近預約過的店、即將到來的預約在之後的任務加入（docs/09 §2）
class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navHome),
        actions: const [NotificationBell()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              key: const Key('home.search'),
              leading: const Icon(Icons.search),
              title: Text(l10n.searchTitle),
              onTap: () => context.push(Routes.search),
            ),
          ),
        ],
      ),
    );
  }
}
