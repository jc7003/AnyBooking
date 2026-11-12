import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/routes.dart';
import '../../../../../core/format/date_text.dart';
import '../../../../../core/widgets/async_widgets.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../domain/booking.dart';
import '../../booking_tile.dart';
import 'merchant_bookings_view_model.dart';

/// M03 預約列表（/merchant/bookings）
class MerchantBookingsView extends ConsumerStatefulWidget {
  const MerchantBookingsView({super.key});

  @override
  ConsumerState<MerchantBookingsView> createState() =>
      _MerchantBookingsViewState();
}

class _MerchantBookingsViewState extends ConsumerState<MerchantBookingsView> {
  late final AppLifecycleListener _lifecycle;

  MerchantBookingsViewModel get _viewModel =>
      ref.read(merchantBookingsViewModelProvider.notifier);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => _viewModel.refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _pickDate(MerchantBookingsState state) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: state.date ?? state.today,
      firstDate: state.today.subtract(const Duration(days: 365)),
      lastDate: state.today.add(const Duration(days: 365)),
    );
    if (picked != null) await _viewModel.setDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(merchantBookingsViewModelProvider);
    final value = async.value;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.navMerchantBookings),
          actions: [
            if (value != null)
              IconButton(
                key: const Key('merchantBookings.pickDate'),
                tooltip: l10n.merchantBookingsFilterDate,
                onPressed: () => _pickDate(value),
                icon: const Icon(Icons.calendar_month),
              ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.merchantBookingsPending),
              Tab(text: l10n.bookingsUpcoming),
              Tab(text: l10n.bookingsPast),
            ],
          ),
        ),
        body: switch (async) {
          AsyncValue(:final value?) => Column(
            children: [
              if (async.isLoading) const LinearProgressIndicator(),
              if (value.date case final date?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: InputChip(
                    key: const Key('merchantBookings.dateChip'),
                    label: Text(dateWithWeekday(date, l10n)),
                    onDeleted: () => _viewModel.setDate(null),
                  ),
                ),
              Expanded(
                child: TabBarView(
                  children: [
                    _List(
                      state: value,
                      bookings: value.pending,
                      empty: l10n.todayPendingEmpty,
                    ),
                    _List(
                      state: value,
                      bookings: value.upcoming,
                      empty: l10n.bookingsUpcomingEmpty,
                    ),
                    _List(
                      state: value,
                      bookings: value.past,
                      empty: l10n.bookingsPastEmpty,
                    ),
                  ],
                ),
              ),
            ],
          ),
          AsyncError(:final error) => LoadErrorView(
            error: error,
            onRetry: () => ref.invalidate(merchantBookingsViewModelProvider),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _List extends ConsumerWidget {
  const _List({
    required this.state,
    required this.bookings,
    required this.empty,
  });

  final MerchantBookingsState state;
  final List<Booking> bookings;
  final String empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return RefreshIndicator(
      onRefresh: ref.read(merchantBookingsViewModelProvider.notifier).refresh,
      child: ListView(
        children: [
          if (bookings.isEmpty)
            Padding(
              padding: const EdgeInsets.all(48),
              child: Center(child: Text(empty)),
            ),
          for (final b in bookings)
            BookingTile(
              booking: b,
              title: state.customerNames[b.customerId] ?? l10n.customerUnknown,
              onTap: () => context.push(Routes.merchantBookingDetail(b.id)),
            ),
        ],
      ),
    );
  }
}
