import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/utils/number_text.dart';

void main() {
  test('drops trailing zeros but keeps the zeros of a whole number', () {
    final expected = {
      0.0: '0',
      -0.0: '0',
      -0.001: '0',
      4.0: '4',
      10.0: '10',
      100.0: '100',
      2.5: '2.5',
      3.25: '3.25',
      10.05: '10.05',
      6.6249: '6.62',
      0.999: '1',
      -1.5: '-1.5',
      -20.0: '-20',
    };
    expected.forEach((value, text) => expect(trimTrailingZeros(value), text));
  });

  test('keeps whole numbers intact with no decimals', () {
    expect(trimTrailingZeros(100, decimals: 0), '100');
    expect(trimTrailingZeros(1.2340, decimals: 4), '1.234');
  });
}
