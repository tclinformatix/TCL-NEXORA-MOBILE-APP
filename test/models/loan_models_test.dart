import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/loan/loan_details_models.dart';
import 'package:nexora/models/loan/loan_management_models.dart';
import 'package:nexora/models/loan/my_loan_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';

import '../helpers/loan_fixtures.dart';

void main() {
  group('LoanTypeOptionModel', () {
    final types = UtilsPaginatedList.fromJson(
      loanTypesJson(),
      LoanTypeOptionModel.fromJson,
    ).results;

    test('reads the ceilings the form warns against', () {
      expect(types.first.displayName, 'Car Loan (CAR)');
      expect(types.first.maxLoanAmount, 100000);
      expect(types.first.maxRepaymentPeriodMonths, 24);
      expect(types.first.interestRate, 5);
    });

    test('a percentage-of-salary type has no fixed ceiling', () {
      expect(types.last.maxLoanAmount, isNull);
    });
  });

  group('LoanListItemModel', () {
    test('reads the borrower off the employee card', () {
      final item = LoanListItemModel.fromJson(loanListItemJson());
      expect(item.employeeId, 'TCL10125');
      expect(item.employeeName, 'Ahsanul Amin Shanto');
      expect(item.companyId, 7);
      expect(item.loanTypeName, 'Car Loan');
      expect(item.totalInstallments, 12);
    });

    test('repaid fraction is clamped and safe for a zero amount', () {
      expect(
        LoanListItemModel.fromJson(
          loanListItemJson(paid: '15000.00'),
        ).repaidFraction,
        0.25,
      );
      expect(
        LoanListItemModel.fromJson(
          loanListItemJson(amount: '0.00'),
        ).repaidFraction,
        0,
      );
      expect(
        LoanListItemModel.fromJson(
          loanListItemJson(paid: '90000.00'),
        ).repaidFraction,
        1,
      );
    });

    test('approved, disbursed and active loans can still be paid out', () {
      for (final status in ['APPROVED', 'DISBURSED', 'ACTIVE', 'active']) {
        expect(
          LoanListItemModel.fromJson(
            loanListItemJson(status: status),
          ).isDisbursable,
          isTrue,
          reason: status,
        );
      }
      for (final status in [
        'DRAFT',
        'PENDING',
        'COMPLETED',
        'REJECTED',
        'CANCELLED',
      ]) {
        expect(
          LoanListItemModel.fromJson(
            loanListItemJson(status: status),
          ).isDisbursable,
          isFalse,
          reason: status,
        );
      }
    });

    test('the list response carries its paging', () {
      final response = LoanListResponseModel.fromJson(
        loanListJson([loanListItemJson()]),
      );
      expect(response.results, hasLength(1));
      expect(response.totalPages, 1);
      expect(response.currentPage, 1);
    });
  });

  group('LoanDetailModel', () {
    final detail = LoanDetailModel.fromJson(loanDetailsJson(reason: 'Commute'));

    test('reads the terms, the purpose and the flags', () {
      expect(detail.loanTypeId, 3);
      expect(detail.loanTypeName, 'Car Loan');
      expect(detail.companyId, 7);
      expect(detail.totalInstallments, 12);
      expect(detail.purposeDisplay, 'Vehicle');
      expect(detail.reason, 'Commute');
      expect(detail.canEdit, isTrue);
      expect(detail.canSubmit, isTrue);
      expect(detail.canDelete, isTrue);
      expect(detail.displayName, 'Ahsanul Amin Shanto');
    });

    test('a loan past Draft is not editable', () {
      final approved = LoanDetailModel.fromJson(
        loanDetailsJson(status: 'APPROVED'),
      );
      expect(approved.canEdit, isFalse);
      expect(approved.isDisbursableStatus, isTrue);
    });
  });

  group('LoanEmployeeStatistics', () {
    final stats = LoanEmployeeStatistics.fromJson(loanStatisticsJson());

    test('reads the schedule of the viewed loan', () {
      expect(stats.currentLoan.id, 41);
      expect(stats.currentLoan.periodBreakdown.map((r) => r.status), [
        'past',
        'skipped',
        'future',
      ]);
      expect(stats.currentLoan.settledPeriods, 1);
      expect(stats.currentLoan.collectedTotal, 5250);
      expect(stats.currentLoan.dueTotal, 5250);
      expect(
        stats.currentLoan.periodBreakdown.first.voucher?.journalEntryId,
        'je-9',
      );
    });

    test('reads the other loans and the lifetime totals', () {
      expect(stats.otherLoans.single.isSettled, isTrue);
      expect(stats.otherLoans.single.repaidPercentage, 100);
      expect(stats.summary.loanCount, 2);
      expect(stats.summary.totalOutstanding, '54750.00');
      expect(stats.employee.companyId, 7);
    });
  });

  group('LoanAmortization', () {
    test('a loan disbursed with interest off has no schedule', () {
      final empty = LoanAmortization.fromJson(amortizationJson());
      expect(empty.hasSchedule, isFalse);
      expect(empty.interestEnabled, isFalse);
    });

    test('reads the principal / interest split', () {
      final data = LoanAmortization.fromJson(
        amortizationJson(withSchedule: true),
      );
      expect(data.hasSchedule, isTrue);
      expect(data.interestEnabled, isTrue);
      expect(data.isReducingBalance, isTrue);
      expect(data.totalPayable, '61500.00');
      expect(data.paidCount, 1);
      expect(data.schedule.first.payPeriodName, 'November 2026');
      expect(data.schedule.last.isPaid, isFalse);
      expect(data.schedule.last.isPartPaid, isFalse);
    });

    test('a half-paid installment is "part paid", not due', () {
      final row = LoanInstallmentRow.fromJson({
        'id': 3,
        'installment_no': 3,
        'total_amount': '1000.00',
        'is_paid': false,
        'paid_amount': '500.00',
      });
      expect(row.isPartPaid, isTrue);
    });
  });

  group('LoanPayPeriodStatistics', () {
    test(
      'a processed period reads the posted figure, which is amount_paid',
      () {
        final stats = LoanPayPeriodStatistics.tryParse({
          'id': 26,
          'name': 'November 2026',
          'start_date': '2026-11-01',
          'end_date': '2026-11-30',
          'is_processed': true,
          'entries': [
            {
              'employee': {
                'employee_id': 'TCL10125',
                'employee_full_name': 'Ahsanul Amin Shanto',
              },
              'loan_id': 41,
              'amount_paid': '5250.00',
              'balance_after': '49500.00',
            },
          ],
          'total': '5250.00',
          'total_remaining': '49500.00',
          'skipped_entries': [
            {
              'employee': {'employee_id': 'TCL10126'},
              'loan_id': 42,
              'would_be_due': '5000.00',
              'remaining_balance': '20000.00',
            },
          ],
          'skipped_total': '5000.00',
        })!;

        expect(stats.isProcessed, isTrue);
        expect(stats.entries.single.amount, '5250.00');
        expect(stats.entries.single.balance, '49500.00');
        expect(stats.entries.single.loanId, 41);
        expect(stats.skippedEntries.single.wouldBeDue, '5000.00');
      },
    );

    test('an unprocessed period reads what payroll expects', () {
      final stats = LoanPayPeriodStatistics.tryParse({
        'id': 27,
        'name': 'December 2026',
        'is_processed': false,
        'entries': [
          {
            'employee': {'employee_id': 'TCL10125'},
            'loan_id': 41,
            'expected_amount': '5250.00',
            'remaining_after': '44250.00',
          },
        ],
      })!;
      expect(stats.entries.single.amount, '5250.00');
      expect(stats.entries.single.balance, '44250.00');
    });

    test('there is nothing to read without a pay period', () {
      expect(LoanPayPeriodStatistics.tryParse(null), isNull);
    });
  });

  group('MyLoanPortfolio', () {
    final portfolio = MyLoanPortfolio.fromJson(loanPortfolioJson());

    test('splits the loans by where they stand', () {
      expect(portfolio.active.map((e) => e.id), [41, 42]);
      expect(portfolio.pending.map((e) => e.id), [55, 56]);
      expect(portfolio.history.map((e) => e.id), [12]);
      expect(portfolio.find(56)?.summary.status, 'PENDING');
      expect(portfolio.find(999), isNull);
    });

    test('reads the employee, totals and next deduction', () {
      expect(portfolio.companyId, 7);
      expect(portfolio.summary.loanCount, 3);
      expect(portfolio.nextDeduction.payPeriodName, 'November 2026');
      expect(portfolio.nextDeduction.totalDueValue, 10250);
    });

    test('only a Draft carries the actions it may still take', () {
      final draft = portfolio.find(55)!;
      expect(
        [draft.canEdit, draft.canSubmit, draft.canDelete],
        [true, true, true],
      );
      expect(portfolio.find(56)!.canEdit, isFalse);
      expect(portfolio.find(41)!.canEdit, isFalse);
    });

    test('the next deduction skips periods already settled or suspended', () {
      final entry = MyLoanEntry.fromJson(
        loanEntryJson(
          id: 41,
          periodBreakdown: [
            {'status': 'past', 'collected': '5250.00', 'due': '0.00'},
            {
              'status': 'skipped',
              'pay_period_name': 'Nov',
              'collected': '0',
              'due': '5250.00',
            },
            {
              'status': 'future',
              'pay_period_name': 'December 2026',
              'collected': '0',
              'due': '5250.00',
            },
          ],
        ),
      );
      expect(entry.nextDue?.payPeriodName, 'December 2026');
    });

    test('the portfolio row is shaped for the shared schedule tab', () {
      final stats = portfolio.find(41)!.toScheduleStats();
      expect(stats.totalPaid, '5250.00');
      expect(stats.remainingBalance, '54750.00');
      expect(stats.periodBreakdown.single.status, 'current');
    });
  });
}
