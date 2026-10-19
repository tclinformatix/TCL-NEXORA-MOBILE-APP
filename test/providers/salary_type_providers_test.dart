import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salary/salary_allowance_type_models.dart';
import 'package:nexora/providers/salaryProviders/salary_allowance_type_details_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_allowance_type_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_deduction_type_details_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_deduction_type_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/salary_type_fixtures.dart';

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
  group('SalaryAllowanceTypeProvider', () {
    test('selects the first company and loads its types', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 7);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.allowanceTypes.map((t) => t.id), [3, 2, 1]);
      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['page_size'], 20);
      expect(query['calculation_type'], isNull);
      expect(query['is_taxable'], isNull);
      expect(query['is_mandatory'], isNull);
      expect(query['is_active'], isNull);
    });

    test('takes the calculation types the utils endpoint sends', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);
      expect(provider.calculationTypes.first.value, 'FIXED');

      await provider.fetchUtils();

      expect(provider.calculationTypes.last.label, 'Percentage of Base Salary');
    });

    test('no types is the empty state, not an error', () async {
      final repo = FakeSalaryAllowanceTypeRepository(types: []);
      final provider = SalaryAllowanceTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed utils call reports the backend\'s message', () async {
      final repo = FakeSalaryAllowanceTypeRepository()
        ..utilsError = apiError('Not allowed');
      final provider = SalaryAllowanceTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(repo.listQueries, isEmpty);
    });

    test('a failed list call is a list error', () async {
      final repo = FakeSalaryAllowanceTypeRepository()
        ..listError = apiError('Company ID is required');
      final provider = SalaryAllowanceTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('every filter and the search are sent', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectCalculationType('PERCENTAGE');
      await provider.selectTaxable(false);
      await provider.selectMandatory(true);
      await provider.selectStatus(true);
      await provider.handleSearch('rent');

      final last = repo.listQueries.last;
      expect(last['calculation_type'], 'PERCENTAGE');
      expect(last['is_taxable'], false);
      expect(last['is_mandatory'], true);
      expect(last['is_active'], true);
      expect(last['search'], 'rent');
      expect(provider.hasActiveFilters, isTrue);
    });

    test('setting a filter to what it already is asks for nothing', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      await provider.selectCalculationType(null);
      await provider.selectTaxable(null);
      await provider.selectMandatory(null);
      await provider.selectStatus(null);
      await provider.handleSearch('');

      expect(repo.listQueries, hasLength(asked));
    });

    test('changing company keeps the other filters', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectTaxable(true);

      await provider.selectCompany(8);

      expect(repo.listQueries.last['company_id'], 8);
      expect(repo.listQueries.last['is_taxable'], true);
    });

    test(
      'reset clears every filter and returns to the first company',
      () async {
        final repo = FakeSalaryAllowanceTypeRepository();
        final provider = SalaryAllowanceTypeProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectCalculationType('FIXED');
        await provider.selectMandatory(true);
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedCalculationType, isNull);
        expect(provider.selectedMandatory, isNull);
        expect(provider.hasActiveFilters, isFalse);
        final last = repo.listQueries.last;
        expect(last['company_id'], 7);
        expect(last['calculation_type'], isNull);
        expect(last['search'], isNull);
      },
    );

    test('paging keeps the filters and the chosen page size', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectStatus(true);

      await provider.changePageSize(2);

      expect(provider.currentPage, 1);
      expect(provider.totalPages, 2);
      expect(repo.listQueries.last['page_size'], 2);
      expect(repo.listQueries.last['is_active'], true);

      await provider.goToNextPage();

      expect(provider.currentPage, 2);
      expect(repo.listQueries.last['page'], 2);
      expect(repo.listQueries.last['page_size'], 2);
      expect(repo.listQueries.last['is_active'], true);
      expect(provider.allowanceTypes.map((t) => t.id), [1]);
    });

    test('only the latest list answer lands', () async {
      final repo = FakeSalaryAllowanceTypeRepository()..deferList = true;
      final provider = SalaryAllowanceTypeProvider(repository: repo);
      final utils = provider.fetchUtils();
      await Future<void>.delayed(Duration.zero);
      expect(repo.pending, hasLength(1));

      final slow = repo.pending[0];
      final filtering = provider.selectStatus(true);
      await Future<void>.delayed(Duration.zero);
      final fast = repo.pending[1];

      fast.complete(
        SalaryAllowanceTypesListResponseModel(
          count: 1,
          totalPages: 1,
          currentPage: 1,
          pageSize: 20,
          results: [allowanceType(id: 9)],
        ),
      );
      slow.complete(repo.page(1, 20));
      await Future.wait([utils, filtering]);

      expect(provider.allowanceTypes.map((t) => t.id), [9]);
    });

    testWidgets('create refreshes the first page and reports success', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final ok = await provider.createAllowanceType({
        'company': 7,
        'allowance_name': 'Transport',
      });

      expect(ok, isTrue);
      expect(repo.created.single['allowance_name'], 'Transport');
      expect(repo.listQueries, hasLength(asked + 1));
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create reports failure and reloads nothing', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;
      repo.mutationError = apiError('Allowance name cannot be empty.');

      final ok = await provider.createAllowanceType({'company': 7});

      expect(ok, isFalse);
      expect(repo.created, isEmpty);
      expect(repo.listQueries, hasLength(asked));
      await _settleToasts(tester);
    });

    test('refreshList steps back a page after deleting its only row', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);
      await provider.fetchUtils();
      await provider.changePageSize(2);
      await provider.goToNextPage();
      expect(provider.allowanceTypes, hasLength(1));
      repo.types = repo.types.sublist(0, 2);

      await provider.refreshList(afterDelete: true);

      expect(repo.listQueries.last['page'], 1);
      expect(provider.currentPage, 1);
    });

    test('record history is fetched by id', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeProvider(repository: repo);

      await provider.fetchHistoryById(id: 3);

      expect(repo.historyRequests, [3]);
      expect(provider.historyByIdStatus, DataUiStatus.empty);
    });
  });

  group('SalaryAllowanceTypeDetailsProvider', () {
    test('loads the record', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.id, 5);
      expect(provider.details?.company?.name, 'Tanvir Constructions');
      expect(repo.detailRequests, [5]);
    });

    test(
      'a failed details call is an error with the backend message',
      () async {
        final repo = FakeSalaryAllowanceTypeRepository()
          ..detailsError = apiError('Not found', statusCode: 404);
        final provider = SalaryAllowanceTypeDetailsProvider(repository: repo);

        await provider.fetchDetails(5);

        expect(provider.detailsStatus, DataUiStatus.error);
        expect(provider.detailsError, 'Not found');
        expect(provider.details, isNull);
      },
    );

    test('the calculation types come from utils, best effort', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeDetailsProvider(repository: repo);

      await provider.fetchCalculationTypes();
      expect(provider.calculationTypes.last.label, 'Percentage of Base Salary');

      final failing = FakeSalaryAllowanceTypeRepository()
        ..utilsError = apiError('boom');
      final fallback = SalaryAllowanceTypeDetailsProvider(repository: failing);
      await fallback.fetchCalculationTypes();
      expect(fallback.calculationTypes.map((c) => c.value), [
        'FIXED',
        'PERCENTAGE',
      ]);
    });

    testWidgets('update sends the payload and reloads the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      final ok = await provider.updateAllowanceType(5, {
        'allowance_name': 'Rent',
      });

      expect(ok, isTrue);
      expect(repo.updated.single.id, 5);
      expect(repo.updated.single.data['allowance_name'], 'Rent');
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('a refused update reports failure and keeps the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeDetailsProvider(repository: repo);
      await provider.fetchDetails(5);
      repo.mutationError = apiError('Bad percentage');

      final ok = await provider.updateAllowanceType(5, {});

      expect(ok, isFalse);
      expect(repo.detailRequests, [5]);
      expect(provider.details?.id, 5);
      await _settleToasts(tester);
    });

    testWidgets('delete reports success and failure', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeDetailsProvider(repository: repo);

      expect(await provider.deleteAllowanceType(2), isTrue);
      expect(repo.deleted, [2]);

      repo.mutationError = apiError('In use');
      expect(await provider.deleteAllowanceType(3), isFalse);
      expect(repo.deleted, [2]);
      await _settleToasts(tester);
    });

    test('history is fetched by id', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeDetailsProvider(repository: repo);

      await provider.fetchHistoryById(5);

      expect(repo.historyRequests, [5]);
      expect(provider.historyStatus, DataUiStatus.empty);
    });

    test('resetState forgets the record and its permissions', () async {
      final repo = FakeSalaryAllowanceTypeRepository();
      final provider = SalaryAllowanceTypeDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      provider.resetState();

      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
      expect(provider.permissionStatus, DataUiStatus.initial);
      expect(provider.hasViewPermission, isFalse);
    });
  });

  group('SalaryDeductionTypeProvider', () {
    test('selects the first company and loads its types', () async {
      final repo = FakeSalaryDeductionTypeRepository();
      final provider = SalaryDeductionTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.deductionTypes.map((t) => t.id), [3, 2, 1]);
      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['category'], isNull);
      expect(query['calculation_type'], isNull);
    });

    test('takes the categories and calculation types utils sends', () async {
      final repo = FakeSalaryDeductionTypeRepository();
      final provider = SalaryDeductionTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.categories.map((c) => c.value), hasLength(7));
      expect(provider.categories.first.label, 'Tax');
      expect(
        provider.calculationTypes.last.label,
        'Percentage of Gross Salary',
      );
    });

    test('every filter and the search are sent', () async {
      final repo = FakeSalaryDeductionTypeRepository();
      final provider = SalaryDeductionTypeProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectCategory('LOAN');
      await provider.selectCalculationType('FIXED');
      await provider.selectMandatory(false);
      await provider.selectStatus(true);
      await provider.handleSearch('loan');

      final last = repo.listQueries.last;
      expect(last['category'], 'LOAN');
      expect(last['calculation_type'], 'FIXED');
      expect(last['is_mandatory'], false);
      expect(last['is_active'], true);
      expect(last['search'], 'loan');
      expect(provider.hasActiveFilters, isTrue);
    });

    test(
      'reset clears every filter and returns to the first company',
      () async {
        final repo = FakeSalaryDeductionTypeRepository();
        final provider = SalaryDeductionTypeProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectCategory('TAX');
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedCategory, isNull);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['category'], isNull);
      },
    );

    testWidgets('create refreshes the first page and reports success', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryDeductionTypeRepository();
      final provider = SalaryDeductionTypeProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createDeductionType({
        'company': 7,
        'deduction_name': 'Mess',
        'max_deduction_amount': null,
      });

      expect(ok, isTrue);
      expect(repo.created.single['max_deduction_amount'], isNull);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });
  });

  group('SalaryDeductionTypeDetailsProvider', () {
    test('loads the record with its cap', () async {
      final repo = FakeSalaryDeductionTypeRepository();
      final provider = SalaryDeductionTypeDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.details?.id, 5);
      expect(provider.details?.maxDeductionAmount, 8000);
    });

    test('the choices come from utils, best effort', () async {
      final repo = FakeSalaryDeductionTypeRepository();
      final provider = SalaryDeductionTypeDetailsProvider(repository: repo);
      await provider.fetchChoices();
      expect(provider.categories.first.value, 'TAX');

      final failing = FakeSalaryDeductionTypeRepository()
        ..utilsError = apiError('boom');
      final fallback = SalaryDeductionTypeDetailsProvider(repository: failing);
      await fallback.fetchChoices();
      expect(fallback.categories.map((c) => c.value), hasLength(7));
      expect(fallback.calculationTypes.map((c) => c.value), [
        'FIXED',
        'PERCENTAGE',
      ]);
    });

    testWidgets('update and delete report their outcome', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryDeductionTypeRepository();
      final provider = SalaryDeductionTypeDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      expect(
        await provider.updateDeductionType(5, {'category': 'TAX'}),
        isTrue,
      );
      expect(repo.updated.single.data['category'], 'TAX');
      expect(repo.detailRequests, [5, 5]);

      expect(await provider.deleteDeductionType(5), isTrue);
      expect(repo.deleted, [5]);

      repo.mutationError = apiError('In use');
      expect(await provider.updateDeductionType(5, {}), isFalse);
      expect(await provider.deleteDeductionType(6), isFalse);
      await _settleToasts(tester);
    });
  });
}
