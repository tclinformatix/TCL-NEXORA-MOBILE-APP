import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_cost_center_models.dart';
import 'package:nexora/models/payroll/payroll_run_models.dart';
import 'package:nexora/models/payroll/payroll_run_simulation_models.dart';

import '../helpers/payroll_run_fixtures.dart';

void main() {
  group('PayrollRunStatusOption.parse', () {
    test('reads a value → label map', () {
      final options = PayrollRunStatusOption.parse({
        'DRAFT': 'Draft',
        'PAID': 'Paid',
      });
      expect(options.map((o) => '${o.value}:${o.label}'), [
        'DRAFT:Draft',
        'PAID:Paid',
      ]);
    });

    test('reads {id, name} rows and [value, label] pairs', () {
      expect(
        PayrollRunStatusOption.parse([
          {'id': 'DRAFT', 'name': 'Draft'},
          ['PAID', 'Paid'],
        ]).map((o) => o.value),
        ['DRAFT', 'PAID'],
      );
    });

    test('utils fall back to the built-in list', () {
      final utils = PayrollRunUtils.fromJson({'companies': <dynamic>[]});
      expect(utils.statuses, PayrollRunStatusOption.defaults);
    });
  });

  group('PayrollRunListItem', () {
    test('parses a row with its disbursement progress', () {
      final run = defaultPayrollRuns()[1];
      expect(run.runName, 'February Payroll');
      expect(run.totalNetPay, 900000);
      expect(run.isApproved, isTrue);
      expect(run.disbursement!.paidTotal, 450000);
      expect(run.disbursement!.partialCount, 1);
      expect(run.statusLabel, 'Approved');
    });

    test('has no progress before approval', () {
      expect(defaultPayrollRuns().first.disbursement, isNull);
    });
  });

  test('PayrollRunStatusSummary counts per stage and tolerates a gap', () {
    final summary = PayrollRunStatusSummary.fromJson({
      'statuses': {
        'DRAFT': {'count': 2, 'net': '0.00', 'label': 'Draft'},
        'PAID': {'count': 1, 'net': '500.50'},
      },
      'total_count': 3,
      'total_net': '500.50',
    });
    expect(summary.stage('DRAFT').count, 2);
    expect(summary.stage('PAID').net, 500.5);
    expect(summary.stage('APPROVED').count, 0);
    expect(summary.totalCount, 3);
  });

  group('PayrollRunDetail', () {
    test('parses the run, its flags, people and insights', () {
      final run = PayrollRunDetail.fromJson(payrollRunDetailJson());
      expect(run.companyId, 7);
      expect(run.payPeriodId, 31);
      expect(run.locationNames, ['Head Office', 'Plant 2']);
      expect(run.totalNetPay, 80000);
      expect(run.canRecalculate, isTrue);
      expect(run.canCalculate, isFalse);
      expect(run.needsCoverage, isTrue);
      expect(run.inDisbursement, isFalse);
      expect(run.includeAdvances, isFalse);
      expect(run.rebateEmployees.single.employeeId, 'EMP-001');
      expect(run.skipLoanEmployees.single.name, 'Babul Mia');
      expect(run.createdBy.fullName, 'Payroll Officer');
      expect(run.paidAmount, 30000);
      expect(run.unpaidAmount, 50000);
      expect(run.locationInsights.first.net, 60000);
      expect(run.salaryBands.last.headcount, 3);
      expect(run.signatoryDetails, isNull);
    });

    test('a draft carries no insights and a processing run is calculating', () {
      final draft = PayrollRunDetail.fromJson(
        payrollRunDetailJson(status: 'DRAFT'),
      );
      expect(draft.locationInsights, isEmpty);
      expect(draft.canViewPayrollRecords, isFalse);
      expect(
        PayrollRunDetail.fromJson(
          payrollRunDetailJson(status: 'PROCESSING'),
        ).isCalculating,
        isTrue,
      );
    });

    test('defaults survive an almost empty answer', () {
      final run = PayrollRunDetail.fromJson({'id': '9'});
      expect(run.id, 9);
      expect(run.includeOvertime, isTrue);
      expect(run.overrideRebateRequirement, isTrue);
      expect(run.rebateEmployees, isEmpty);
      expect(run.statusLabel, 'Unknown');
    });
  });

  group('PayrollRunCalculationOptions', () {
    test('opens on what the run was calculated with', () {
      final options = PayrollRunCalculationOptions.fromRun(
        PayrollRunDetail.fromJson(payrollRunDetailJson()),
      );
      expect(options.includeAdvances, isFalse);
      expect(options.rebateEmployeeIds, {'EMP-001'});
      expect(options.skipLoanEmployeeIds, {'EMP-002'});
    });

    test('sends skips only while loans are included', () {
      final options = PayrollRunCalculationOptions(
        skipLoanEmployeeIds: {'EMP-002'},
      );
      expect(options.toJson()['skip_loan_for_employee'], isTrue);
      expect(options.toJson()['skip_loans_for_employees'], ['EMP-002']);

      options.includeLoans = false;
      expect(options.toJson()['skip_loan_for_employee'], isFalse);
      expect(options.toJson()['skip_loans_for_employees'], isEmpty);
    });

    test('sends the rebate list only while the override is on', () {
      final options = PayrollRunCalculationOptions(
        rebateEmployeeIds: {'EMP-001'},
      );
      expect(options.toJson()['apply_rebate_for_employees'], ['EMP-001']);
      options.overrideRebateRequirement = false;
      expect(options.toJson()['apply_rebate_for_employees'], isEmpty);
    });
  });

  test('PayrollRunCalculationResult separates skipped people from notices', () {
    final result = PayrollRunCalculationResult.fromJson({
      'message': 'Payroll calculated successfully',
      'calculation_errors': ['EMP-9 skipped'],
      'calculation_warnings': ['Mess sheet not finalized'],
    });
    expect(result.skipped, ['EMP-9 skipped']);
    expect(result.warnings, ['Mess sheet not finalized']);
    expect(result.isClean, isFalse);
    expect(PayrollRunCalculationResult.fromJson(const {}).isClean, isTrue);
  });

  group('PayrollRecoveryPreview', () {
    final preview = PayrollRecoveryPreview.fromJson(recoveryPreviewJson());

    test('groups agreements by employee', () {
      expect(preview.loanGroups.map((g) => g.employeeId), [
        'EMP-001',
        'EMP-002',
      ]);
      expect(preview.loanGroups.first.total, 6000);
      expect(preview.loans.first.label, 'Car Loan #11');
      expect(preview.advances.single.label, 'Advance #21');
    });

    test('loan totals leave out the employees skipped by hand', () {
      final all = preview.loanTotals(const {});
      expect(all.installment, 8000);
      expect(all.arrears, 1000);
      expect(all.skippedCount, 0);

      final skipped = preview.loanTotals({'EMP-001'});
      expect(skipped.installment, 3000);
      expect(skipped.arrears, 0);
      expect(skipped.skippedCount, 1);
      expect(skipped.skippedAmount, 6000);
    });

    test('advance totals and the excluded list by reason', () {
      expect(preview.advanceTotals.installment, 2000);
      expect(preview.advanceTotals.arrears, 500);
      expect(
        preview
            .excludedByReason(includeLoans: true, includeAdvances: true)
            .keys,
        ['Approved but not disbursed yet'],
      );
      expect(
        preview.excludedByReason(includeLoans: false, includeAdvances: true),
        isEmpty,
      );
    });

    test('search matches name, id or department', () {
      final group = preview.loanGroups.first;
      expect(group.matches('anika'), isTrue);
      expect(group.matches('accounts'), isTrue);
      expect(group.matches('stores'), isFalse);
    });
  });

  test('PayrollRunCandidate prefers the payroll location and searches', () {
    final row = PayrollRunCandidate.fromJson({
      'employee_id': 'EMP-7',
      'employee_full_name': 'Rafi Khan',
      'designation': 'Driver',
      'department': 'Transport',
      'working_location': 'Depot',
      'payroll_location': 'Head Office',
      'excluded_reason': 'No joining date on record',
    });
    expect(row.location, 'Head Office');
    expect(row.matches('transport', const {}), isTrue);
    expect(row.matches('', {'Depot'}), isFalse);
    expect(row.matches('emp-7', {'Head Office'}), isTrue);
  });

  test('PayrollRunRosterEmployee reads the {employee_id: {...}} map', () {
    final rows = PayrollRunRosterEmployee.listOf({
      'EMP-1': {
        'employee_full_name': 'A',
        'employee_designation': 'D',
        'location_id': 4,
        'location_name': 'HO',
        'is_paid': true,
      },
      'EMP-2': {'employee_full_name': 'B', 'location_id': 4},
    });
    expect(rows.first.employeeId, 'EMP-1');
    expect(rows.first.locationId, 4);
    // Paid only when the server says fully paid; absent reads as unpaid.
    expect(rows.map((r) => r.isPaid), [true, false]);
    expect(PayrollRunRosterEmployee.listOf(const []), isEmpty);
  });

  test('PayrollSyncIssues lists the records worth recalculating', () {
    final issues = PayrollSyncIssues.fromJson({
      'issue_count': 2,
      'employee_count': 2,
      'pending_count': 1,
      'by_source': [
        {'source': 'advance', 'label': 'Salary advance', 'count': 2},
      ],
      'employees': [
        {
          'employee_id': 'EMP-1',
          'employee_name': 'A',
          'payroll_record_id': 91,
          'recalculable': true,
          'issues': [
            {
              'id': 1,
              'source_label': 'Salary advance',
              'change_type_display': 'Updated',
              'clears_on_recalculate': true,
            },
          ],
        },
        {
          'employee_id': 'EMP-2',
          'employee_name': 'B',
          'payroll_record_id': 92,
          'recalculable': false,
          'issues': <dynamic>[],
        },
      ],
    });
    expect(issues.recalculableRecordIds, [91]);
    expect(issues.bySource.single.label, 'Salary advance');
    expect(
      issues.employees.first.issues.single.title,
      'Salary advance (updated)',
    );
  });

  test('PayrollEmergencyRecords reports its worst severity', () {
    final records = PayrollEmergencyRecords.fromJson({
      'record_count': 2,
      'pay_period_name': 'January 2026',
      'groups': [
        {'key': 'a', 'severity': 'info', 'title': 'A', 'count': 1},
        {'key': 'b', 'severity': 'danger', 'title': 'B', 'count': 1},
      ],
    });
    expect(records.worstSeverity, 'danger');
    expect(records.isEmpty, isFalse);
  });

  test(
    'PayrollCoverageEmployee words its reason and knows who is assignable',
    () {
      final synced = PayrollCoverageEmployee.fromJson({
        'employee_id': 'E1',
        'reason': 'NO_COST_CENTER',
      });
      final unsynced = PayrollCoverageEmployee.fromJson({
        'employee_id': 'E2',
        'reason': 'EMPLOYEE_NOT_SYNCED',
        'reason_label': 'Not in ERP',
      });
      expect(synced.why, 'Location has no cost centre');
      expect(synced.isAssignable, isTrue);
      expect(unsynced.why, 'Not in ERP');
      expect(unsynced.isAssignable, isFalse);
      expect(PayrollRunCoverage(unassigned: [unsynced]).canAssignAny, isFalse);
    },
  );

  group('Bank advice generation', () {
    final eligibility = BankAdviceEligibility.fromJson(adviceEligibilityJson());

    test('parses candidates, totals and what blocks them', () {
      expect(eligibility.canGenerate, isTrue);
      expect(eligibility.selectableCount, 2);
      expect(eligibility.selectableTotalByLocation[1], 42000);
      final blocked = eligibility.employees[2];
      final flagged = eligibility.employees[3];
      expect(blocked.isBlocked, isTrue);
      expect(flagged.isBlocked, isFalse);
      expect(flagged.selectable, isFalse);
    });

    test('blocks whom the server says is not eligible, whatever the flag', () {
      BankAdviceCandidate row(String flag, {required bool eligible}) =>
          BankAdviceCandidate.fromJson({
            'employee_id': 'E1',
            'flags': [flag],
            'eligible': eligible,
          });

      for (final flag in ['APPROVED_AS_CASH', 'ON_HOLD', 'NO_ACCOUNT']) {
        expect(row(flag, eligible: false).isBlocked, isTrue, reason: flag);
      }
      // A flag the app has not heard of is only a warning.
      expect(row('SOMETHING_NEW', eligible: true).isBlocked, isFalse);
    });

    test('accounts read either list key and build a label', () {
      final accounts = BankAdviceAccount.listOf({
        'results': [
          {'id': 9, 'bank_name': 'Trust Bank', 'account_number': '0011'},
        ],
      });
      expect(accounts.single.id, '9');
      expect(accounts.single.label, 'Trust Bank — 0011');
    });
  });

  group('Cost centre models', () {
    test('unassigned answer carries the ERP company and the centres', () {
      final answer = PayrollCostCenterUnassigned.fromJson({
        'company_id': 'uuid-1',
        'count': 1,
        'employees': [
          {'employee_id': 'E1', 'employee_name': 'A', 'reason': 'NO_LOCATION'},
        ],
        'cost_centers': [
          {
            'id': 'cc',
            'cost_center_name': 'Admin',
            'cost_center_location__location_name': 'HO',
          },
        ],
      });
      expect(answer.erpCompanyId, 'uuid-1');
      expect(answer.costCenters.single.label, 'Admin — HO');
      expect(answer.employees.single.why, 'No payroll location set');
    });

    test('assignments read a bare list or a data wrapper', () {
      final row = {
        'id': 4,
        'employee': 'E1',
        'employee_name': 'A',
        'cost_center': 'cc',
        'cost_center_name': 'Admin',
      };
      expect(PayrollCostCenterAssignment.listOf([row]).single.id, '4');
      expect(
        PayrollCostCenterAssignment.listOf({
          'data': [row],
        }).single.matches('admin'),
        isTrue,
      );
    });
  });

  group('Simulation models', () {
    final result = PayrollSimulationResult.fromJson(simulationResultJson());
    final record = result.records.first;

    test('parses the result and its scope', () {
      expect(result.id, isNull);
      expect(result.scope, 'January 2026 · Head Office');
      expect(result.summary.totalNetPay, 78000);
      expect(result.errors, hasLength(1));
      expect(result.locations, ['Head Office', 'Plant 2']);
    });

    test('a record lists its earnings and deductions without the zeros', () {
      expect(record.earningRows.map((e) => e.key), [
        'Base Salary',
        'House Rent',
        'Medical',
      ]);
      expect(record.deductionRows.map((e) => e.key), [
        'Late Deduction',
        'Income Tax',
        'Car Loan',
        'Paid Outstanding Car Loan',
      ]);
      expect(record.attendance.map((a) => '${a.label}=${a.value}'), [
        'Working Days=26',
        'Present=25',
      ]);
    });

    test('carried forward adds what was billed and what was not cleared', () {
      expect(record.carriedToNextPeriod, {
        'Outstanding PF': 300,
        'Outstanding Car Loan': 800,
      });
    });

    test('line items know their tone and direction', () {
      final allowance = record.lineItems.first;
      final loan = record.lineItems.last;
      expect(allowance.isDeduction, isFalse);
      expect(allowance.typeLabel, 'Allowance');
      expect(loan.isDeduction, isTrue);
      expect(loan.tone, 'deduction');
      expect(
        const PayrollLineItem(type: 'ABSENT-DEDUCTION').typeLabel,
        'Absent Deduction',
      );
      expect(const PayrollLineItem(type: 'PROGRESSIVE TAX').tone, 'tax');
    });

    test('component breakdown totals each component across employees', () {
      final components = buildPayrollComponentBreakdown(result.records);
      final rent = components.firstWhere((c) => c.name == 'House Rent');
      expect(rent.total, 30000);
      expect(rent.employees, hasLength(2));
      expect(rent.isDeduction, isFalse);
      expect(rent.average, 15000);

      final loan = components.firstWhere((c) => c.name == 'Car Loan');
      expect(loan.category, 'Loan Deduction');
      expect(loan.isDeduction, isTrue);
      // A component nobody was charged (Absent Deduction: 0) is left out.
      expect(components.any((c) => c.name == 'Absent Deduction'), isFalse);
    });

    test('orders known keys first and unknown ones alphabetically', () {
      expect(payrollOrderWithinFamily(['b', 'z', 'a', 'x'], ['x', 'z']), [
        'x',
        'z',
        'a',
        'b',
      ]);
    });

    test('a saved row reads its summary', () {
      final row = PayrollSimulationRow.fromJson({
        'id': 3,
        'name': 'Jan',
        'pay_period': {'name': 'January 2026'},
        'locations': [
          {'name': 'HO'},
          {'name': 'P2'},
        ],
        'summary': {'total_employees': 5, 'total_net_pay': 1000},
        'error_count': 2,
      });
      expect(row.locationNames, 'HO, P2');
      expect(row.totalEmployees, 5);
      expect(row.errorCount, 2);
    });
  });
}
