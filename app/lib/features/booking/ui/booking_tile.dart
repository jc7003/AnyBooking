import 'package:flutter/material.dart';

import '../../../core/format/date_text.dart';
import '../../../core/time/shop_time.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/booking.dart';
import 'booking_text.dart';

/// 預約列表的一列：標題、服務與時間（店家時區）、狀態
class BookingTile extends StatelessWidget {
  const BookingTile({
    super.key,
    required this.booking,
    required this.title,
    required this.onTap,
  });

  final Booking booking;

  /// 客人端顯示店名、店家端顯示客人名稱
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final start = inShopTime(booking.startsAt, booking.timezone);
    return ListTile(
      key: Key('booking.${booking.id}'),
      title: Text(title),
      subtitle: Text('${booking.serviceName} · ${dateTimeText(start, l10n)}'),
      trailing: BookingStatusChip(status: booking.status),
      onTap: onTap,
    );
  }
}

class BookingStatusChip extends StatelessWidget {
  const BookingStatusChip({super.key, required this.status});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      BookingStatus.pending => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      BookingStatus.confirmed => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      _ => (colors.surfaceContainerHighest, colors.onSurfaceVariant),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          bookingStatusLabel(status, AppLocalizations.of(context)),
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: foreground),
        ),
      ),
    );
  }
}
