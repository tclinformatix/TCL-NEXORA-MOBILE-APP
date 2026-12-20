import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:nexora/utils/date_formats.dart';

void main() {
  final moment = DateTime(2026, 3, 9, 14, 5);

  test('formats as a new DateFormat would', () {
    for (final pattern in [
      'dd MMM yyyy',
      'dd/MM/yyyy',
      'dd MMM yyyy, hh:mm a',
      'MMMM yyyy',
    ]) {
      expect(
        dateFormat(pattern).format(moment),
        DateFormat(pattern).format(moment),
      );
    }
  });

  test('the same pattern gives the same object', () {
    expect(dateFormat('dd MMM yyyy'), same(dateFormat('dd MMM yyyy')));
    expect(dateFormat('dd MMM yyyy'), isNot(same(dateFormat('dd-MM-yyyy'))));
  });
}
