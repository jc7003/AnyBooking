import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/routes.dart';

import '../../../../../core/error/error_messages.dart';
import '../../../../../core/format/date_text.dart';
import '../../../../../core/format/duration_text.dart';
import '../../../../../core/time/clock.dart';
import '../../../../../core/time/shop_time.dart';
import '../../../../../core/widgets/async_widgets.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../domain/booking.dart';
import '../../../domain/booking_rules.dart';
import '../../booking_text.dart';
import '../../booking_tile.dart';
import '../../reason_dialog.dart';
import '../../../../calendar_sync/ui/calendar_ask.dart';
import 'merchant_booking_detail_view_model.dart';

/// M04 預約詳情（店家，/merchant/bookings/:id）
class MerchantBookingDetailView extends ConsumerWidget {
  const MerchantBookingDetailView({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = merchantBookingDetailViewModelProvider(bookingId);
    final async = ref.watch(provider);
    final now = ref.watch(clockProvider)();
    final viewModel = ref.read(provider.notifier);

    Future<void> reject() async {
      final reason = await showReasonDialog(
        context,
        title: l10n.merchantRejectTitle,
        label: l10n.merchantReasonOptional,
        confirmLabel: l10n.merchantReject,
        dismissLabel: l10n.dialogBack,
      );
      if (reason != null) await viewModel.reject(reason);
    }

    Future<void> cancel() async {
      final reason = await showReasonDialog(
        context,
        title: l10n.merchantCancelTitle,
        label: l10n.merchantReasonRequired,
        confirmLabel: l10n.bookingCancelConfirm,
        dismissLabel: l10n.dialogBack,
        required: true,
      );
      if (reason != null) await viewModel.cancel(reason);
    }

    Future<void> confirm() async {
      if (await viewModel.confirm() && context.mounted) {
        await askCalendarSyncIfNeeded(context, ref);
      }
    }

    Future<void> openChat() async {
      final id = await viewModel.openChat();
      if (id != null && context.mounted) {
        await context.push(Routes.chat(id));
      }
    }

    Future<void> markNoShow() async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(l10n.merchantNoShowConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.dialogBack),
            ),
            FilledButton(
              key: const Key('noShow.confirm'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.merchantMarkNoShow),
            ),
          ],
        ),
      );
      if (ok == true) await viewModel.markNoShow();
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookingDetailTitle)),
      body: switch (async) {
        // 重新查詢時保留原本的畫面（帶著舊資料的讀取中／錯誤）
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: _Body(
            state: value,
            now: now,
            onConfirm: confirm,
            onReject: reject,
            onCancel: cancel,
            onNoShow: markNoShow,
            onMessage: openChat,
          ),
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(provider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.state,
    required this.now,
    required this.onConfirm,
    required this.onReject,
    required this.onCancel,
    required this.onNoShow,
    required this.onMessage,
  });

  final MerchantBookingDetailState state;
  final DateTime now;
  final VoidCallback onConfirm;
  final VoidCallback onReject;
  final VoidCallback onCancel;
  final VoidCallback onNoShow;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final b = state.booking;
    DateTime local(DateTime t) => inShopTime(t, b.timezone);

    Widget pad(Widget child) =>
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: child);

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        ListTile(
          title: Text(
            state.customerName ?? l10n.customerUnknown,
            style: theme.textTheme.titleLarge,
          ),
          trailing: BookingStatusChip(status: b.status),
        ),
        if (_statusDetail(b, now, l10n) case final detail?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(detail),
          ),
        const Divider(height: 24),
        ListTile(
          leading: const Icon(Icons.content_cut),
          title: Text(
            [
              l10n.slotServiceTitle(
                b.serviceName,
                durationText(b.durationMinutes, l10n),
              ),
              if (b.price case final price?) l10n.priceTwd(price),
            ].join(' · '),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.schedule),
          title: Text(dateTimeText(local(b.startsAt), l10n)),
        ),
        ListTile(
          leading: const Icon(Icons.notes),
          title: Text(b.customerNote ?? l10n.merchantNoNote),
        ),
        if (state.error case final error?)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              error.message(l10n),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        if (state.isBusy)
          const Center(child: ButtonSpinner())
        else ...[
          if (canMerchantRespond(b, now)) ...[
            pad(
              FilledButton(
                key: const Key('merchantDetail.confirm'),
                onPressed: onConfirm,
                child: Text(l10n.merchantConfirm),
              ),
            ),
            pad(
              OutlinedButton(
                key: const Key('merchantDetail.reject'),
                onPressed: onReject,
                child: Text(l10n.merchantReject),
              ),
            ),
          ],
          if (canMerchantCancel(b, now))
            pad(
              OutlinedButton(
                key: const Key('merchantDetail.cancel'),
                onPressed: onCancel,
                child: Text(l10n.bookingCancel),
              ),
            ),
          if (canMarkNoShow(b, now))
            pad(
              OutlinedButton(
                key: const Key('merchantDetail.noShow'),
                onPressed: onNoShow,
                child: Text(l10n.merchantMarkNoShow),
              ),
            ),
          pad(
            OutlinedButton.icon(
              key: const Key('merchantDetail.message'),
              onPressed: onMessage,
              icon: const Icon(Icons.chat_bubble_outline),
              label: Text(l10n.chatSendMessage),
            ),
          ),
        ],
      ],
    );
  }

  static String? _statusDetail(Booking b, DateTime now, AppLocalizations l10n) {
    final reason = b.cancelReason;
    return switch (b.status) {
      BookingStatus.pending => switch (b.expiresAt) {
        final expires? when now.isBefore(expires) => l10n.merchantPendingDetail(
          remainingText(expires.difference(now), l10n),
          dateTimeText(inShopTime(expires, b.timezone), l10n),
        ),
        _ => null,
      },
      BookingStatus.rejected || BookingStatus.cancelled =>
        reason == null ? null : l10n.merchantReasonLabel(reason),
      _ => null,
    };
  }
}
