import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll_breakdown_models.dart';
import 'package:nexora/models/salaryAdvance/my_early_payout_models.dart';

/// The detail response from the API doc (trimmed of the signatory extras).
Map<String, dynamic> detailJson() => {
  'id': 2,
  'employee': 'TCL99999',
  'employee_id': 'TCL99999',
  'employee_name': 'TCL Informatix Ltd Admin',
  'employee_details': {
    'employee_id': 'TCL99999',
    'employee_full_name': 'TCL Informatix Ltd Admin',
    'company_name': 'Tanvir Constructions Limited',
    'designation': 'test-1',
    'department': 'test 4',
  },
  'payroll_run': 334,
  'payroll_run_name': 'payout test',
  'pay_period_name': 'September 2026',
  'payroll_run_status': 'APPROVED',
  'amount': '0.00',
  'reason': 'fcdsfdsfds98',
  'remarks': 'd98',
  'status': 'APPROVED',
  'payroll_breakdown': {
    'payroll_record_id': 51736,
    'sections': [
      {
        'sequence': 1,
        'key': 'gross_salary',
        'label': 'Gross Salary',
        'kind': 'amount',
        'amount': 150000.0,
      },
      {
        'sequence': 2,
        'key': 'benefits',
        'label': 'Benefits',
        'kind': 'lines',
        'items': [],
        'total': 0.0,
      },
      {
        'sequence': 3,
        'key': 'gross_pay',
        'label': 'Gross Pay',
        'kind': 'amount',
        'amount': 150000.0,
      },
      {
        'sequence': 4,
        'key': 'attendance_deduction',
        'label': 'Attendance Deduction',
        'kind': 'lines',
        'items': [],
        'total': 0.0,
      },
      {
        'sequence': 7,
        'key': 'other_deductions',
        'label': 'Other Deductions',
        'kind': 'lines',
        'items': [
          {
            'key': 'Monthly Tax',
            'label': 'Monthly Tax',
            'amount': 12500.0,
            'group': 'Tax',
            'family': 'tax_deductions',
            'collection_sequence': 3,
            'carried_forward': 0.0,
            'fully_deducted': true,
          },
          {
            'key': 'Paid Outstanding Absent Deduction',
            'label': 'Outstanding Absent Deduction',
            'amount': 137500.0,
            'group': 'Arrears',
            'family': 'outstanding_deductions',
            'carried_forward': 0.0,
            'fully_deducted': true,
          },
        ],
        'total': 150000.0,
      },
      {
        'sequence': 8,
        'key': 'net_wage',
        'label': 'Net Wage',
        'kind': 'amount',
        'amount': 0.0,
      },
      {
        'sequence': 9,
        'key': 'outstanding_this_month',
        'label': 'Carried to Next Period',
        'kind': 'lines',
        'items': [],
        'total': 0.0,
        'description': 'This period\'s salary could not cover these amounts.',
      },
    ],
    'totals': {
      'gross_salary': 150000.0,
      'total_allowance': 0.0,
      'gross_pay': 150000.0,
      'total_deduction': 150000.0,
      'net_wage': 0.0,
    },
    'payment': {
      'is_paid': false,
      'payment_date': null,
      'amount_paid': 0.0,
      'outstanding': 0.0,
      'payment_status': 'UNPAID',
    },
  },
  'approved_at': '2026-09-08T14:37:33.539785+06:00',
  'approved_by_name': 'TCL Informatix Ltd Admin',
  'can_edit': false,
  'can_delete': false,
  'can_submit': false,
  'can_export': true,
  'can_mark_as_paid': true,
  'signatory_details': {
    'success': true,
    'overall_status': 'Approved',
    'task_type': 'payroll_payment_collection',
    'task_content_type_id': 355,
    'task_object_id': '2',
    'data': {
      '1': [
        {
          'pk': 1470,
          'layer_final_status': 'Approved',
          'sequence_no': 1,
          'status': 'Approved',
          'role': 'signatory',
          'can_approve': false,
          'can_reject': false,
          'can_override_approve': false,
          'can_override_reject': false,
          'sequence_approver_informtion': {
            'id': 'TCL99999',
            'full_name': 'TCL Informatix Ltd Admin',
            'department_name': 'test 4',
            'designation_title': 'test-1',
            'comments': '',
            'layer_status': 'Approved',
          },
          'action_by_information': {
            'full_name': 'TCL Informatix Ltd Admin',
            'id': 'TCL99999',
            'department_name': 'test 4',
            'designation_title': 'test-1',
          },
          'action_at': '08-09-2026 02:37:33 PM',
          'extra_informations': {
            'original_approver_employee_id': 'TCL99999',
            'original_approver_name': 'TCL Informatix Admin',
            'original_approver_company': 'Tanvir Constructions Limited',
            'original_action_by_employee_id': 'TCL99999',
            'original_action_by_name': 'TCL Informatix Admin',
          },
        },
      ],
    },
  },
  'created_by_info': {
    'employee_id': 'TCL99999',
    'employee_full_name': 'TCL Informatix Ltd Admin',
    'employee_designation': 'test-1',
    'employee_department': 'test 4',
  },
  'updated_by_info': {},
  'created_at': '2026-09-08T14:36:05.609166+06:00',
  'updated_at': '2026-09-08T14:36:33.566543+06:00',
};

