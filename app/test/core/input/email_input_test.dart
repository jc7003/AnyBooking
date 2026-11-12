import 'package:anybooking/core/input/email_input.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String type(String text) {
  var value = TextEditingValue.empty;
  final input = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );
  value = input;
  for (final f in emailInputFormatters) {
    value = f.formatEditUpdate(TextEditingValue.empty, value);
  }
  return value.text;
}

void main() {
  test('keeps characters used in email addresses', () {
    expect(
      type('Owen.Chen_01+test%x-y@any-booking.page'),
      'Owen.Chen_01+test%x-y@any-booking.page',
    );
  });

  test('drops Chinese, full-width characters and spaces', () {
    expect(type('王小明 a@b.c'), 'a@b.c');
    expect(type('ａ＠ｂ．ｃ'), '');
    expect(type(' a @ b '), 'a@b');
  });
}
