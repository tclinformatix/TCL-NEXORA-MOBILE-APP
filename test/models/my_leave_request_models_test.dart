import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/models/leaveManagement/my_leave_request_models.dart';

void main() {
  test('my leave request utils parse static data and the policy list', () {
    final statics = MyLeaveRequestUtilsResponse.fromJson({
      'companies': [
        {'id': 1, 'name': 'Tanvir Constructions Limited', 'short_name': 'TCL'},
      ],
      'status': {'Pending': 'Pending', 'Approved': 'Approved'},
    });
    expect(statics.companies.single.name, 'Tanvir Constructions Limited');
    expect(statics.statuses, {'Pending': 'Pending', 'Approved': 'Approved'});
    expect(statics.leavePolicies, isNull);

    final scoped = MyLeaveRequestUtilsResponse.fromJson({
      'leave': {
        'count': 2,
        'next': null,
        'results': [
          {
            'id': 1,
            'leave_type': 'Casual Leave',
            'terms_and_conditions': '1. Eligibility',
            'leave_days_per_year': 10,
            'allow_document_upload': false,
            'allow_previous_date': false,
          },
          {
            'id': 2,
            'leave_type': 'Medical Leave',
            'terms_and_conditions': '',
            'leave_days_per_year': 14,
            'allow_document_upload': true,
            'allow_previous_date': true,
          },
        ],
      },
    });
    expect(scoped.companies, isEmpty);
    final policies = scoped.leavePolicies!.results;
    expect(policies.map((p) => p.leaveType), ['Casual Leave', 'Medical Leave']);
    expect(policies.first.allowDocumentUpload, isFalse);
    expect(policies.last.allowPreviousDate, isTrue);
  });

  test('employee leave models tolerate self-service payloads', () {
    // No `employee_working_location` on `employee` / `created_by`, and the
    // signatory `approvals` block (deliberately not parsed) is ignored.
    final person = {
      'employee_id': 'TCL99999',
      'employee_full_name': 'TCL Informatix Ltd Admin',
      'employee_designation': 'test-1',
      'employee_department': 'test 4',
    };
    final list = EmployeeLeaveRequestListResponse.fromJson({
      'count': 1,
      'total_pages': 1,
      'current_page': 1,
      'page_size': 20,
      'next': null,
      'previous': null,
      'results': [
        {
          'id': 2247,
          'employee': person,
          'leave_policy': {'id': 2, 'leave_type': 'Medical Leave'},
          'leave_start_date': '2026-09-15',
          'leave_end_date': '2026-09-15',
          'leave_days': 1,
          'status': 'Pending',
          'created_at': '2026-09-14T11:26:06.120438+06:00',
          'created_by': person,
        },
      ],
    });
    final item = list.results.single;
    expect(item.employee.workingLocation, isEmpty);
    expect(item.createdBy.fullName, 'TCL Informatix Ltd Admin');

    final detail = EmployeeLeaveRequestDetailModel.fromJson({
      'id': 2252,
      'employee': person,
      'leave_policy': {
        'id': 1,
        'leave_type': 'Casual Leave',
        'leave_days_per_year': 10,
        'terms_and_conditions': 'terms',
        'include_holidays': true,
        'number_of_days': null,
        'is_special_leave': false,
        'allow_document_upload': false,
        'allow_previous_date': false,
      },
      'leave_start_date': '2026-09-30',
      'leave_end_date': '2026-09-30',
      'leave_days': 1,
      'leave_reason': null,
      'status': 'Pending',
      'created_by': person,
      'documents': [],
      'approvals': [
        {
          'layer_type': 'Line Manager',
          'all_signatories': [
            {'approval_id': 10725, 'status': 'Pending'},
          ],
        },
      ],
      'can_update': true,
      'can_cancel': true,
      'created_at': '2026-09-30T16:09:46.339354+06:00',
    });
    expect(detail.canUpdate, isTrue);
    expect(detail.canCancel, isTrue);
    expect(detail.leaveReason, isEmpty);
    expect(detail.leavePolicy.numberOfDays, isNull);
  });
}
