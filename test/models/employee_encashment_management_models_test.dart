import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_encashment_management_models.dart';

// Payloads copied from lib/screens/leaveManagement/employee_encashment_management_doc.txt.
void main() {
  group('EmployeeEncashmentUtilsResponse', () {
    test('parses the static response (companies and statuses)', () {
      final response = EmployeeEncashmentUtilsResponse.fromJson({
        'companies': [
          {
            'id': 1,
            'name': 'Tanvir Constructions Limited',
            'short_name': 'TCL',
          },
        ],
        'status': {
          'Draft': 'Draft',
          'Pending': 'Pending',
          'Approved': 'Approved',
          'Rejected': 'Rejected',
          'Cancelled': 'Cancelled',
        },
      });

      expect(response.companies.single.id, 1);
      expect(response.companies.single.name, 'Tanvir Constructions Limited');
      expect(response.statuses.keys, [
        'Draft',
        'Pending',
        'Approved',
        'Rejected',
        'Cancelled',
      ]);
      expect(response.employees, isNull);
      expect(response.encashable, isNull);
    });

    test('parses the paginated employees and keeps the next-page params', () {
      final response = EmployeeEncashmentUtilsResponse.fromJson({
        'employees': {
          'count': 353,
          'next':
              'http://localhost:8000/api/service_leave_management/leave-encashment-management/utils/?employee=true&employees_page=2&company_id=1',
          'results': [
            {
              'employee_id': 'TCL99999',
              'employee_first_name': 'TCL',
              'employee_middle_name': 'Informatix',
              'employee_last_name': 'Ltd Admin',
              'employee_department__name': 'test 4',
              'employee_designation__title': 'test-1',
            },
          ],
        },
      });

      final employees = response.employees!;
      expect(employees.count, 353);
      expect(employees.hasMore, isTrue);
      expect(employees.nextPageQueryParams, {
        'employee': 'true',
        'employees_page': '2',
        'company_id': '1',
      });
      expect(employees.results.single.employeeId, 'TCL99999');
      expect(
        employees.results.single.displayName,
        'TCL Informatix Ltd Admin (TCL99999)',
      );
      expect(employees.results.single.departmentName, 'test 4');
    });

    test('parses the encashable response', () {
      final response = EmployeeEncashmentUtilsResponse.fromJson({
        'encashable': {
          'year': 2026,
          'earned_leave_policy': {'id': 4, 'leave_type': 'Earned Leave'},
          'eligibility_months_required': 12,
          'months_of_service': 8,
          'earned_leave_balance': 0,
          'pending_leave_days': 0,
          'usable_balance': 0,
          'encashment_percentage': 10.0,
          'max_encashable_days': 0,
          'requests_allowed_per_year': 2,
          'requests_used_this_year': 0,
          'requests_remaining': 2,
          'open_request_id': null,
          'salary_per_day': 5000.0,
          'estimated_max_amount': 0.0,
          'can_encash': false,
          'reasons': ['Earned leave becomes available after 12 months.'],
        },
      });

      final encashable = response.encashable!;
      expect(encashable.canEncash, isFalse);
      expect(encashable.salaryPerDay, 5000);
      expect(encashable.openRequestId, isNull);
      expect(encashable.reasons, [
        'Earned leave becomes available after 12 months.',
      ]);
    });

    test('an empty response is all empty', () {
      final response = EmployeeEncashmentUtilsResponse.fromJson(const {});

      expect(response.companies, isEmpty);
      expect(response.statuses, isEmpty);
      expect(response.employees, isNull);
      expect(response.encashable, isNull);
    });
  });

  group('EmployeeEncashmentHistoryByIdData', () {
    test('reads the employee name from the nested employee details', () {
      final data = EmployeeEncashmentHistoryByIdData.fromJson({
        'model_name': 'LeaveEncashmentRequest',
        'employee_details': {'employee_full_name': 'Md. Masudur Rahman'},
      });

      expect(data.modelName, 'LeaveEncashmentRequest');
      expect(data.employeeName, 'Md. Masudur Rahman');
    });

    test('prefers a flat employee name and tolerates its absence', () {
      expect(
        EmployeeEncashmentHistoryByIdData.fromJson({
          'employee_name': 'Flat Name',
          'employee_details': {'employee_full_name': 'Nested'},
        }).employeeName,
        'Flat Name',
      );
      expect(
        EmployeeEncashmentHistoryByIdData.fromJson(const {}).employeeName,
        isNull,
      );
    });
  });
}
