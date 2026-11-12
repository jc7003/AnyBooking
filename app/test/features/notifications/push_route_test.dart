import 'package:anybooking/features/notifications/domain/push_route.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app routes are opened as is', () {
    expect(resolvePushRoute('/bookings/b1'), '/bookings/b1');
    expect(resolvePushRoute('/merchant/bookings/b1'), '/merchant/bookings/b1');
    expect(resolvePushRoute('/shops/s1'), '/shops/s1');
  });

  test('conversations open the chat list until M7', () {
    expect(resolvePushRoute('/chats/c1'), '/chats');
  });

  test('missing or external routes are ignored', () {
    expect(resolvePushRoute(null), isNull);
    expect(resolvePushRoute(''), isNull);
    expect(resolvePushRoute('https://example.com'), isNull);
    expect(resolvePushRoute('//example.com'), isNull);
  });
}
