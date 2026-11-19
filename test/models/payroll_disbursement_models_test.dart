import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';

import '../helpers/payroll_disbursement_fixtures.dart';

void main() {
  group('PayrollDisbursementRun', () {
    test('reads the queue row: money, people and locations', () {
      final run = PayrollDisbursementRun.fromJson(
        disbursementRunJson(
          paidCount: 5,
          partialCount: 2,
          heldCount: 1,
          paidTotal: '60000.00',
          heldAmount: '10000.00',
        ),
      );

      expect(run.runName, 'May 2026 Payroll');
      expect(run.netTotal, 250000);
      expect(run.paidTotal, 60000);
      expect(run.outstandingTotal, 190000);
      expect(run.readyAmount, 180000);
      expect(run.partialCount, 2);
      expect(run.locationSummary, 'Head Office, Site A +1');
      expect(run.approvedAt, isNotNull);
      // The queue's rows carry no detail.
      expect(run.canDisburse, isFalse);
      expect(run.vouchers, isNull);
    });

    test('the run page adds can_disburse and the voucher trail', () {
      final run = PayrollDisbursementRun.fromJson(
        disbursementRunJson(detail: true),
      );

      expect(run.canDisburse, isTrue);
      expect(run.vouchers?.accrual?.voucherNo, 'JV-0001');
      expect(run.vouchers?.accrual?.isAccrual, isTrue);
      expect(run.vouchers?.isEmpty, isFalse);
    });

    test('what is held is never "ready", and never goes below zero', () {
      final run = PayrollDisbursementRun.fromJson(
        disbursementRunJson(paidTotal: '250000.00', heldAmount: '5.00'),
      );
      expect(run.readyAmount, 0);
    });
  });

  group('PayrollRecordsPage', () {
    test('reads rows, page position and the per-state counts', () {
      final page = PayrollRecordsPage.fromJson({
        'count': 25,
        'total_pages': 2,
        'current_page': 1,
        'page_size': 20,
        'counts': {'payable': 22, 'held': 3, 'paid': 0},
        'results': [
          disbursementRecordJson('E001', paid: '4000.00'),
          disbursementRecordJson('E002', onHold: true),
          disbursementRecordJson('E003', isPaid: true),
        ],
      }, 20);

      expect(page.page.count, 25);
      expect(page.page.totalPages, 2);
      expect(page.counts['payable'], 22);

      final partial = page.records[0];
      expect(partial.isPartial, isTrue);
      expect(partial.isPayable, isTrue);
      expect(partial.outstanding, 6000);

      final held = page.records[1];
      expect(held.onHold, isTrue);
      expect(held.isPayable, isFalse);
      expect(held.hold?.categoryDisplay, 'Clearance pending');

      final paid = page.records[2];
      expect(paid.isPaid, isTrue);
      expect(paid.isPayable, isFalse);
      expect(paid.methodValue, 'BANK');
      expect(paid.lastPaymentDate, isNotNull);
      expect(paid.hasBankAccount, isTrue);
    });
  });

  group('PayrollHoldsPage', () {
    test('accepts a paginated answer', () {
      final page = PayrollHoldsPage.fromJson({
        'count': 2,
        'total_pages': 1,
        'current_page': 1,
        'results': [
          salaryHoldJson(1, 'E001'),
          salaryHoldJson(2, 'E002', status: 'RELEASED'),
        ],
      }, 20);

      expect(page.holds, hasLength(2));
      expect(page.holds[0].isActive, isTrue);
      expect(page.holds[0].heldByName, 'Hira Rahman');
      expect(page.holds[1].isActive, isFalse);
      expect(page.holds[1].releasedByName, 'Rafi Khan');
      expect(page.holds[1].releaseNote, 'Form received');
      expect(page.holds[0].outstanding, 10000);
    });

    test('accepts the bare list an unpaged call sends', () {
      final page = PayrollHoldsPage.fromJson([salaryHoldJson(1, 'E001')], 20);

      expect(page.holds, hasLength(1));
      expect(page.page.count, 1);
    });
  });

  group('Filters and readiness', () {
    test('scoped utils parse locations and pay periods', () {
      final utils = PayrollDisbursementScopedUtils.fromJson({
        'locations': {
          'count': 1,
          'next': null,
          'results': [
            {'id': 1, 'name': 'Head Office'},
          ],
        },
        'payperiods': {
          'count': 1,
          'next': 'http://x/?payperiods_page=2',
          'results': [
            {
              'id': 3,
              'period_name': 'May 2026',
              'start_date': '2026-05-01',
              'end_date': '2026-05-31',
            },
          ],
        },
      });

      expect(utils.locations?.results.single.name, 'Head Office');
      expect(utils.payPeriods?.results.single.periodName, 'May 2026');
      expect(utils.payPeriods?.hasMore, isTrue);
      expect(PayrollDisbursementScopedUtils.fromJson({}).locations, isNull);
    });

    test('only an explicit "not ready" blocks paying', () {
      expect(const PayrollErpReadiness().blocksPayment, isFalse);
      expect(
        PayrollErpReadiness.fromJson({
          'disbursement_ready': false,
          'disbursement_blockers': ['No payable account.'],
        }).blocksPayment,
        isTrue,
      );
      expect(
        PayrollErpReadiness.fromJson({'configured': null}).blocksPayment,
        isFalse,
      );
    });
  });

  group('bank advice', () {
    test('an issued or draft letter can be paid against; others cannot', () {
      PayrollBankAdvice letter(String status) =>
          PayrollBankAdvice.fromJson(bankAdviceJson(status: status));

      expect(letter('ISSUED').isAttachable, isTrue);
      expect(letter('DRAFT').isAttachable, isTrue);
      expect(letter('DRAFT').isDraft, isTrue);
      expect(letter('DISBURSED').isAttachable, isFalse);
      expect(letter('CANCELLED').isAttachable, isFalse);
    });

    test('the picker label marks a draft', () {
      String money(double v) => v.toStringAsFixed(0);
      expect(
        PayrollBankAdvice.fromJson(bankAdviceJson()).optionLabel(money),
        'ADV/2026/0001 — 3 employee(s) · 30000',
      );
      expect(
        PayrollBankAdvice.fromJson(
          bankAdviceJson(status: 'DRAFT'),
        ).optionLabel(money),
        'ADV/2026/0001 (Draft) — 3 employee(s) · 30000',
      );
    });

    test('reads when it was raised, so the latest can come first', () {
      expect(
        PayrollBankAdvice.fromJson(
          bankAdviceJson(createdAt: '2026-06-03T10:15:00+06:00'),
        ).createdAt,
        isNotNull,
      );
      expect(PayrollBankAdvice.fromJson(bankAdviceJson()).createdAt, isNull);
    });

    test('a line reports how much of it has been paid under the letter', () {
      final line = PayrollBankAdviceLine.fromJson({
        'employee': 'E001',
        'employee_name': 'Person 1',
        'amount': '4000.00',
        'amount_paid': '2500.00',
        'remaining': '1500.00',
        'settled': false,
      });

      expect(line.amountPaid, 2500);
      expect(line.payableAmount, 1500);
      expect(line.isSettled, isFalse);
    });

    test('a settled line has nothing left, whatever else is reported', () {
      final settled = PayrollBankAdviceLine.fromJson({
        'employee': 'E001',
        'amount': '4000.00',
        'settled': true,
      });
      expect(settled.isSettled, isTrue);

      final drained = PayrollBankAdviceLine.fromJson({
        'employee': 'E001',
        'amount': '4000.00',
        'remaining': '0.00',
      });
      expect(drained.isSettled, isTrue);
      expect(drained.payableAmount, 0);
    });

    test('an older server sends no progress: the line is its whole amount', () {
      final line = PayrollBankAdviceLine.fromJson({
        'employee': 'E001',
        'amount': '4000.00',
      });

      expect(line.amountPaid, isNull);
      expect(line.remaining, isNull);
      expect(line.settled, isNull);
      expect(line.payableAmount, 4000);
      expect(line.isSettled, isFalse);
    });
  });

  test('a cheque page is read from the ERP leaf', () {
    final leaf = PayrollChequeLeaf.fromJson({
      'id': 'a1b2',
      'cheque_page_number': '000127',
      'numeric_number': 127,
    });

    expect(leaf.id, 'a1b2');
    expect(leaf.label, '000127');
    expect(leaf.numericNumber, 127);
  });

  test('a disbursement answer names who was paid in full and in part', () {
    final result = PayrollDisburseResult.fromJson({
      'message': 'Disbursed: 2 paid in full and 1 paid in part.',
      'run_status': 'PAID',
      'paid': ['E001', 'E002'],
      'part_paid': ['E003'],
      'skipped_on_hold': ['E004'],
    });

    expect(result.paid, hasLength(2));
    expect(result.partPaid, ['E003']);
    expect(result.skippedOnHold, ['E004']);
    expect(result.runIsPaid, isTrue);
  });
}
