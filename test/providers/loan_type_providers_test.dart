import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/loan/loan_type_models.dart';
import 'package:nexora/providers/loanProviders/loan_type_details_provider.dart';
import 'package:nexora/providers/loanProviders/loan_type_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_type_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('list', () {
    test('selects the first company and loads its types', () async {
      final repo = FakeLoanTypeRepository();
      final provider = LoanTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 7);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.loanTypes.map((t) => t.id), [3, 2, 1]);
      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['repayment_type'], isNull);
      expect(query['limit_type'], isNull);
      expect(query['interest_method'], isNull);
      expect(query['allow_multiple'], isNull);
      expect(query['is_active'], isNull);
      expect(query['page_size'], 20);
    });

    test(
      'the choice lists come from utils, replacing the built-in ones',
      () async {
        final repo = FakeLoanTypeRepository()
          ..utils = LoanTypeUtilsResponse.fromJson({
            'companies': [
              {'id': 7, 'name': 'Tanvir Constructions'},
            ],
            'repayment_types': {'WEEKLY': 'Weekly'},
          });
        final provider = LoanTypeProvider(repository: repo);

        await provider.fetchUtils();

        expect(provider.repaymentTypes.map((c) => c.value), ['WEEKLY']);
        // A list utils didn't send keeps the built-in one.
        expect(provider.limitTypes.map((c) => c.value), [
          'FIXED',
          'PERCENTAGE',
        ]);
      },
    );

    test('no types is the empty state, not an error', () async {
      final provider = LoanTypeProvider(
        repository: FakeLoanTypeRepository(types: []),
      );

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed utils call reports the backend\'s message', () async {
      final repo = FakeLoanTypeRepository()
        ..utilsError = loanTypeError('Not allowed', statusCode: 403);
      final provider = LoanTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(repo.listQueries, isEmpty);
    });

    test('a failed list call is a list error', () async {
      final repo = FakeLoanTypeRepository()
        ..listError = loanTypeError('Company ID is required');
      final provider = LoanTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('every filter is sent as its raw value', () async {
      final repo = FakeLoanTypeRepository();
      final provider = LoanTypeProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectRepaymentType('DEDUCTION');
      await provider.selectLimitType('PERCENTAGE');
      await provider.selectInterestMethod('REDUCING_BALANCE');
      await provider.selectAllowMultiple(true);
      await provider.selectStatus(false);
      await provider.handleSearch('salary');

      final last = repo.listQueries.last;
      expect(last['repayment_type'], 'DEDUCTION');
      expect(last['limit_type'], 'PERCENTAGE');
      expect(last['interest_method'], 'REDUCING_BALANCE');
      expect(last['allow_multiple'], isTrue);
      expect(last['is_active'], isFalse);
      expect(last['search'], 'salary');
      expect(provider.hasActiveFilters, isTrue);
    });

    test(
      'reset clears the filters and goes back to the first company',
      () async {
        final repo = FakeLoanTypeRepository();
        final provider = LoanTypeProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectLimitType('FIXED');
        await provider.selectAllowMultiple(false);
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedLimitType, isNull);
        expect(provider.selectedAllowMultiple, isNull);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['search'], isNull);
        expect(repo.listQueries.last['company_id'], 7);
      },
    );

    test('page size is sent and starts over at page one', () async {
      final repo = FakeLoanTypeRepository();
      final provider = LoanTypeProvider(repository: repo);
      await provider.fetchUtils();

      await provider.changePageSize(50);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 50);
    });

    testWidgets('create sends the payload and shows the newest first', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeLoanTypeRepository();
      final provider = LoanTypeProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createLoanType({
        'company': 7,
        'loan_name': 'Bike Loan',
      });

      expect(ok, isTrue);
      expect(repo.created.single['loan_name'], 'Bike Loan');
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create does not reload the list', (tester) async {
      await _withToasts(tester);
      final repo = FakeLoanTypeRepository()
        ..mutationError = loanTypeError(
          'Interest rate must be between 0 and 100.',
        );
      final provider = LoanTypeProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final ok = await provider.createLoanType({'company': 7});

      expect(ok, isFalse);
      expect(repo.listQueries, hasLength(asked));
      await _settleToasts(tester);
    });

    test('refreshing keeps the page, and steps back after a delete', () async {
      final repo = FakeLoanTypeRepository(
        types: [for (var i = 21; i >= 1; i--) loanType(id: i)],
      );
      final provider = LoanTypeProvider(repository: repo);
      await provider.fetchUtils();
      await provider.goToLastPage();
      expect(provider.loanTypes.map((t) => t.id), [1]);

      await provider.refreshList();
      expect(repo.listQueries.last['page'], 2);

      repo.types = repo.types.where((t) => t.id != 1).toList();
      await provider.refreshList(afterDelete: true);
      expect(repo.listQueries.last['page'], 1);
    });

    test(
      'history is fetched for the record, and dropped with the company',
      () async {
        final repo = FakeLoanTypeRepository();
        final provider = LoanTypeProvider(repository: repo);
        await provider.fetchUtils();

        await provider.fetchHistoryById(id: 3);
        expect(repo.historyRequests, [3]);
        expect(provider.historyByIdStatus, DataUiStatus.empty);

        await provider.selectCompany(8);
        expect(provider.historyById, isNull);
        expect(provider.historyByIdStatus, DataUiStatus.initial);
      },
    );
  });

  group('details', () {
    test('loads the record', () async {
      final repo = FakeLoanTypeRepository();
      final provider = LoanTypeDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.id, 5);
      expect(provider.details?.description, 'Vehicle purchase loan.');
    });

    test('a failed load is an error with the reason', () async {
      final repo = FakeLoanTypeRepository()
        ..detailsError = loanTypeError('Not found', statusCode: 404);
      final provider = LoanTypeDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
    });

    test('the choice lists are best effort', () async {
      final repo = FakeLoanTypeRepository()
        ..utilsError = loanTypeError('Boom', statusCode: 500);
      final provider = LoanTypeDetailsProvider(repository: repo);

      await provider.fetchChoices();

      expect(provider.repaymentTypes.map((c) => c.value), contains('MONTHLY'));

      repo.utilsError = null;
      repo.utils = LoanTypeUtilsResponse.fromJson({
        'companies': <dynamic>[],
        'interest_methods': {'FLAT': 'Flat', 'COMPOUND': 'Compound'},
      });
      await provider.fetchChoices();
      expect(provider.interestMethods.map((c) => c.value), [
        'FLAT',
        'COMPOUND',
      ]);
    });

    testWidgets('update sends the payload and reloads the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeLoanTypeRepository();
      final provider = LoanTypeDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      final ok = await provider.updateLoanType(5, {'loan_name': 'Auto Loan'});

      expect(ok, isTrue);
      expect(repo.updated.single.id, 5);
      expect(repo.updated.single.data['loan_name'], 'Auto Loan');
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('a refused update does not reload', (tester) async {
      await _withToasts(tester);
      final repo = FakeLoanTypeRepository();
      final provider = LoanTypeDetailsProvider(repository: repo);
      await provider.fetchDetails(5);
      repo.mutationError = loanTypeError('Max loan amount is required.');

      final ok = await provider.updateLoanType(5, {});

      expect(ok, isFalse);
      expect(repo.detailRequests, [5]);
      await _settleToasts(tester);
    });

    testWidgets('delete reports whether it worked', (tester) async {
      await _withToasts(tester);
      final repo = FakeLoanTypeRepository();
      final provider = LoanTypeDetailsProvider(repository: repo);

      expect(await provider.deleteLoanType(5), isTrue);
      expect(repo.deleted, [5]);

      repo.mutationError = loanTypeError(
        'Cannot delete a loan type that has loans recorded against it. Deactivate it instead.',
      );
      expect(await provider.deleteLoanType(6), isFalse);
      expect(repo.deleted, [5]);
      await _settleToasts(tester);
    });

    test('resetting forgets the record and the lists', () async {
      final repo = FakeLoanTypeRepository();
      final provider = LoanTypeDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      provider.resetState();

      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
      expect(provider.permissionStatus, DataUiStatus.initial);
    });
  });
}
