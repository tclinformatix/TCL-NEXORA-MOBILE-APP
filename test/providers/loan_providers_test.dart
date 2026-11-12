import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/loan/loan_management_models.dart';
import 'package:nexora/providers/loanProviders/loan_details_provider.dart';
import 'package:nexora/providers/loanProviders/loan_management_provider.dart';
import 'package:nexora/providers/loanProviders/my_loan_details_provider.dart';
import 'package:nexora/providers/loanProviders/my_loan_form_provider.dart';
import 'package:nexora/providers/loanProviders/my_loans_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_details_provider.dart'
    show SalaryAdvanceVoidStatus;
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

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

Future<LoanManagementProvider> _loaded(
  FakeLoanManagementRepository repo,
) async {
  final provider = LoanManagementProvider(repository: repo);
  await provider.fetchUtils();
  return provider;
}

void main() {
  group('LoanManagementProvider', () {
    test(
      'picks the first company, then loads its filters and its loans',
      () async {
        final repo = FakeLoanManagementRepository();
        final provider = await _loaded(repo);

        expect(provider.selectedCompanyId, 7);
        expect(provider.filterEmployees.single.employeeId, 'TCL10125');
        expect(provider.filterLoanTypes.map((t) => t.name), [
          'Car Loan',
          'Salary Loan',
        ]);
        expect(provider.filterPayPeriods.single.periodName, 'November 2026');
        expect(provider.loans, hasLength(3));
        expect(provider.listStatus, DataUiStatus.loaded);
        expect(repo.listQueries.single['company_id'], 7);
      },
    );

    test(
      'filters travel to the list request and restart at page one',
      () async {
        final repo = FakeLoanManagementRepository();
        final provider = await _loaded(repo);

        await provider.selectEmployee('TCL10125');
        await provider.selectLoanType(3);
        await provider.selectStatus('APPROVED');

        final last = repo.listQueries.last;
        expect(last['employee_id'], 'TCL10125');
        expect(last['loan_type_id'], 3);
        expect(last['status'], 'APPROVED');
        expect(last['page'], 1);

        await provider.handleSearch('rafiq');
        expect(repo.listQueries.last['search'], 'rafiq');
      },
    );

    test('a pay period and a date range are alternatives', () async {
      final repo = FakeLoanManagementRepository();
      final provider = await _loaded(repo);

      await provider.selectStartDate('2026-10-01');
      await provider.selectEndDate('2026-10-31');
      expect(repo.listQueries.last['start_date'], '2026-10-01');

      // Choosing a pay period drops the dates the backend would ignore.
      await provider.selectPayPeriod(26);
      expect(provider.selectedPayPeriodId, 26);
      expect(provider.selectedPayPeriod?.periodName, 'November 2026');
      expect(provider.selectedStartDate, isNull);
      expect(provider.selectedEndDate, isNull);
      expect(repo.listQueries.last['pay_period_id'], 26);
      expect(repo.listQueries.last['start_date'], isNull);

      // ...and choosing dates drops the pay period.
      await provider.selectStartDate('2026-12-01');
      expect(provider.selectedPayPeriodId, isNull);
      expect(provider.selectedPayPeriod, isNull);
    });

    test('changing the company clears everything scoped to it', () async {
      final repo = FakeLoanManagementRepository();
      final provider = await _loaded(repo);
      await provider.selectEmployee('TCL10125');
      await provider.selectPayPeriod(26);

      await provider.selectCompany(null);

      expect(provider.selectedEmployeeId, isNull);
      expect(provider.selectedPayPeriodId, isNull);
      expect(provider.loans, isEmpty);
      expect(provider.listStatus, DataUiStatus.initial);
    });

    test(
      'only an approved, disbursed or active loan can be selected',
      () async {
        final repo = FakeLoanManagementRepository();
        final provider = await _loaded(repo);

        expect(provider.selectableIds, [41]);
        expect(provider.isItemSelectable(provider.loans[1]), isFalse);
      },
    );

    testWidgets('selecting a loan that cannot be paid out warns instead', (
      tester,
    ) async {
      await _withToasts(tester);
      final provider = await _loaded(FakeLoanManagementRepository());

      provider.toggleItemSelection(provider.loans[1]);

      expect(provider.selectedCount, 0);
      await _settleToasts(tester);
    });

    testWidgets('create returns the new loan\'s id and refetches the list', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeLoanManagementRepository()..createdId = 91;
      final provider = await _loaded(repo);
      final before = repo.listQueries.length;

      final ok = await provider.createLoan({'loan_amount': '1000'});

      expect(ok, isTrue);
      expect(provider.lastCreatedLoanId, 91);
      expect(repo.createCalls.single, {'loan_amount': '1000'});
      expect(repo.listQueries.length, before + 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create leaves the list alone', (tester) async {
      await _withToasts(tester);
      final repo = FakeLoanManagementRepository()
        ..mutationError = apiError('Pending Employee Loan already exists');
      final provider = await _loaded(repo);
      final before = repo.listQueries.length;

      expect(await provider.createLoan({}), isFalse);
      expect(provider.lastCreatedLoanId, isNull);
      expect(repo.listQueries.length, before);
      await _settleToasts(tester);
    });

    testWidgets('bulk disburse leaves selection mode and refetches', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeLoanManagementRepository();
      final provider = await _loaded(repo);
      provider.enterSelectionMode(41);
      final before = repo.listQueries.length;

      final ok = await provider.disburseSelected({
        'items': [
          {'id': 41},
        ],
      });

      expect(ok, isTrue);
      expect(provider.isSelectionMode, isFalse);
      expect(repo.disburseBatchCalls.single['items'], [
        {'id': 41},
      ]);
      expect(repo.listQueries.length, before + 1);
      await _settleToasts(tester);
    });

    test('suggests a repayment start date through the repository', () async {
      final repo = FakeLoanManagementRepository()
        ..suggestedStart = DateTime(2027, 1, 1);
      final provider = await _loaded(repo);

      final date = await provider.suggestRepaymentStart(
        loanTypeId: 3,
        employeeId: 'TCL10125',
      );

      expect(date, DateTime(2027, 1, 1));
      expect(repo.suggestionCalls.single, (
        loanTypeId: 3,
        employeeId: 'TCL10125',
      ));
    });

    test('the create form loads employees and loan types together', () async {
      final provider = await _loaded(FakeLoanManagementRepository());

      await provider.loadFormEntities(companyId: 7);

      expect(provider.formEmployees, hasLength(1));
      expect(provider.formLoanTypes, hasLength(2));
      expect(provider.formLoading, isFalse);
    });
  });

  group('LoanDetailsProvider', () {
    test(
      'loads the loan, the schedule, the payouts and the amortization',
      () async {
        final repo = FakeLoanManagementRepository();
        final provider = LoanDetailsProvider(repository: repo);

        await provider.loadAll(41);

        expect(provider.details?.id, 41);
        expect(provider.stats?.currentLoan.periodBreakdown, hasLength(3));
        expect(provider.disbursementsReady, isTrue);
        expect(provider.nothingLeftToDisburse, isFalse);
        // Interest off: loaded, but with nothing to show.
        expect(provider.amortization?.hasSchedule, isFalse);
      },
    );

    test(
      'the company is the loan\'s own when the page was opened without one',
      () async {
        final provider = LoanDetailsProvider(
          repository: FakeLoanManagementRepository(),
        );
        expect(provider.companyId, isNull);

        await provider.fetchDetails(41);
        expect(provider.companyId, 7);

        provider.setCompanyId(9);
        expect(provider.companyId, 9);
      },
    );

    test('a failed load leaves the other slices usable', () async {
      final repo = FakeLoanManagementRepository()
        ..detailsError = apiError('Loan \'41\' does not exist.', status: 404);
      final provider = LoanDetailsProvider(repository: repo);

      await provider.loadAll(41);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Loan \'41\' does not exist.');
      expect(provider.statsStatus, DataUiStatus.loaded);
      expect(provider.disbursementsStatus, DataUiStatus.loaded);
    });

    test('nothing left to pay out hides the Disburse offer', () async {
      final repo = FakeLoanManagementRepository()
        ..disbursements = loanDisbursementsJson(outstanding: '0.00');
      final provider = LoanDetailsProvider(repository: repo);

      await provider.fetchDisbursements(41);

      expect(provider.nothingLeftToDisburse, isTrue);
    });

    testWidgets('a void of a batch-paid disbursement asks to confirm first', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeLoanManagementRepository()
        ..mutationError = ApiException(
          statusCode: 400,
          message:
              'This disbursement shares a voucher with 2 others. Resend with void_siblings to void them all.',
        );
      final provider = LoanDetailsProvider(repository: repo);

      final first = await provider.voidDisbursement(41, 13, reason: 'oops');

      expect(first.status, SalaryAdvanceVoidStatus.needsSiblingConfirmation);
      expect(first.message, contains('void_siblings'));
      expect(repo.voidCalls.single.voidSiblings, isFalse);

      repo.mutationError = null;
      final second = await provider.voidDisbursement(
        41,
        13,
        reason: 'oops',
        voidSiblings: true,
      );
      expect(second.status, SalaryAdvanceVoidStatus.success);
      expect(repo.voidCalls.last.voidSiblings, isTrue);
      await _settleToasts(tester);
    });

    testWidgets('the SHARED_VOUCHER refusal names the others on the voucher', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeLoanManagementRepository()
        ..mutationError = ApiException(
          statusCode: 400,
          message: 'Paid on one voucher with 1 other disbursement(s).',
          details: {
            'code': 'SHARED_VOUCHER',
            'voucher_no': 'JV-7',
            'siblings': [
              {
                'disbursement_id': 22,
                'employee_id': 'TCL10127',
                'employee_name': 'Ahsanul Shanto',
                'amount': '5000.00',
              },
            ],
          },
        );
      final provider = LoanDetailsProvider(repository: repo);

      final first = await provider.voidDisbursement(41, 13, reason: 'oops');

      expect(first.status, SalaryAdvanceVoidStatus.needsSiblingConfirmation);
      expect(first.voucherNo, 'JV-7');
      expect(first.siblings.single.employeeId, 'TCL10127');
      expect(repo.voidCalls.single.voidSiblings, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('disbursing refetches the loan, the payouts and the schedule', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeLoanManagementRepository();
      final provider = LoanDetailsProvider(repository: repo);

      final ok = await provider.disburseLoan(41, {'disbursed_amount': '60000'});

      expect(ok, isTrue);
      expect(repo.disburseCalls.single.id, 41);
      expect(provider.details, isNotNull);
      expect(provider.disbursements, isNotNull);
      expect(provider.amortization, isNotNull);
      await _settleToasts(tester);
    });
  });

  group('MyLoansProvider', () {
    test('loads the portfolio and exposes the employee\'s company', () async {
      final provider = MyLoansProvider(repository: FakeMyLoanRepository());

      await provider.fetchPortfolio();

      expect(provider.portfolioStatus, DataUiStatus.loaded);
      expect(provider.portfolio?.active, hasLength(2));
      expect(provider.companyId, 7);
    });

    test('a failed load reports the backend\'s message', () async {
      final repo = FakeMyLoanRepository()
        ..portfolioError = apiError('No employee found with the ID: x');
      final provider = MyLoansProvider(repository: repo);

      await provider.fetchPortfolio();

      expect(provider.portfolioStatus, DataUiStatus.error);
      expect(provider.portfolioError, 'No employee found with the ID: x');
      expect(provider.portfolio, isNull);
    });

    test('a silent refetch that fails keeps what was on screen', () async {
      final repo = FakeMyLoanRepository();
      final provider = MyLoansProvider(repository: repo);
      await provider.fetchPortfolio();

      repo.portfolioError = apiError('boom');
      await provider.fetchPortfolio(silent: true);

      expect(provider.portfolio?.active, hasLength(2));
    });

    testWidgets('create returns the new id and refetches the portfolio', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyLoanRepository()..createdId = 301;
      final provider = MyLoansProvider(repository: repo);

      final id = await provider.createLoan({'loan_amount': '5000'});

      expect(id, 301);
      expect(repo.createCalls.single, {'loan_amount': '5000'});
      expect(repo.portfolioCalls, 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create is null and refetches nothing', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyLoanRepository()
        ..mutationError = apiError('Pending Employee Loan already exists');
      final provider = MyLoansProvider(repository: repo);

      expect(await provider.createLoan({}), isNull);
      expect(repo.portfolioCalls, 0);
      await _settleToasts(tester);
    });

    testWidgets('submit and delete refetch the portfolio; failures do not', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyLoanRepository();
      final provider = MyLoansProvider(repository: repo);

      expect(await provider.submitLoan(55), isTrue);
      expect(await provider.deleteLoan(55), isTrue);
      expect(repo.portfolioCalls, 2);

      repo.mutationError = apiError('nope');
      expect(await provider.submitLoan(55), isFalse);
      expect(await provider.deleteLoan(55), isFalse);
      expect(repo.portfolioCalls, 2);
      await _settleToasts(tester);
    });

    test('the edit form is opened on the full record', () async {
      final repo = FakeMyLoanRepository();
      final provider = MyLoansProvider(repository: repo);

      final details = await provider.fetchForEdit(55);

      expect(details?.reason, isEmpty);
      expect(details?.loanTypeId, 3);
    });
  });

  group('MyLoanDetailsProvider', () {
    test('loads the loan, its schedule and the amortization', () async {
      final repo = FakeMyLoanRepository();
      final provider = MyLoanDetailsProvider(repository: repo);

      await provider.loadAll(41);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.portfolioEntry(41)?.summary.loanType, 'Car Loan');
      expect(provider.portfolioEntry(999), isNull);
      expect(provider.amortization?.hasSchedule, isFalse);
      expect(provider.companyId, 7);
    });

    test('a failed portfolio costs only the schedule', () async {
      final repo = FakeMyLoanRepository()..portfolioError = apiError('boom');
      final provider = MyLoanDetailsProvider(repository: repo);

      await provider.loadAll(55);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.portfolioStatus, DataUiStatus.error);
      expect(provider.portfolioError, 'boom');
      expect(provider.portfolioEntry(55), isNull);
    });

    testWidgets('an edit refetches every slice', (tester) async {
      await _withToasts(tester);
      final repo = FakeMyLoanRepository();
      final provider = MyLoanDetailsProvider(repository: repo);

      final ok = await provider.updateLoan(55, {'loan_amount': '9000'});

      expect(ok, isTrue);
      expect(repo.updateCalls.single.data, {'loan_amount': '9000'});
      expect(repo.portfolioCalls, 1);
      expect(provider.details, isNotNull);
      await _settleToasts(tester);
    });
  });

  group('MyLoanFormProvider', () {
    test('loads the loan types of the employee\'s company', () async {
      final repo = FakeMyLoanRepository();
      final provider = MyLoanFormProvider(repository: repo, companyId: 7);

      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.loanTypes.map((t) => t.code), ['CAR', 'SAL']);
      expect(repo.loanTypeCompanyIds, [7]);
    });

    test('suggests a repayment start date for a loan type', () async {
      final repo = FakeMyLoanRepository()
        ..suggestedStart = DateTime(2027, 2, 1);
      final provider = MyLoanFormProvider(repository: repo, companyId: 7);

      expect(await provider.suggestRepaymentStart(3), DateTime(2027, 2, 1));
      expect(repo.suggestionCalls, [3]);

      repo.suggestedStart = null;
      expect(await provider.suggestRepaymentStart(3), isNull);
    });
  });

  test('a loan type\'s display name carries its code', () {
    final type = LoanTypeOptionModel.fromJson({
      'id': 1,
      'loan_code': 'X',
      'loan_name': 'Xtra',
    });
    expect(type.displayName, 'Xtra (X)');
  });
}
