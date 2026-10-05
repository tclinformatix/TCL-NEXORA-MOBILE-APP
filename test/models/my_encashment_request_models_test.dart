import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/my_encashment_request_models.dart';

// Payloads copied from lib/screens/leaveManagement/my_encashment_requests_doc.txt.
void main() {
  group('MyEncashmentUtilsResponse', () {
    test('parses the static response (statuses only)', () {
      final response = MyEncashmentUtilsResponse.fromJson({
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

      expect(response.statuses.keys, [
        'Draft',
        'Pending',
        'Approved',
        'Rejected',
        'Cancelled',
      ]);
      expect(response.encashable, isNull);
    });

    test('parses the encashable response', () {
      final response = MyEncashmentUtilsResponse.fromJson({
        'encashable': {
          'year': 2026,
          'earned_leave_policy': {'id': 4, 'leave_type': 'Earned Leave'},
          'eligibility_months_required': 12,
          'months_of_service': 8,
          'earned_leave_balance': 0,
          'pending_leave_days': 0,
          'usable_balance': 13,
          'encashment_percentage': 10.0,
          'max_encashable_days': 1,
          'requests_allowed_per_year': 2,
          'requests_used_this_year': 0,
          'requests_remaining': 2,
          'open_request_id': 5,
          'salary_per_day': 4000.0,
          'estimated_max_amount': 4000.0,
          'can_encash': false,
          'reasons': ['An encashment request is already in Draft status.', ''],
        },
      });

      final encashable = response.encashable!;
      expect(encashable.year, 2026);
      expect(encashable.earnedLeavePolicyId, 4);
      expect(encashable.leaveType, 'Earned Leave');
      expect(encashable.usableBalance, 13);
      expect(encashable.maxEncashableDays, 1);
      expect(encashable.requestsRemaining, 2);
      expect(encashable.openRequestId, 5);
      expect(encashable.canEncash, isFalse);
      // Blank reasons are dropped.
      expect(encashable.reasons, [
        'An encashment request is already in Draft status.',
      ]);
      expect(encashable.amountFor(2), 8000);
    });

    test('tolerates a missing policy and open request', () {
      final encashable = MyEncashableModel.fromJson({
        'year': '2026',
        'earned_leave_policy': null,
        'open_request_id': null,
      });

      expect(encashable.year, 2026);
      expect(encashable.earnedLeavePolicyId, isNull);
      expect(encashable.leaveType, 'Earned Leave');
      expect(encashable.openRequestId, isNull);
      expect(encashable.canEncash, isFalse);
      expect(encashable.reasons, isEmpty);
    });
  });

  group('MyEncashmentListResponse', () {
    test('parses a page, reading the amount from its string form', () {
      final response = MyEncashmentListResponse.fromJson({
        'count': 2,
        'total_pages': 1,
        'current_page': 1,
        'page_size': 20,
        'next': null,
        'previous': null,
        'results': [
          {
            'id': 6,
            'employee_details': {
              'employee_id': 'TCL10002',
              'employee_full_name': 'Md. Masudur Rahman',
              'employee_status': 'Active',
              'employee_department_name': 'Top Management',
              'employee_designation_name': 'Director',
            },
            'number_of_days_requested': 1,
            'total_amount_encashed': '1250.50',
            'status': 'Pending',
            'status_display': 'Pending',
            'created_by_hr': false,
            'created_at': '2026-10-05T17:23:15.551103+06:00',
            'can_edit': false,
            'can_cancel': false,
          },
        ],
      });

      expect(response.count, 2);
      expect(response.totalPages, 1);
      final item = response.results.single;
      expect(item.id, 6);
      expect(item.employee.fullName, 'Md. Masudur Rahman');
      expect(item.employee.designation, 'Director');
      expect(item.numberOfDaysRequested, 1);
      expect(item.totalAmountEncashed, 1250.5);
      expect(item.status, 'Pending');
      expect(item.createdAt, isNotNull);
      expect(item.canCancel, isFalse);
    });

    test('an empty or malformed body parses as an empty page', () {
      final response = MyEncashmentListResponse.fromJson(const {});

      expect(response.results, isEmpty);
      expect(response.currentPage, 1);
      expect(response.totalPages, 1);
    });
  });

  group('MyEncashmentDetailModel', () {
    Map<String, dynamic> detailJson({Object? signatories}) => {
      'id': 6,
      'employee_details': {
        'employee_id': 'TCL10002',
        'employee_full_name': 'Md. Masudur Rahman',
        'employee_status': 'Active',
        'employee_department_name': 'Top Management',
        'employee_designation_name': 'Director',
      },
      'number_of_days_requested': 1,
      'total_amount_encashed': '0.00',
      'employee_comments': null,
      'status': 'Pending',
      'status_display': 'Pending',
      'created_by_hr': false,
      'created_at': '2026-10-05T17:23:15.551103+06:00',
      'updated_at': '2026-10-05T17:23:15.551103+06:00',
      'signatory_details': signatories,
      'signatory_history': null,
      'can_edit': false,
      'can_cancel': true,
      'can_submit': false,
    };

    test('parses the signatory layers from the doc sample', () {
      final details = MyEncashmentDetailModel.fromJson(
        detailJson(
          signatories: {
            'success': true,
            'overall_status': 'Pending',
            'final_actor': null,
            'snapshot_status': 'pending',
            'task_type': 'leave_encashment',
            'task_content_type_id': 355,
            'task_object_id': '6',
            'data': {
              '1': [
                {
                  'pk': 1602,
                  'layer_final_status': 'Pending',
                  'sequence_no': 1,
                  'status': 'Pending',
                  'role': 'signatory',
                  'can_approve': false,
                  'can_reject': false,
                  'can_override_approve': false,
                  'can_override_reject': false,
                  'sequence_approver_informtion': {
                    'id': 'TCL99999',
                    'full_name': 'TCL Informatix Admin',
                    'department_name': 'Information and Technology (IT)',
                    'designation_title': 'Head of IT',
                    'comments': '',
                    'layer_status': 'Pending',
                  },
                  'action_by_information': <String, dynamic>{},
                  'action_at': null,
                  'extra_informations': {
                    'original_approver_employee_id': 'TCL99999',
                    'original_approver_name': 'TCL Informatix Admin',
                    'original_approver_company': 'Tanvir Constructions Limited',
                    'original_action_by_employee_id': null,
                    'original_action_by_name': null,
                  },
                },
              ],
            },
          },
        ),
      );

      expect(details.id, 6);
      expect(details.employeeComments, isNull);
      expect(details.canCancel, isTrue);
      expect(details.canSubmit, isFalse);
      expect(details.year, 2026);

      final signatories = details.signatoryDetails!;
      expect(signatories.taskType, 'leave_encashment');
      expect(signatories.taskObjectId, '6');
      expect(signatories.taskContentTypeId, 355);
      expect(signatories.layers.keys, [1]);
      final entry = signatories.layers[1]!.single;
      expect(entry.pk, 1602);
      expect(
        entry.sequenceApproverInformation.fullName,
        'TCL Informatix Admin',
      );
    });

    test('a null signatory_details stays null', () {
      final details = MyEncashmentDetailModel.fromJson(detailJson());

      expect(details.signatoryDetails, isNull);
    });
  });
}
