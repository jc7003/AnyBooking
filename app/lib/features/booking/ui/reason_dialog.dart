import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

/// 輸入原因的確認對話框（取消、拒絕）。
/// 按確定回傳原因（選填時可能是空字串）；按取消或點外面回傳 null。
Future<String?> showReasonDialog(
  BuildContext context, {
  required String title,
  required String label,
  required String confirmLabel,
  required String dismissLabel,
  bool required = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ReasonDialog(
    title: title,
    label: label,
    confirmLabel: confirmLabel,
    dismissLabel: dismissLabel,
    required: required,
  ),
);

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.label,
    required this.confirmLabel,
    required this.dismissLabel,
    required this.required,
  });

  final String title;
  final String label;
  final String confirmLabel;
  final String dismissLabel;
  final bool required;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();
  var _missing = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    if (widget.required && _reason.text.trim().isEmpty) {
      setState(() => _missing = true);
      return;
    }
    Navigator.of(context).pop(_reason.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('reason.field'),
        controller: _reason,
        autofocus: widget.required,
        maxLines: 3,
        minLines: 1,
        decoration: InputDecoration(
          labelText: widget.label,
          errorText: _missing ? l10n.errorReasonRequired : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.dismissLabel),
        ),
        FilledButton(
          key: const Key('reason.confirm'),
          onPressed: _confirm,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
