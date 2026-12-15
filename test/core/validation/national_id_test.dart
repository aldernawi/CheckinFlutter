import 'package:checkin_flutter/core/validation/national_id.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts exactly 12 digits', () {
    expect(NationalId.isValid('123456789012'), isTrue);
    expect(NationalId.isValid('12345678901'), isFalse);
    expect(NationalId.isValid('1234567890123'), isFalse);
    expect(NationalId.isValid('12345678901a'), isFalse);
  });

  test('converts Arabic digits and removes other characters', () {
    var value = const TextEditingValue(text: '١٢٣-۴۵٦ab7');
    for (final formatter in NationalId.inputFormatters) {
      value = formatter.formatEditUpdate(TextEditingValue.empty, value);
    }
    expect(value.text, '1234567');
  });
}
