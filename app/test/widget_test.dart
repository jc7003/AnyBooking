import 'package:flutter_test/flutter_test.dart';

import 'package:anybooking/app/app.dart';

void main() {
  testWidgets('app shell renders', (tester) async {
    await tester.pumpWidget(const AnyBookingApp());
    expect(find.textContaining('AnyBooking'), findsOneWidget);
  });
}
