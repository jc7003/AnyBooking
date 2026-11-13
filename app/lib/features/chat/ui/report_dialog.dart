import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

/// 檢舉原因（docs/09 §3.7）。回傳要寫入 reports.reason 的文字；取消時為 null
Future<String?> showReportDialog(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _ReportDialog());

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _detail = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reasons = [
      l10n.reportReasonHarassment,
      l10n.reportReasonScam,
      l10n.reportReasonOther,
    ];
    return AlertDialog(
      title: Text(l10n.reportTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (value) => setState(() => _reason = value),
              child: Column(
                children: [
                  for (final (i, r) in reasons.indexed)
                    RadioListTile<String>(
                      key: Key('report.reason.$i'),
                      value: r,
                      title: Text(r),
                      contentPadding: EdgeInsets.zero,
                    ),
                ],
              ),
            ),
            TextField(
              key: const Key('report.detail'),
              controller: _detail,
              maxLength: 500,
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(labelText: l10n.reportDetailLabel),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('report.submit'),
          onPressed: _reason == null
              ? null
              : () {
                  final detail = _detail.text.trim();
                  Navigator.of(context)
                      .pop(detail.isEmpty ? _reason : '$_reason：$detail');
                },
          child: Text(l10n.reportSubmit),
        ),
      ],
    );
  }
}
