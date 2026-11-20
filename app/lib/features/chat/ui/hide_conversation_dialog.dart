import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

/// 移除對話的確認框（docs/08 §1.8）。[partyDeleted]：對方已刪除帳號，移除即永久刪除
Future<bool> confirmHideConversation(
  BuildContext context, {
  required bool partyDeleted,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.chatHideTitle),
      content: Text(
        partyDeleted ? l10n.chatHideDeletedMessage : l10n.chatHideMessage,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('hideConversation.confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.chatHideConfirm),
        ),
      ],
    ),
  );
  return confirmed == true;
}
