import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../data/calendar_settings_controller.dart';

/// 首次詢問是否自動加入行事曆（docs/07 §3.1）。
/// 客人在 C06、店家在第一次確認成功後呼叫；已經回答過就不再詢問。
Future<void> askCalendarSyncIfNeeded(
  BuildContext context,
  WidgetRef ref,
) async {
  final controller = ref.read(calendarSettingsControllerProvider.notifier);
  if (!await controller.needsFirstAsk() || !context.mounted) return;

  final l10n = AppLocalizations.of(context);
  final accepted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Text(l10n.calendarAskTitle),
      content: Text(l10n.calendarAskMessage),
      actions: [
        TextButton(
          key: const Key('calendarAsk.no'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.calendarAskNo),
        ),
        FilledButton(
          key: const Key('calendarAsk.yes'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.calendarAskYes),
        ),
      ],
    ),
  );
  if (accepted != true) {
    await controller.disableAutoSync();
    return;
  }
  final result = await controller.enableAutoSync();
  if (result == CalendarEnableResult.permissionDenied && context.mounted) {
    showCalendarPermissionDenied(context, ref);
  }
}

/// 拒絕行事曆權限的提示＋[前往設定]
void showCalendarPermissionDenied(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  // 提示可能在畫面關閉後才被點，先取得（keepAlive 的）controller
  final controller = ref.read(calendarSettingsControllerProvider.notifier);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(l10n.calendarPermissionDenied),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: l10n.calendarOpenSettings,
        onPressed: controller.openSystemSettings,
      ),
    ),
  );
}
