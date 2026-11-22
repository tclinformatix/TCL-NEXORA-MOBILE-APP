import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/utils/exit_date_utils.dart';

void main() {
  group('exit date helpers', () {
    test('the exit date is the day after the last working day', () {
      expect(
        exitDateForLastWorkingDay(DateTime(2026, 8, 4)),
        DateTime(2026, 8, 5),
      );
    });

    test('the last working day is the day before the exit date', () {
      expect(
        lastWorkingDayForExitDate(DateTime(2026, 8, 5)),
        DateTime(2026, 8, 4),
      );
    });

    test('they cross month and year ends', () {
      expect(
        exitDateForLastWorkingDay(DateTime(2026, 8, 31)),
        DateTime(2026, 9, 1),
      );
      expect(
        exitDateForLastWorkingDay(DateTime(2026, 12, 31)),
        DateTime(2027, 1, 1),
      );
      expect(
        lastWorkingDayForExitDate(DateTime(2026, 3, 1)),
        DateTime(2026, 2, 28),
      );
    });

    test('a time of day is dropped', () {
      expect(
        exitDateForLastWorkingDay(DateTime(2026, 8, 4, 18, 30)),
        DateTime(2026, 8, 5),
      );
    });
  });
}
