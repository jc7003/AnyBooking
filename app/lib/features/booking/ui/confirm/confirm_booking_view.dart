import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/format/duration_text.dart';
import '../../../../core/time/shop_time.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/booking_draft.dart';
import 'confirm_booking_view_model.dart';

/// C05 確認預約（/shops/:shopId/book/confirm）
class ConfirmBookingView extends ConsumerStatefulWidget {
  const ConfirmBookingView({super.key, required this.draft});

  final BookingDraft draft;

  @override
  ConsumerState<ConfirmBookingView> createState() => _ConfirmBookingViewState();
}

class _ConfirmBookingViewState extends ConsumerState<ConfirmBookingView> {
  final _note = TextEditingController();

  ConfirmBookingViewModelProvider get _provider =>
      confirmBookingViewModelProvider(widget.draft);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final booking = await ref.read(_provider.notifier).submit(_note.text);
    if (!mounted) return;
    if (booking != null) {
      context.go(Routes.bookingSubmitted(booking.id));
      return;
    }
    final error = ref.read(_provider).value?.error;
    if (error == null || !returnsToSlotPicker(error)) return;
    // 時段已不能用：提示後回到 C04，C04 會重新查詢
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(error.message(l10n)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.confirmBackToSlots),
          ),
        ],
      ),
    );
    if (mounted) context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(_provider);
    final draft = widget.draft;
    DateTime local(DateTime t) => inShopTime(t, draft.shop.timezone);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.confirmTitle)),
      body: switch (async) {
        AsyncData(:final value) => SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              _Row(label: l10n.confirmShop, value: draft.shop.name),
              _Row(
                label: l10n.confirmService,
                value: l10n.slotServiceTitle(
                  draft.service.name,
                  durationText(draft.service.durationMinutes, l10n),
                ),
              ),
              _Row(
                label: l10n.confirmTime,
                value: dateTimeText(local(draft.slot.startsAt), l10n),
              ),
              if (draft.service.price case final price?)
                _Row(label: l10n.confirmPrice, value: l10n.priceTwd(price)),
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  key: const Key('confirm.note'),
                  controller: _note,
                  maxLength: customerNoteMaxLength,
                  maxLines: 3,
                  minLines: 1,
                  decoration: InputDecoration(
                    labelText: l10n.confirmNoteLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(
                  l10n.confirmRuleHint(
                    dateTimeText(local(value.confirmDeadline), l10n),
                  ),
                ),
              ),
              if (value.error case final error?)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    error.message(l10n),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                  key: const Key('confirm.submit'),
                  onPressed: value.isSubmitting ? null : _submit,
                  child: value.isSubmitting
                      ? const ButtonSpinner()
                      : Text(l10n.confirmSubmit),
                ),
              ),
            ],
          ),
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(_provider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    title: Text(label, style: Theme.of(context).textTheme.bodySmall),
    subtitle: Text(value, style: Theme.of(context).textTheme.bodyLarge),
  );
}
