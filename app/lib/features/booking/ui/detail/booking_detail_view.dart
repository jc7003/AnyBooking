import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/format/duration_text.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/time/shop_time.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/booking.dart';
import '../../domain/booking_rules.dart';
import '../booking_text.dart';
import '../booking_tile.dart';
import 'booking_detail_view_model.dart';

/// C08 預約詳情（客人，/bookings/:id）
/// 「傳訊息」在 M7、「加入行事曆」在 M6 加入（docs/09 §2.3）
class BookingDetailView extends ConsumerStatefulWidget {
  const BookingDetailView({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<BookingDetailView> createState() => _BookingDetailViewState();
}

class _BookingDetailViewState extends ConsumerState<BookingDetailView> {
  /// 待確認的倒數每分鐘更新一次
  Timer? _ticker;

  BookingDetailViewModelProvider get _provider =>
      bookingDetailViewModelProvider(widget.bookingId);

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _cancel() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _CancelDialog(),
    );
    if (reason == null || !mounted) return;
    await ref.read(_provider.notifier).cancel(reason);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(_provider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookingDetailTitle)),
      body: switch (async) {
        AsyncData(:final value) => RefreshIndicator(
          onRefresh: () => ref.refresh(_provider.future),
          child: _Body(
            state: value,
            now: now,
            onCancel: _cancel,
            onOpenMap: ref.read(_provider.notifier).openMap,
            onDial: ref.read(_provider.notifier).dial,
            onBookAgain: () => context.push(
              Routes.bookSlot(
                value.booking.shopId,
                serviceId: value.booking.serviceId!,
              ),
            ),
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

class _Body extends StatelessWidget {
  const _Body({
    required this.state,
    required this.now,
    required this.onCancel,
    required this.onOpenMap,
    required this.onDial,
    required this.onBookAgain,
  });

  final BookingDetailState state;
  final DateTime now;
  final VoidCallback onCancel;
  final VoidCallback onOpenMap;
  final VoidCallback onDial;
  final VoidCallback onBookAgain;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final b = state.booking;
    DateTime local(DateTime t) => inShopTime(t, b.timezone);
    final shop = b.shop;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        ListTile(
          title: Text(shop?.name ?? '', style: theme.textTheme.titleLarge),
          trailing: BookingStatusChip(status: b.status),
        ),
        if (_statusDetail(b, now, l10n) case final detail?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(detail),
          ),
        const Divider(height: 24),
        _Info(
          icon: Icons.content_cut,
          text: [
            l10n.slotServiceTitle(
              b.serviceName,
              durationText(b.durationMinutes, l10n),
            ),
            if (b.price case final price?) l10n.priceTwd(price),
          ].join(' · '),
        ),
        _Info(
          icon: Icons.schedule,
          text: dateTimeText(local(b.startsAt), l10n),
        ),
        if (b.customerNote case final note?)
          _Info(icon: Icons.notes, text: note),
        if (shop?.address case final address?)
          _Info(icon: Icons.place_outlined, text: address),
        if (shop?.phone case final phone?)
          _Info(icon: Icons.phone_outlined, text: phone, onTap: onDial),
        if (state.error case final error?)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              error.message(l10n),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        ..._actions(b, l10n),
      ],
    );
  }

  /// docs/09 §2.3 各狀態可用的操作
  List<Widget> _actions(Booking b, AppLocalizations l10n) {
    Widget pad(Widget child) =>
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: child);
    return [
      if (b.status == BookingStatus.confirmed && b.shop?.address != null)
        pad(
          OutlinedButton.icon(
            key: const Key('detail.map'),
            onPressed: onOpenMap,
            icon: const Icon(Icons.directions),
            label: Text(l10n.bookingOpenMap),
          ),
        ),
      if (canBookAgain(b))
        pad(
          FilledButton(
            key: const Key('detail.bookAgain'),
            onPressed: onBookAgain,
            child: Text(
              b.status == BookingStatus.completed
                  ? l10n.bookingBookAgain
                  : l10n.bookingRebook,
            ),
          ),
        ),
      if (canCustomerCancel(b, now))
        pad(
          OutlinedButton(
            key: const Key('detail.cancel'),
            onPressed: state.isBusy ? null : onCancel,
            child: state.isBusy
                ? const ButtonSpinner()
                : Text(l10n.bookingCancel),
          ),
        ),
    ];
  }

  static String? _statusDetail(Booking b, DateTime now, AppLocalizations l10n) {
    DateTime local(DateTime t) => inShopTime(t, b.timezone);
    final reason = b.cancelReason;
    return switch (b.status) {
      BookingStatus.pending => switch (b.expiresAt) {
        final expires? => l10n.bookingPendingDetail(
          remainingText(expires.difference(now), l10n),
          dateTimeText(local(expires), l10n),
        ),
        null => null,
      },
      BookingStatus.confirmed => null,
      BookingStatus.rejected =>
        reason == null
            ? l10n.bookingRejectedDetail
            : l10n.bookingRejectedWithReason(reason),
      BookingStatus.expired => l10n.bookingExpiredDetail,
      BookingStatus.cancelled =>
        b.cancelledBy == BookingActor.customer
            ? l10n.bookingCancelledByMe
            : reason == null
            ? l10n.bookingCancelledByShop
            : l10n.bookingCancelledByShopWithReason(reason),
      BookingStatus.completed || BookingStatus.noShow => null,
    };
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.text, this.onTap});

  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      ListTile(leading: Icon(icon), title: Text(text), onTap: onTap);
}

/// 取消確認：原因選填。按「確定取消」回傳原因（可為空字串），按返回回傳 null
class _CancelDialog extends StatefulWidget {
  const _CancelDialog();

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.bookingCancelTitle),
      content: TextField(
        key: const Key('cancel.reason'),
        controller: _reason,
        decoration: InputDecoration(
          labelText: l10n.bookingCancelReasonOptional,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.bookingCancelKeep),
        ),
        FilledButton(
          key: const Key('cancel.confirm'),
          onPressed: () => Navigator.of(context).pop(_reason.text),
          child: Text(l10n.bookingCancelConfirm),
        ),
      ],
    );
  }
}
