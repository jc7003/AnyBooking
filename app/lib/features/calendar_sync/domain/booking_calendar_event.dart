import '../../../l10n/app_localizations.dart';
import '../../booking/domain/booking.dart';
import 'calendar_event_data.dart';

/// 預約 → 行事曆事件內容（docs/07 §3.3）。時間不含緩衝。
/// App 內預約連結要等 deep link（M8）完成後再加入備註。
CalendarEventData customerCalendarEvent(Booking b, AppLocalizations l10n) {
  final shop = b.shop;
  return CalendarEventData(
    title: l10n.calendarEventCustomerTitle(b.serviceName, shop?.name ?? ''),
    startsAt: b.startsAt,
    endsAt: b.endsAt,
    location: shop?.address,
    description: switch (shop?.phone) {
      final phone? when phone.isNotEmpty => l10n.calendarEventPhone(phone),
      _ => null,
    },
    reminders: const [Duration(hours: 1)],
  );
}

CalendarEventData merchantCalendarEvent(
  Booking b,
  String? customerName,
  AppLocalizations l10n,
) => CalendarEventData(
  title: l10n.calendarEventMerchantTitle(
    b.serviceName,
    customerName == null || customerName.isEmpty
        ? l10n.customerUnknown
        : customerName,
  ),
  startsAt: b.startsAt,
  endsAt: b.endsAt,
  description: switch (b.customerNote) {
    final note? when note.isNotEmpty => l10n.calendarEventNote(note),
    _ => null,
  },
);
