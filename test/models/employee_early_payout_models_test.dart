import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salaryAdvance/employee_early_payout_models.dart';

void main() {
  group('employee option', () {
    test('parses the double-underscored employee fields', () {
      final employee = EarlyPayoutEmployeeOptionModel.fromJson(const {
        'employee__employee_id': 'TCL99999',
        'employee__employee_first_name': 'TCL',
        'employee__employee_middle_name': 'Informatix',
        'employee__employee_last_name': 'Ltd Admin',
      });

      expect(employee.employeeId, 'TCL99999');
      expect(employee.fullName, 'TCL Informatix Ltd Admin');
      expect(employee.displayName, 'TCL Informatix Ltd Admin (TCL99999)');
    });

    test('skips an absent middle name without a double space', () {
      final employee = EarlyPayoutEmployeeOptionModel.fromJson(const {
        'employee__employee_id': 'TCL1',
        'employee__employee_first_name': 'Jane',
        'employee__employee_middle_name': null,
        'employee__employee_last_name': 'Doe',
      });

      expect(employee.fullName, 'Jane Doe');
    });

    test('falls back to the id when there is no name', () {
      final employee = EarlyPayoutEmployeeOptionModel.fromJson(const {
        'employee__employee_id': 'TCL1',
      });

      expect(employee.fullName, '');
      expect(employee.displayName, 'TCL1');
    });
  });

  group('utils employee list', () {
    test('is paginated and keeps the next-page cursor', () {
      final page = parseEarlyPayoutEmployees({
        'employee': {
          'count': 1,
          'next': 'http://x/utils/?employee=true&page=2',
          'results': [
            {'employee__employee_id': 'TCL99999'},
          ],
        },
      })!;

      expect(page.count, 1);
      expect(page.hasMore, isTrue);
      expect(page.nextPageQueryParams?['page'], '2');
      expect(page.results.single.employeeId, 'TCL99999');
    });

    test('is null when the response has no employee entry', () {
      expect(parseEarlyPayoutEmployees(const {}), isNull);
      expect(parseEarlyPayoutEmployees({'employee': 'x'}), isNull);
    });
  });

  group('history module data', () {
    test('reads the model and employee names, flat or nested', () {
      expect(
        EarlyPayoutHistoryByIdData.fromJson(const {
          'model_name': 'Payroll Payment Collection',
          'employee_name': 'TCL Informatix Ltd Admin',
        }).employeeName,
        'TCL Informatix Ltd Admin',
      );
      expect(
        EarlyPayoutHistoryByIdData.fromJson(const {
          'employee_details': {'employee_full_name': 'Nested Name'},
        }).employeeName,
        'Nested Name',
      );
    });

    test('tolerates an empty object', () {
      final data = EarlyPayoutHistoryByIdData.fromJson(const {});

      expect(data.modelName, isNull);
      expect(data.employeeName, isNull);
    });
  });
}
