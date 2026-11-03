import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_department_type_models.dart';
import 'package:nexora/providers/businessCompanyProviders/company_department_type_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_department_type_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// A toast cannot be asserted after `pumpAndSettle` (its progress bar animates
/// until it closes), so step through its entrance by hand.
Future<void> _showToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<DepartmentTypeModel> _types(int count) => [
  for (var i = count; i >= 1; i--) typeRow(id: i, name: 'Type $i'),
];

const _form = DepartmentTypeFormData(
  companyId: 1,
  departmentType: 'Sales',
  description: 'Revenue teams',
);

/// A provider that has loaded its utils, so a company is selected.
Future<CompanyDepartmentTypeProvider> _ready(
  FakeDepartmentTypeRepository repo,
) async {
  final provider = CompanyDepartmentTypeProvider(repository: repo);
  await provider.fetchUtils();
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('utils', () {
    test('selects the first company', () async {
      final provider = await _ready(FakeDepartmentTypeRepository());

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.companies.map((c) => c.id), [1, 2]);
      expect(provider.selectedCompanyId, 1);
      expect(provider.selectedCompany?.name, 'Tanvir Constructions');
    });

    test('a second load is skipped unless forced', () async {
      final repo = FakeDepartmentTypeRepository();
      final provider = await _ready(repo);

      await provider.fetchUtils();
      expect(repo.utilsCalls, 1);

      await provider.fetchUtils(force: true);
      expect(repo.utilsCalls, 2);
    });

    test('a reload keeps the company the user picked', () async {
      final provider = await _ready(FakeDepartmentTypeRepository());
      await provider.selectCompany(2);

      await provider.fetchUtils(force: true);

      expect(provider.selectedCompanyId, 2);
    });

    test(
      'a company the user can no longer see falls back to the first',
      () async {
        final repo = FakeDepartmentTypeRepository();
        final provider = await _ready(repo);
        await provider.selectCompany(2);
        repo.companies = [defaultTypeCompanies.first];

        await provider.fetchUtils(force: true);

        expect(provider.selectedCompanyId, 1);
      },
    );

    test("a failed call reports the backend's message", () async {
      final provider = CompanyDepartmentTypeProvider(
        repository: FakeDepartmentTypeRepository()
          ..utilsError = typeApiError('Nope'),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Nope');
      expect(provider.selectedCompanyId, isNull);
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyDepartmentTypeProvider(
        repository: ThrowingDepartmentTypeRepository(),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, contains('Network error'));
    });
  });

  group('list', () {
    test('loads the selected company\'s types', () async {
      final repo = FakeDepartmentTypeRepository();
      final provider = await _ready(repo);

      await provider.fetchDepartmentTypes();

      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.departmentTypes.map((t) => t.departmentType), [
        'Engineering',
        'Finance & Accounts',
        'HR & Admin',
      ]);
      expect(repo.listQueries.single['company_id'], 1);
      expect(repo.listQueries.single['page_size'], 20);
    });

    test('asks for nothing without a company', () async {
      final repo = FakeDepartmentTypeRepository(companies: const []);
      final provider = await _ready(repo);

      await provider.fetchDepartmentTypes();

      expect(provider.selectedCompanyId, isNull);
      expect(repo.listQueries, isEmpty);
      expect(provider.listStatus, DataUiStatus.initial);
    });

    test('an empty company is the empty state', () async {
      final repo = FakeDepartmentTypeRepository(
        typesByCompany: {1: const <DepartmentTypeModel>[]},
      );
      final provider = await _ready(repo);

      await provider.fetchDepartmentTypes();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed fetch reports the message', () async {
      final repo = FakeDepartmentTypeRepository()
        ..listError = typeApiError('Company ID is required');
      final provider = await _ready(repo);

      await provider.fetchDepartmentTypes();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('searching goes back to page 1 and is sent to the server', () async {
      final repo = FakeDepartmentTypeRepository(
        typesByCompany: {1: _types(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();
      await provider.goToNextPage();
      expect(provider.currentPage, 2);

      await provider.handleSearch('Type 4');

      expect(repo.listQueries.last['search'], 'Type 4');
      expect(repo.listQueries.last['page'], 1);
      expect(provider.hasActiveFilters, isTrue);
      expect(
        provider.departmentTypes.every(
          (t) => t.departmentType.contains('Type 4'),
        ),
        isTrue,
      );
    });

    test('the same search twice asks once', () async {
      final repo = FakeDepartmentTypeRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();

      await provider.handleSearch('Fin');
      await provider.handleSearch('Fin');

      expect(repo.listQueries.where((q) => q['search'] == 'Fin'), hasLength(1));
    });

    test('clearing the search drops it', () async {
      final repo = FakeDepartmentTypeRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();
      await provider.handleSearch('Fin');

      await provider.clearSearch();

      expect(repo.listQueries.last['search'], isNull);
      expect(provider.hasActiveFilters, isFalse);
    });

    test(
      'resetting the filters clears the search and keeps the company',
      () async {
        final repo = FakeDepartmentTypeRepository();
        final provider = await _ready(repo);
        await provider.selectCompany(2);
        await provider.handleSearch('Wea');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 2);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['search'], isNull);
        expect(repo.listQueries.last['company_id'], 2);
      },
    );

    test('another company starts at page 1', () async {
      final repo = FakeDepartmentTypeRepository(
        typesByCompany: {1: _types(45), 2: _types(3)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();
      await provider.goToNextPage();

      await provider.selectCompany(2);

      expect(repo.listQueries.last['company_id'], 2);
      expect(repo.listQueries.last['page'], 1);
      expect(provider.departmentTypes, hasLength(3));
    });

    test('a slow answer for a company the user has left is dropped', () async {
      final repo = FakeDepartmentTypeRepository()..deferList = true;
      final provider = await _ready(repo);

      final first = provider.fetchDepartmentTypes();
      final second = provider.selectCompany(2);
      // Answer the newer request first, then the stale one.
      repo.pendingLists[1].complete(
        repo.page([typeRow(id: 9, companyId: 2, name: 'Weaving')], 1, 20),
      );
      await second;
      repo.pendingLists[0].complete(repo.page(defaultDepartmentTypes(), 1, 20));
      await first;

      expect(provider.departmentTypes.map((t) => t.departmentType), [
        'Weaving',
      ]);
    });
  });

  group('pagination', () {
    test('walks the pages and respects the bounds', () async {
      final repo = FakeDepartmentTypeRepository(
        typesByCompany: {1: _types(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();

      expect(provider.totalPages, 3);
      expect(provider.canGoPrevious, isFalse);
      expect(provider.canGoNext, isTrue);

      await provider.goToNextPage();
      expect(provider.currentPage, 2);
      await provider.goToLastPage();
      expect(provider.currentPage, 3);
      expect(provider.canGoNext, isFalse);

      await provider.goToNextPage();
      expect(provider.currentPage, 3);

      await provider.goToPreviousPage();
      expect(provider.currentPage, 2);
      await provider.goToFirstPage();
      expect(provider.currentPage, 1);

      await provider.jumpToPage(3);
      expect(provider.currentPage, 3);
      await provider.jumpToPage(9);
      expect(provider.currentPage, 3);
    });

    test('changing the page size goes back to page 1', () async {
      final repo = FakeDepartmentTypeRepository(
        typesByCompany: {1: _types(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();
      await provider.goToNextPage();

      await provider.changePageSize(10);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 10);
      expect(provider.pageSize, 10);
      expect(provider.totalPages, 5);
    });
  });

  group('create / update / delete', () {
    testWidgets('create toasts, returns true and shows page 1', (tester) async {
      await _withToasts(tester);
      final repo = FakeDepartmentTypeRepository(
        typesByCompany: {1: _types(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();
      await provider.goToNextPage();

      final future = provider.createDepartmentType(_form);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isTrue);
      expect(find.text('Department type created successfully'), findsOneWidget);
      expect(repo.created.single.departmentType, 'Sales');
      expect(provider.currentPage, 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create toasts the message and refetches nothing', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeDepartmentTypeRepository()
        ..mutationError = typeApiError(
          "A department type with the name 'Sales' already exists for this company.",
        );
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();
      final queriesBefore = repo.listQueries.length;

      final future = provider.createDepartmentType(_form);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isFalse);
      expect(find.textContaining('already exists'), findsOneWidget);
      expect(repo.listQueries.length, queriesBefore);
      await _settleToasts(tester);
    });

    testWidgets('update toasts and stays on the page it was on', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeDepartmentTypeRepository(
        typesByCompany: {1: _types(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();
      await provider.goToNextPage();

      final future = provider.updateDepartmentType(25, _form);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isTrue);
      expect(find.text('Department type updated successfully'), findsOneWidget);
      expect(repo.updated.single.id, 25);
      expect(provider.currentPage, 2);
      await _settleToasts(tester);
    });

    testWidgets('a network failure on create gets the generic toast', (
      tester,
    ) async {
      await _withToasts(tester);
      final provider = CompanyDepartmentTypeProvider(
        repository: ThrowingDepartmentTypeRepository(),
      );

      final future = provider.createDepartmentType(_form);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isFalse);
      expect(find.textContaining('Network error'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('delete toasts and refetches the page', (tester) async {
      await _withToasts(tester);
      final repo = FakeDepartmentTypeRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();

      final future = provider.deleteDepartmentType(2);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isTrue);
      expect(find.text('Department type deleted successfully'), findsOneWidget);
      expect(repo.deleted, [2]);
      expect(repo.listQueries, hasLength(2));
      await _settleToasts(tester);
    });

    testWidgets('deleting a page\'s only row steps back a page', (
      tester,
    ) async {
      await _withToasts(tester);
      // 21 rows at 20 a page: page 2 holds one.
      final repo = FakeDepartmentTypeRepository(
        typesByCompany: {1: _types(21)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();
      await provider.goToNextPage();
      expect(provider.departmentTypes, hasLength(1));

      final future = provider.deleteDepartmentType(1);
      await _showToast(tester);
      await future;

      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the row and toasts why', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeDepartmentTypeRepository()
        ..mutationError = typeApiError('This type is in use');
      final provider = await _ready(repo);
      await provider.fetchDepartmentTypes();

      final future = provider.deleteDepartmentType(2);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isFalse);
      expect(find.text('This type is in use'), findsOneWidget);
      expect(provider.departmentTypes, hasLength(3));
      await _settleToasts(tester);
    });
  });

  group('history', () {
    test('loads one record\'s trail', () async {
      final repo = FakeDepartmentTypeRepository();
      final provider = await _ready(repo);

      await provider.fetchHistoryById(id: 3);

      expect(repo.historyRequests, [3]);
      expect(provider.historyByIdStatus, DataUiStatus.empty);
    });

    test('the same record is not asked twice unless forced', () async {
      final repo = FakeDepartmentTypeRepository();
      final provider = await _ready(repo);

      await provider.fetchHistoryById(id: 3);
      await provider.fetchHistoryById(id: 3);
      expect(repo.historyRequests, [3]);

      await provider.fetchHistoryById(id: 3, force: true);
      expect(repo.historyRequests, [3, 3]);

      await provider.fetchHistoryById(id: 2);
      expect(repo.historyRequests, [3, 3, 2]);
    });
  });

  test('resetDataAndState forgets everything', () async {
    final repo = FakeDepartmentTypeRepository();
    final provider = await _ready(repo);
    await provider.fetchDepartmentTypes();
    await provider.handleSearch('Fin');

    provider.resetDataAndState();

    expect(provider.utilsStatus, DataUiStatus.initial);
    expect(provider.listStatus, DataUiStatus.initial);
    expect(provider.permissionStatus, DataUiStatus.initial);
    expect(provider.companies, isEmpty);
    expect(provider.selectedCompanyId, isNull);
    expect(provider.departmentTypes, isEmpty);
    expect(provider.hasActiveFilters, isFalse);
    expect(provider.hasViewPermission, isFalse);
  });
}
