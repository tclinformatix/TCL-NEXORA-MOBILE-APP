import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/employee_pay_item_models.dart';
import 'package:nexora/providers/employeeProviders/employee_pay_item_details_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_pay_item_form_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_pay_items_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/employee_pay_item_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// A list provider over a fake of [kind], with the fake to inspect.
(EmployeePayItemsProvider, FakePayItemApi) _list(EmployeePayItemKind kind) {
  if (kind.isDeduction) {
    final repo = FakeEmployeeDeductionRepository();
    return (EmployeeDeductionsProvider(repository: repo), repo);
  }
  final repo = FakeEmployeeBenefitRepository();
  return (EmployeeBenefitsProvider(repository: repo), repo);
}

(EmployeePayItemDetailsProvider, FakePayItemApi) _details(
  EmployeePayItemKind kind,
) {
  if (kind.isDeduction) {
    final repo = FakeEmployeeDeductionRepository();
    return (EmployeeDeductionDetailsProvider(repository: repo), repo);
  }
  final repo = FakeEmployeeBenefitRepository();
  return (EmployeeBenefitDetailsProvider(repository: repo), repo);
}

(EmployeePayItemFormProvider, FakePayItemApi) _form(EmployeePayItemKind kind) {
  if (kind.isDeduction) {
    final repo = FakeEmployeeDeductionRepository();
    return (EmployeePayItemFormProvider(repository: repo, companyId: 7), repo);
  }
  final repo = FakeEmployeeBenefitRepository();
  return (EmployeePayItemFormProvider(repository: repo, companyId: 7), repo);
}

