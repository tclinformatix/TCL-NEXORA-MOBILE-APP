import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/utils/name_utils.dart';

void main() {
  group('getInitials', () {
    test('uses the first and last words', () {
      expect(getInitials('TCL Informatix Ltd Admin'), 'TA');
    });

    test('handles a single name and surrounding whitespace', () {
      expect(getInitials('  tanvir  '), 'T');
    });

    test('handles missing names', () {
      expect(getInitials(null), '');
      expect(getInitials('   '), '');
    });

    test('respects a single-character limit', () {
      expect(getInitials('Tanvir Ahmed', maxCharacters: 1), 'T');
    });
  });
}
