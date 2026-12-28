import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/leave_policy_models.dart';

void main() {
  test('leave policy list and details parse the documented API shapes', () {
    final list = LeavePolicyListResponseModel.fromJson({
      'count': '1',
      'total_pages': 1,
      'current_page': 1,
      'page_size': 20,
      'next': null,
      'previous': null,
      'results': [
        {
          'id': '7',
          'company': {'id': 1, 'name': 'Example Company'},
          'leave_type': 'Earned Leave',
          'leave_days_per_year': 0,
          'is_paid': true,
          'include_earned_leave': true,
          'is_special_leave': false,
          'is_active': true,
          'created_at': '2026-09-01T13:59:22.555118+06:00',
        },
      ],
    });

    expect(list.count, 1);
    expect(list.results.single.id, 7);
    expect(list.results.single.company.name, 'Example Company');
    expect(list.results.single.includeEarnedLeave, isTrue);

    final details = LeavePolicyDetailModel.fromJson({
      'id': 4,
      'company': '1',
      'company_name': 'Example Company',
      'leave_type': 'Earned Leave',
      'leave_days_per_year': 0,
      'max_carry_forward_percentage': 50,
      'is_paid': true,
      'terms_and_conditions': 'Policy terms',
      'include_holidays': true,
      'is_department_lead_first_signatory': true,
      'is_line_manager_first_signatory': true,
      'skip_line_manager_if_in_signatory': true,
      'skip_department_lead_if_in_signatory': false,
      'include_earned_leave': true,
      'employee_eligibilty': '12',
      'encashment_requests_per_year': 2,
      'number_of_days': 18,
      'leave_earned_for_number_of_days': 1,
      'encashment_policy': '10.00',
      'max_earned_leave_balance': 40,
      'is_special_leave': false,
      'is_active': true,
      'allow_document_upload': false,
      'allow_previous_date': false,
    });

    expect(details.companyId, 1);
    expect(details.maxCarryForwardPercentage, 50);
    expect(details.employeeEligibility, 12);
    expect(details.encashmentPolicy, 10);
    expect(details.isLineManagerFirstSignatory, isTrue);
    expect(details.skipDepartmentLeadIfInSignatory, isFalse);
  });

  test('nullable earned leave settings remain nullable', () {
    final details = LeavePolicyDetailModel.fromJson({
      'id': 1,
      'company': 2,
      'include_earned_leave': false,
      'employee_eligibilty': null,
      'number_of_days': null,
      'leave_earned_for_number_of_days': null,
    });

    expect(details.includeEarnedLeave, isFalse);
    expect(details.employeeEligibility, isNull);
    expect(details.numberOfDays, isNull);
    expect(details.leaveEarnedForNumberOfDays, isNull);
  });
}
