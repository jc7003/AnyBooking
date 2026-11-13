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
import '../../../calendar_sync/data/calendar_sync_controller.dart';
import '../../../calendar_sync/domain/calendar_rules.dart';
import '../../../calendar_sync/ui/calendar_ask.dart';
import '../../domain/booking.dart';
import '../../domain/booking_rules.dart';
import '../booking_text.dart';
import '../booking_tile.dart';
import '../reason_dialog.dart';
import 'booking_detail_view_model.dart';

/// C08 預約詳情（客人，/bookings/:id）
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
    final l10n = AppLocalizations.of(context);
    final reason = await showReasonDialog(
      context,
      title: l10n.bookingCancelTitle,
      label: l10n.bookingCancelReasonOptional,
      confirmLabel: l10n.bookingCancelConfirm,
      dismissLabel: l10n.bookingCancelKeep,
    );
    if (reason == null || !mounted) return;
    await ref.read(_provider.notifier).cancel(reason);
  }

  Future<void> _openChat() async {
    final id = await ref.read(_provider.notifier).openChat();
    if (id != null && mounted) unawaited(context.push(Routes.chat(id)));
  }

  Future<void> _addToCalendar() async {
    final added = await ref.read(_provider.notifier).addToCalendar();
    if (!mounted) return;
    if (!added) return showCalendarPermissionDenied(context, ref);
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.bookingAddedToCalendar)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(_provider);
    final now = ref.watch(clockProvider)();
    // 對照表讀取中先不顯示「加入行事曆」
    final calendarEntries = ref.watch(calendarSyncEntriesProvider).value;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookingDetailTitle)),
      body: switch (async) {
        // 重新查詢時保留原本的畫面（帶著舊資料的讀取中／錯誤）
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(_provider.future),
          child: _Body(
            state: value,
            now: now,
            canAddToCalendar:
                calendarEntries != null &&
                canAddToCalendar(
                  value.booking,
                  calendarEntries[widget.bookingId],
                  now,
                ),
            onAddToCalendar: _addToCalendar,
            onMessage: _openChat,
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
    required this.canAddToCalendar,
    required this.onAddToCalendar,
    required this.onMessage,
    required this.onCancel,
    required this.onOpenMap,
    required this.onDial,
    required this.onBookAgain,
  });

  final BookingDetailState state;
  final DateTime now;
  final bool canAddToCalendar;
  final VoidCallback onAddToCalendar;
  final VoidCallback onMessage;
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
      if (canAddToCalendar)
        pad(
          OutlinedButton.icon(
            key: const Key('detail.addToCalendar'),
            onPressed: onAddToCalendar,
            icon: const Icon(Icons.event_available_outlined),
            label: Text(l10n.bookingAddToCalendar),
          ),
        ),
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
      pad(
        OutlinedButton.icon(
          key: const Key('detail.message'),
          onPressed: onMessage,
          icon: const Icon(Icons.chat_bubble_outline),
          label: Text(l10n.chatSendMessage),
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
