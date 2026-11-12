import 'package:anybooking/core/time/shop_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('inShopTime converts an instant to the shop timezone', () {
    final t = inShopTime(DateTime.utc(2026, 11, 13, 2), 'Asia/Taipei');
    expect([t.month, t.day, t.hour, t.minute], [11, 13, 10, 0]);
  });

  test('shopToday follows the shop timezone, not the device', () {
    // UTC 11/12 16:00 = 台北 11/13 00:00
    expect(
      shopToday(DateTime.utc(2026, 11, 12, 16), 'Asia/Taipei'),
      DateTime(2026, 11, 13),
    );
    expect(
      shopToday(DateTime.utc(2026, 11, 12, 15, 59), 'Asia/Taipei'),
      DateTime(2026, 11, 12),
    );
  });

  test('dateParam is yyyy-MM-dd', () {
    expect(dateParam(DateTime(2027, 2, 3)), '2027-02-03');
  });
}
