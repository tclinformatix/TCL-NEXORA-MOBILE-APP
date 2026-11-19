import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salaryAppraisal/salary_increment_models.dart';

import '../helpers/salary_increment_fixtures.dart';

void main() {
  group('SalaryIncrementCurrentSalary.placement', () {
    test('HR\'s answer names where the employee sits today, with ids', () {
      final salary = currentSalary(placement: true);
      final placement = salary.placement!;

      expect(placement.designation?.id, 1);
      expect(placement.designation?.label, 'Engineer');
      expect(placement.salaryStructure?.id, 5);
      expect(placement.salaryStructure?.label, 'Junior');
      expect(placement.workingLocation?.id, 7);
      expect(placement.workingLocation?.label, 'Dhaka');
      expect(placement.department?.id, 9);
      expect(placement.department?.label, 'Civil');
    });

    test('the other endpoints send none', () {
      expect(currentSalary().placement, isNull);
    });

    test('an employee with no department leaves that one empty', () {
      final json = currentSalaryJson()
        ..['current_placement'] = <String, dynamic>{
          'designation': {'id': 1, 'title': 'Engineer'},
          'salary_structure': {'id': 5, 'structure_name': 'Junior'},
          'working_location': {'id': 7, 'name': 'Dhaka'},
          'department': null,
        };

      final placement = SalaryIncrementCurrentSalary.fromJson(json).placement!;

      expect(placement.department, isNull);
      expect(placement.designation?.id, 1);
    });

    test(
      'the assignment\'s structure stands in when the placement has none',
      () {
        final json = currentSalaryJson()
          ..['current_placement'] = <String, dynamic>{
            'designation': {'id': 1, 'title': 'Engineer'},
            'salary_structure': null,
            'working_location': {'id': 7, 'name': 'Dhaka'},
            'department': {'id': 9, 'name': 'Civil'},
          }
          ..['salary_structure'] = {'id': 6, 'structure_name': 'Senior'};

        final placement = SalaryIncrementCurrentSalary.fromJson(
          json,
        ).placement!;

        expect(placement.salaryStructure?.id, 6);
        expect(placement.salaryStructure?.label, 'Senior');
      },
    );

    test('the salary figures are read as before', () {
      final salary = currentSalary(placement: true);

      expect(salary.amount, 40000);
      expect(salary.structureName, 'Junior');
    });
  });
}
