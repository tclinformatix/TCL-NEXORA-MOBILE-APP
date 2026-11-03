import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_designation_models.dart';
import 'package:nexora/models/employee/employee_bulk_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_designation_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_designation_options.dart';
import 'package:nexora/providers/businessCompanyProviders/company_designation_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_designation_fixtures.dart';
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

List<CompanyDesignationListItem> _designations(int count) => [
  for (var i = count; i >= 1; i--) designationRow(id: i, title: 'Role $i'),
];

const _form = CompanyDesignationFormData(
  companyId: 1,
  title: 'Quality Lead',
  designationWeight: 7,
);

/// Answers the utils but not the list: the "no network" case for the list.
class _OfflineListRepository extends FakeCompanyDesignationRepository {
  @override
  Future<CompanyDesignationListResponseModel> fetchDesignations({
    required int companyId,
    int? departmentId,
    bool? isManagement,
    bool? isExecutive,
    String? search,
    int? page,
    int pageSize = 20,
  }) => Future.error(StateError('offline'));
}

/// A list provider that has loaded its utils, so a company is selected.
Future<CompanyDesignationProvider> _ready(
  FakeCompanyDesignationRepository repo,
) async {
  final provider = CompanyDesignationProvider(repository: repo);
  await provider.fetchUtils();
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CompanyDesignationOptions', () {
    CompanyDesignationOptions options(
      FakeCompanyDesignationRepository repo, {
      VoidCallback? notify,
    }) => CompanyDesignationOptions(repository: repo, notify: notify ?? () {});

    test('loads every requested utils list in one request', () async {
      final repo = FakeCompanyDesignationRepository();
      final o = options(repo);

      await o.load(1, {
        DesignationOptionList.departments,
        DesignationOptionList.employees,
      });

      expect(repo.optionQueries, hasLength(1));
      expect(repo.listQueries, isEmpty);
      expect(o.status, DataUiStatus.loaded);
      expect(o.departments.items.map((d) => d.name), [
        'Civil Engineering',
        'Finance',
      ]);
      expect(o.employees.items, hasLength(3));
      // The designations were not asked for.
      expect(o.designations.items, isEmpty);
    });

    test(
      'the designations are paged from the list route, with the rest',
      () async {
        final repo = FakeCompanyDesignationRepository();
        final o = options(repo);

        await o.load(1, {
          DesignationOptionList.employees,
        }, withDesignations: true);

        expect(repo.optionQueries, hasLength(1));
        expect(repo.listQueries, hasLength(1));
        expect(repo.listQueries.single['company_id'], 1);
        expect(o.designations.items.map((d) => d.title), [
          'Chief Executive',
          'Project Manager',
          'Site Engineer',
        ]);
        expect(o.employees.items, hasLength(3));
      },
    );

    test('designations alone need no utils call', () async {
      final repo = FakeCompanyDesignationRepository();
      final o = options(repo);

      await o.load(1, const {}, withDesignations: true);

      expect(repo.optionQueries, isEmpty);
      expect(o.designations.items, hasLength(3));
      expect(o.status, DataUiStatus.loaded);
    });

    test('without a company, or nothing to load, nothing is asked', () async {
      final repo = FakeCompanyDesignationRepository();
      final o = options(repo);

      await o.load(null, {DesignationOptionList.departments});
      await o.load(1, const {});

      expect(repo.optionQueries, isEmpty);
      expect(repo.listQueries, isEmpty);
      expect(o.status, DataUiStatus.initial);
    });

    test('a search asks for that list alone and replaces it', () async {
      final repo = FakeCompanyDesignationRepository();
      final o = options(repo);
      await o.load(1, {
        DesignationOptionList.departments,
        DesignationOptionList.employees,
      });

      await o.searchDepartments('fin');

      final query = repo.optionQueries.last;
      expect(query.lists, {DesignationOptionList.departments});
      expect(query.search[DesignationOptionList.departments], 'fin');
      expect(o.departments.items.map((d) => d.name), ['Finance']);
      // The other list is untouched.
      expect(o.employees.items, hasLength(3));
    });

    test(
      'load more appends the next page, asking for that list only',
      () async {
        final repo = FakeCompanyDesignationRepository(
          departmentOptions: [
            for (var i = 1; i <= 5; i++)
              DesignationDepartmentOption(id: i, name: 'Department $i'),
          ],
          optionPageSize: 2,
        );
        final o = options(repo);
        await o.load(1, {
          DesignationOptionList.departments,
          DesignationOptionList.employees,
        });
        expect(o.departments.items, hasLength(2));
        expect(o.departments.hasMore, isTrue);

        await o.loadMoreDepartments();

        final query = repo.optionQueries.last;
        expect(query.lists, {DesignationOptionList.departments});
        expect(query.pageParams?['departments_page'], '2');
        expect(o.departments.items, hasLength(4));

        await o.loadMoreDepartments();
        expect(o.departments.items, hasLength(5));
        expect(o.departments.hasMore, isFalse);
      },
    );

    test('the designations page the list route and search it', () async {
      final repo = FakeCompanyDesignationRepository(
        designationsByCompany: {1: _designations(25)},
      );
      final o = options(repo);
      await o.load(1, const {}, withDesignations: true);
      expect(o.designations.items, hasLength(20));
      expect(o.designations.hasMore, isTrue);

      await o.loadMoreDesignations();

      expect(repo.listQueries.last['page'], 2);
      expect(o.designations.items, hasLength(25));
      expect(o.designations.hasMore, isFalse);

      await o.searchDesignations('Role 7');
      expect(repo.listQueries.last['search'], 'Role 7');
      expect(repo.listQueries.last['page'], 1);
      expect(o.designations.items.map((d) => d.title), ['Role 7']);
    });

    test('loading another company starts over', () async {
      final repo = FakeCompanyDesignationRepository();
      final o = options(repo);
      await o.load(1, {DesignationOptionList.departments});
      await o.searchDepartments('fin');

      await o.load(2, {DesignationOptionList.departments});

      expect(o.companyId, 2);
      expect(repo.optionQueries.last.companyId, 2);
      expect(o.departments.searchText, '');
      expect(o.departments.items, hasLength(2));
    });

    test('a failed load keeps the message and empties the lists', () async {
      final repo = FakeCompanyDesignationRepository()
        ..optionsError = desigApiError('Company ID is required');
      final o = options(repo);

      await o.load(1, {DesignationOptionList.departments});

      expect(o.status, DataUiStatus.error);
      expect(o.error, 'Company ID is required');
      expect(o.departments.items, isEmpty);
    });

    test('a network failure gets the generic message', () async {
      final o = CompanyDesignationOptions(
        repository: ThrowingDesignationRepository(),
        notify: () {},
      );

      await o.load(1, {DesignationOptionList.departments});

      expect(o.status, DataUiStatus.error);
      expect(o.error, contains('Network error'));
    });

    test('a failed search leaves what is shown alone', () async {
      final repo = FakeCompanyDesignationRepository();
      final o = options(repo);
      await o.load(1, {DesignationOptionList.departments});
      repo.optionsError = desigApiError('boom');

      await o.searchDepartments('x');

      expect(o.departments.items, hasLength(2));
    });

    test('reset forgets the company and the lists', () async {
      final repo = FakeCompanyDesignationRepository();
      final o = options(repo);
      await o.load(1, {
        DesignationOptionList.departments,
      }, withDesignations: true);

      o.reset();

      expect(o.companyId, isNull);
      expect(o.status, DataUiStatus.initial);
      expect(o.departments.items, isEmpty);
      expect(o.designations.items, isEmpty);
    });
  });

  group('list: utils', () {
    test('selects the first company', () async {
      final provider = await _ready(FakeCompanyDesignationRepository());

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.companies.map((c) => c.id), [1, 2]);
      expect(provider.selectedCompanyId, 1);
      expect(provider.selectedCompany?.name, 'Tanvir Constructions');
    });

    test('a second load is skipped unless forced', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);

      await provider.fetchUtils();
      expect(repo.utilsCalls, 1);

      await provider.fetchUtils(force: true);
      expect(repo.utilsCalls, 2);
    });

    test('a reload keeps the company the user picked', () async {
      final provider = await _ready(FakeCompanyDesignationRepository());
      await provider.selectCompany(2);

      await provider.fetchUtils(force: true);

      expect(provider.selectedCompanyId, 2);
    });

    test("a failed call reports the backend's message", () async {
      final provider = CompanyDesignationProvider(
        repository: FakeCompanyDesignationRepository()
          ..utilsError = desigApiError('Nope'),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Nope');
      expect(provider.selectedCompanyId, isNull);
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyDesignationProvider(
        repository: ThrowingDesignationRepository(),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, contains('Network error'));
    });
  });

  group('list: data and filters', () {
    test("loads the selected company's designations", () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);

      await provider.fetchDesignations();

      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.designations.map((d) => d.title), [
        'Chief Executive',
        'Project Manager',
        'Site Engineer',
      ]);
      expect(repo.listQueries.single['company_id'], 1);
      expect(repo.listQueries.single['page_size'], 20);
    });

    test('asks for nothing without a company', () async {
      final repo = FakeCompanyDesignationRepository(companies: const []);
      final provider = await _ready(repo);

      await provider.fetchDesignations();

      expect(repo.listQueries, isEmpty);
      expect(provider.listStatus, DataUiStatus.initial);
    });

    test('an empty company is the empty state', () async {
      final repo = FakeCompanyDesignationRepository(
        designationsByCompany: {1: const <CompanyDesignationListItem>[]},
      );
      final provider = await _ready(repo);

      await provider.fetchDesignations();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed fetch reports the message', () async {
      final repo = FakeCompanyDesignationRepository()
        ..listError = desigApiError('Company ID is required');
      final provider = await _ready(repo);

      await provider.fetchDesignations();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('a network failure gets the generic message', () async {
      final provider = await _ready(_OfflineListRepository());

      await provider.fetchDesignations();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, contains('Network error'));
    });

    test(
      'loads the department filter for the company in one request',
      () async {
        final repo = FakeCompanyDesignationRepository();
        final provider = await _ready(repo);

        await provider.loadFilterOptions();

        expect(repo.optionQueries, hasLength(1));
        expect(repo.optionQueries.single.lists, {
          DesignationOptionList.departments,
        });
        expect(provider.filterOptions.departments.items, hasLength(2));
      },
    );

    test('a department filter is sent and goes back to page 1', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      await provider.selectDepartment(3);

      expect(repo.listQueries.last['department_id'], 3);
      expect(repo.listQueries.last['page'], 1);
      expect(provider.selectedDepartmentId, 3);
      expect(provider.hasActiveFilters, isTrue);
    });

    test('the management filter is sent as true and as false', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      await provider.selectManagement(true);
      expect(repo.listQueries.last['is_management'], isTrue);
      expect(provider.designations.map((d) => d.title), [
        'Chief Executive',
        'Project Manager',
      ]);

      await provider.selectManagement(false);
      expect(repo.listQueries.last['is_management'], isFalse);
      expect(provider.designations.map((d) => d.title), ['Site Engineer']);

      await provider.selectManagement(null);
      expect(repo.listQueries.last['is_management'], isNull);
      expect(provider.designations, hasLength(3));
    });

    test('the executive filter combines with the management one', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      await provider.selectManagement(true);
      await provider.selectExecutive(false);

      expect(repo.listQueries.last['is_management'], isTrue);
      expect(repo.listQueries.last['is_executive'], isFalse);
      expect(provider.designations.map((d) => d.title), ['Project Manager']);
      expect(provider.isManagementFilter, isTrue);
      expect(provider.isExecutiveFilter, isFalse);
    });

    test('the same filter twice asks once', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      await provider.selectManagement(true);
      await provider.selectManagement(true);
      await provider.selectDepartment(3);
      await provider.selectDepartment(3);

      expect(repo.listQueries, hasLength(3));
    });

    test('search is sent and clearing it drops it', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      await provider.handleSearch('site');
      expect(repo.listQueries.last['search'], 'site');
      expect(provider.hasActiveFilters, isTrue);

      await provider.clearSearch();
      expect(repo.listQueries.last['search'], isNull);
      expect(provider.hasActiveFilters, isFalse);
    });

    test(
      'resetting clears every filter and the search, keeping the company',
      () async {
        final repo = FakeCompanyDesignationRepository();
        final provider = await _ready(repo);
        await provider.selectCompany(2);
        await provider.selectDepartment(7);
        await provider.selectManagement(true);
        await provider.selectExecutive(true);
        await provider.handleSearch('loom');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 2);
        expect(provider.selectedDepartmentId, isNull);
        expect(provider.isManagementFilter, isNull);
        expect(provider.isExecutiveFilter, isNull);
        expect(provider.hasActiveFilters, isFalse);
        final last = repo.listQueries.last;
        expect(last['department_id'], isNull);
        expect(last['is_management'], isNull);
        expect(last['is_executive'], isNull);
        expect(last['search'], isNull);
      },
    );

    test(
      'another company starts over with its own options and no filters',
      () async {
        final repo = FakeCompanyDesignationRepository();
        final provider = await _ready(repo);
        await provider.loadFilterOptions();
        await provider.selectDepartment(3);

        await provider.selectCompany(2);

        expect(provider.selectedDepartmentId, isNull);
        expect(repo.listQueries.last['company_id'], 2);
        expect(repo.listQueries.last['department_id'], isNull);
        expect(repo.listQueries.last['page'], 1);
        expect(repo.optionQueries.last.companyId, 2);
        expect(provider.designations.map((d) => d.title), ['Loom Operator']);
      },
    );

    test('a slow answer for a company the user has left is dropped', () async {
      final repo = FakeCompanyDesignationRepository()..deferList = true;
      final provider = await _ready(repo);

      final first = provider.fetchDesignations();
      final second = provider.selectCompany(2);
      repo.pendingLists[1].complete(
        repo.page([designationRow(id: 9, companyId: 2, title: 'Loom')], 1, 20),
      );
      await second;
      repo.pendingLists[0].complete(repo.page(defaultDesignations(), 1, 20));
      await first;

      expect(provider.designations.map((d) => d.title), ['Loom']);
    });
  });

  group('list: pagination', () {
    test('walks the pages and respects the bounds', () async {
      final repo = FakeCompanyDesignationRepository(
        designationsByCompany: {1: _designations(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDesignations();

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
      final repo = FakeCompanyDesignationRepository(
        designationsByCompany: {1: _designations(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDesignations();
      await provider.goToNextPage();

      await provider.changePageSize(10);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 10);
    });

    test(
      'refreshList steps back a page after deleting the only row on it',
      () async {
        final repo = FakeCompanyDesignationRepository(
          designationsByCompany: {1: _designations(21)},
        );
        final provider = await _ready(repo);
        await provider.fetchDesignations();
        await provider.goToNextPage();
        expect(provider.designations, hasLength(1));

        await provider.refreshList(afterDelete: true);

        expect(repo.listQueries.last['page'], 1);
      },
    );
  });

  group('list: create', () {
    testWidgets('create toasts and shows page 1', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository(
        designationsByCompany: {1: _designations(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchDesignations();
      await provider.goToNextPage();

      final future = provider.createDesignation(_form);
      await _showToast(tester);
      final ok = await future;

      expect(ok, isTrue);
      expect(
        find.text('Company designation created successfully'),
        findsOneWidget,
      );
      expect(repo.created.single.title, 'Quality Lead');
      expect(provider.currentPage, 1);
      await _settleToasts(tester);
    });

    testWidgets('a designation made for another company moves the list there', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      final future = provider.createDesignation(
        const CompanyDesignationFormData(companyId: 2, title: 'Dyer'),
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
      final repo = FakeCompanyDesignationRepository()
        ..mutationError = desigApiError('Designation title cannot be empty.');
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      final future = provider.createDesignation(_form);
      await _showToast(tester);

      expect(await future, isFalse);
      expect(find.text('Designation title cannot be empty.'), findsOneWidget);
      expect(repo.listQueries, hasLength(1));
      await _settleToasts(tester);
    });

    testWidgets('bulk create sends them together and counts them', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      final future = provider.bulkCreateDesignations(const [
        _form,
        CompanyDesignationFormData(companyId: 1, title: 'Auditor'),
      ]);
      await _showToast(tester);

      expect(await future, isTrue);
      expect(find.text('2 designations created successfully'), findsOneWidget);
      expect(repo.bulkCreated.single, hasLength(2));
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused bulk create creates nothing and toasts why', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository()
        ..mutationError = desigApiError(
          'Validation failed for some designations',
        );
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      final future = provider.bulkCreateDesignations(const [_form]);
      await _showToast(tester);

      expect(await future, isFalse);
      expect(find.textContaining('Validation failed'), findsOneWidget);
      expect(repo.bulkCreated, isEmpty);
      await _settleToasts(tester);
    });

    test('an empty bulk create asks for nothing', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);

      expect(await provider.bulkCreateDesignations(const []), isFalse);
      expect(repo.bulkCreated, isEmpty);
    });
  });

  group('list: assign employees', () {
    testWidgets('hands the result back, and refreshes the counts', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository()
        ..skipOnAction.add('EMP-011');
      final provider = await _ready(repo);
      await provider.fetchDesignations();

      final future = provider.assignEmployees(
        designationId: 3,
        employeeIds: ['EMP-010', 'EMP-011'],
      );
      await _showToast(tester);
      final result = await future;

      expect(repo.assigned.single.designationId, 3);
      expect(result?.succeeded, 1);
      expect(result?.skipped.single.employeeId, 'EMP-011');
      expect(find.textContaining('Successfully assigned 1'), findsOneWidget);
      // The cards show employee counts, so the list was fetched again.
      expect(repo.listQueries, hasLength(2));
      await _settleToasts(tester);
    });

    testWidgets('a refusal toasts and returns null', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository()
        ..mutationError = desigApiError(
          'employee_ids and designation_id are required.',
        );
      final provider = await _ready(repo);

      final future = provider.assignEmployees(
        designationId: 3,
        employeeIds: ['EMP-010'],
      );
      await _showToast(tester);

      expect(await future, isNull);
      expect(find.textContaining('are required'), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('list: permissions', () {
    testWidgets('every bulk format is open to a user who holds them all', (
      tester,
    ) async {
      final context = await _permissionContext(tester);
      final provider = CompanyDesignationProvider(
        repository: FakeCompanyDesignationRepository(),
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
      final provider = CompanyDesignationProvider(
        repository: FakeCompanyDesignationRepository(),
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
      final provider = CompanyDesignationProvider(
        repository: FakeCompanyDesignationRepository(),
      );

      await provider.checkActionPermissions(context: context);

      expect(provider.hasBulkUploadPermission, isFalse);
      expect(provider.hasCreatePermission, isTrue);
    });
  });

  group('list: history and reset', () {
    test("loads one record's trail, once unless forced", () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);

      await provider.fetchHistoryById(id: 3);
      await provider.fetchHistoryById(id: 3);
      expect(repo.historyRequests, [3]);

      await provider.fetchHistoryById(id: 3, force: true);
      expect(repo.historyRequests, [3, 3]);
    });

    test('resetDataAndState forgets everything', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await _ready(repo);
      await provider.fetchDesignations();
      await provider.selectDepartment(3);
      await provider.selectManagement(true);
      await provider.fetchHistoryById(id: 3);

      provider.resetDataAndState();

      expect(provider.companies, isEmpty);
      expect(provider.selectedCompanyId, isNull);
      expect(provider.selectedDepartmentId, isNull);
      expect(provider.isManagementFilter, isNull);
      expect(provider.designations, isEmpty);
      expect(provider.listStatus, DataUiStatus.initial);
      expect(provider.utilsStatus, DataUiStatus.initial);
      expect(provider.historyById, isNull);
      expect(provider.hasActiveFilters, isFalse);
    });
  });

  group('details', () {
    test('loads the record with its employees', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = CompanyDesignationDetailsProvider(repository: repo);

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.title, 'Chief Executive');
      expect(provider.allEmployees, hasLength(3));
      expect(repo.detailRequests, [3]);
    });

    test('a failed load reports the message', () async {
      final provider = CompanyDesignationDetailsProvider(
        repository: FakeCompanyDesignationRepository()
          ..detailsError = desigApiError('Not found', statusCode: 404),
      );

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyDesignationDetailsProvider(
        repository: ThrowingDesignationRepository(),
      );

      await provider.fetchDetails(3);

      expect(provider.detailsError, contains('Network error'));
    });

    test(
      'a silent refresh keeps the page, and its old data on failure',
      () async {
        final repo = FakeCompanyDesignationRepository();
        final provider = CompanyDesignationDetailsProvider(repository: repo);
        await provider.fetchDetails(3);
        repo.detailsError = desigApiError('boom');

        await provider.fetchDetails(3, force: true, silent: true);

        expect(provider.detailsStatus, DataUiStatus.loaded);
        expect(provider.details?.title, 'Chief Executive');
      },
    );

    testWidgets('update toasts, refetches silently and returns true', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository();
      final provider = CompanyDesignationDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final future = provider.updateDesignation(
        3,
        const CompanyDesignationFormData(
          companyId: 1,
          title: 'Group CEO',
          designationWeight: 120,
          isManagement: true,
          isExecutive: true,
        ),
      );
      await _showToast(tester);
      final ok = await future;

      expect(ok, isTrue);
      expect(
        find.text('Company designation updated successfully'),
        findsOneWidget,
      );
      expect(repo.updated.single.id, 3);
      expect(provider.details?.title, 'Group CEO');
      expect(provider.details?.designationWeight, 120);
      expect(provider.detailsStatus, DataUiStatus.loaded);
      await _settleToasts(tester);
    });

    testWidgets('a refused update toasts why and returns false', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository()
        ..mutationError = desigApiError(
          'Designation weight must be non-negative.',
        );
      final provider = CompanyDesignationDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final future = provider.updateDesignation(3, _form);
      await _showToast(tester);

      expect(await future, isFalse);
      expect(find.textContaining('non-negative'), findsOneWidget);
      expect(provider.details?.title, 'Chief Executive');
      await _settleToasts(tester);
    });

    testWidgets('a refused delete toasts why and returns false', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository()
        ..mutationError = desigApiError(
          'This designation cannot be deleted because employees are assigned to it.',
        );
      final provider = CompanyDesignationDetailsProvider(repository: repo);

      final future = provider.deleteDesignation(3);
      await _showToast(tester);

      expect(await future, isFalse);
      expect(find.textContaining('cannot be deleted'), findsOneWidget);
      expect(repo.deleted, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('delete toasts and returns true', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository();
      final provider = CompanyDesignationDetailsProvider(repository: repo);

      final future = provider.deleteDesignation(3);
      await _showToast(tester);

      expect(await future, isTrue);
      expect(repo.deleted, [3]);
      await _settleToasts(tester);
    });
  });

  group('details: assigned employees', () {
    Future<CompanyDesignationDetailsProvider> loaded(
      WidgetTester tester,
      FakeCompanyDesignationRepository repo, {
      Set<String> denied = const {},
    }) async {
      final context = await _permissionContext(tester, denied: denied);
      final provider = CompanyDesignationDetailsProvider(repository: repo);
      await provider.checkPermissions(context: context);
      await provider.fetchDetails(3);
      return provider;
    }

    test('the search filters on the device and sends nothing', () async {
      final repo = FakeCompanyDesignationRepository();
      final provider = CompanyDesignationDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      provider.setEmployeeSearch('karim');

      expect(provider.employees.map((e) => e.employeeId), ['EMP-002']);
      expect(provider.employeesFiltered, isTrue);
      expect(provider.allEmployees, hasLength(3));
      expect(repo.detailRequests, [3]);

      provider.setEmployeeSearch('');
      expect(provider.employees, hasLength(3));
    });

    test('the search also matches department and location', () async {
      final provider = CompanyDesignationDetailsProvider(
        repository: FakeCompanyDesignationRepository(),
      );
      await provider.fetchDetails(3);

      provider.setEmployeeSearch('finance');
      expect(provider.employees.map((e) => e.employeeId), ['EMP-003']);

      provider.setEmployeeSearch('dhaka hq');
      expect(provider.employees.map((e) => e.employeeId), ['EMP-003']);
    });

    testWidgets('removal selection needs the assign permission', (
      tester,
    ) async {
      final provider = await loaded(
        tester,
        FakeCompanyDesignationRepository(),
        denied: const {'assign'},
      );

      provider.startRemovalSelection('EMP-001');

      expect(provider.isSelectionMode, isFalse);
    });

    testWidgets('a long press selects just that employee', (tester) async {
      final provider = await loaded(tester, FakeCompanyDesignationRepository());

      provider.startRemovalSelection('EMP-002');

      expect(provider.isSelectionMode, isTrue);
      expect(provider.selectedCount, 1);
      expect(provider.selectedEmployees.map((e) => e.employeeId), ['EMP-002']);
      expect(provider.allEmployeesSelected, isFalse);
    });

    testWidgets('the action starts with nobody selected', (tester) async {
      final provider = await loaded(tester, FakeCompanyDesignationRepository());

      provider.startRemovalSelection();

      expect(provider.isSelectionMode, isTrue);
      expect(provider.hasSelection, isFalse);
    });

    testWidgets('select all covers everyone, search or not; again clears', (
      tester,
    ) async {
      final provider = await loaded(tester, FakeCompanyDesignationRepository());
      provider.startRemovalSelection();
      provider.setEmployeeSearch('karim');

      provider.toggleSelectAllEmployees();
      expect(provider.selectedCount, 3);
      expect(provider.allEmployeesSelected, isTrue);

      provider.toggleSelectAllEmployees();
      expect(provider.selectedCount, 0);
    });

    testWidgets('removing ends the mode, reloads and tells how it went', (
      tester,
    ) async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await loaded(tester, repo);
      provider.startRemovalSelection('EMP-001');
      provider.toggleSelection('EMP-003');

      final future = provider.removeEmployees(
        3,
        employees: provider.selectedEmployees,
      );
      await _showToast(tester);
      final result = await future;

      expect(repo.removed.single.designationId, 3);
      expect(repo.removed.single.employeeIds, ['EMP-001', 'EMP-003']);
      expect(result.succeeded, 2);
      expect(
        find.text('Removed 2 employees from the designation'),
        findsOneWidget,
      );
      expect(provider.isSelectionMode, isFalse);
      expect(provider.allEmployees.map((e) => e.employeeId), ['EMP-002']);
      await _settleToasts(tester);
    });

    testWidgets('removing one says employee, not employees', (tester) async {
      final repo = FakeCompanyDesignationRepository();
      final provider = await loaded(tester, repo);
      await _withToasts(tester);

      final future = provider.removeEmployees(
        3,
        employees: [provider.allEmployees.first],
      );
      await _showToast(tester);
      await future;

      expect(
        find.text('Removed 1 employee from the designation'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('a partial removal is a warning and names the shortfall', (
      tester,
    ) async {
      final repo = FakeCompanyDesignationRepository()
        ..skipOnAction.add('EMP-002');
      final provider = await loaded(tester, repo);
      await _withToasts(tester);
      provider.startRemovalSelection();
      provider.selectAll(['EMP-001', 'EMP-002']);

      final future = provider.removeEmployees(
        3,
        employees: provider.selectedEmployees,
      );
      await _showToast(tester);
      final result = await future;

      expect(result.succeeded, 1);
      expect(result.skipped.single.employeeId, 'EMP-002');
      expect(
        find.text('Removed 1 of 2 employees from the designation'),
        findsOneWidget,
      );
      // The mode ended, and the page shows who is left.
      expect(provider.isSelectionMode, isFalse);
      expect(provider.allEmployees.map((e) => e.employeeId), [
        'EMP-002',
        'EMP-003',
      ]);
      await _settleToasts(tester);
    });

    testWidgets('a removal that removed nobody is an error and reloads nothing', (
      tester,
    ) async {
      final repo = FakeCompanyDesignationRepository()
        ..mutationError = desigApiError('Employee not found');
      final provider = await loaded(tester, repo);
      await _withToasts(tester);
      provider.startRemovalSelection('EMP-001');

      final future = provider.removeEmployees(
        3,
        employees: provider.selectedEmployees,
      );
      await _showToast(tester);
      final result = await future;

      expect(result.succeeded, 0);
      expect(find.text('Could not remove the employee'), findsOneWidget);
      expect(provider.allEmployees, hasLength(3));
      // Only the initial load; nothing changed, so there was nothing to refresh.
      expect(repo.detailRequests, [3]);
      await _settleToasts(tester);
    });

    testWidgets(
      'someone another session already removed drops out of the selection',
      (tester) async {
        final repo = FakeCompanyDesignationRepository();
        final provider = await loaded(tester, repo);
        provider.startRemovalSelection('EMP-001');
        provider.toggleSelection('EMP-002');
        repo.detailsById[3] = designationDetails(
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
      final repo = FakeCompanyDesignationRepository()
        ..skipOnAction.add('EMP-011');
      final provider = CompanyDesignationDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final future = provider.assignEmployees(
        3,
        employeeIds: ['EMP-010', 'EMP-011'],
      );
      await _showToast(tester);
      final result = await future;

      expect(repo.assigned.single.designationId, 3);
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

    testWidgets('a refused assignment toasts and returns null', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyDesignationRepository()
        ..mutationError = desigApiError(
          'Designation does not belong to company',
        );
      final provider = CompanyDesignationDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final future = provider.assignEmployees(3, employeeIds: ['EMP-010']);
      await _showToast(tester);

      expect(await future, isNull);
      expect(find.textContaining('does not belong'), findsOneWidget);
      expect(provider.allEmployees, hasLength(3));
      await _settleToasts(tester);
    });

    test(
      'resetState forgets the record, the search and the selection',
      () async {
        final provider = CompanyDesignationDetailsProvider(
          repository: FakeCompanyDesignationRepository(),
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
