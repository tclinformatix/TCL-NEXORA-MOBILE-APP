import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';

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

  group('SalaryAdvanceEmergencyRecordModel', () {
    test('parses an importable emergency record', () {
      final record = SalaryAdvanceEmergencyRecordModel.fromJson({
        'id': 12,
        'employee_id': 'TCL10126',
        'employee_name': 'Syed Saurav Anwar Niloy',
        'pay_period': 37,
        'pay_period_name': 'July 2027',
        'kind': 'EMERGENCY_ADVANCE',
        'status': 'NOT_MIGRATED',
        'amount': '15000.00',
        'reason': 'Medical emergency',
        'remarks': '',
        'has_sync_issue': true,
        'created_at': '2026-09-14T11:02:51.512330+06:00',
      });

      expect(record.id, 12);
      expect(record.employeeId, 'TCL10126');
      expect(record.payPeriodId, 37);
      expect(record.amount, '15000.00');
      expect(record.reason, 'Medical emergency');
      expect(record.hasSyncIssue, isTrue);
      expect(record.createdAt, isNotNull);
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

    test('reads the emergency_source of an imported advance', () {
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
