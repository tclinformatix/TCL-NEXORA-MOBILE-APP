import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/loan/loan_calculator_models.dart';
import 'package:nexora/providers/loanProviders/loan_calculator_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_calculator_fixtures.dart';
import '../helpers/loan_fixtures.dart';
import '../helpers/my_advance_fixtures.dart' show apiError;

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

({
  LoanCalculatorProvider provider,
  FakeLoanCalculatorRepository calculator,
  FakeLoanManagementRepository lookups,
})
_make() {
  final calculator = FakeLoanCalculatorRepository();
  final lookups = FakeLoanManagementRepository();
  return (
    provider: LoanCalculatorProvider(
      repository: calculator,
      loanRepository: lookups,
    ),
    calculator: calculator,
    lookups: lookups,
  );
}

void main() {
  group('lookups', () {
    test('picks the first company, then loads its lists in one call', () async {
      final (:provider, :calculator, :lookups) = _make();

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.lookupsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 7);
      expect(provider.employees.single.employeeId, 'TCL10125');
      expect(provider.loanTypes.map((t) => t.name), [
        'Car Loan',
        'Salary Loan',
      ]);
      expect(provider.loans.single.id, 41);

      // `static` for the companies, then one call for the three lists.
      expect(calculator.utilsCalls, hasLength(2));
      expect(calculator.utilsCalls.first['static'], isTrue);
      final scoped = calculator.utilsCalls.last;
      expect(scoped['company_id'], 7);
      expect(scoped['employee'], isTrue);
      expect(scoped['loan_type'], isTrue);
      expect(scoped['loan'], isTrue);
      expect(scoped['static'], isFalse);
    });

    test('never asks Loan Management for a lookup', () async {
      final (:provider, :calculator, :lookups) = _make();

      await provider.fetchUtils();

      expect(lookups.listQueries, isEmpty);
    });

    test(
      'a loan type reads its limit type and a percentage has no cap',
      () async {
        final (:provider, :calculator, :lookups) = _make();
        await provider.fetchUtils();

        final car = provider.loanTypes.firstWhere((t) => t.name == 'Car Loan');
        final salary = provider.loanTypes.firstWhere(
          (t) => t.name == 'Salary Loan',
        );

        expect(car.isPercentage, isFalse);
        expect(car.maxLoanAmount, 100000);
        expect(salary.isPercentage, isTrue);
        expect(salary.maxLoanPercentage, 200);
        expect(salary.maxLoanAmount, isNull);
        expect(salary.interestMethod, 'REDUCING_BALANCE');
      },
    );

    test('a loan is named by its employee, type and balance', () async {
      final (:provider, :calculator, :lookups) = _make();
      calculator.loans = [
        settleableLoanJson(
          id: 30,
          first: 'Jane',
          last: 'Doe',
          employeeId: 'EMP-002',
          status: 'DISBURSED',
          remaining: '12500.50',
        ),
      ];

      await provider.fetchUtils();

      final loan = provider.loans.single;
      expect(loan.employeeName, 'Jane Doe');
      expect(loan.employeeId, 'EMP-002');
      expect(loan.loanTypeName, 'Car Loan');
      expect(loan.remainingBalance, 12500.5);
      expect(loan.status, 'DISBURSED');
    });

    test('a failed companies call is an error, with the reason', () async {
      final (:provider, :calculator, :lookups) = _make();
      calculator.error = ApiException(
        statusCode: 403,
        message: 'No permission',
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'No permission');
      expect(calculator.utilsCalls, hasLength(1));
    });

    test(
      'a failed company call is a lookups error that can be retried',
      () async {
        final (:provider, :calculator, :lookups) = _make();
        calculator.scopedUtilsError = ApiException(
          statusCode: 400,
          message: 'Company ID is required.',
        );

        await provider.fetchUtils();

        // The companies loaded; it is the company's lists that did not.
        expect(provider.utilsStatus, DataUiStatus.loaded);
        expect(provider.lookupsStatus, DataUiStatus.error);
        expect(provider.lookupsError, 'Company ID is required.');
        expect(provider.employees, isEmpty);

        calculator.scopedUtilsError = null;
        await provider.fetchLookups();

        expect(provider.lookupsStatus, DataUiStatus.loaded);
        expect(provider.employees, isNotEmpty);
      },
    );

    test('searching employees asks the server for just that list', () async {
      final (:provider, :calculator, :lookups) = _make();
      await provider.fetchUtils();

      await provider.searchEmployees('shanto');

      final call = calculator.utilsCalls.last;
      expect(call['employee'], isTrue);
      expect(call['employee_search'], 'shanto');
      expect(call['loan'], isFalse);
      expect(call['loan_type'], isFalse);
    });

    test('searching loans asks the server for just that list', () async {
      final (:provider, :calculator, :lookups) = _make();
      await provider.fetchUtils();

      await provider.searchLoans('car');

      final call = calculator.utilsCalls.last;
      expect(call['loan'], isTrue);
      expect(call['loan_search'], 'car');
      expect(call['employee'], isFalse);
    });

    test('more loans are fetched with the page the server named', () async {
      final (:provider, :calculator, :lookups) = _make();
      calculator.loansNext =
          'http://x/utils/?company_id=7&loan=true&loans_page=2';
      await provider.fetchUtils();
      expect(provider.loansHasMore, isTrue);

      calculator.loansNext = null;
      calculator.loans = [settleableLoanJson(id: 52)];
      await provider.loadMoreLoans();

      expect(calculator.utilsCalls.last['loan_page_params'], {
        'company_id': '7',
        'loan': 'true',
        'loans_page': '2',
      });
      expect(provider.loans.map((l) => l.id), [41, 52]);
      expect(provider.loansHasMore, isFalse);
    });

    test('changing the company drops what was picked in the old one', () async {
      final (:provider, :calculator, :lookups) = _make();
      await provider.fetchUtils();
      provider.selectEmployee('TCL10125');
      provider.selectLoanType(3);
      provider.selectLoan(41);
      expect(provider.selectedLoan?.loanTypeName, 'Car Loan');

      await provider.selectCompany(9);

      expect(provider.selectedCompanyId, 9);
      expect(provider.selectedEmployeeId, isNull);
      expect(provider.selectedEmployee, isNull);
      expect(provider.selectedLoanTypeId, isNull);
      expect(provider.selectedLoanId, isNull);
      expect(provider.selectedLoan, isNull);
      // The new company's lists were asked for, not the old one's kept.
      expect(calculator.utilsCalls.last['company_id'], 9);
    });

    test('remembers the picked employee apart from the option list', () async {
      final (:provider, :calculator, :lookups) = _make();
      await provider.fetchUtils();

      provider.selectEmployee('TCL10125');

      expect(provider.selectedEmployee?.fullName, 'Ahsanul Amin Shanto');
      expect(provider.selectedLoanType, isNull);
      provider.selectLoanType(3);
      expect(provider.selectedLoanType?.name, 'Car Loan');
    });

    test('remembers the picked loan apart from the option list', () async {
      final (:provider, :calculator, :lookups) = _make();
      await provider.fetchUtils();
      provider.selectLoan(41);

      // A later search replaces the list; the pick must survive it.
      calculator.loans = [settleableLoanJson(id: 99)];
      await provider.searchLoans('x');

      expect(provider.loans.map((l) => l.id), [99]);
      expect(provider.selectedLoanId, 41);
      expect(provider.selectedLoan?.id, 41);
    });
  });

  group('calculations', () {
    testWidgets('an installment calculation keeps its result', (tester) async {
      await _withToasts(tester);
      final (:provider, :calculator, :lookups) = _make();

      await provider.calculateInstallment(
        loanAmount: '120000',
        interestRate: '12',
        totalInstallments: 12,
        method: LoanCalculationMethod.compound,
      );

      expect(provider.installment.status, DataUiStatus.loaded);
      expect(provider.installment.result?.installmentAmount, 11200);
      expect(calculator.installmentCalls.single, {
        'loan_amount': '120000',
        'interest_rate': '12',
        'total_installments': 12,
        'method': 'compound',
      });
      await _settleToasts(tester);
    });

    testWidgets('a failure toasts and leaves nothing behind', (tester) async {
      await _withToasts(tester);
      final (:provider, :calculator, :lookups) = _make();
      calculator.error = apiError('Invalid input data: nope');

      await provider.calculateInstallment(
        loanAmount: '1',
        interestRate: '1',
        totalInstallments: 1,
        method: LoanCalculationMethod.simple,
      );

      expect(provider.installment.status, DataUiStatus.initial);
      expect(provider.installment.result, isNull);
      await _settleToasts(tester);
    });

    testWidgets('clearing while a run is in flight discards its answer', (
      tester,
    ) async {
      await _withToasts(tester);
      final gate = Completer<void>();
      final calculator = _SlowCalculator(gate.future);
      final provider = LoanCalculatorProvider(
        repository: calculator,
        loanRepository: FakeLoanManagementRepository(),
      );

      final run = provider.calculateInstallment(
        loanAmount: '1',
        interestRate: '1',
        totalInstallments: 1,
        method: LoanCalculationMethod.simple,
      );
      expect(provider.installment.isRunning, isTrue);

      provider.clearResult('installment');
      gate.complete();
      await run;

      expect(provider.installment.result, isNull);
      expect(provider.installment.status, DataUiStatus.initial);
    });

    testWidgets('eligibility needs both picks and sends the tenure', (
      tester,
    ) async {
      await _withToasts(tester);
      final (:provider, :calculator, :lookups) = _make();
      await provider.fetchUtils();

      await provider.checkEligibility(requestedAmount: '50000');
      expect(calculator.eligibilityCalls, isEmpty);

      provider.selectEmployee('TCL10125');
      provider.selectLoanType(3);
      await provider.checkEligibility(
        requestedAmount: '50000',
        totalInstallments: 12,
      );

      expect(calculator.eligibilityCalls.single, {
        'employee_id': 'TCL10125',
        'loan_type_id': 3,
        'requested_amount': '50000',
        'total_installments': 12,
      });
      expect(provider.eligibility.result?.eligible, isTrue);
      await _settleToasts(tester);
    });

    testWidgets('a new pick makes the old verdict stale', (tester) async {
      await _withToasts(tester);
      final (:provider, :calculator, :lookups) = _make();
      await provider.fetchUtils();
      provider.selectEmployee('TCL10125');
      provider.selectLoanType(3);
      await provider.checkEligibility(requestedAmount: '50000');
      expect(provider.eligibility.result, isNotNull);

      provider.selectLoanType(4);

      expect(provider.eligibility.result, isNull);
      await _settleToasts(tester);
    });

    testWidgets('a settlement needs a loan', (tester) async {
      await _withToasts(tester);
      final (:provider, :calculator, :lookups) = _make();

      await provider.calculateEarlySettlement(
        settlementDate: '2026-10-18',
        penaltyRate: '0',
      );
      expect(calculator.settlementCalls, isEmpty);

      provider.selectLoan(41);
      await provider.calculateEarlySettlement(
        settlementDate: '2026-10-18',
        penaltyRate: '2',
      );

      expect(calculator.settlementCalls.single, {
        'loan_id': 41,
        'settlement_date': '2026-10-18',
        'penalty_rate': '2',
      });
      expect(provider.settlement.result?.totalSettlementAmount, 40966.67);
      await _settleToasts(tester);
    });
  });

  group('createLoan', () {
    testWidgets('creates through Loan Management and says so', (tester) async {
      await _withToasts(tester);
      final (:provider, :calculator, :lookups) = _make();

      final created = await provider.createLoan({'employee': 'TCL10125'});

      expect(created, isTrue);
      expect(lookups.createCalls.single, {'employee': 'TCL10125'});
      await _settleToasts(tester);
    });

    testWidgets('a refusal comes back false', (tester) async {
      await _withToasts(tester);
      final (:provider, :calculator, :lookups) = _make();
      lookups.mutationError = apiError('Pending Employee Loan already exists');

      final created = await provider.createLoan({});

      expect(created, isFalse);
      await _settleToasts(tester);
    });
  });
}

/// Answers an installment calculation only once [gate] opens.
class _SlowCalculator extends FakeLoanCalculatorRepository {
  final Future<void> gate;

  _SlowCalculator(this.gate);

  @override
  Future<LoanInstallmentResult> calculateInstallment({
    required String loanAmount,
    required String interestRate,
    required int totalInstallments,
    required LoanCalculationMethod method,
  }) async {
    await gate;
    return LoanInstallmentResult.fromJson(installmentJson());
  }
}
