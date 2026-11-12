import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/booking.dart';
import '../booking_tile.dart';
import 'my_bookings_view_model.dart';

/// C07 我的預約（/bookings）
class MyBookingsView extends ConsumerStatefulWidget {
  const MyBookingsView({super.key});

  @override
  ConsumerState<MyBookingsView> createState() => _MyBookingsViewState();
}

class _MyBookingsViewState extends ConsumerState<MyBookingsView> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(myBookingsProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(myBookingsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.navMyBookings),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.bookingsUpcoming),
              Tab(text: l10n.bookingsPast),
            ],
          ),
        ),
        body: switch (async) {
          // 重新查詢時保留原本的畫面（帶著舊資料的讀取中／錯誤）
          AsyncValue(:final value?) => TabBarView(
            children: [
              _List(
                bookings: value.upcoming,
                empty: l10n.bookingsUpcomingEmpty,
              ),
              _List(bookings: value.past, empty: l10n.bookingsPastEmpty),
            ],
          ),
          AsyncError(:final error) => LoadErrorView(
            error: error,
            onRetry: () => ref.invalidate(myBookingsProvider),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _List extends ConsumerWidget {
  const _List({required this.bookings, required this.empty});

  final List<Booking> bookings;
  final String empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () => ref.refresh(myBookingsProvider.future),
      child: bookings.isEmpty
          // 空的時候也要能下拉重新整理
          ? ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(48),
                  child: Center(child: Text(empty)),
                ),
              ],
            )
          : ListView(
              children: [
                for (final b in bookings)
                  BookingTile(
                    booking: b,
                    title: b.shop?.name ?? '',
                    onTap: () => context.push(Routes.bookingDetail(b.id)),
                  ),
              ],
            ),
    );
  }
}
