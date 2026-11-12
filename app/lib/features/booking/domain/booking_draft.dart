import '../../shop/domain/service.dart';
import '../../shop/domain/shop.dart';
import 'slots.dart';

/// C04 選好的時段，帶到 C05 確認預約
class BookingDraft {
  const BookingDraft({
    required this.shop,
    required this.service,
    required this.slot,
  });

  final Shop shop;
  final Service service;
  final TimeSlot slot;
}
