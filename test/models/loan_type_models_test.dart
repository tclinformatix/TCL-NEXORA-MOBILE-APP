import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/loan/loan_calculator_models.dart';
import 'package:nexora/models/loan/loan_management_models.dart';
import 'package:nexora/models/loan/loan_type_models.dart';
import 'package:nexora/screens/loan/utils/loan_type_utils.dart';

import '../helpers/loan_calculator_fixtures.dart';
import '../helpers/loan_type_fixtures.dart';

void main() {
  group('a list row', () {
    test('reads a fixed type', () {
      final type = loanType(id: 3);

      expect(type.id, 3);
      expect(type.loanName, 'Car Loan');
      expect(type.loanCode, 'LOAN-CAR');
      expect(type.limitType, 'FIXED');
      expect(type.limitTypeDisplay, 'Fixed Amount');
      expect(type.maxLoanAmount, 100000);
      expect(type.maxLoanPercentage, isNull);
      expect(type.isPercentage, isFalse);
      expect(type.interestRate, 5);
      expect(type.interestMethod, 'FLAT');
      expect(type.interestMethodDisplay, 'Flat Rate');
      expect(type.maxRepaymentPeriodMonths, 24);
      expect(type.repaymentType, 'MONTHLY');
      expect(type.repaymentTypeDisplay, 'Monthly Installments');
      expect(type.allowMultiple, isFalse);
      expect(type.isActive, isTrue);
    });

    test('reads a percentage type, which has no amount', () {
      final type = loanType(
        id: 2,
        limitType: 'PERCENTAGE',
        amount: null,
        percentage: '200.00',
      );

      expect(type.isPercentage, isTrue);
      expect(type.maxLoanAmount, isNull);
      expect(type.maxLoanPercentage, 200);
    });

    test('a bare row falls back to the model defaults', () {
      final type = LoanTypeModel.fromJson({'id': 9});

      expect(type.limitType, 'FIXED');
      expect(type.interestMethod, 'FLAT');
      expect(type.interestRate, 0);
      expect(type.loanName, isEmpty);
      expect(type.allowMultiple, isFalse);
      expect(type.isActive, isFalse);
    });
  });

  group('a detail', () {
    test('adds the company, description and dates', () {
      final detail = LoanTypeDetailModel.fromJson(loanTypeDetailJson(id: 5));

      expect(detail.loanName, 'Car Loan');
      expect(detail.company?.label, 'Tanvir Constructions (TCL)');
      expect(detail.description, 'Vehicle purchase loan.');
      expect(detail.createdAt?.year, 2026);
      expect(detail.updatedAt, isNotNull);
    });

    test('an empty company is none', () {
      final detail = LoanTypeDetailModel.fromJson({
        ...loanTypeDetailJson(id: 5),
        'company_details': <String, dynamic>{},
      });

      expect(detail.company, isNull);
    });
  });

  group('the list response', () {
    test('reads the page and its rows', () {
      final response = LoanTypesListResponseModel.fromJson({
        'count': 41,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [loanTypeJson(id: 1), loanTypeJson(id: 2)],
      });

      expect(response.count, 41);
      expect(response.totalPages, 3);
      expect(response.currentPage, 2);
      expect(response.results.map((t) => t.id), [1, 2]);
    });

    test('an empty body is one empty page', () {
      final response = LoanTypesListResponseModel.fromJson({});

      expect(response.results, isEmpty);
      expect(response.totalPages, 1);
      expect(response.currentPage, 1);
    });
  });

  group('utils', () {
    test('reads the companies and the three {VALUE: label} lists', () {
      final utils = loanTypeUtils();

      expect(utils.companies.map((c) => c.id), [7, 8]);
      expect(utils.repaymentTypes.map((c) => c.value), [
        'MONTHLY',
        'QUARTERLY',
        'LUMP_SUM',
        'DEDUCTION',
      ]);
      expect(utils.limitTypes.map((c) => c.label), [
        'Fixed Amount',
        'Percentage of Salary',
      ]);
      expect(utils.interestMethods.map((c) => c.value), [
        'FLAT',
        'REDUCING_BALANCE',
      ]);
    });

    test('a missing list is empty, so the built-in one stays', () {
      final utils = LoanTypeUtilsResponse.fromJson({'companies': <dynamic>[]});

      expect(utils.repaymentTypes, isEmpty);
      expect(
        defaultLoanRepaymentTypes.map((c) => c.value),
        contains('MONTHLY'),
      );
      expect(defaultLoanLimitTypes.map((c) => c.value), [
        'FIXED',
        'PERCENTAGE',
      ]);
      expect(defaultLoanInterestMethods.map((c) => c.value), [
        'FLAT',
        'REDUCING_BALANCE',
      ]);
    });
  });

  group('labels', () {
    test('a fixed cap reads as money, a percentage as a share of salary', () {
      expect(loanTypeMaxLimitLabel(loanType(id: 1)), '৳100,000.00');
      expect(
        loanTypeMaxLimitLabel(
          loanType(
            id: 2,
            limitType: 'PERCENTAGE',
            amount: null,
            percentage: '200.00',
          ),
        ),
        '200% of salary',
      );
      expect(
        loanTypeMaxLimitLabel(
          loanType(id: 2, limitType: 'PERCENTAGE', amount: null),
        ),
        '—',
      );
      expect(loanTypeMaxLimitLabel(loanType(id: 2, amount: null)), '—');
    });

    test('the interest rate is annual and drops trailing zeros', () {
      expect(
        loanTypeInterestLabel(loanType(id: 1, rate: '5.00')),
        '5% per year',
      );
      expect(
        loanTypeInterestLabel(loanType(id: 1, rate: '12.50')),
        '12.5% per year',
      );
      expect(
        loanTypeInterestLabel(loanType(id: 1, rate: '0.00')),
        '0% per year',
      );
    });

    test('a period is singular for one month', () {
      expect(loanTypePeriodLabel(1), '1 month');
      expect(loanTypePeriodLabel(12), '12 months');
    });

    test('a choice prefers the server\'s label', () {
      expect(loanTypeChoiceLabel('Flat Rate', 'FLAT'), 'Flat Rate');
      expect(loanTypeChoiceLabel('', 'FLAT'), 'FLAT');
    });
  });

  group('the form\'s rules', () {
    String? check({
      String name = 'Car Loan',
      String? limitType = 'FIXED',
      String amount = '100000',
      String percentage = '',
      String interest = '5',
      String months = '12',
    }) => validateLoanTypeForm(
      name: name,
      limitType: limitType,
      amountText: amount,
      percentageText: percentage,
      interestText: interest,
      monthsText: months,
    );

    test('a complete fixed type is fine', () {
      expect(check(), isNull);
    });

    test('a name is required', () {
      expect(check(name: '   '), 'Loan name is required');
    });

    test('a limit type is required', () {
      expect(check(limitType: null), isNotNull);
    });

    test('a fixed type needs an amount above zero', () {
      expect(check(amount: ''), contains('amount'));
      expect(check(amount: '0'), contains('amount'));
      expect(check(amount: '0.01'), isNull);
    });

    test('a percentage type needs a share above zero, and has a ceiling', () {
      String? percent(String value) =>
          check(limitType: 'PERCENTAGE', amount: '', percentage: value);

      expect(percent(''), contains('percentage'));
      expect(percent('0'), contains('percentage'));
      expect(percent('200'), isNull);
      expect(percent('999.99'), isNull);
      // The serializer says 1000, but the column holds five digits.
      expect(percent('1000'), contains('999.99'));
    });

    test('the field the limit type does not use is ignored', () {
      expect(
        check(limitType: 'PERCENTAGE', amount: 'junk', percentage: '50'),
        isNull,
      );
      expect(check(limitType: 'FIXED', percentage: 'junk'), isNull);
    });

    test('the interest rate is 0 to 100', () {
      expect(check(interest: '0'), isNull);
      expect(check(interest: '100'), isNull);
      expect(check(interest: '100.01'), contains('between 0 and 100'));
      expect(check(interest: ''), contains('between 0 and 100'));
    });

    test('the period is at least a month', () {
      expect(check(months: '1'), isNull);
      expect(check(months: '0'), contains('at least 1 month'));
      expect(check(months: ''), contains('at least 1 month'));
    });
  });

  group('the type options the loan forms read', () {
    LoanTypeOptionModel option(Map<String, dynamic> json) =>
        LoanTypeOptionModel.fromJson({
          'id': 1,
          'loan_code': 'X',
          'loan_name': 'X',
          'interest_rate': '0',
          'max_repayment_period_months': 12,
          'repayment_type': 'MONTHLY',
          ...json,
        });

    test('a fixed type keeps its ceiling', () {
      final type = option({
        'max_loan_calculation_type': 'FIXED',
        'max_loan_amount': '50000.00',
      });

      expect(type.isPercentage, isFalse);
      expect(type.maxLoanAmount, 50000);
    });

    test('a percentage type has none, even with a stale amount', () {
      final type = option({
        'max_loan_calculation_type': 'PERCENTAGE',
        'max_loan_amount': '50000.00',
        'max_loan_percentage': '200.00',
        'interest_method': 'REDUCING_BALANCE',
      });

      expect(type.isPercentage, isTrue);
      expect(type.maxLoanAmount, isNull);
      expect(type.maxLoanPercentage, 200);
      expect(type.interestMethod, 'REDUCING_BALANCE');
    });

    test('an older answer without the new keys reads as fixed and flat', () {
      final type = option({'max_loan_amount': '1000'});

      expect(type.maxLoanCalculationType, 'FIXED');
      expect(type.maxLoanAmount, 1000);
      expect(type.interestMethod, 'FLAT');
    });
  });

  group('the calculator\'s utils', () {
    test('a settleable loan is named by its employee', () {
      final loan = LoanSettlementOption.fromJson(
        settleableLoanJson(first: 'Jane', middle: 'Q', last: 'Doe'),
      );

      expect(loan.employeeName, 'Jane Q Doe');
      expect(loan.employeeId, 'TCL10125');
      expect(loan.remainingBalance, 40000);
      expect(loan.status, 'ACTIVE');
    });

    test('each list is only present when its flag was asked for', () {
      final onlyCompanies = LoanCalculatorUtilsResponse.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions'},
        ],
      });
      expect(onlyCompanies.companies.single.id, 7);
      expect(onlyCompanies.employees, isNull);
      expect(onlyCompanies.loanTypes, isNull);
      expect(onlyCompanies.loans, isNull);

      final scoped = LoanCalculatorUtilsResponse.fromJson({
        'employees': utilsPageJson([calculatorEmployeeJson()]),
        'loan_types': {
          'count': 1,
          'next': null,
          'results': [
            {
              'id': 3,
              'loan_code': 'CAR',
              'loan_name': 'Car Loan',
              'max_loan_amount': '1000',
            },
          ],
        },
        'loans': utilsPageJson([settleableLoanJson()], next: 'http://x/?a=1'),
      });
      expect(scoped.companies, isEmpty);
      expect(scoped.employees?.results.single.employeeId, 'TCL10125');
      expect(scoped.loanTypes?.results.single.name, 'Car Loan');
      expect(scoped.loans?.results.single.id, 41);
      expect(scoped.loans?.hasMore, isTrue);
    });
  });
}
