import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_department_models.dart';
import 'package:nexora/models/employee/employee_bulk_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_department_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_department_options.dart';
import 'package:nexora/providers/businessCompanyProviders/company_department_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_department_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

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

/// A context with the permission and auth providers a provider's permission
/// check reads, where every action not in [denied] is allowed.
Future<BuildContext> _permissionContext(
  WidgetTester tester, {
  Set<String> denied = const {},
}) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    ),
  );
  return captured;
}

List<CompanyDepartmentListItem> _departments(int count) => [
  for (var i = count; i >= 1; i--) departmentRow(id: i, name: 'Dept $i'),
];

const _form = CompanyDepartmentFormData(
  companyId: 1,
  name: 'Quality Control',
  departmentIdPrefix: '12',
  departmentTypeIds: [3],
);

/// A list provider that has loaded its utils, so a company is selected.
Future<CompanyDepartmentProvider> _ready(
  FakeCompanyDepartmentRepository repo,
) async {
  final provider = CompanyDepartmentProvider(repository: repo);
  await provider.fetchUtils();
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CompanyDepartmentOptions', () {
    CompanyDepartmentOptions options(
      FakeCompanyDepartmentRepository repo, {
      VoidCallback? notify,
    }) => CompanyDepartmentOptions(repository: repo, notify: notify ?? () {});

    test('loads every requested list in one request', () async {
      final repo = FakeCompanyDepartmentRepository();
      final o = options(repo);

      await o.load(1, {
        DepartmentOptionList.locations,
        DepartmentOptionList.departmentTypes,
      });

      expect(repo.optionQueries, hasLength(1));
      expect(o.status, DataUiStatus.loaded);
      expect(o.locations.items.map((l) => l.name), [
        'Ashulia Plant',
        'Dhaka HQ',
      ]);
      expect(o.departmentTypes.items, hasLength(3));
      // A list that was not asked for stays empty.
      expect(o.parentDepartments.items, isEmpty);
      expect(o.employees.items, isEmpty);
    });

    test('without a company there is nothing to load', () async {
      final repo = FakeCompanyDepartmentRepository();
      final o = options(repo);

      await o.load(null, {DepartmentOptionList.locations});

      expect(repo.optionQueries, isEmpty);
      expect(o.status, DataUiStatus.initial);
    });

    test('a search asks for that list alone and replaces it', () async {
      final repo = FakeCompanyDepartmentRepository();
      final o = options(repo);
      await o.load(1, {
        DepartmentOptionList.locations,
        DepartmentOptionList.departmentTypes,
      });

      await o.searchLocations('dhaka');

      final query = repo.optionQueries.last;
      expect(query.lists, {DepartmentOptionList.locations});
      expect(query.search[DepartmentOptionList.locations], 'dhaka');
      expect(o.locations.items.map((l) => l.name), ['Dhaka HQ']);
      // The other list is untouched.
      expect(o.departmentTypes.items, hasLength(3));
    });

    test(
      'load more appends the next page, asking for that list only',
      () async {
        final repo = FakeCompanyDepartmentRepository(
          locationOptions: [
            for (var i = 1; i <= 5; i++)
              DepartmentLocationOption(id: i, name: 'Location $i'),
          ],
          optionPageSize: 2,
        );
        final o = options(repo);
        await o.load(1, {
          DepartmentOptionList.locations,
          DepartmentOptionList.departmentTypes,
        });
        expect(o.locations.items, hasLength(2));
        expect(o.locations.hasMore, isTrue);

        await o.loadMoreLocations();

        final query = repo.optionQueries.last;
        expect(query.lists, {DepartmentOptionList.locations});
        expect(query.pageParams?['locations_page'], '2');
        expect(o.locations.items, hasLength(4));

        await o.loadMoreLocations();
        expect(o.locations.items, hasLength(5));
        expect(o.locations.hasMore, isFalse);
      },
    );

    test('loading another company starts over', () async {
      final repo = FakeCompanyDepartmentRepository();
      final o = options(repo);
      await o.load(1, {DepartmentOptionList.locations});
      await o.searchLocations('dhaka');

      await o.load(2, {DepartmentOptionList.locations});

      expect(o.companyId, 2);
      expect(repo.optionQueries.last.companyId, 2);
      expect(o.locations.searchText, '');
      expect(o.locations.items, hasLength(2));
    });

    test('a failed load keeps the message and empties the lists', () async {
      final repo = FakeCompanyDepartmentRepository()
        ..optionsError = deptApiError('Company ID is required');
      final o = options(repo);

      await o.load(1, {DepartmentOptionList.locations});

      expect(o.status, DataUiStatus.error);
      expect(o.error, 'Company ID is required');
      expect(o.locations.items, isEmpty);
    });

    test('a network failure gets the generic message', () async {
      final o = CompanyDepartmentOptions(
        repository: ThrowingDepartmentRepository(),
        notify: () {},
      );

      await o.load(1, {DepartmentOptionList.locations});

      expect(o.status, DataUiStatus.error);
      expect(o.error, contains('Network error'));
    });

    test('a failed search leaves what is shown alone', () async {
      final repo = FakeCompanyDepartmentRepository();
      final o = options(repo);
      await o.load(1, {DepartmentOptionList.locations});
      repo.optionsError = deptApiError('boom');

      await o.searchLocations('x');

      expect(o.locations.items, hasLength(2));
    });

    test('reset forgets the company and the lists', () async {
      final repo = FakeCompanyDepartmentRepository();
      final o = options(repo);
      await o.load(1, {DepartmentOptionList.locations});

      o.reset();

      expect(o.companyId, isNull);
      expect(o.status, DataUiStatus.initial);
      expect(o.locations.items, isEmpty);
    });
  });

  group('list: utils', () {
    test('selects the first company', () async {
      final provider = await _ready(FakeCompanyDepartmentRepository());

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.companies.map((c) => c.id), [1, 2]);
      expect(provider.selectedCompanyId, 1);
      expect(provider.selectedCompany?.name, 'Tanvir Constructions');
    });

    test('a second load is skipped unless forced', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);

      await provider.fetchUtils();
      expect(repo.utilsCalls, 1);

      await provider.fetchUtils(force: true);
      expect(repo.utilsCalls, 2);
    });

    test('a reload keeps the company the user picked', () async {
      final provider = await _ready(FakeCompanyDepartmentRepository());
      await provider.selectCompany(2);

      await provider.fetchUtils(force: true);

      expect(provider.selectedCompanyId, 2);
    });

    test("a failed call reports the backend's message", () async {
      final provider = CompanyDepartmentProvider(
        repository: FakeCompanyDepartmentRepository()
          ..utilsError = deptApiError('Nope'),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Nope');
      expect(provider.selectedCompanyId, isNull);
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyDepartmentProvider(
        repository: ThrowingDepartmentRepository(),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, contains('Network error'));
    });
  });

  group('list: data and filters', () {
    test("loads the selected company's departments", () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);

      await provider.fetchDepartments();

      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.departments.map((d) => d.name), [
        'Civil Engineering',
        'Finance',
        'Store',
      ]);
      expect(repo.listQueries.single['company_id'], 1);
      expect(repo.listQueries.single['page_size'], 20);
    });

    test('asks for nothing without a company', () async {
      final repo = FakeCompanyDepartmentRepository(companies: const []);
      final provider = await _ready(repo);

      await provider.fetchDepartments();

      expect(repo.listQueries, isEmpty);
      expect(provider.listStatus, DataUiStatus.initial);
    });

    test('an empty company is the empty state', () async {
      final repo = FakeCompanyDepartmentRepository(
        departmentsByCompany: {1: const <CompanyDepartmentListItem>[]},
      );
      final provider = await _ready(repo);

      await provider.fetchDepartments();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed fetch reports the message', () async {
      final repo = FakeCompanyDepartmentRepository()
        ..listError = deptApiError('Company ID is required');
      final provider = await _ready(repo);

      await provider.fetchDepartments();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('loads the filter options for the company in one request', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);

      await provider.loadFilterOptions();

      expect(repo.optionQueries, hasLength(1));
      expect(repo.optionQueries.single.lists, {
        DepartmentOptionList.locations,
        DepartmentOptionList.departmentTypes,
      });
      expect(provider.filterOptions.locations.items, hasLength(2));
      expect(provider.filterOptions.departmentTypes.items, hasLength(3));
    });

    test('a location filter is sent and goes back to page 1', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartments();

      await provider.selectLocation(2);

      expect(repo.listQueries.last['location_id'], 2);
      expect(repo.listQueries.last['page'], 1);
      expect(provider.departments.map((d) => d.name), ['Store']);
      expect(provider.hasActiveFilters, isTrue);
    });

    test('a department type filter is sent', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartments();

      await provider.selectDepartmentType(2);

      expect(repo.listQueries.last['department_type_id'], 2);
      expect(provider.departments.map((d) => d.name), ['Finance', 'Store']);
    });

    test('the same filter twice asks once', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartments();

      await provider.selectLocation(2);
      await provider.selectLocation(2);

      expect(repo.listQueries, hasLength(2));
    });

    test('search is sent and clearing it drops it', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartments();

      await provider.handleSearch('fin');
      expect(repo.listQueries.last['search'], 'fin');
      expect(provider.hasActiveFilters, isTrue);

      await provider.clearSearch();
      expect(repo.listQueries.last['search'], isNull);
      expect(provider.hasActiveFilters, isFalse);
    });

    test(
      'resetting clears the filters and the search, keeping the company',
      () async {
        final repo = FakeCompanyDepartmentRepository();
        final provider = await _ready(repo);
        await provider.selectCompany(2);
        await provider.selectLocation(7);
        await provider.selectDepartmentType(8);
        await provider.handleSearch('wea');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 2);
        expect(provider.selectedLocationId, isNull);
        expect(provider.selectedDepartmentTypeId, isNull);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['location_id'], isNull);
        expect(repo.listQueries.last['department_type_id'], isNull);
        expect(repo.listQueries.last['search'], isNull);
      },
    );

    test(
      "another company starts over with its own options and no filters",
      () async {
        final repo = FakeCompanyDepartmentRepository();
        final provider = await _ready(repo);
        await provider.loadFilterOptions();
        await provider.selectLocation(1);

        await provider.selectCompany(2);

        expect(provider.selectedLocationId, isNull);
        expect(repo.listQueries.last['company_id'], 2);
        expect(repo.listQueries.last['location_id'], isNull);
        expect(repo.listQueries.last['page'], 1);
        expect(repo.optionQueries.last.companyId, 2);
        expect(provider.departments.map((d) => d.name), ['Weaving']);
      },
    );

    test('a slow answer for a company the user has left is dropped', () async {
      final repo = FakeCompanyDepartmentRepository()..deferList = true;
      final provider = await _ready(repo);

      final first = provider.fetchDepartments();
      final second = provider.selectCompany(2);
      repo.pendingLists[1].complete(
        repo.page([departmentRow(id: 9, companyId: 2, name: 'Weaving')], 1, 20),
      );
      await second;
      repo.pendingLists[0].complete(repo.page(defaultDepartments(), 1, 20));
      await first;

      expect(provider.departments.map((d) => d.name), ['Weaving']);
    });
  });

  group('list: pagination', () {
    test('walks the pages and respects the bounds', () async {
      final repo = FakeCompanyDepartmentRepository(
        departmentsByCompany: {1: _departments(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartments();

      expect(provider.totalPages, 3);
      expect(provider.canGoPrevious, isFalse);

      await provider.goToNextPage();
      expect(provider.currentPage, 2);
      await provider.goToLastPage();
      expect(provider.currentPage, 3);
      expect(provider.canGoNext, isFalse);
      await provider.goToPreviousPage();
      expect(provider.currentPage, 2);
      await provider.goToFirstPage();
      expect(provider.currentPage, 1);
      await provider.jumpToPage(9);
      expect(provider.currentPage, 1);
    });

    test('changing the page size goes back to page 1', () async {
      final repo = FakeCompanyDepartmentRepository(
        departmentsByCompany: {1: _departments(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartments();
      await provider.goToNextPage();

      await provider.changePageSize(10);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 10);
    });

    test(
      'refreshList steps back a page after deleting the only row on it',
      () async {
        final repo = FakeCompanyDepartmentRepository(
          departmentsByCompany: {1: _departments(21)},
        );
        final provider = await _ready(repo);
        await provider.fetchDepartments();
        await provider.goToNextPage();
        expect(provider.departments, hasLength(1));

        await provider.refreshList(afterDelete: true);

        expect(repo.listQueries.last['page'], 1);
      },
    );
  });

  group('list: create', () {
    testWidgets('create toasts and shows page 1', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository(
        departmentsByCompany: {1: _departments(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDepartments();
      await provider.goToNextPage();

      final future = provider.createDepartment(_form);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isTrue);
      expect(
        find.text('Company department created successfully'),
        findsOneWidget,
      );
      expect(repo.created.single.name, 'Quality Control');
      expect(provider.currentPage, 1);
      await _settleToasts(tester);
    });

    testWidgets('a department made for another company moves the list there', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartments();

      final future = provider.createDepartment(
        const CompanyDepartmentFormData(
          companyId: 2,
          name: 'Dyeing',
          departmentTypeIds: [1],
        ),
      );
      await _showToast(tester);
      await future;

      expect(provider.selectedCompanyId, 2);
      expect(repo.listQueries.last['company_id'], 2);
      await _settleToasts(tester);
    });

    testWidgets('a refused create toasts the message and refetches nothing', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository()
        ..mutationError = deptApiError(
          'Department ID prefix must be a positive integer.',
        );
      final provider = await _ready(repo);
      await provider.fetchDepartments();

      final future = provider.createDepartment(_form);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isFalse);
      expect(find.textContaining('prefix must be'), findsOneWidget);
      expect(repo.listQueries, hasLength(1));
      await _settleToasts(tester);
    });

    testWidgets('bulk create sends them together and counts them', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartments();

      final future = provider.bulkCreateDepartments([
        _form,
        const CompanyDepartmentFormData(
          companyId: 1,
          name: 'Planning',
          departmentTypeIds: [1],
        ),
      ]);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isTrue);
      expect(find.text('2 departments created successfully'), findsOneWidget);
      expect(repo.bulkCreated.single, hasLength(2));
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused bulk create creates nothing and toasts why', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository()
        ..mutationError = deptApiError('Row 2 is invalid');
      final provider = await _ready(repo);
      await provider.fetchDepartments();

      final future = provider.bulkCreateDepartments([_form]);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isFalse);
      expect(find.text('Row 2 is invalid'), findsOneWidget);
      expect(repo.bulkCreated, isEmpty);
      await _settleToasts(tester);
    });

    test('an empty bulk create asks for nothing', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);

      expect(await provider.bulkCreateDepartments(const []), isFalse);
      expect(repo.bulkCreated, isEmpty);
    });
  });

  group('list: assign employees', () {
    testWidgets('hands the result back so skipped people can be listed', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository()
        ..skipOnAction.add('EMP-011');
      final provider = await _ready(repo);

      final future = provider.assignEmployees(
        departmentId: 3,
        employeeIds: ['EMP-010', 'EMP-011'],
        designationId: 5,
      );
      await _showToast(tester);
      final result = await future;

      expect(repo.assigned.single.companyId, 1);
      expect(repo.assigned.single.departmentId, 3);
      expect(repo.assigned.single.designationId, 5);
      expect(result?.succeeded, 1);
      expect(result?.skipped.single.employeeId, 'EMP-011');
      expect(find.textContaining('Successfully assigned 1'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a refusal toasts and returns null', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository()
        ..mutationError = deptApiError(
          'employee_ids and department_id are required.',
        );
      final provider = await _ready(repo);

      final future = provider.assignEmployees(
        departmentId: 3,
        employeeIds: ['EMP-010'],
      );
      await _showToast(tester);

      expect(await future, isNull);
      expect(find.textContaining('are required'), findsOneWidget);
      await _settleToasts(tester);
    });

    test('without a company nothing is sent', () async {
      final repo = FakeCompanyDepartmentRepository(companies: const []);
      final provider = await _ready(repo);

      final result = await provider.assignEmployees(
        departmentId: 3,
        employeeIds: ['EMP-010'],
      );

      expect(result, isNull);
      expect(repo.assigned, isEmpty);
    });
  });

  group('list: permissions', () {
    testWidgets('every bulk format is open to a user who holds them all', (
      tester,
    ) async {
      final context = await _permissionContext(tester);
      final provider = CompanyDepartmentProvider(
        repository: FakeCompanyDepartmentRepository(),
      );

      await provider.checkActionPermissions(context: context);

      expect(provider.permissionStatus, DataUiStatus.loaded);
      expect(provider.hasViewPermission, isTrue);
      expect(provider.hasAssignPermission, isTrue);
      expect(provider.bulkFormats, EmployeeBulkFormat.values);
      expect(provider.hasBulkUploadPermission, isTrue);
    });

    testWidgets('only the formats with their own action are offered', (
      tester,
    ) async {
      final context = await _permissionContext(
        tester,
        denied: const {'bulk-upload', 'bulk-upload-csv', 'bulk-upload-json'},
      );
      final provider = CompanyDepartmentProvider(
        repository: FakeCompanyDepartmentRepository(),
      );

      await provider.checkActionPermissions(context: context);

      expect(provider.bulkFormats, [EmployeeBulkFormat.xlsx]);
    });

    testWidgets('without any bulk action there is no bulk upload', (
      tester,
    ) async {
      final context = await _permissionContext(
        tester,
        denied: const {
          'bulk-upload',
          'bulk-upload-excel',
          'bulk-upload-csv',
          'bulk-upload-json',
        },
      );
      final provider = CompanyDepartmentProvider(
        repository: FakeCompanyDepartmentRepository(),
      );

      await provider.checkActionPermissions(context: context);

      expect(provider.hasBulkUploadPermission, isFalse);
      expect(provider.hasCreatePermission, isTrue);
    });
  });

  group('list: history and reset', () {
    test("loads one record's trail, once unless forced", () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);

      await provider.fetchHistoryById(id: 3);
      await provider.fetchHistoryById(id: 3);
      expect(repo.historyRequests, [3]);

      await provider.fetchHistoryById(id: 3, force: true);
      expect(repo.historyRequests, [3, 3]);
    });

    test('resetDataAndState forgets everything', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = await _ready(repo);
      await provider.fetchDepartments();
      await provider.loadFilterOptions();
      await provider.selectLocation(1);

      provider.resetDataAndState();

      expect(provider.utilsStatus, DataUiStatus.initial);
      expect(provider.listStatus, DataUiStatus.initial);
      expect(provider.companies, isEmpty);
      expect(provider.selectedCompanyId, isNull);
      expect(provider.selectedLocationId, isNull);
      expect(provider.departments, isEmpty);
      expect(provider.filterOptions.locations.items, isEmpty);
      expect(provider.hasViewPermission, isFalse);
    });
  });

  // ── Details ───────────────────────────────────────────────────────────────

  group('details', () {
    test('loads the record with its employees', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = CompanyDepartmentDetailsProvider(repository: repo);

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.name, 'Civil Engineering');
      expect(provider.allEmployees, hasLength(3));
      expect(repo.detailRequests, [3]);
    });

    test('a failed load reports the message', () async {
      final provider = CompanyDepartmentDetailsProvider(
        repository: FakeCompanyDepartmentRepository()
          ..detailsError = deptApiError('Not found', statusCode: 404),
      );

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyDepartmentDetailsProvider(
        repository: ThrowingDepartmentRepository(),
      );

      await provider.fetchDetails(3);

      expect(provider.detailsError, contains('Network error'));
    });

    test(
      'a silent refresh keeps the page, and its old data on failure',
      () async {
        final repo = FakeCompanyDepartmentRepository();
        final provider = CompanyDepartmentDetailsProvider(repository: repo);
        await provider.fetchDetails(3);
        repo.detailsError = deptApiError('boom');

        await provider.fetchDetails(3, force: true, silent: true);

        expect(provider.detailsStatus, DataUiStatus.loaded);
        expect(provider.details?.name, 'Civil Engineering');
      },
    );

    testWidgets('update toasts, refetches silently and returns true', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository();
      final provider = CompanyDepartmentDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final future = provider.updateDepartment(
        3,
        const CompanyDepartmentFormData(
          companyId: 1,
          name: 'Civil Works',
          departmentIdPrefix: '5',
          departmentTypeIds: [3],
        ),
      );
      await _showToast(tester);
      final ok = await future;

      expect(ok, isTrue);
      expect(
        find.text('Company department updated successfully'),
        findsOneWidget,
      );
      expect(repo.updated.single.id, 3);
      expect(provider.details?.name, 'Civil Works');
      expect(provider.detailsStatus, DataUiStatus.loaded);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete toasts why and returns false', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository()
        ..mutationError = deptApiError(
          'This department cannot be deleted because employees are assigned to it.',
        );
      final provider = CompanyDepartmentDetailsProvider(repository: repo);

      final future = provider.deleteDepartment(3);
      await _showToast(tester);

      expect(await future, isFalse);
      expect(find.textContaining('cannot be deleted'), findsOneWidget);
      expect(repo.deleted, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('delete toasts and returns true', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository();
      final provider = CompanyDepartmentDetailsProvider(repository: repo);

      final future = provider.deleteDepartment(3);
      await _showToast(tester);

      expect(await future, isTrue);
      expect(repo.deleted, [3]);
      await _settleToasts(tester);
    });
  });

  group('details: assigned employees', () {
    test('the search filters on the device and sends nothing', () async {
      final repo = FakeCompanyDepartmentRepository();
      final provider = CompanyDepartmentDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      provider.setEmployeeSearch('karim');

      expect(provider.employees.map((e) => e.employeeId), ['EMP-002']);
      expect(provider.employeesFiltered, isTrue);
      expect(provider.allEmployees, hasLength(3));
      expect(repo.detailRequests, [3]);

      provider.setEmployeeSearch('');
      expect(provider.employees, hasLength(3));
    });

    test('the search also matches designation and location', () async {
      final provider = CompanyDepartmentDetailsProvider(
        repository: FakeCompanyDepartmentRepository(),
      );
      await provider.fetchDetails(3);

      provider.setEmployeeSearch('surveyor');
      expect(provider.employees.map((e) => e.employeeId), ['EMP-003']);

      provider.setEmployeeSearch('dhaka hq');
      expect(provider.employees.map((e) => e.employeeId), ['EMP-003']);
    });

    testWidgets('removal selection needs the assign permission', (
      tester,
    ) async {
      final context = await _permissionContext(
        tester,
        denied: const {'assign'},
      );
      final provider = CompanyDepartmentDetailsProvider(
        repository: FakeCompanyDepartmentRepository(),
      );
      await provider.checkPermissions(context: context);
      await provider.fetchDetails(3);

      provider.startRemovalSelection('EMP-001');

      expect(provider.isSelectionMode, isFalse);
    });

    testWidgets('a long press selects just that employee', (tester) async {
      final context = await _permissionContext(tester);
      final provider = CompanyDepartmentDetailsProvider(
        repository: FakeCompanyDepartmentRepository(),
      );
      await provider.checkPermissions(context: context);
      await provider.fetchDetails(3);

      provider.startRemovalSelection('EMP-002');

      expect(provider.isSelectionMode, isTrue);
      expect(provider.selectedCount, 1);
      expect(provider.selectedEmployees.map((e) => e.employeeId), ['EMP-002']);
      expect(provider.allEmployeesSelected, isFalse);
    });

    testWidgets('the action starts with nobody selected', (tester) async {
      final context = await _permissionContext(tester);
      final provider = CompanyDepartmentDetailsProvider(
        repository: FakeCompanyDepartmentRepository(),
      );
      await provider.checkPermissions(context: context);
      await provider.fetchDetails(3);

      provider.startRemovalSelection();

      expect(provider.isSelectionMode, isTrue);
      expect(provider.hasSelection, isFalse);
    });

    testWidgets('select all covers everyone, search or not; again clears', (
      tester,
    ) async {
      final context = await _permissionContext(tester);
      final provider = CompanyDepartmentDetailsProvider(
        repository: FakeCompanyDepartmentRepository(),
      );
      await provider.checkPermissions(context: context);
      await provider.fetchDetails(3);
      provider.startRemovalSelection();
      provider.setEmployeeSearch('karim');

      provider.toggleSelectAllEmployees();
      expect(provider.selectedCount, 3);
      expect(provider.allEmployeesSelected, isTrue);

      provider.toggleSelectAllEmployees();
      expect(provider.selectedCount, 0);
    });

    testWidgets('removing sends the codes, ends the mode and reloads', (
      tester,
    ) async {
      await _withToasts(tester);
      final context = await _permissionContext(tester);
      final repo = FakeCompanyDepartmentRepository();
      final provider = CompanyDepartmentDetailsProvider(repository: repo);
      await provider.checkPermissions(context: context);
      await provider.fetchDetails(3);
      provider.startRemovalSelection('EMP-001');
      provider.toggleSelection('EMP-003');

      final future = provider.removeEmployees(
        3,
        employeeIds: [for (final e in provider.selectedEmployees) e.employeeId],
      );
      await _showToast(tester);
      final result = await future;

      expect(repo.removed.single.departmentId, 3);
      expect(repo.removed.single.employeeIds, ['EMP-001', 'EMP-003']);
      expect(result?.succeeded, 2);
      expect(provider.isSelectionMode, isFalse);
      expect(provider.allEmployees.map((e) => e.employeeId), ['EMP-002']);
      await _settleToasts(tester);
    });

    testWidgets('a refused removal keeps the mode and the selection', (
      tester,
    ) async {
      await _withToasts(tester);
      final context = await _permissionContext(tester);
      final repo = FakeCompanyDepartmentRepository()
        ..mutationError = deptApiError('Employees not found');
      final provider = CompanyDepartmentDetailsProvider(repository: repo);
      await provider.checkPermissions(context: context);
      await provider.fetchDetails(3);
      provider.startRemovalSelection('EMP-001');

      final future = provider.removeEmployees(3, employeeIds: ['EMP-001']);
      await _showToast(tester);

      expect(await future, isNull);
      expect(provider.isSelectionMode, isTrue);
      expect(provider.selectedCount, 1);
      expect(provider.allEmployees, hasLength(3));
      await _settleToasts(tester);
    });

    testWidgets(
      'someone another session already removed drops out of the selection',
      (tester) async {
        final context = await _permissionContext(tester);
        final repo = FakeCompanyDepartmentRepository();
        final provider = CompanyDepartmentDetailsProvider(repository: repo);
        await provider.checkPermissions(context: context);
        await provider.fetchDetails(3);
        provider.startRemovalSelection('EMP-001');
        provider.toggleSelection('EMP-002');
        repo.detailsById[3] = departmentDetails(
          id: 3,
          employees: [employeeRow(id: 'EMP-002', name: 'Karim Ali')],
        );

        await provider.fetchDetails(3, force: true, silent: true);

        expect(provider.selectedIds, {'EMP-002'});
        expect(provider.isSelectionMode, isTrue);
      },
    );

    testWidgets('assigning toasts, reloads the people and returns the result', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDepartmentRepository()
        ..skipOnAction.add('EMP-011');
      final provider = CompanyDepartmentDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final future = provider.assignEmployees(
        3,
        companyId: 1,
        employeeIds: ['EMP-010', 'EMP-011'],
        designationId: 6,
      );
      await _showToast(tester);
      final result = await future;

      expect(repo.assigned.single.designationId, 6);
      expect(result?.skipped, hasLength(1));
      expect(
        provider.allEmployees.map((e) => e.employeeId),
        contains('EMP-010'),
      );
      expect(
        provider.allEmployees.map((e) => e.employeeId),
        isNot(contains('EMP-011')),
      );
      await _settleToasts(tester);
    });

    test(
      'resetState forgets the record, the search and the selection',
      () async {
        final provider = CompanyDepartmentDetailsProvider(
          repository: FakeCompanyDepartmentRepository(),
        );
        await provider.fetchDetails(3);
        provider.setEmployeeSearch('x');
        provider.enterSelectionMode('EMP-001');

        provider.resetState();

        expect(provider.details, isNull);
        expect(provider.detailsStatus, DataUiStatus.initial);
        expect(provider.employeeSearch, '');
        expect(provider.isSelectionMode, isFalse);
        expect(provider.hasViewPermission, isFalse);
      },
    );
  });
}