void main() {
  for (final kind in EmployeePayItemKind.values) {
    final noun = kind.isDeduction ? 'deduction' : 'benefit';

    group('$noun list provider', () {
      test('selects the first company and loads its records', () async {
        final (provider, repo) = _list(kind);

        await provider.fetchUtils();

        expect(provider.selectedCompanyId, 7);
        expect(provider.utilsStatus, DataUiStatus.loaded);
        expect(provider.listStatus, DataUiStatus.loaded);
        expect(provider.items.map((i) => i.id), [3, 2, 1]);
        expect(repo.listQueries.single['company_id'], 7);
        expect(repo.listQueries.single['page_size'], 20);
      });

      test('asks for the type list only, in one call', () async {
        final (provider, repo) = _list(kind);

        await provider.fetchUtils();

        expect(repo.scopedQueries, hasLength(1));
        expect(repo.scopedQueries.single['types'], isTrue);
        expect(repo.scopedQueries.single['employees'], isFalse);
        expect(provider.typeOptions.map((t) => t.id), [3, 4]);
        expect(provider.optionsStatus, DataUiStatus.loaded);
      });

      test('the type filter, the status and the search are sent', () async {
        final (provider, repo) = _list(kind);
        await provider.fetchUtils();

        await provider.selectType(4);
        await provider.selectStatus(false);
        await provider.handleSearch('  jane ');

        final last = repo.listQueries.last;
        expect(last['type_id'], 4);
        expect(last['is_active'], false);
        expect(last['search'], 'jane');
        expect(last['page'], 1);
        expect(provider.hasActiveFilters, isTrue);
      });

      test('a change of filter goes back to the first page', () async {
        final (provider, repo) = _list(kind);
        repo.items = [
          for (var i = 1; i <= 7; i++)
            payItem(kind, id: i, employeeId: 'EMP-$i'),
        ];
        await provider.fetchUtils();
        await provider.changePageSize(5);
        await provider.goToNextPage();
        expect(provider.currentPage, 2);

        await provider.selectStatus(true);

        expect(repo.listQueries.last['page'], 1);
        expect(provider.currentPage, 1);
      });

      test('a new company drops the type pick', () async {
        final (provider, repo) = _list(kind);
        await provider.fetchUtils();
        await provider.selectType(3);
        repo.scopedQueries.clear();

        await provider.selectCompany(8);

        expect(provider.selectedCompanyId, 8);
        expect(provider.selectedTypeId, isNull);
        expect(repo.listQueries.last['company_id'], 8);
        expect(repo.listQueries.last['type_id'], isNull);
        expect(repo.scopedQueries.single['company_id'], 8);
      });

      test('Reset clears every filter and the search', () async {
        final (provider, repo) = _list(kind);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectType(3);
        await provider.selectStatus(true);
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedTypeId, isNull);
        expect(provider.selectedStatus, isNull);
        expect(provider.searchQuery, '');
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['company_id'], 7);
      });

      test('an empty page is empty, a refusal is an error', () async {
        final (provider, repo) = _list(kind);
        repo.items = [];
        await provider.fetchUtils();
        expect(provider.listStatus, DataUiStatus.empty);

        repo.listError = payItemError('Company ID is required');
        await provider.fetchItems(page: 1);
        expect(provider.listStatus, DataUiStatus.error);
        expect(provider.listError, 'Company ID is required');
      });

      test('a failed utils call is reported and loads no list', () async {
        final (provider, repo) = _list(kind);
        repo.utilsError = payItemError('No access');

        await provider.fetchUtils();

        expect(provider.utilsStatus, DataUiStatus.error);
        expect(provider.utilsError, 'No access');
        expect(repo.listQueries, isEmpty);
      });

      testWidgets('create sends the body and returns to the first page', (
        tester,
      ) async {
        await _withToasts(tester);
        final (provider, repo) = _list(kind);
        repo.items = [
          for (var i = 1; i <= 7; i++)
            payItem(kind, id: i, employeeId: 'EMP-$i'),
        ];
        await provider.fetchUtils();
        await provider.changePageSize(5);
        await provider.goToNextPage();

        final ok = await provider.createItem({
          'employee': 'EMP-001',
          kind.typeKey: 3,
          'amount': '5000.00',
        });

        expect(ok, isTrue);
        expect(repo.created.single['employee'], 'EMP-001');
        expect(repo.listQueries.last['page'], 1);
        await _settleToasts(tester);
      });

      testWidgets('a refused create keeps the page and says why', (
        tester,
      ) async {
        await _withToasts(tester);
        final (provider, repo) = _list(kind);
        await provider.fetchUtils();
        final before = repo.listQueries.length;
        repo.mutationError = payItemError('Selected type is inactive.');

        final ok = await provider.createItem({'employee': 'EMP-001'});

        expect(ok, isFalse);
        expect(repo.listQueries, hasLength(before));
        await _settleToasts(tester);
      });

      testWidgets('bulk create sends every body in one call', (tester) async {
        await _withToasts(tester);
        final (provider, repo) = _list(kind);
        await provider.fetchUtils();
        final bodies = [
          for (final id in ['EMP-001', 'EMP-002'])
            {
              'employee': id,
              kind.typeKey: 3,
              'effective_from': '2026-10-01',
              'amount': '5000.00',
            },
        ];

        final ok = await provider.bulkCreate(bodies);

        expect(ok, isTrue);
        expect(repo.bulkCreated.single, bodies);
        expect(repo.listQueries.last['page'], 1);
        await _settleToasts(tester);
      });

      testWidgets('a refused bulk create reloads nothing', (tester) async {
        await _withToasts(tester);
        final (provider, repo) = _list(kind);
        await provider.fetchUtils();
        final before = repo.listQueries.length;
        repo.mutationError = payItemError('Row 1: amount is required');

        final ok = await provider.bulkCreate([
          {'employee': 'EMP-001'},
        ]);

        expect(ok, isFalse);
        expect(repo.bulkCreated, isEmpty);
        expect(repo.listQueries, hasLength(before));
        await _settleToasts(tester);
      });

      test('after deleting the last row of a page it steps back', () async {
        final (provider, repo) = _list(kind);
        repo.items = [
          for (var i = 1; i <= 6; i++)
            payItem(kind, id: i, employeeId: 'EMP-$i'),
        ];
        await provider.fetchUtils();
        await provider.changePageSize(5);
        await provider.goToNextPage();
        expect(provider.items, hasLength(1));
        repo.items = repo.items.take(5).toList();

        await provider.refreshList(afterDelete: true);

        expect(repo.listQueries.last['page'], 1);
        expect(provider.items, hasLength(5));
      });
    });

    group('$noun details provider', () {
      test('loads a record', () async {
        final (provider, repo) = _details(kind);

        await provider.fetchDetails(5);

        expect(provider.detailsStatus, DataUiStatus.loaded);
        expect(provider.details?.id, 5);
        expect(repo.detailRequests, [5]);
      });

      test('a failed load is an error with the backend words', () async {
        final (provider, repo) = _details(kind);
        repo.detailsError = payItemError('Not found', statusCode: 404);

        await provider.fetchDetails(5);

        expect(provider.detailsStatus, DataUiStatus.error);
        expect(provider.detailsError, 'Not found');
      });

      testWidgets('an update sends the body and reads the record again', (
        tester,
      ) async {
        await _withToasts(tester);
        final (provider, repo) = _details(kind);
        await provider.fetchDetails(5);

        final ok = await provider.updateItem(5, {'amount': '6000.00'});

        expect(ok, isTrue);
        expect(repo.updated.single.id, 5);
        expect(repo.updated.single.data, {'amount': '6000.00'});
        expect(repo.detailRequests, [5, 5]);
        await _settleToasts(tester);
      });

      testWidgets('a refused update does not reload', (tester) async {
        await _withToasts(tester);
        final (provider, repo) = _details(kind);
        await provider.fetchDetails(5);
        repo.mutationError = payItemError('Amount exceeds the cap');

        final ok = await provider.updateItem(5, {'amount': '99999.00'});

        expect(ok, isFalse);
        expect(repo.detailRequests, [5]);
        await _settleToasts(tester);
      });

      testWidgets('delete reports whether it worked', (tester) async {
        await _withToasts(tester);
        final (provider, repo) = _details(kind);

        expect(await provider.deleteItem(5), isTrue);
        expect(repo.deleted, [5]);

        repo.mutationError = payItemError('In use');
        expect(await provider.deleteItem(6), isFalse);
        await _settleToasts(tester);
      });
    });

    group('$noun form provider', () {
      test('loads the employees and the types in one call', () async {
        final (provider, repo) = _form(kind);

        await provider.load();

        expect(provider.status, DataUiStatus.loaded);
        expect(provider.employees.map((e) => e.employeeId), [
          'EMP-001',
          'EMP-002',
        ]);
        expect(provider.types.map((t) => t.id), [3, 4]);
        final queries = repo.scopedQueries;
        expect(queries, hasLength(1));
        expect(queries.single['employees'], isTrue);
        expect(queries.single['types'], isTrue);
        expect(queries.single['company_id'], 7);
      });

      test('a search asks the server and keeps the company', () async {
        final (provider, repo) = _form(kind);
        await provider.load();

        await provider.searchEmployees(' jane ');
        await provider.searchTypes('rent');

        final queries = repo.scopedQueries;
        expect(queries[1]['employee_search'], 'jane');
        expect(queries[1]['company_id'], 7);
        expect(queries[2]['type_search'], 'rent');
      });
    });
  }
}
