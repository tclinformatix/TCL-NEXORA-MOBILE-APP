import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/attendance/my_regularization_request_models.dart';

void main() {
  group('requestable regularization statuses', () {
    const choices = {
      'present': 'Present',
      'absent': 'Absent',
      'late': 'Late',
      'on_leave': 'On Leave',
      'half_day': 'Half Day',
    };

    test('leave and half-day are not offered: they come from a leave '
        'application, not a regularization', () {
      final offered = myRegularizationRequestableChoices(choices);

      expect(offered.map((e) => e.key), ['present', 'absent', 'late']);
      expect(offered.map((e) => e.value), ['Present', 'Absent', 'Late']);
    });

    test('the full map is left alone, so an existing request can still be '
        'labelled', () {
      myRegularizationRequestableChoices(choices);

      expect(choices['on_leave'], 'On Leave');
      expect(choices['half_day'], 'Half Day');
    });

    test('nothing to hide leaves the choices as they were', () {
      final offered = myRegularizationRequestableChoices({
        'present': 'Present',
      });

      expect(offered.single.key, 'present');
    });

    test('an empty map offers nothing', () {
      expect(myRegularizationRequestableChoices(const {}), isEmpty);
    });
  });
}
