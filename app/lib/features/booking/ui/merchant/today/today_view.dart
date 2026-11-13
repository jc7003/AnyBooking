import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/routes.dart';
import '../../../../../core/error/error_messages.dart';
import '../../../../../core/format/date_text.dart';
import '../../../../../core/time/clock.dart';
import '../../../../../core/time/shop_time.dart';
import '../../../../../core/widgets/async_widgets.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../shop/domain/business_hours.dart';
import '../../../domain/booking.dart';
import '../../../domain/day_timeline.dart';
import '../../booking_text.dart';
import '../../reason_dialog.dart';
import '../../../../calendar_sync/ui/calendar_ask.dart';
import 'today_view_model.dart';
import '../../../../notifications/ui/bell/notification_bell.dart';

/// M02 今日（/merchant/today）
class TodayView extends ConsumerStatefulWidget {
  const TodayView({super.key});

  @override
  ConsumerState<TodayView> createState() => _TodayViewState();
}

class _TodayViewState extends ConsumerState<TodayView> {
  late final AppLifecycleListener _lifecycle;

  /// 倒數每分鐘更新一次
  Timer? _ticker;

  TodayViewModel get _viewModel => ref.read(todayViewModelProvider.notifier);

  Future<void> _confirm(String bookingId) async {
    if (await _viewModel.confirm(bookingId) && mounted) {
      await askCalendarSyncIfNeeded(context, ref);
    }
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => _viewModel.refresh());
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _reject(Booking booking) async {
    final l10n = AppLocalizations.of(context);
    final reason = await showReasonDialog(
      context,
      title: l10n.merchantRejectTitle,
      label: l10n.merchantReasonOptional,
      confirmLabel: l10n.merchantReject,
      dismissLabel: l10n.dialogBack,
    );
    if (reason != null) await _viewModel.reject(booking.id, reason);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(todayViewModelProvider);
    final now = ref.watch(clockProvider)();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(switch (async.value?.today) {
          final today? => l10n.todayTitle(dateWithWeekday(today, l10n)),
          null => l10n.navToday,
        }),
        actions: const [NotificationBell()],
      ),
      body: switch (async) {
        // 重新查詢時保留原本的畫面（帶著舊資料的讀取中／錯誤）
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: _viewModel.refresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (value.error case final error?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    error.message(l10n),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              _Header(l10n.todayPendingHeader(value.pending.length)),
              if (value.pending.isEmpty)
                _Empty(l10n.todayPendingEmpty)
              else
                for (final b in value.pending)
                  _PendingCard(
                    booking: b,
                    customerName:
                        value.customerNames[b.customerId] ??
                        l10n.customerUnknown,
                    now: now,
                    busy: value.busyIds.contains(b.id),
                    onTap: () =>
                        context.push(Routes.merchantBookingDetail(b.id)),
                    onConfirm: () => _confirm(b.id),
                    onReject: () => _reject(b),
                  ),
              _Header(l10n.todayScheduleHeader),
              if (value.timeline.isEmpty)
                _Empty(l10n.todayScheduleEmpty)
              else
                for (final item in value.timeline)
                  switch (item) {
                    TimelineBooking(:final booking) => ListTile(
                      key: Key('timeline.${booking.id}'),
                      leading: Text(
                        hm(inShopTime(booking.startsAt, value.shop.timezone)),
                        style: theme.textTheme.titleSmall,
                      ),
                      title: Text(
                        '${value.customerNames[booking.customerId] ?? l10n.customerUnknown}'
                        ' · ${booking.serviceName}',
                      ),
                      onTap: () => context.push(
                        Routes.merchantBookingDetail(booking.id),
                      ),
                    ),
                    TimelineBreak(:final startMinute, :final endMinute) =>
                      ListTile(
                        leading: Text(
                          formatMinutes(startMinute),
                          style: theme.textTheme.titleSmall,
                        ),
                        title: Text(
                          l10n.todayBreak(formatMinutes(endMinute)),
                          style: TextStyle(color: theme.colorScheme.outline),
                        ),
                      ),
                  },
            ],
          ),
        ),
        AsyncError(:final error) => LoadErrorView(
          error: error,
          onRetry: () => ref.invalidate(todayViewModelProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({
    required this.booking,
    required this.customerName,
    required this.now,
    required this.busy,
    required this.onTap,
    required this.onConfirm,
    required this.onReject,
  });

  final Booking booking;
  final String customerName;
  final DateTime now;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onConfirm;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final start = inShopTime(booking.startsAt, booking.timezone);
    final left = booking.expiresAt!.difference(now);
    return Card(
      key: Key('pending.${booking.id}'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$customerName · ${booking.serviceName}'),
              Text(dateTimeText(start, l10n)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.todayRemaining(remainingText(left, l10n)),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  if (busy)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: ButtonSpinner(),
                    )
                  else ...[
                    TextButton(
                      key: Key('pending.${booking.id}.reject'),
                      onPressed: onReject,
                      child: Text(l10n.merchantReject),
                    ),
                    FilledButton(
                      key: Key('pending.${booking.id}.confirm'),
                      onPressed: onConfirm,
                      child: Text(l10n.merchantConfirm),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.outline),
    ),
  );
}
