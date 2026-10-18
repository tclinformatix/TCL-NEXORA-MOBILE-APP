import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/loan/loan_calculator_models.dart';
import 'package:nexora/models/loan/loan_management_models.dart';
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
    provider: LoanCalculatorProvider(repository: calculator, lookups: lookups),
    calculator: calculator,
    lookups: lookups,
  );
}

void main() {
  group('lookups', () {
    test(
      'picks the first company, then loads its employees and types',
      () async {
        final (:provider, :calculator, :lookups) = _make();

        await provider.fetchUtils();

        expect(provider.utilsStatus, DataUiStatus.loaded);
        expect(provider.selectedCompanyId, 7);
        expect(provider.employees.single.employeeId, 'TCL10125');
        expect(provider.loanTypes.map((t) => t.name), [
          'Car Loan',
          'Salary Loan',
        ]);
      },
    );

    test('offers ACTIVE and DISBURSED loans, newest first', () async {
      final (:provider, :calculator, :lookups) = _make();
      lookups.listByStatus['ACTIVE'] = loanListJson([
        loanListItemJson(id: 10, status: 'ACTIVE'),
        loanListItemJson(id: 30, status: 'ACTIVE'),
      ]);
      lookups.listByStatus['DISBURSED'] = loanListJson([
        loanListItemJson(id: 20, status: 'DISBURSED'),
      ]);

      await provider.fetchUtils();

      expect(provider.loansStatus, DataUiStatus.loaded);
      expect(provider.settleableLoans.map((l) => l.id), [30, 20, 10]);
      expect(
        lookups.listQueries.map((q) => q['status']),
        containsAll(['ACTIVE', 'DISBURSED']),
      );
    });

    test('a failed utils call is an error, with the reason', () async {
      final (:provider, :calculator, :lookups) = _make();
      final failing = LoanCalculatorProvider(
        repository: calculator,
        lookups: _FailingLookups(),
      );

      await failing.fetchUtils();

      expect(failing.utilsStatus, DataUiStatus.error);
      expect(failing.utilsError, 'No permission');
    });

    test('changing the company drops what was picked in the old one', () async {
      final (:provider, :calculator, :lookups) = _make();
      await provider.fetchUtils();
      provider.selectEmployee('TCL10125');
      provider.selectLoanType(3);
      provider.selectLoan(41);

      await provider.selectCompany(9);

      expect(provider.selectedCompanyId, 9);
      expect(provider.selectedEmployeeId, isNull);
      expect(provider.selectedEmployee, isNull);
      expect(provider.selectedLoanTypeId, isNull);
      expect(provider.selectedLoanId, isNull);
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
        lookups: FakeLoanManagementRepository(),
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

/// A lookups repository whose every call is refused.
class _FailingLookups extends FakeLoanManagementRepository {
  @override
  Future<LoanUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? employeePageParams,
    bool payPeriod = false,
    String? payPeriodSearch,
    Map<String, dynamic>? payPeriodPageParams,
    bool loanType = false,
    String? loanTypeSearch,
  }) async => throw ApiException(statusCode: 403, message: 'No permission');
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