void main() {
  group('utils', () {
    test('static response carries companies and status labels', () {
      final utils = MyEarlyPayoutUtilsResponse.fromJson({
        'companies': [
          {
            'id': 1,
            'name': 'Tanvir Constructions Limited',
            'short_name': 'TCL',
          },
        ],
        'status': {'DRAFT': 'Draft', 'PENDING': 'Pending Approval'},
      });

      expect(utils.companies.single.id, 1);
      expect(utils.companies.single.shortName, 'TCL');
      expect(utils.statuses['PENDING'], 'Pending Approval');
      expect(utils.payrollRuns, isNull);
    });

    test('payroll runs are paginated and show period then run name', () {
      final utils = MyEarlyPayoutUtilsResponse.fromJson({
        'payroll_run': {
          'count': 3,
          'next': 'http://x/utils/?company_id=1&payroll_run=true&page=2',
          'results': [
            {
              'id': 337,
              'pay_period__period_name': 'November 2026',
              'run_name': 'payout test 4',
            },
          ],
        },
      });

      final runs = utils.payrollRuns!;
      expect(runs.count, 3);
      expect(runs.hasMore, isTrue);
      expect(runs.nextPageQueryParams?['page'], '2');
      expect(runs.results.single.id, 337);
      expect(runs.results.single.displayName, 'November 2026 — payout test 4');
    });

    test('a run option degrades gracefully when a name is missing', () {
      expect(
        const MyEarlyPayoutRunOptionModel(
          id: 7,
          runName: 'Run A',
          periodName: '',
        ).displayName,
        'Run A',
      );
      expect(
        const MyEarlyPayoutRunOptionModel(
          id: 7,
          runName: '',
          periodName: '',
        ).displayName,
        'Run #7',
      );
    });
  });

  group('status labels', () {
    test('the utils map wins, then the known keys, then a tidied key', () {
      expect(earlyPayoutStatusLabel('PENDING'), 'Pending Approval');
      expect(
        earlyPayoutStatusLabel('PENDING', {'PENDING': 'In Review'}),
        'In Review',
      );
      expect(earlyPayoutStatusLabel('ON_HOLD'), 'On hold');
      expect(earlyPayoutStatusLabel(''), '—');
    });
  });

  group('list', () {
    test('parses a page and the per-row action flags', () {
      final page = MyEarlyPayoutListResponse.fromJson({
        'count': 2,
        'total_pages': 1,
        'current_page': 1,
        'page_size': 10,
        'next': null,
        'previous': null,
        'results': [
          {
            'id': 3,
            'employee_id': 'TCL99999',
            'employee_name': 'TCL Informatix Ltd Admin',
            'payroll_run': 336,
            'payroll_run_name': 'payout test 3',
            'pay_period_name': 'February 2027',
            'amount': '1250.50',
            'status': 'DRAFT',
            'reason': 'hiyuhbiuh',
            'can_edit': true,
            'can_delete': true,
            'can_submit': true,
            'can_export': true,
            'created_at': '2026-09-08T15:16:18.661288+06:00',
          },
        ],
      });

      final item = page.results.single;
      expect(page.totalPages, 1);
      expect(item.payrollRunId, 336);
      expect(item.amount, 1250.5);
      expect(item.status, 'DRAFT');
      expect(item.canEdit && item.canDelete && item.canSubmit, isTrue);
      expect(item.createdAt, isNotNull);
    });
  });

  group('detail', () {
    test('parses the request, employee, flags and actors', () {
      final detail = MyEarlyPayoutDetailModel.fromJson(detailJson());

      expect(detail.id, 2);
      expect(detail.employee.fullName, 'TCL Informatix Ltd Admin');
      expect(detail.employee.companyName, 'Tanvir Constructions Limited');
      expect(detail.payrollRunId, 334);
      expect(detail.payrollRunStatus, 'APPROVED');
      expect(detail.remarks, 'd98');
      expect(detail.canExport, isTrue);
      expect(detail.canMarkAsPaid, isTrue);
      expect(detail.canEdit, isFalse);
      expect(detail.createdBy?.fullName, 'TCL Informatix Ltd Admin');
      // An empty info object is no actor at all.
      expect(detail.updatedBy, isNull);
    });

    test('flat employee fields back-fill a missing employee_details', () {
      final json = detailJson()..remove('employee_details');
      final detail = MyEarlyPayoutDetailModel.fromJson(json);

      expect(detail.employee.employeeId, 'TCL99999');
      expect(detail.employee.fullName, 'TCL Informatix Ltd Admin');
      expect(detail.employee.companyName, '');
    });

    test('unwraps the HRM signatory layers and their task metadata', () {
      final signatories = MyEarlyPayoutDetailModel.fromJson(
        detailJson(),
      ).signatoryDetails!;

      expect(signatories.taskType, 'payroll_payment_collection');
      expect(signatories.taskObjectId, '2');
      expect(signatories.layers.keys, [1]);
      expect(signatories.layers[1], hasLength(1));
    });

    test('a bare create response still parses', () {
      final detail = MyEarlyPayoutDetailModel.fromJson(const {'id': 9});

      expect(detail.id, 9);
      expect(detail.breakdown, isNull);
      expect(detail.signatoryDetails, isNull);
      expect(detail.remarks, isNull);
      expect(detail.status, '');
      expect(detail.canMarkAsPaid, isFalse);
    });
  });

  group('payroll breakdown', () {
    final breakdown = MyEarlyPayoutDetailModel.fromJson(
      detailJson(),
    ).breakdown!;

    test('reads the headline figures from the sections', () {
      expect(breakdown.payrollRecordId, 51736);
      expect(breakdown.grossSalary, 150000);
      expect(breakdown.grossPay, 150000);
      expect(breakdown.otherDeductionsTotal, 150000);
      expect(breakdown.totalDeductions, 150000);
      expect(breakdown.netWage, 0);
      expect(breakdown.totalOutstanding, 0);
      expect(breakdown.payment.isPaid, isFalse);
      expect(breakdown.payment.paymentStatus, 'UNPAID');
    });

    test('keeps the tag and family of each deduction line', () {
      final tax = breakdown.otherDeductionItems.first;
      expect(tax.label, 'Monthly Tax');
      expect(tax.group, 'Tax');
      expect(tax.family, 'tax_deductions');
      expect(breakdown.otherDeductionItems.last.group, 'Arrears');
      expect(breakdown.benefitItems, isEmpty);
    });

    test('falls back to totals when a section is missing', () {
      final model = PayrollBreakdownModel.fromJson({
        'sections': [],
        'totals': {
          'gross_salary': 1000.0,
          'total_allowance': 200.0,
          'total_attendance_deduction': 50.0,
          'recorded_total_deductions': 300.0,
          'recorded_net_salary': 850.0,
          'total_outstanding_this_month': 25.0,
        },
      });

      expect(model.grossSalary, 1000);
      expect(model.totalAllowance, 200);
      // Gross pay is derived when neither the section nor the total has it.
      expect(model.grossPay, 1200);
      expect(model.attendanceDeduction, 50);
      expect(model.otherDeductionsTotal, 300);
      expect(model.totalDeductions, 350);
      expect(model.netWage, 850);
      expect(model.totalOutstanding, 25);
      expect(model.totalArrearsOwed, 0);
    });

    test('no breakdown object means no snapshot', () {
      expect(PayrollBreakdownModel.tryParse(null), isNull);
      expect(PayrollBreakdownModel.tryParse(const {}), isNull);
      expect(PayrollBreakdownModel.tryParse('x'), isNull);
    });
  });
}
