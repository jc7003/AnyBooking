import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/chat/ui/conversations/conversations_view_model.dart';
import '../features/mode/data/app_mode_repository.dart';
import '../l10n/app_localizations.dart';

/// 底部導覽列（docs/09 §1），依目前模式顯示：
/// - 客人模式：首頁／我的預約／對話／設定
/// - 店家模式：今日／預約／對話／設定
///
/// [navigationShell] 的分頁順序見 router.dart：
/// 0 首頁、1 我的預約、2 對話、3 設定、4 今日、5 預約（店家）
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _customerBranches = [0, 1, 2, 3];
  static const _merchantBranches = [4, 5, 2, 3];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(currentAppModeProvider).value ?? AppMode.customer;
    final merchant = mode == AppMode.merchant;
    final branches = merchant ? _merchantBranches : _customerBranches;
    final selected = branches.indexOf(navigationShell.currentIndex);
    final unreadChats = ref.watch(unreadConversationCountProvider);

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected < 0 ? 0 : selected,
        onDestinationSelected: (index) {
          final branch = branches[index];
          navigationShell.goBranch(
            branch,
            // 點目前所在的分頁時回到該分頁的第一頁
            initialLocation: branch == navigationShell.currentIndex,
          );
        },
        destinations: [
          if (merchant) ...[
            NavigationDestination(
              icon: const Icon(Icons.today_outlined),
              selectedIcon: const Icon(Icons.today),
              label: l10n.navToday,
            ),
            NavigationDestination(
              icon: const Icon(Icons.event_note_outlined),
              selectedIcon: const Icon(Icons.event_note),
              label: l10n.navMerchantBookings,
            ),
          ] else ...[
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: l10n.navHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.event_note_outlined),
              selectedIcon: const Icon(Icons.event_note),
              label: l10n.navMyBookings,
            ),
          ],
          NavigationDestination(
            icon: Badge(
              key: const Key('nav.chatsBadge'),
              isLabelVisible: unreadChats > 0,
              label: Text('$unreadChats'),
              child: const Icon(Icons.chat_bubble_outline),
            ),
            selectedIcon: Badge(
              isLabelVisible: unreadChats > 0,
              label: Text('$unreadChats'),
              child: const Icon(Icons.chat_bubble),
            ),
            label: l10n.navChats,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }
}
