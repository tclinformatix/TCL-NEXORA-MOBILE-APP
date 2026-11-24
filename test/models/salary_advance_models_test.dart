import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Colors;
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/screens/salaryAdvance/utils/salary_advance_utils.dart';

void main() {
  group('SalaryAdvancePayPeriodModel', () {
    test('reads approved_payroll_run_id only when the API sent it', () {
      final plain = SalaryAdvancePayPeriodModel.fromJson({
        'id': 37,
        'period_name': 'July 2027',
        'start_date': '2027-07-01',
        'end_date': '2027-07-31',
      });
      final approved = SalaryAdvancePayPeriodModel.fromJson({
        'id': 38,
        'period_name': 'August 2027',
        'approved_payroll_run_id': 14,
      });

      expect(plain.approvedPayrollRunId, isNull);
      expect(plain.startDate, DateTime(2027, 7, 1));
      expect(approved.approvedPayrollRunId, 14);
    });
  });

  group('advance-headroom response', () {
    final json = <String, dynamic>{
      'scenario': 'NORMAL',
      'reason': null,
      'pay_period': {'id': 37, 'name': 'July 2027'},
      'headroom': {
        'basic_cap': '40000.00',
        'same_period_advances': '10000.00',
        'basic_headroom': '30000.00',
        'projected_net': '28500.00',
        'pending_same_period_advances': '2000.00',
        'carried_forward': '0.00',
        'net_cap': '26500.00',
        'max_requestable': '26500',
        'binding_constraint': 'NET',
        'loans': [
          {
            'id': 7,
            'name': 'Car Loan',
            'scheduled_amount': '3000.00',
            'remaining_balance': '12000.00',
            'adjusted_amount': '1500.00',
            'other_adjustment': null,
          },
          {
            'id': 9,
            'name': 'Bike Loan',
            'scheduled_amount': '500.00',
            'remaining_balance': '2000.00',
            'adjusted_amount': null,
            'other_adjustment': {'amount': '250.00', 'advance': 61},
          },
        ],
      },
      'projection': {
        'assumptions': [
          {'code': 'MESS_ESTIMATED_LAST_PERIOD', 'message': 'Mess estimated'},
        ],
        'warnings': <dynamic>[],
      },
    };

    test('reads the caps, the binding limit and the loans', () {
      final evaluation = EmergencyAdvanceHeadroomEvaluation.tryParse(json)!;
      final figures = evaluation.figures!;

      expect(figures.maxRequestable, 26500);
      expect(figures.isNetBinding, isTrue);
      expect(figures.samePeriodAdvances, 10000);
      expect(figures.pendingSamePeriodAdvances, 2000);
      expect(evaluation.assumptions.map((n) => n.message), ['Mess estimated']);
      expect(evaluation.warnings, isEmpty);

      expect(figures.loans.map((l) => l.name), ['Car Loan', 'Bike Loan']);
      expect(figures.loans.first.adjustedAmount, 1500);
      expect(figures.loans.last.adjustedAmount, isNull);
      expect(figures.loans.last.otherAdjustment?.advanceId, 61);
      expect(figures.adjustedLoans.single.id, 7);
    });

    test('an older server still sends outstanding_advances', () {
      final headroom = Map<String, dynamic>.of(
        json['headroom'] as Map<String, dynamic>,
      )..remove('same_period_advances');
      final old = {
        ...json,
        'headroom': {...headroom, 'outstanding_advances': '7000.00'},
      };

      final figures = EmergencyAdvanceHeadroomEvaluation.tryParse(
        old,
      )!.figures!;
      expect(figures.samePeriodAdvances, 7000);
    });

    test(
      'a period that cannot take an advance has no figures, only a reason',
      () {
        final blocked = EmergencyAdvanceHeadroomEvaluation.tryParse({
          'scenario': 'INVALID_PERIOD',
          'reason': 'Choose a later period.',
          'headroom': null,
        })!;
        final early = EmergencyAdvanceHeadroomEvaluation.tryParse({
          'scenario': 'EARLY_PAYOUT',
          'reason': 'Payroll is approved.',
          'headroom': null,
        })!;

        expect(blocked.figures, isNull);
        expect(blocked.reason, 'Choose a later period.');
        expect(blocked.isBlocked, isFalse);
        expect(early.isEarlyPayout, isTrue);
        expect(
          EmergencyAdvanceHeadroomEvaluation.tryParse({
            'scenario': 'BLOCKED',
            'headroom': null,
          })!.isBlocked,
          isTrue,
        );
      },
    );
  });

  group('single-period advances', () {
    test('only advances raised with installments are described as such', () {
      expect(isSinglePeriodAdvance(1), isTrue);
      expect(isSinglePeriodAdvance(0), isTrue);
      expect(isSinglePeriodAdvance(3), isFalse);
      expect(recoveryPlanLabel(1), 'Single period');
      expect(recoveryPlanLabel(3), '3 installments');
    });
  });

  group('conversion to a salary payment', () {
    Map<String, dynamic> conversion({
      bool available = true,
      String amount = '20000.00',
      String undisbursed = '30000.00',
    }) => {
      'available': available,
      'reason': available ? null : 'The salary for this period has been paid.',
      'amount': amount,
      'outstanding': '20000.00',
      'undisbursed': undisbursed,
      'run': {
        'id': 9,
        'name': 'November Payroll',
        'period': 'November 2026',
        'net_salary': '60000.00',
        'amount_paid': '40000.00',
      },
    };

    Map<String, dynamic> listRow(Map<String, dynamic>? conversion) => {
      'id': 5,
      'employee_id': 'TCL10126',
      'employee_name': 'Syed Niloy',
      'advance_amount': '30000.00',
      'status': 'APPROVED',
      if (conversion != null) 'conversion': conversion,
    };

    test('reads what the conversion pays and the run it pays through', () {
      final parsed = SalaryAdvanceConversion.tryParse(conversion())!;

      expect(parsed.available, isTrue);
      expect(parsed.amount, 20000);
      expect(parsed.undisbursed, 30000);
      expect(parsed.runId, 9);
      expect(parsed.runName, 'November Payroll');
      expect(parsed.period, 'November 2026');
      // The salary owes less than is left of the advance.
      expect(parsed.isCapped, isTrue);
    });

    test('a conversion that pays all of what is left is not capped', () {
      final parsed = SalaryAdvanceConversion.tryParse(
        conversion(amount: '30000.00'),
      )!;
      expect(parsed.isCapped, isFalse);
    });

    test('no conversion block, no conversion', () {
      expect(SalaryAdvanceConversion.tryParse(null), isNull);
      expect(SalaryAdvanceConversion.tryParse('x'), isNull);
    });

    test('a list row to convert is not disbursable in a batch', () {
      final open = SalaryAdvanceListItemModel.fromJson(listRow(null));
      expect(open.canConvert, isFalse);
      expect(open.isDisbursable, isTrue);

      final toConvert = SalaryAdvanceListItemModel.fromJson(
        listRow(conversion()),
      );
      expect(toConvert.canConvert, isTrue);
      expect(toConvert.isDisbursable, isFalse);

      // A conversion that is not on offer does not block the batch.
      final notAvailable = SalaryAdvanceListItemModel.fromJson(
        listRow(conversion(available: false)),
      );
      expect(notAvailable.canConvert, isFalse);
      expect(notAvailable.isDisbursable, isTrue);
    });

    test('the answer of a conversion carries the note about a remainder', () {
      final result = SalaryAdvanceConvertResult.fromJson({
        'advance_id': 5,
        'status': 'APPROVED',
        'converted_amount': '20000.00',
        'left_on_advance': '10000.00',
        'note': '10,000.00 was more than the salary still owed.',
      });

      expect(result.convertedAmount, 20000);
      expect(result.leftOnAdvance, 10000);
      expect(result.note, contains('more than the salary'));

      final plain = SalaryAdvanceConvertResult.fromJson({
        'status': 'CONVERTED',
        'converted_amount': '30000.00',
        'left_on_advance': '0.00',
        'note': null,
      });
      expect(plain.note, isNull);
    });

    test('CONVERTED reads as a status of its own', () {
      expect(salaryAdvanceStatusLabel('CONVERTED'), 'Converted to Salary');
      expect(salaryAdvanceStatusColor('CONVERTED'), isNot(Colors.grey));
    });
  });

  group('SalaryAdvancePayPeriodStatistics', () {
    test('an unprocessed period reads expected_amount / remaining_after', () {
      final stats = SalaryAdvancePayPeriodStatistics.tryParse({
        'id': 26,
        'name': 'November 2026',
        'start_date': '2026-11-01',
        'end_date': '2026-11-30',
        'is_processed': false,
        'entries': [
          {
            'employee': {
              'employee_id': 'TCL10125',
              'employee_full_name': 'Ahsanul Amin Shanto',
              'department': 'SQA',
              'designation': null,
              'location': 'Head Office',
            },
            'advance_id': 105,
            'expected_amount': 5000.0,
            'remaining_after': 0.0,
          },
        ],
      })!;

      expect(stats.isProcessed, isFalse);
      expect(stats.entries.single.advanceId, 105);
      expect(stats.entries.single.amount, '5000.0');
      expect(stats.entries.single.balance, '0.0');
      expect(stats.entries.single.employee.designation, '');
      expect(stats.entries.single.employee.location, 'Head Office');
    });

    test('a processed period reads amount_recovered / balance_after', () {
      final stats = SalaryAdvancePayPeriodStatistics.tryParse({
        'id': 25,
        'name': 'October 2026',
        'is_processed': true,
        'entries': [
          {
            'employee': {'employee_id': 'TCL1', 'employee_full_name': 'A'},
            'advance_id': 98,
            'amount_recovered': 25000.0,
            'balance_after': 1000.0,
          },
        ],
      })!;

      expect(stats.entries.single.amount, '25000.0');
      expect(stats.entries.single.balance, '1000.0');
    });

    test('is null when the response has no pay_period', () {
      expect(SalaryAdvancePayPeriodStatistics.tryParse(null), isNull);
    });
  });

  group('SalaryAdvanceDetailModel', () {
    final json = <String, dynamic>{
      'id': 105,
      'employee': 'TCL10125',
      'employee_name': 'Ahsanul',
      'employee_full_name': 'Ahsanul Amin Shanto',
      'advance_amount': '5000.00',
      'advance_date': '2026-10-12',
      'recovery_start_period': 26,
      'recovery_period_name': 'November 2026',
      'recovery_installments': 2,
      'installment_amount': '2500.00',
      'total_recovered': '2500.00',
      'remaining_balance': '2500.00',
      'status': 'DISBURSED',
      'approved_by_name': 'Tanvir',
      'approved_at': '2026-10-12T13:08:16.281758+06:00',
      'reason': 'test reason 2',
      'purpose': '',
      'purpose_display': '',
      'remarks': '',
      'employee_details': {
        'employee_id': 'TCL10125',
        'employee_full_name': 'Ahsanul Amin Shanto',
        'company_name': 'Tanvir Constructions Limited',
        'designation': 'SQA999',
        'department': 'SQA',
      },
      'can_submit': false,
      'can_edit': false,
      'can_delete': false,
      'can_mark_as_paid': false,
      'signatory_details': {
        'success': true,
        'overall_status': 'Approved',
        'task_object_id': '105',
        'data': <String, dynamic>{},
      },
      'created_by_info': {
        'employee_id': 'TCL10125',
        'employee_full_name': 'Ahsanul Amin Shanto',
      },
      'updated_by_info': <String, dynamic>{},
      'emergency_source': null,
    };

    test('parses the details response', () {
      final details = SalaryAdvanceDetailModel.fromJson(json);

      expect(details.employeeId, 'TCL10125');
      expect(details.displayName, 'Ahsanul Amin Shanto');
      expect(details.recoveryStartPeriodId, 26);
      expect(details.recoveredFraction, 0.5);
      expect(details.recoveredInstallments, 1);
      expect(details.employee.companyName, 'Tanvir Constructions Limited');
      expect(details.createdBy?.fullName, 'Ahsanul Amin Shanto');
      expect(details.updatedBy, isNull);
      expect(details.emergencySource, isNull);
      expect(details.signatoryDetails?.layers, isEmpty);
    });

    test('reads the emergency_source of an advance raised for a request', () {
      final details = SalaryAdvanceDetailModel.fromJson({
        ...json,
        'emergency_source': {
          'id': 12,
          'amount': '15000.00',
          'pay_period_name': 'July 2027',
          'created_at': '2026-09-14T11:02:51.512330+06:00',
        },
      });

      expect(details.emergencySource?.id, 12);
      expect(details.emergencySource?.payPeriodName, 'July 2027');
    });

    test('reads the loan installments HR skipped or reduced', () {
      final details = SalaryAdvanceDetailModel.fromJson({
        ...json,
        'loan_adjustments': [
          {
            'loan': 7,
            'loan_name': 'Car Loan',
            'scheduled_amount': '3000.00',
            'amount': '0.00',
          },
          {
            'loan': 9,
            'loan_name': 'Bike Loan',
            'scheduled_amount': '500.00',
            'amount': '250.50',
          },
        ],
      });

      expect(details.loanAdjustments.map((a) => a.loanId), [7, 9]);
      expect(details.loanAdjustments.first.isSkip, isTrue);
      expect(details.loanAdjustments.last.isSkip, isFalse);
      // None sent (an advance raised without any, or from My Advances).
      expect(SalaryAdvanceDetailModel.fromJson(json).loanAdjustments, isEmpty);
    });
  });

  group('SalaryAdvanceEmployeeStatistics', () {
    test('parses the schedule rows, their vouchers and the history', () {
      final stats = SalaryAdvanceEmployeeStatistics.fromJson({
        'employee': {
          'employee_id': 'TCL10125',
          'employee_full_name': 'Ahsanul Amin Shanto',
          'company_id': 1,
          'department': 'SQA',
          'designation': 'SQA999',
          'location': 'Head Office',
        },
        'current_advance': {
          'id': 105,
          'advance_amount': 5000.0,
          'recovery_installments': 2,
          'installment_amount': 2500.0,
          'total_recovered': 2500.0,
          'remaining_balance': 2500.0,
          'status': 'DISBURSED',
          'period_breakdown': [
            {
              'pay_period_id': 26,
              'pay_period_name': 'November 2026',
              'status': 'past',
              'collected': 2500.0,
              'due': 0.0,
              'voucher': {
                'voucher_no': 'JV-1',
                'journal_entry_id': 'abc',
                'status': 'POSTED',
              },
            },
            {
              'pay_period_id': 27,
              'pay_period_name': 'December 2026',
              'status': 'future',
              'collected': 0.0,
              'due': 2500.0,
              'is_estimated': true,
            },
          ],
        },
        'other_advances': [
          {
            'id': 98,
            'advance_amount': 25000.0,
            'recovered_amount': 0.0,
            'remaining_balance': 25000.0,
            'recovered_percentage': 0.0,
            'is_settled': false,
            'status': 'DISBURSED',
            'status_display': 'Disbursed',
          },
        ],
        'summary': {
          'advance_count': 5,
          'total_taken': 75400.0,
          'total_recovered': 0.0,
          'total_outstanding': 75400.0,
        },
      });

      expect(stats.employee.companyId, 1);
      final rows = stats.currentAdvance.periodBreakdown;
      expect(rows, hasLength(2));
      expect(rows.first.voucher?.journalEntryId, 'abc');
      expect(rows.last.voucher, isNull);
      expect(rows.last.isEstimated, isTrue);
      expect(stats.currentAdvance.settledPeriods, 1);
      expect(stats.currentAdvance.collectedTotal, 2500);
      expect(stats.otherAdvances.single.id, 98);
      expect(stats.summary.advanceCount, 5);
    });
  });

  group('SalaryAdvanceDisbursementsModel', () {
    test('parses rows and tells which can be voided', () {
      final data = SalaryAdvanceDisbursementsModel.fromJson({
        'id': 105,
        'status': 'DISBURSED',
        'approved_amount': '5000.00',
        'disbursed_total': '5000.00',
        'outstanding_to_disburse': '0.00',
        'disbursements': [
          {
            'id': 13,
            'disbursed_amount': '5000.00',
            'disbursement_date': '2026-10-12',
            'payment_method': 'CHEQUE',
            'status': 'POSTED',
            'is_legacy_backfill': false,
            'voucher': {
              'voucher_no': 'BPV-2610-0010',
              'journal_entry_id': 'je-1',
              'status': 'SUBMITTED',
            },
            'cheque_number': '7164544',
            'cheque_date': '2026-10-12',
            'is_post_dated': false,
            'payee_name': null,
            'erp_cheque_id': '2567',
            'erp_bank_transaction_id': null,
          },
          {
            'id': 14,
            'disbursed_amount': '100.00',
            'payment_method': 'CASH',
            'status': 'VOIDED',
          },
          {
            'id': 15,
            'disbursed_amount': '100.00',
            'payment_method': 'CASH',
            'status': 'POSTED',
            'is_legacy_backfill': true,
          },
        ],
      });

      final rows = data.disbursements;
      expect(rows.first.chequeNumber, '7164544');
      expect(rows.first.payeeName, isNull);
      expect(rows.first.voucher?.status, 'SUBMITTED');
      expect(rows.map((r) => r.canVoid), [true, false, false]);
      expect(data.outstandingValue, 0);
    });
  });

  group('part-paid advances', () {
    test('the list item reads what is paid and what is left', () {
      final item = SalaryAdvanceListItemModel.fromJson({
        'id': 5,
        'employee_id': 'TCL1',
        'employee_name': 'Syed Niloy',
        'advance_amount': '8000.00',
        'status': 'PARTIALLY_DISBURSED',
        'disbursed_total': '5000.00',
        'outstanding_to_disburse': '3000.00',
      });

      expect(item.disbursedTotal, '5000.00');
      expect(item.outstandingToDisburse, '3000.00');
      expect(item.isPartiallyDisbursed, isTrue);
      expect(item.isDisbursable, isTrue);
    });

    test('only an approved or part-paid advance can be disbursed', () {
      bool disbursable(String status) => SalaryAdvanceListItemModel.fromJson({
        'id': 1,
        'advance_amount': '100.00',
        'status': status,
      }).isDisbursable;

      expect(disbursable('APPROVED'), isTrue);
      expect(disbursable('PARTIALLY_DISBURSED'), isTrue);
      for (final status in [
        'DRAFT',
        'PENDING',
        'DISBURSED',
        'PAID',
        'REJECTED',
      ]) {
        expect(disbursable(status), isFalse, reason: status);
      }
    });

    test('a server that predates part-payment owes the whole amount', () {
      final item = SalaryAdvanceListItemModel.fromJson({
        'id': 1,
        'advance_amount': '2000.00',
        'status': 'APPROVED',
      });

      expect(item.disbursedTotal, '0');
      expect(item.outstandingToDisburse, '2000.00');
    });

    test('the status has a label and a colour of its own', () {
      expect(
        salaryAdvanceStatusLabel('PARTIALLY_DISBURSED'),
        'Partially Disbursed',
      );
      expect(
        salaryAdvanceStatusColor('PARTIALLY_DISBURSED'),
        isNot(salaryAdvanceStatusColor('DISBURSED')),
      );
    });

    test('the details read the totals and know when to show them', () {
      Map<String, dynamic> json(String status, String paid) => {
        'id': 1,
        'employee': 'TCL1',
        'advance_amount': '8000.00',
        'status': status,
        'disbursed_total': paid,
        'outstanding_to_disburse': '3000.00',
      };

      final part = SalaryAdvanceDetailModel.fromJson(
        json('PARTIALLY_DISBURSED', '5000.00'),
      );
      expect(part.disbursedTotal, '5000.00');
      expect(part.outstandingToDisburse, '3000.00');
      expect(part.isPartiallyDisbursed, isTrue);
      expect(part.hasDisbursement, isTrue);

      final draft = SalaryAdvanceDetailModel.fromJson({
        'id': 2,
        'employee': 'TCL1',
        'status': 'DRAFT',
      });
      expect(draft.hasDisbursement, isFalse);
      expect(draft.disbursedTotal, '0');
    });

    test('an amount is checked against what is left, as the server does', () {
      expect(disbursementAmountError('1000', 3000), isNull);
      expect(disbursementAmountError('3000.00', 3000), isNull);
      expect(
        disbursementAmountError('3000.01', 3000),
        'Only ৳3,000.00 is left',
      );
      expect(disbursementAmountError('0', 3000), 'Must be more than zero');
      expect(
        disbursementAmountError('12.345', 3000),
        'Enter an amount with up to 2 decimals',
      );
      expect(
        disbursementAmountError('', 3000),
        'Enter an amount with up to 2 decimals',
      );
      expect(
        disbursementAmountError('abc', 3000),
        'Enter an amount with up to 2 decimals',
      );
    });
  });

  group('outstanding deductions HR can leave out of the limit', () {
    final headroom = <String, dynamic>{
      'basic_cap': '40000.00',
      'same_period_advances': '0.00',
      'basic_headroom': '40000.00',
      'projected_net': '20000.00',
      'pending_same_period_advances': '0.00',
      'carried_forward': '2300.00',
      'net_cap': '20000.00',
      'max_requestable': '20000',
      'binding_constraint': 'NET',
      'outstandings': [
        {
          'run': 21,
          'key': 'Outstanding Advance Recovery',
          'source': 'ADVANCE:12',
          'family': 'ADVANCE',
          'amount': '1500.00',
          'period_name': 'May 2027',
          'skipped': true,
        },
        {
          'run': 22,
          'key': 'Outstanding Monthly Tax Deduction',
          'source': '',
          'family': 'TAX',
          'amount': 800.0,
          'period_name': 'June 2027',
          'skipped': false,
        },
        {
          'run': 23,
          'key': 'Outstanding Loan Recovery',
          'source': 'LOAN:3',
          'amount': '250.00',
          'period_name': 'June 2027',
          'skipped': true,
        },
      ],
    };

    test('the headroom lists each item with where it came from', () {
      final figures = EmergencyAdvanceHeadroomEvaluation.tryParse({
        'scenario': 'NORMAL',
        'headroom': headroom,
        'projection': {'assumptions': [], 'warnings': []},
      })!.figures!;

      expect(figures.outstandings, hasLength(3));
      final first = figures.outstandings.first;
      expect(first.run, 21);
      expect(first.key, 'Outstanding Advance Recovery');
      expect(first.amount, 1500);
      expect(first.periodName, 'May 2027');
      expect(first.skipped, isTrue);
      expect(first.id, '21|ADVANCE:12|Outstanding Advance Recovery');
      expect(first.sourceLabel, 'Advance #12');
      expect(figures.outstandings[1].sourceLabel, isNull);
      expect(figures.outstandings.last.sourceLabel, 'Loan #3');
    });

    test('what the request leaves out is the sum of the skipped items', () {
      final figures = EmergencyAdvanceHeadroomFigures.fromJson(headroom);

      expect(figures.skippedOutstanding, 1750);
    });

    test(
      'a headroom without outstandings (older server, none owed) has none',
      () {
        final figures = EmergencyAdvanceHeadroomFigures.fromJson({
          ...headroom,
          'outstandings': null,
        });

        expect(figures.outstandings, isEmpty);
        expect(figures.skippedOutstanding, 0);
      },
    );

    test('the advance keeps the skips it was saved with', () {
      final details = SalaryAdvanceDetailModel.fromJson({
        'id': 1,
        'employee': 'TCL1',
        'status': 'DRAFT',
        'outstanding_skips': [
          {
            'run': 21,
            'key': 'Outstanding Advance Recovery',
            'source': 'ADVANCE:12',
          },
          {'run': 22, 'key': 'Outstanding Monthly Tax Deduction'},
        ],
      });

      expect(details.outstandingSkips, hasLength(2));
      expect(details.outstandingSkips.first.source, 'ADVANCE:12');
      // A blank source is how an arrear with no balance behind it is named.
      expect(details.outstandingSkips.last.source, '');
      expect(details.outstandingSkips.last.toJson(), {
        'run': 22,
        'key': 'Outstanding Monthly Tax Deduction',
        'source': '',
      });
    });
  });

  group('SalaryAdvanceVoidResult', () {
    test('keeps the four lists as plain strings', () {
      final result = SalaryAdvanceVoidResult.fromJson({
        'message': 'Disbursement voided',
        'outcome': 'REVERSED',
        'reversed_by_voucher_no': 'JV-2026-000131',
        'status': 'VOIDED',
        'cheques_unwound': ['7164544'],
        'bank_transactions_unwound': ['BT-2026-000081'],
        'needs_attention': [
          'Cheque 7164544 was already PRESENTED when the payroll was reversed. It is marked STOPPED here, but the bank must be told.',
        ],
        'voided_with_it': ['102'],
      });

      expect(result.chequesUnwound, ['7164544']);
      expect(result.bankTransactionsUnwound, ['BT-2026-000081']);
      expect(result.needsAttention, hasLength(1));
      expect(result.voidedWith, ['102']);
    });

    test('the summary names the reversing voucher and what was unwound', () {
      final result = SalaryAdvanceVoidResult.fromJson({
        'outcome': 'REVERSED',
        'reversed_by_voucher_no': 'JV-2026-000131',
        'cheques_unwound': ['7164544'],
        'bank_transactions_unwound': ['BT-1', 'BT-2'],
        'voided_with_it': ['102'],
      });

      expect(
        result.summary,
        'Disbursement voided. Reversing voucher JV-2026-000131 posted. '
        '1 cheque stopped, 2 bank transactions reversed, '
        '1 other disbursement on the same voucher voided.',
      );
    });

    test('a never-posted voucher is cancelled, not reversed', () {
      final result = SalaryAdvanceVoidResult.fromJson({
        'outcome': 'CANCELLED',
        'reversed_by_voucher_no': null,
      });

      expect(result.summary, contains('cancelled rather than reversed'));
    });

    test('missing lists default to empty', () {
      final result = SalaryAdvanceVoidResult.fromJson({'outcome': 'CANCELLED'});

      expect(result.chequesUnwound, isEmpty);
      expect(result.needsAttention, isEmpty);
      expect(result.voidedWith, isEmpty);
    });
  });

  group('SalaryAdvanceApplicationTemplates', () {
    test('only offers a choice when not enforced and more than one', () {
      SalaryAdvanceApplicationTemplates parse(bool enforce, int count) =>
          SalaryAdvanceApplicationTemplates.fromJson({
            'enforce_default': enforce,
            'templates': [
              for (var i = 0; i < count; i++)
                {'id': i + 1, 'name': 'T$i', 'is_default': i == 0},
            ],
          });

      expect(parse(false, 2).canChoose, isTrue);
      expect(parse(true, 2).canChoose, isFalse);
      expect(parse(false, 1).canChoose, isFalse);
    });
  });
}
