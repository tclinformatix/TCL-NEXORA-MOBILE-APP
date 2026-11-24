import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';

import '../helpers/fake_emergency_advance_repository.dart';

void main() {
  group('static utils', () {
    test('parses the choice maps in the server\'s order', () {
      final utils = EmergencyAdvanceStaticUtils.fromJson({
        'companies': [
          {
            'id': 1,
            'name': 'Tanvir Constructions Limited',
            'short_name': 'TCL',
          },
        ],
        'status': {
          'UNRESOLVED': 'Unresolved',
          'IN_PROGRESS': 'In Progress',
          'RESOLVED': 'Resolved',
        },
        'route': {
          'PAYROLL': 'Payroll Disbursement',
          'ADVANCE': 'Salary Advance',
        },
        'next_action': {
          'PAY_FROM_PAYROLL': 'Pay from payroll',
          'BLOCKED': 'Blocked',
          'NONE': 'Resolved',
        },
      });

      expect(utils.companies.single.id, 1);
      expect(utils.statuses.keys, ['UNRESOLVED', 'IN_PROGRESS', 'RESOLVED']);
      expect(utils.routes['ADVANCE'], 'Salary Advance');
      expect(utils.nextActions['PAY_FROM_PAYROLL'], 'Pay from payroll');
    });

    test('an old-shaped or empty response degrades to empty maps', () {
      final utils = EmergencyAdvanceStaticUtils.fromJson({
        'companies': <dynamic>[],
        'kind': {'EARLY_PAYOUT': 'Early Payout'},
      });

      expect(utils.statuses, isEmpty);
      expect(utils.routes, isEmpty);
      expect(utils.nextActions, isEmpty);
    });
  });

  group('labels', () {
    test('the utils map wins, then the built-in label, then a tidy key', () {
      expect(emergencyAdvanceStatusLabel('IN_PROGRESS'), 'In Progress');
      expect(
        emergencyAdvanceStatusLabel('IN_PROGRESS', {'IN_PROGRESS': 'Underway'}),
        'Underway',
      );
      expect(emergencyAdvanceRouteLabel('PAYROLL'), 'Payroll Disbursement');
      expect(
        emergencyAdvanceNextActionLabel('DISBURSE_ADVANCE'),
        'Disburse advance',
      );
      expect(emergencyAdvanceStatusLabel('SOMETHING_NEW'), 'Something new');
      expect(emergencyAdvanceSourceLabel(null), '—');
      expect(
        emergencyAdvanceSourceLabel('EARLY_PAYOUT_REQUEST'),
        'Salary paid through an early payout request',
      );
    });

    test('payroll statuses read as sentences', () {
      expect(emergencyAdvancePayrollStatusLabel(null), 'Not calculated');
      expect(emergencyAdvancePayrollStatusLabel('NO_RUN'), 'Not calculated');
      expect(
        emergencyAdvancePayrollStatusLabel('APPROVED'),
        'Payroll approved',
      );
      expect(emergencyAdvancePayrollStatusLabel('PAID'), 'Paid');
    });
  });

  group('pay period options', () {
    test('the create form\'s lookup carries the employee\'s payroll', () {
      final period = EmergencyAdvancePayPeriodOption.fromJson({
        'id': 22,
        'period_name': 'July 2026',
        'start_date': '2026-07-01',
        'end_date': '2026-07-31',
        'status': 'OPEN',
        'payroll_run_id': 300,
        'payroll_run_status': 'APPROVED',
        'payroll_is_paid': false,
      });

      expect(period.hasPayrollInfo, isTrue);
      expect(period.displayName, 'July 2026 — Payroll approved');
    });

    test(
      'no run for the period reads "Not calculated"; the filter lookup is plain',
      () {
        final noRun = EmergencyAdvancePayPeriodOption.fromJson({
          'id': 23,
          'period_name': 'August 2026',
          'payroll_run_id': null,
          'payroll_run_status': null,
          'payroll_is_paid': null,
        });
        expect(noRun.displayName, 'August 2026 — Not calculated');

        final plain = EmergencyAdvancePayPeriodOption.fromJson({
          'id': 24,
          'period_name': 'September 2026',
          'status': 'OPEN',
        });
        expect(plain.hasPayrollInfo, isFalse);
        expect(plain.displayName, 'September 2026');
      },
    );
  });

  group('employee context', () {
    test('parses the panels and the open requests', () {
      final context = EmergencyAdvanceEmployeeContext.fromJson({
        'last_salary_disbursement': {
          'payroll_record_id': 11,
          'payroll_run_id': 300,
          'payroll_run_name': 'Payroll Run July 2026',
          'pay_period_name': 'July 2026',
          'gross_salary': 55000.0,
          'net_salary': 48500.0,
          'amount_paid': 48500.0,
          'payment_status': 'PAID',
          'payment_date': '2026-07-30',
          'payment_method': null,
        },
        'last_salary_advance': {
          'id': 5,
          'advance_amount': 20000.0,
          'advance_date': '2026-08-01',
          'status': 'DISBURSED',
          'status_display': 'Disbursed',
          'recovery_installments': 1,
          'installment_amount': 20000.0,
          'total_recovered': 0.0,
          'remaining_balance': 20000.0,
          'recovery_period_name': 'September 2026',
        },
        'open_records': [
          {
            'id': 2,
            'pay_period_name': 'October 2026',
            'amount': 5000.0,
            'status': 'IN_PROGRESS',
            'status_display': 'In Progress',
          },
        ],
      });

      expect(context.lastSalary?.netSalary, 48500);
      expect(context.lastSalary?.paymentMethod, isNull);
      expect(context.lastAdvance?.isSinglePeriod, isTrue);
      expect(context.lastAdvance?.recoveryPeriodName, 'September 2026');
      expect(context.openRecords.single.statusLabel, 'In Progress');
      expect(context.openRecords.single.amount, 5000);
    });

    test('an employee never paid and never advanced has two nulls', () {
      final context = EmergencyAdvanceEmployeeContext.fromJson({
        'last_salary_disbursement': null,
        'last_salary_advance': null,
        'open_records': <dynamic>[],
      });

      expect(context.lastSalary, isNull);
      expect(context.lastAdvance, isNull);
      expect(context.openRecords, isEmpty);
    });
  });

  group('creation state', () {
    test(
      'a payable period: payroll route, the outstanding salary is the cap',
      () {
        final state = EmergencyAdvanceCreationState.fromJson(
          creationStateJson(warnings: ['This salary is on hold.']),
        );

        expect(state.isPayroll, isTrue);
        expect(state.isAdvance, isFalse);
        expect(state.isBlocked, isFalse);
        expect(state.suggestedAmount, 48500);
        expect(state.maxAmount, 48500);
        expect(state.amountBasis, 'PAYROLL_OUTSTANDING');
        expect(state.payroll.runName, 'HO November 2026');
        expect(state.payroll.outstanding, 48500);
        expect(state.headroom, isNull);
        expect(state.warnings, ['This salary is on hold.']);
      },
    );

    test('an unapproved period: advance route with the headroom figures', () {
      final state = EmergencyAdvanceCreationState.fromJson(
        creationStateJson(route: 'ADVANCE', suggested: 15000, max: 15000),
      );

      expect(state.isAdvance, isTrue);
      expect(state.payroll.status, 'CALCULATED');
      final figures = state.headroom!.figures!;
      expect(figures.maxRequestable, 15000);
      expect(figures.isNetBinding, isTrue);
      expect(figures.basicCap, 40000);
      expect(figures.pendingSamePeriodAdvances, 500);
      expect(state.headroom!.assumptions.map((n) => n.message), [
        'Mess fooding estimated.',
      ]);
      expect(
        state.headroom!.assumptions.single.code,
        'MESS_ESTIMATED_LAST_PERIOD',
      );
      expect(state.headroom!.warnings, isEmpty);
    });

    test('the projection keeps assumptions and warnings apart', () {
      final evaluation = EmergencyAdvanceHeadroomEvaluation.tryParse(
        headroomEvaluationJson(
          warnings: [
            {
              'code': 'TAX_UNAVAILABLE',
              'message': 'Tax could not be worked out.',
            },
            // Nothing to show without a message.
            {'code': 'IN_CALCULATED_RUN'},
          ],
        ),
      )!;

      expect(evaluation.assumptions.map((n) => n.message), [
        'Mess fooding estimated.',
      ]);
      expect(evaluation.warnings.single.code, 'TAX_UNAVAILABLE');
      expect(
        evaluation.warnings.single.message,
        'Tax could not be worked out.',
      );
    });

    test('the projection carries the projected payslip', () {
      final evaluation = EmergencyAdvanceHeadroomEvaluation.tryParse(
        headroomEvaluationJson(),
      )!;

      final breakdown = evaluation.breakdown!;
      expect(breakdown.grossPay, 45000);
      expect(breakdown.totalDeductions, 29500);
      expect(breakdown.netWage, 15500);
      expect(breakdown.payrollRecordId, isNull);
      expect(breakdown.payment.isPaid, isFalse);
    });

    test('blocked: no route, no amounts, the reason, and the open record', () {
      final state = EmergencyAdvanceCreationState.fromJson(
        creationStateJson(
          blockedReason: 'Emergency record #5 is already open.',
          existingRecordId: 5,
        ),
      );

      expect(state.isBlocked, isTrue);
      expect(state.isPayroll, isFalse);
      expect(state.route, isNull);
      expect(state.maxAmount, isNull);
      expect(state.blockedReason, 'Emergency record #5 is already open.');
      expect(state.existingRecordId, 5);
    });

    test('an evaluation without figures keeps its reason', () {
      final evaluation = EmergencyAdvanceHeadroomEvaluation.tryParse({
        'scenario': 'INVALID_PERIOD',
        'reason': 'An advance cannot be recovered from this period.',
        'pay_period': null,
        'headroom': null,
        'projection': <String, dynamic>{},
      });

      expect(evaluation?.figures, isNull);
      expect(evaluation?.scenario, 'INVALID_PERIOD');
      expect(evaluation?.reason, contains('cannot be recovered'));
      expect(evaluation?.assumptions, isEmpty);
      expect(evaluation?.warnings, isEmpty);
      expect(evaluation?.breakdown, isNull);
      expect(EmergencyAdvanceHeadroomEvaluation.tryParse(null), isNull);
    });
  });

  group('payroll snapshot', () {
    test('no run for the period', () {
      final snapshot = EmergencyAdvancePayrollSnapshot.fromJson({
        'status': 'NO_RUN',
        'status_display': 'Not calculated',
        'run': null,
        'payroll_record_id': null,
        'net_salary': null,
        'amount_paid': null,
        'outstanding': null,
        'payment_status': null,
        'is_paid': false,
        'on_hold': false,
        'early_payout_request': null,
      });

      expect(snapshot.hasRun, isFalse);
      expect(snapshot.runName, isNull);
      expect(snapshot.outstanding, isNull);
      expect(snapshot.statusLabel, 'Not calculated');
      expect(snapshot.earlyPayoutRequest, isNull);
    });

    test('an open early payout request and a hold', () {
      final snapshot = EmergencyAdvancePayrollSnapshot.fromJson({
        'status': 'APPROVED',
        'status_display': 'Approved',
        'run': {'id': 312, 'run_name': 'HO November 2026'},
        'net_salary': 48500.0,
        'amount_paid': 0.0,
        'outstanding': 48500.0,
        'on_hold': true,
        'early_payout_request': {
          'id': 9,
          'status': 'PENDING',
          'status_display': 'Pending',
        },
      });

      expect(snapshot.hasRun, isTrue);
      expect(snapshot.runId, 312);
      expect(snapshot.onHold, isTrue);
      expect(snapshot.earlyPayoutRequest?.id, 9);
      expect(snapshot.statusLabel, 'Approved');
    });
  });

  group('summary', () {
    test('parses the counters the tiles use', () {
      final summary = EmergencyAdvanceSummary.fromJson({
        'total': 12,
        'unresolved': 5,
        'in_progress': 2,
        'resolved': 5,
        'payable_now': 3,
        'needs_advance': 2,
        'awaiting_approval': 1,
        'to_disburse': 1,
      });

      expect(summary.total, 12);
      expect(summary.unresolved, 5);
      expect(summary.inProgress, 2);
      expect(summary.resolved, 5);
      expect(summary.payableNow, 3);
      expect(summary.needsAdvance, 2);
    });
  });

  group('list item', () {
    test('parses an unresolved row: no route, source or resolver yet', () {
      final item = EmergencyAdvancePayoutListItem.fromJson(
        emergencyListRowJson(),
      );

      expect(item.id, 8);
      expect(item.employeeId, 'TCL10126');
      expect(item.companyId, 1);
      expect(item.payPeriodId, 26);
      expect(item.payPeriodStart, DateTime(2026, 11, 1));
      expect(item.status, 'UNRESOLVED');
      expect(item.resolutionRoute, isNull);
      expect(item.routeLabel, isNull);
      expect(item.resolutionSource, isNull);
      expect(item.amount, 20000);
      expect(item.suggestedAmount, 48500);
      expect(item.amountBasisDisplay, 'Outstanding net salary');
      expect(item.salaryAdvanceId, isNull);
      expect(item.resolvedAt, isNull);
      expect(item.canEdit, isTrue);
      expect(item.isResolved, isFalse);
      expect(item.nextAction.key, 'PAY_FROM_PAYROLL');
      expect(item.nextAction.hint, isNull);
    });

    test('reads the list\'s payroll block', () {
      final item = EmergencyAdvancePayoutListItem.fromJson(
        emergencyListRowJson(),
      );

      expect(item.payrollStatus, 'APPROVED');
      expect(item.payrollRunName, 'HO November 2026');
      expect(item.payrollIsPaid, isFalse);
      expect(item.payrollLabel, 'Payroll approved');
    });

    test('an in-progress row carries its route, advance and status', () {
      final item = EmergencyAdvancePayoutListItem.fromJson(
        emergencyListRowJson(scenario: EmergencyScenario.advancePending),
      );

      expect(item.status, 'IN_PROGRESS');
      expect(item.routeLabel, 'Salary Advance');
      expect(item.salaryAdvanceId, 103);
      expect(item.salaryAdvanceStatus, 'PENDING');
      expect(item.nextAction.key, 'AWAIT_APPROVAL');
      expect(item.canEdit, isFalse);
      expect(item.canDelete, isFalse);
    });

    test('a resolved row has a source and a resolved time', () {
      final item = EmergencyAdvancePayoutListItem.fromJson(
        emergencyListRowJson(scenario: EmergencyScenario.resolvedPayroll),
      );

      expect(item.isResolved, isTrue);
      expect(item.resolutionSource, 'RECORD');
      expect(item.resolutionSourceDisplay, 'Paid from payroll on this record');
      expect(item.resolvedAt, isNotNull);
      expect(item.nextAction.isResolved, isTrue);
      expect(item.payrollIsPaid, isTrue);
    });

    test('labels prefer the utils map, then the server, then the built-in', () {
      final item = EmergencyAdvancePayoutListItem.fromJson(
        emergencyListRowJson(),
      );
      expect(item.statusLabel(), 'Unresolved');
      expect(item.statusLabel({'UNRESOLVED': 'Open'}), 'Open');

      final bare = EmergencyAdvancePayoutListItem.fromJson({
        'id': 1,
        'status': 'IN_PROGRESS',
      });
      expect(bare.statusLabel(), 'In Progress');
      expect(bare.payrollStatus, 'NO_RUN');
      expect(bare.nextAction.key, 'NONE');
      expect(bare.nextAction.displayLabel, 'Resolved');
    });

    test('tolerates numbers where strings are documented and vice versa', () {
      final item = EmergencyAdvancePayoutListItem.fromJson({
        'id': '9',
        'pay_period': '3',
        'amount': 1250.5,
        'suggested_amount': '900',
      });
      expect(item.id, 9);
      expect(item.payPeriodId, 3);
      expect(item.amount, 1250.5);
      expect(item.suggestedAmount, 900);
    });
  });

  group('list response', () {
    test('parses pagination and rows', () {
      final response = EmergencyAdvancePayoutListResponse.fromJson({
        'count': 7,
        'total_pages': 1,
        'current_page': 1,
        'page_size': 10,
        'next': null,
        'previous': null,
        'results': [emergencyListRowJson()],
      });

      expect(response.count, 7);
      expect(response.totalPages, 1);
      expect(response.results.single.id, 8);
      expect(response.next, isNull);
    });

    test('a bare response is an empty first page', () {
      final response = EmergencyAdvancePayoutListResponse.fromJson({});
      expect(response.results, isEmpty);
      expect(response.currentPage, 1);
      expect(response.pageSize, 10);
    });
  });

  group('detail', () {
    test(
      'a payable record: the payroll route is open and pay_amount is set',
      () {
        final detail = EmergencyAdvancePayoutDetail.fromJson(
          emergencyRecordJson(),
        );

        expect(detail.employee.fullName, 'Syed Saurav Anwar Niloy');
        expect(detail.employee.companyName, 'Tanvir Constructions Limited');
        // The detail's payroll is the fuller snapshot; the shared list fields
        // read from it too.
        expect(detail.payrollRunName, 'HO November 2026');
        expect(detail.payrollStatus, 'APPROVED');
        expect(detail.nextAction.key, 'PAY_FROM_PAYROLL');
        expect(detail.nextAction.hint, contains('payroll disbursement'));

        final resolution = detail.resolution;
        expect(resolution.route, 'PAYROLL');
        expect(resolution.availableRoute, 'PAYROLL');
        expect(resolution.payAmount, 20000);
        expect(resolution.advance, isNull);
        expect(resolution.headroom, isNull);
        expect(resolution.blockedReason, isNull);
        expect(resolution.payroll.outstanding, 48500);
        expect(resolution.steps.map((step) => '${step.key}:${step.state}'), [
          'RECORDED:done',
          'PAYROLL_APPROVED:done',
          'PAID:current',
        ]);
        expect(resolution.steps.first.by, 'Tanvir Ahmed');
        expect(resolution.steps.first.at, isNotNull);
      },
    );

    test('a record that needs an advance carries the headroom', () {
      final detail = EmergencyAdvancePayoutDetail.fromJson(
        emergencyRecordJson(scenario: EmergencyScenario.needsAdvance),
      );

      expect(detail.nextAction.key, 'START_ADVANCE');
      expect(detail.resolution.route, 'ADVANCE');
      expect(detail.resolution.payAmount, isNull);
      expect(detail.resolution.headroom?.figures?.maxRequestable, 15000);
      expect(detail.payrollStatus, 'CALCULATED');
      expect(detail.resolution.steps[1].state, 'current');
    });

    test('an advance in flight links to the advance', () {
      final detail = EmergencyAdvancePayoutDetail.fromJson(
        emergencyRecordJson(scenario: EmergencyScenario.advanceApproved),
      );

      final advance = detail.resolution.advance!;
      expect(advance.id, 103);
      expect(advance.advanceAmount, 20000);
      expect(advance.statusLabel, 'Approved');
      expect(advance.approvedAt, isNotNull);
      expect(advance.recoveryPeriodName, 'November 2026');
      expect(detail.nextAction.key, 'DISBURSE_ADVANCE');
      expect(detail.routeStartedAt, isNotNull);
      expect(detail.routeStartedBy?.fullName, 'Tanvir Ahmed');
    });

    test('a blocked record explains why', () {
      final detail = EmergencyAdvancePayoutDetail.fromJson(
        emergencyRecordJson(scenario: EmergencyScenario.blocked),
      );

      expect(detail.nextAction.key, 'BLOCKED');
      expect(detail.resolution.blockedReason, contains('on hold'));
      expect(detail.resolution.payroll.onHold, isTrue);
    });

    test(
      'a record resolved through payroll has the payment and the resolver',
      () {
        final detail = EmergencyAdvancePayoutDetail.fromJson(
          emergencyRecordJson(scenario: EmergencyScenario.resolvedPayroll),
        );

        expect(detail.isResolved, isTrue);
        expect(detail.resolutionSource, 'RECORD');
        final payment = detail.payrollPayment!;
        expect(payment.amount, 20000);
        expect(payment.payrollRunName, 'HO November 2026');
        expect(payment.paymentMethod, 'BANK');
        expect(payment.isFinal, isFalse);
        expect(detail.resolvedBy?.fullName, 'Tanvir Ahmed');
        expect(detail.nextAction.isResolved, isTrue);
      },
    );

    test('events keep the server\'s newest-first order', () {
      final detail = EmergencyAdvancePayoutDetail.fromJson(
        emergencyRecordJson(scenario: EmergencyScenario.resolvedPayroll),
      );

      expect(detail.events.map((event) => event.event), [
        'RESOLVED',
        'CREATED',
      ]);
      expect(detail.events.first.eventDisplay, 'Resolved');
      expect(detail.events.last.actor, 'Tanvir Ahmed');
      expect(detail.events.last.createdAt, isNotNull);
    });

    test('nobody recorded means null actors, not empty ones', () {
      final detail = EmergencyAdvancePayoutDetail.fromJson(
        emergencyRecordJson(),
      );

      expect(detail.createdBy?.fullName, 'Tanvir Ahmed');
      expect(detail.resolvedBy, isNull);
      expect(detail.routeStartedBy, isNull);
      expect(detail.routeStartedAt, isNull);
      expect(detail.payrollPayment, isNull);
    });

    test(
      'a creation state reads the prediction, the takeover and the source',
      () {
        final state = EmergencyAdvanceCreationState.fromJson({
          ...creationStateJson(route: 'ADVANCE', suggested: 30000, max: 15000),
          // `cap` is the newer name for `max_amount`.
          'cap': 16000,
          'suggested_from': 'ADVANCE',
          'adopt_advance': {
            'id': 77,
            'status': 'PENDING',
            'status_display': 'Pending',
            'advance_amount': '30000.00',
            'disbursed_amount': '0.00',
          },
          'recovery_period': {'id': 27, 'period_name': 'December 2026'},
        });

        expect(state.maxAmount, 16000);
        expect(state.suggestedAmount, 30000);
        expect(state.suggestedFrom, 'ADVANCE');
        expect(state.adoptAdvance?.id, 77);
        expect(state.adoptAdvance?.statusDisplay, 'Pending');
        expect(state.adoptAdvance?.advanceAmount, 30000);
        expect(state.recoveryPeriodName, 'December 2026');
      },
    );

    test('an older creation state still reads max_amount', () {
      final state = EmergencyAdvanceCreationState.fromJson(creationStateJson());

      expect(state.maxAmount, 48500);
      expect(state.suggestedFrom, isNull);
      expect(state.adoptAdvance, isNull);
      expect(state.recoveryPeriodName, isNull);
    });

    test('overCapBy measures how far an amount is above the prediction', () {
      final state = EmergencyAdvanceCreationState.fromJson(
        creationStateJson(max: 48500),
      );

      expect(state.overCapBy(48500), 0);
      // Cent rounding does not count as over.
      expect(state.overCapBy(48500.004), 0);
      expect(state.overCapBy(50000), 1500);

      // No prediction (the limit could not be worked out): nothing is over.
      final unknown = EmergencyAdvanceCreationState.fromJson(
        creationStateJson(route: 'ADVANCE', max: null),
      );
      expect(unknown.overCapBy(1e9), 0);
    });

    test('a record carries its over-cap confirmation and excess advance', () {
      final plain = EmergencyAdvancePayoutDetail.fromJson(
        emergencyRecordJson(),
      );
      expect(plain.overCapAcknowledged, isFalse);
      expect(plain.excessAdvanceId, isNull);

      final over = EmergencyAdvancePayoutDetail.fromJson({
        ...emergencyRecordJson(),
        'over_cap_acknowledged': true,
        'excess_advance_id': 91,
        'excess_advance_status': 'APPROVED',
      });
      expect(over.overCapAcknowledged, isTrue);
      expect(over.excessAdvanceId, 91);
      expect(over.excessAdvanceStatus, 'APPROVED');
    });

    test('a bulk preview row says what a line would become', () {
      final preview = EmergencyAdvanceBulkPreview.fromJson({
        'preview': true,
        'ok': false,
        'rows': [
          {
            'index': 0,
            'employee_name': 'Syed Niloy',
            'pay_period_name': 'November 2026',
            'route': 'ADVANCE',
            'suggested_amount': 15000,
            'cap': 15000,
            'amount': 20000,
            'over_cap': 5000,
            'adopt_advance': {
              'id': 9,
              'status': 'PENDING',
              'status_display': 'Pending',
              'advance_amount': '20000.00',
              'disbursed_amount': '1000.00',
            },
            'recovery_period': {'id': 27, 'period_name': 'December 2026'},
            'warnings': ['Heads up'],
            'blocked_reason': null,
          },
          {'index': 1, 'blocked_reason': 'Nothing is left to pay.'},
        ],
      });

      expect(preview.ok, isFalse);
      final first = preview.rows.first;
      expect(first.route, 'ADVANCE');
      expect(first.isOverCap, isTrue);
      expect(first.overCap, 5000);
      expect(first.adoptAdvance?.disbursedAmount, 1000);
      expect(first.recoveryPeriodName, 'December 2026');
      expect(first.warnings, ['Heads up']);
      expect(first.isBlocked, isFalse);
      expect(preview.rows.last.isBlocked, isTrue);
    });

    test('a bulk row sends only what was filled in', () {
      expect(
        const EmergencyAdvanceBulkRow(
          employeeId: 'TCL1',
          payPeriodId: 26,
        ).toJson(),
        {'employee': 'TCL1', 'pay_period': 26, 'acknowledge_over_cap': false},
      );
      expect(
        const EmergencyAdvanceBulkRow(
          employeeId: 'TCL1',
          payPeriodId: 26,
          amount: ' 500 ',
          remarks: 'urgent',
          acknowledgeOverCap: true,
        ).toJson(),
        {
          'employee': 'TCL1',
          'pay_period': 26,
          'amount': '500',
          'remarks': 'urgent',
          'acknowledge_over_cap': true,
        },
      );
    });

    test('a bulk result and a refusal that names rows', () {
      final result = EmergencyAdvanceBulkResult.fromJson({
        'created': [7, 8],
        'count': 2,
        'total': '30000.00',
      });
      expect(result.createdIds, [7, 8]);
      expect(result.count, 2);
      expect(result.total, 30000);

      final byIndex = EmergencyAdvanceBulkRowError.byIndexFrom({
        'error': '1 of 2 rows could not be recorded, so none was.',
        'rows': [
          {'index': 1, 'employee': 'TCL2', 'error': 'Already open.'},
        ],
      });
      expect(byIndex, {1: 'Already open.'});
      expect(EmergencyAdvanceBulkRowError.byIndexFrom({'error': 'x'}), isEmpty);
    });

    test('the summary counts advances still to disburse', () {
      final summary = EmergencyAdvanceSummary.fromJson({
        'total': 12,
        'payable_now': 3,
        'needs_advance': 2,
        'to_disburse': 1,
      });
      expect(summary.toDisburse, 1);
      expect(EmergencyAdvanceSummary.fromJson({'total': 1}).toDisburse, 0);
    });

    test('the answer to raising an advance can carry a submit error', () {
      final plain = EmergencyAdvancePayoutDetail.fromJson(
        emergencyRecordJson(scenario: EmergencyScenario.advanceDraft),
      );
      expect(plain.submitError, isNull);

      final failed = EmergencyAdvancePayoutDetail.fromJson({
        ...emergencyRecordJson(scenario: EmergencyScenario.advanceDraft),
        'submit_error': 'No approval workflow is configured.',
      });
      expect(failed.submitError, 'No approval workflow is configured.');
    });
  });
}
