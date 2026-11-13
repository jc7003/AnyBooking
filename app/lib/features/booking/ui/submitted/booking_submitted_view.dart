import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/format/date_text.dart';
import '../../../../core/time/shop_time.dart';
import '../../../../core/widgets/async_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../calendar_sync/ui/calendar_ask.dart';
import 'booking_submitted_view_model.dart';

/// C06 預約已送出（/bookings/:id/submitted）
/// 第一次預約送出後詢問是否自動加入行事曆（docs/07 §3.1）
class BookingSubmittedView extends ConsumerStatefulWidget {
  const BookingSubmittedView({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<BookingSubmittedView> createState() =>
      _BookingSubmittedViewState();
}

class _BookingSubmittedViewState extends ConsumerState<BookingSubmittedView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) askCalendarSyncIfNeeded(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bookingId = widget.bookingId;
    final l10n = AppLocalizations.of(context);
    final provider = bookingSubmittedProvider(bookingId);
    final async = ref.watch(provider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.submittedTitle),
        automaticallyImplyLeading: false,
      ),
      body: switch (async) {
        AsyncData(value: final booking) => SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 64,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.submittedTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              if (booking.expiresAt case final expires?)
                Text(
                  l10n.submittedWaiting(
                    dateTimeText(inShopTime(expires, booking.timezone), l10n),
                  ),
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 24),
              Card(
                child: ListTile(
                  title: Text(booking.shop?.name ?? ''),
                  subtitle: Text(
                    '${booking.serviceName}\n'
                    '${dateTimeText(inShopTime(booking.startsAt, booking.timezone), l10n)}',
                  ),
                  isThreeLine: true,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('submitted.view'),
                onPressed: () => context.go(Routes.bookingDetail(bookingId)),
                child: Text(l10n.submittedViewBooking),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.go(Routes.home),
                child: Text(l10n.submittedBackHome),
              ),
            ],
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
