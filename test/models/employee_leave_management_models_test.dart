import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';

void main() {
  test('employee leave utils and list responses parse documented shapes', () {
    final utils = EmployeeLeaveUtilsResponse.fromJson({
      'companies': [
        {'id': '1', 'name': 'Example Company', 'short_name': 'EC'},
      ],
      'status': {'Pending': 'Pending', 'Approved': 'Approved'},
      'locations': {
        'count': 1,
        'next': null,
        'results': [
          {'id': 20, 'name': 'Head Office', 'location_code': 'HO-1'},
        ],
      },
      'employees': {
        'count': 1,
        'next': null,
        'results': [
          {
            'employee_id': 'EC100',
            'employee_first_name': 'Ava',
            'employee_middle_name': '',
            'employee_last_name': 'Rahman',
            'employee_department__name': 'Engineering',
            'employee_designation__title': 'Engineer',
          },
        ],
      },
      'leave': {
        'count': 1,
        'next': null,
        'results': [
          {'id': 2, 'leave_type': 'Medical Leave'},
        ],
      },
    });

    expect(utils.companies.single.id, 1);
    expect(utils.locations!.results.single.displayName, 'Head Office (HO-1)');
    expect(utils.employees!.results.single.fullName, 'Ava Rahman');
    expect(utils.leavePolicies!.results.single.leaveType, 'Medical Leave');

    final response = EmployeeLeaveRequestListResponse.fromJson({
      'count': 1,
      'total_pages': 1,
      'current_page': 1,
      'page_size': 20,
      'results': [
        {
          'id': 2248,
          'employee': {
            'employee_id': 'EC100',
            'employee_full_name': 'Ava Rahman',
            'employee_designation': 'Engineer',
            'employee_department': 'Engineering',
            'employee_working_location': 'Head Office',
          },
          'leave_policy': {'id': 2, 'leave_type': 'Medical Leave'},
          'leave_start_date': '2026-09-07',
          'leave_end_date': '2026-09-08',
          'leave_days': '2',
          'status': 'Pending',
          'created_at': '2026-09-14T15:11:07.806243+06:00',
          'created_by': {
            'employee_id': 'ADMIN',
            'employee_full_name': 'System Admin',
          },
        },
      ],
    });

    expect(response.results.single.id, 2248);
    expect(response.results.single.leaveDays, 2);
    expect(response.results.single.employee.workingLocation, 'Head Office');
    expect(response.results.single.createdBy.fullName, 'System Admin');
  });

  test('bulk action response preserves per-request success and failure', () {
    final result = EmployeeLeaveBulkActionResult.fromJson({
      'action': 'reject',
      'total': 2,
      'succeeded': 1,
      'failed': 1,
      'results': [
        {
          'leave_request_id': 2251,
          'employee_id': 'EC100',
          'employee_name': 'Ava Rahman',
          'success': true,
          'message': 'Leave request rejected successfully',
        },
        {
          'leave_request_id': 2252,
          'employee_id': 'EC101',
          'employee_name': 'Noah Islam',
          'success': false,
          'message': 'Request is cancelled',
        },
      ],
    });

    expect(result.action, EmployeeLeaveBulkAction.reject);
    expect(result.succeeded, 1);
    expect(result.failed, 1);
    expect(result.results.first.success, isTrue);
    expect(result.results.last.message, 'Request is cancelled');
  });
}
