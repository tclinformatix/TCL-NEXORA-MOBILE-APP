import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/loan/loan_management_models.dart';
import 'package:nexora/screens/loan/utils/loan_utils.dart';

LoanTypeOptionModel _type({
  double? max = 100000,
  int months = 24,
  double rate = 5,
}) => LoanTypeOptionModel(
  id: 3,
  code: 'CAR',
  name: 'Car Loan',
  maxLoanAmount: max,
  interestRate: rate,
  maxRepaymentPeriodMonths: months,
  repaymentType: 'EQUAL_INSTALLMENT',
);

LoanTermsProblems _check({
  LoanTypeOptionModel? type,
  double? amount,
  int? installments,
  DateTime? loanDate,
  DateTime? repaymentStart,
}) => checkLoanTerms(
  type: type,
  amount: amount,
  installments: installments,
  loanDate: loanDate,
  repaymentStart: repaymentStart,
  money: (v) => v.toStringAsFixed(0),
);

void main() {
  group('checkLoanTerms', () {
    test('an empty form has nothing to complain about yet', () {
      expect(_check(type: _type()).any, isFalse);
    });

    test('an amount over the type\'s ceiling is named with the ceiling', () {
      final problems = _check(type: _type(), amount: 150000);
      expect(
        problems.amount,
        'Loan amount cannot exceed the maximum allowed: 100000',
      );
      expect(_check(type: _type(), amount: 100000).amount, isNull);
    });

    test('a percentage-of-salary type has no ceiling to check client-side', () {
      expect(_check(type: _type(max: null), amount: 9999999).amount, isNull);
    });

    test('installments over the type\'s tenure are refused', () {
      expect(
        _check(type: _type(), installments: 25).installments,
        'Total installments cannot exceed the maximum allowed: 24 months',
      );
      expect(_check(type: _type(), installments: 24).installments, isNull);
    });

    test('nothing is checked against a type that has not been chosen', () {
      expect(_check(amount: 1e9, installments: 999).any, isFalse);
    });

    test('repayment cannot start before the loan date', () {
      final problems = _check(
        loanDate: DateTime(2026, 10, 10, 14, 30),
        repaymentStart: DateTime(2026, 10, 9),
      );
      expect(problems.repaymentStart, isNotNull);
      // The same day is fine, whatever the time of day the loan date carries.
      expect(
        _check(
          loanDate: DateTime(2026, 10, 10, 14, 30),
          repaymentStart: DateTime(2026, 10, 10),
        ).repaymentStart,
        isNull,
      );
    });
  });

  group('estimatedInstallment', () {
    test('is principal plus flat interest over the installments', () {
      expect(
        estimatedInstallment(amount: 60000, installments: 12, interestRate: 5),
        5250,
      );
      expect(
        estimatedInstallment(amount: 12000, installments: 12, interestRate: 0),
        1000,
      );
    });

    test('is zero until both amount and installments are typed', () {
      expect(
        estimatedInstallment(amount: null, installments: 12, interestRate: 5),
        0,
      );
      expect(
        estimatedInstallment(amount: 1000, installments: 0, interestRate: 5),
        0,
      );
    });
  });

  group('wording', () {
    test('status labels and a percent that drops a pointless decimal', () {
      expect(loanStatusLabel('PENDING'), 'Pending Approval');
      expect(loanStatusLabel('active'), 'Active');
      expect(loanStatusLabel('SOMETHING'), 'SOMETHING');
      expect(formatPercent('10.00'), '10%');
      expect(formatPercent('12.5'), '12.5%');
      expect(trimTrailingZeros('5000.00'), '5000');
      expect(trimTrailingZeros('5000.50'), '5000.5');
    });
  });
}
