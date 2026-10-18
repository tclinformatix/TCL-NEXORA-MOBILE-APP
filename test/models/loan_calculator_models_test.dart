import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/loan/loan_calculator_models.dart';

import '../helpers/loan_calculator_fixtures.dart';

void main() {
  group('LoanInstallmentResult', () {
    test('reads the string Decimals the calculator sends', () {
      final result = LoanInstallmentResult.fromJson(installmentJson());

      expect(result.loanAmount, 120000);
      expect(result.installmentAmount, 11200);
      expect(result.totalInterest, 14400);
      expect(result.totalPayable, 134400);
      expect(result.effectiveRate, 12);
      expect(result.totalInstallments, 12);
      expect(result.method, LoanCalculationMethod.simple);
    });

    test('reads the method back', () {
      final result = LoanInstallmentResult.fromJson(
        installmentJson(method: 'compound'),
      );

      expect(result.method, LoanCalculationMethod.compound);
      expect(result.installmentAmount, 10661.85);
    });

    test('an unknown method falls back to flat rate, the API default', () {
      expect(LoanCalculationMethod.fromApi('nonsense').apiValue, 'simple');
      expect(LoanCalculationMethod.fromApi(null).apiValue, 'simple');
    });
  });

  group('LoanScheduleResult', () {
    test('carries the summary and a row per installment', () {
      final result = LoanScheduleResult.fromJson(scheduleJson());

      expect(result.totalPayable, 30900);
      expect(result.totalInterest, 900);
      expect(result.monthlyInstallment, 10300);
      expect(result.rows, hasLength(3));
      expect(result.rows.first.installmentNumber, 1);
      expect(result.rows.first.dueDate, DateTime(2026, 11, 1));
      expect(result.rows.last.dueDate, DateTime(2027, 1, 1));
      expect(result.rows.last.balanceAfter, 0);
    });

    test('an empty response is an empty schedule', () {
      final result = LoanScheduleResult.fromJson(const {});

      expect(result.rows, isEmpty);
      expect(result.monthlyInstallment, 0);
    });
  });

  group('LoanEligibilityResult', () {
    test('reads the verdict, the checks and the figures behind them', () {
      final result = LoanEligibilityResult.fromJson(eligibilityJson());

      expect(result.eligible, isTrue);
      expect(result.hasAssessment, isTrue);
      expect(result.checks.map((c) => c.name), [
        'Employee Status',
        'Debt-to-Income Ratio',
      ]);
      expect(result.checks.every((c) => c.passed), isTrue);
      expect(result.recommendedAmount, 50000);
      expect(result.estimatedInstallment, 4375);
      expect(result.totalMonthlyObligations, 9100);
      expect(result.totalInstallments, 12);
      expect(result.maxLoanAmount, 100000);
      expect(result.debtToIncomeRatio, 18.2);
      expect(result.monthlyGross, 50000);
    });

    test('a failed check makes it ineligible', () {
      final result = LoanEligibilityResult.fromJson(
        eligibilityJson(eligible: false),
      );

      expect(result.eligible, isFalse);
      expect(result.checks.last.passed, isFalse);
    });

    test('an unknown employee has a reason and no assessment at all', () {
      final result = LoanEligibilityResult.fromJson(eligibilityNotFoundJson());

      expect(result.eligible, isFalse);
      expect(result.hasAssessment, isFalse);
      expect(result.reason, 'Employee or loan type not found');
      expect(result.recommendedAmount, isNull);
      expect(result.estimatedInstallment, isNull);
      expect(result.debtToIncomeRatio, isNull);
    });

    test('a missing salary structure leaves the ratio and gross null', () {
      final json = eligibilityJson();
      json['details'] = <String, dynamic>{
        ...(json['details'] as Map<String, dynamic>),
        'monthly_gross': null,
        'debt_to_income_ratio': null,
        'max_loan_amount': null,
      };

      final result = LoanEligibilityResult.fromJson(json);

      expect(result.monthlyGross, isNull);
      expect(result.debtToIncomeRatio, isNull);
      expect(result.maxLoanAmount, isNull);
    });
  });

  group('LoanSettlementResult', () {
    test('reads the breakdown and the day count', () {
      final result = LoanSettlementResult.fromJson(settlementJson());

      expect(result.remainingPrincipal, 40000);
      expect(result.accruedInterest, 166.67);
      expect(result.penaltyAmount, 800);
      expect(result.totalSettlementAmount, 40966.67);
      expect(result.settlementDate, DateTime(2026, 10, 18));
      expect(result.daysSinceLastPayment, 20);
    });
  });
}
