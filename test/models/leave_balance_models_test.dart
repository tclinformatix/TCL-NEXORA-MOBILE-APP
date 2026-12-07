import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/leave_balance_models.dart';

void main() {
  test('leave balance utils parse company-scoped paginated options', () {
    final utils = LeaveBalanceUtilsModel.fromJson({
      'companies': [
        {'id': 1, 'name': 'Tanvir Constructions Limited', 'short_name': 'TCL'},
      ],
      'leave': {
        'count': 1,
        'next': null,
        'results': [
          {'id': 2, 'leave_type': 'Medical Leave'},
        ],
      },
      'employees': {
        'count': 353,
        'next':
            'https://example.test/utils/?employee=true&employees_page=2&company_id=1',
        'results': [
          {
            'employee_id': 'TCL99999',
            'employee_first_name': 'TCL',
            'employee_middle_name': 'Informatix',
            'employee_last_name': 'Admin',
            'employee_department__name': 'Technology',
            'employee_designation__title': 'Administrator',
          },
        ],
      },
    });

    expect(utils.companies.single.shortName, 'TCL');
    expect(utils.leavePolicies!.results.single.leaveType, 'Medical Leave');
    expect(utils.employees!.count, 353);
    expect(utils.employees!.hasMore, isTrue);
    expect(utils.employees!.nextPageQueryParams?['employees_page'], '2');
    expect(
      utils.employees!.results.single.displayName,
      'TCL Informatix Admin (TCL99999)',
    );
  });

  test('leave balance list and detail parse documented API shapes', () {
    final response = LeaveBalanceListResponseModel.fromJson({
      'count': 1,
      'total_pages': 1,
      'current_page': 1,
      'page_size': 20,
      'next': null,
      'previous': null,
      'results': [
        {
          'id': 3892,
          'employee': {
            'employee_id': 'TCL10126',
            'employee_full_name': 'Syed Saurav Anwar Niloy',
            'employee_designation': 'Junior Software Engineer',
            'employee_department': 'Information and Technology (IT)',
          },
          'leave_policy': {
            'id': 2,
            'leave_type': 'Medical Leave',
            'is_active': true,
          },
          'year': 2025,
          'total_used_days': 0,
          'carry_forward_balance': '0.5',
          'leave_balance': 14,
          'available_balance': 14.5,
          'created_at': '2026-09-24T13:42:07.853425+06:00',
        },
      ],
    });
    final item = response.results.single;

    expect(item.employee.employeeId, 'TCL10126');
    expect(item.leavePolicy.leaveType, 'Medical Leave');
    expect(item.carryForwardBalance, 0.5);
    expect(item.availableBalance, 14.5);

    final details = LeaveBalanceDetailModel.fromJson({
      'id': 2681,
      'company_id': 1,
      'employee': {
        'employee_id': 'TCL10126',
        'employee_full_name': 'Syed Saurav Anwar Niloy',
        'employee_designation': 'Junior Software Engineer',
        'employee_department': 'Information and Technology (IT)',
      },
      'leave_policy': {
        'id': 2,
        'leave_type': 'Medical Leave',
        'leave_days_per_year': 14,
        'max_carry_forward_percentage': 50,
        'include_earned_leave': false,
        'is_special_leave': false,
        'is_active': true,
      },
      'available_balance': 13,
      'year': 2026,
      'total_used_days': 1,
      'leave_balance': 13,
      'carry_forward_balance': 0,
      'created_at': '2026-01-11T16:43:16.855653+06:00',
      'updated_at': '2026-09-27T14:00:59.944428+06:00',
    });

    expect(details.companyId, 1);
    expect(details.leavePolicy.leaveDaysPerYear, 14);
    expect(details.totalUsedDays, 1);
    expect(details.updatedAt, isNotNull);
  });
}
