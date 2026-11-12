import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/format/duration_text.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/service.dart';
import 'services_view_model.dart';

/// 新增／編輯服務的表單（由下往上滑出）
class ServiceFormSheet extends ConsumerStatefulWidget {
  const ServiceFormSheet({super.key, required this.initial});

  final ServiceDraft initial;

  @override
  ConsumerState<ServiceFormSheet> createState() => _ServiceFormSheetState();
}

class _ServiceFormSheetState extends ConsumerState<ServiceFormSheet> {
  late final _name = TextEditingController(text: widget.initial.name);
  late final _price = TextEditingController(text: widget.initial.priceText);
  late final _description = TextEditingController(
    text: widget.initial.description,
  );
  late int _duration = widget.initial.durationMinutes;
  late bool _active = widget.initial.isActive;

  /// 按過儲存後才顯示欄位錯誤
  bool _submitted = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  ServiceDraft get _draft => widget.initial.copyWith(
    name: _name.text,
    priceText: _price.text,
    description: _description.text,
    durationMinutes: _duration,
    isActive: _active,
  );

  ServicesViewModel get _viewModel =>
      ref.read(servicesViewModelProvider.notifier);

  Future<void> _save() async {
    setState(() => _submitted = true);
    final draft = _draft;
    if (!draft.isValid) return;
    final ok = await _viewModel.save(draft);
    if (ok && mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.serviceDeleteConfirm(widget.initial.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await _viewModel.delete(widget.initial.id!);
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(servicesViewModelProvider).value;
    final busy = state?.isBusy ?? false;
    final draft = _draft;
    final isNew = widget.initial.id == null;

    return Padding(
      // 鍵盤出現時把表單往上推
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            isNew ? l10n.serviceNewTitle : l10n.serviceEditTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('serviceForm.name'),
            controller: _name,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.serviceNameLabel,
              errorText: _submitted && draft.nameMissing
                  ? l10n.serviceNameRequired
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            key: const Key('serviceForm.duration'),
            initialValue: _duration,
            decoration: InputDecoration(labelText: l10n.serviceDurationLabel),
            items: [
              for (final minutes in serviceDurationOptions)
                DropdownMenuItem(
                  value: minutes,
                  child: Text(durationText(minutes, l10n)),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _duration = value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('serviceForm.price'),
            controller: _price,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.servicePriceLabel,
              prefixText: 'NT\$ ',
              errorText: _submitted && draft.priceInvalid
                  ? l10n.servicePriceInvalid
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: l10n.serviceDescriptionLabel,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.serviceActiveLabel),
            subtitle: Text(l10n.serviceActiveHint),
            value: _active,
            onChanged: (value) => setState(() => _active = value),
          ),
          if (state?.error case final error?)
            Text(
              error.message(l10n),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (!isNew)
                TextButton(
                  key: const Key('serviceForm.delete'),
                  onPressed: busy ? null : _delete,
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: Text(l10n.delete),
                ),
              const Spacer(),
              FilledButton(
                key: const Key('serviceForm.save'),
                onPressed: busy ? null : _save,
                child: busy ? const ButtonSpinner() : Text(l10n.save),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
