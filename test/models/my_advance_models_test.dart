import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salaryAdvance/my_advance_models.dart';

import '../helpers/my_advance_fixtures.dart';

void main() {
  group('MyAdvancePortfolio', () {
    final portfolio = MyAdvancePortfolio.fromJson(portfolioJson());

    test('splits the advances by where they stand', () {
      expect(portfolio.active.map((e) => e.id), [98, 99]);
      expect(portfolio.pending.map((e) => e.id), [105, 106]);
      expect(portfolio.history.map((e) => e.id), [50]);
    });

    test('reads the employee, lifetime totals and next deduction', () {
      expect(portfolio.employee.fullName, 'Ahsanul Amin Shanto');
      expect(portfolio.companyId, 7);
      expect(portfolio.summary.advanceCount, 3);
      expect(portfolio.summary.totalOutstanding, '27500.00');
      expect(portfolio.nextDeduction.payPeriodName, 'November 2026');
      expect(portfolio.nextDeduction.payPeriodId, 26);
      expect(portfolio.nextDeduction.totalDueValue, 27500);
    });

    test('find looks in every section', () {
      expect(portfolio.find(98)?.summary.status, 'DISBURSED');
      expect(portfolio.find(106)?.summary.status, 'PENDING');
      expect(portfolio.find(50)?.summary.isSettled, isTrue);
      expect(portfolio.find(12345), isNull);
    });

    test('only a Draft carries the actions it may still take', () {
      final draft = portfolio.find(105)!;
      expect(draft.canEdit, isTrue);
      expect(draft.canSubmit, isTrue);
      expect(draft.canDelete, isTrue);

      final pending = portfolio.find(106)!;
      expect(pending.canEdit, isFalse);
      expect(pending.canSubmit, isFalse);
      expect(pending.canDelete, isFalse);

      // Active rows have no such flags at all.
      expect(portfolio.find(98)!.canEdit, isFalse);
    });

    test('an active advance keeps its recovery schedule', () {
      final entry = portfolio.find(99)!;
      expect(entry.periodBreakdown.map((r) => r.status), ['past', 'future']);
      expect(entry.periodBreakdown.first.voucher?.voucherNo, 'JV-2026-000010');
      expect(entry.periodBreakdown.last.isEstimated, isTrue);
      expect(portfolio.find(105)!.periodBreakdown, isEmpty);
    });

    test('the next recovery is the first period still to come with an '
        'amount due', () {
      // 99 has October recovered and November projected.
      final next = portfolio.find(99)!.nextDue;
      expect(next?.payPeriodName, 'November 2026');
      expect(next?.dueValue, 2500);
      // 98's only row is the current period.
      expect(portfolio.find(98)!.nextDue?.status, 'current');
      // Nothing is scheduled for a Draft or a closed advance.
      expect(portfolio.find(105)!.nextDue, isNull);
      expect(portfolio.find(50)!.nextDue, isNull);
    });

    test('maps to the shape the shared schedule tab renders', () {
      // The portfolio calls the recovered figure `recovered_amount`; the
      // schedule reads `total_recovered`.
      final stats = portfolio.find(99)!.toScheduleStats();
      expect(stats.id, 99);
      expect(stats.advanceAmount, '5000.00');
      expect(stats.totalRecovered, '2500.00');
      expect(stats.remainingBalance, '2500.00');
      expect(stats.recoveryInstallments, 2);
      expect(stats.periodBreakdown, hasLength(2));
      expect(stats.collectedTotal, 2500);
      expect(stats.dueTotal, 2500);
    });

    test('tolerates a portfolio with nothing in it', () {
      final empty = MyAdvancePortfolio.fromJson({
        'employee': {'employee_id': 'TCL1'},
        'summary': <String, dynamic>{},
        'active': <dynamic>[],
        'pending': <dynamic>[],
        'history': <dynamic>[],
        'next_deduction': {
          'pay_period_id': null,
          'pay_period_name': null,
          'total_due': 0,
        },
      });
      expect(empty.active, isEmpty);
      expect(empty.companyId, isNull);
      expect(empty.nextDeduction.payPeriodName, isNull);
      expect(empty.nextDeduction.payPeriodId, isNull);
      expect(empty.nextDeduction.totalDueValue, 0);
      expect(MyAdvancePortfolio.fromJson(const {}).history, isEmpty);
    });
  });
}
