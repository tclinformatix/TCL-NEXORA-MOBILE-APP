import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/add_employee_models.dart';
import 'package:nexora/models/employee/employee_bulk_models.dart';
import 'package:nexora/models/employee/employee_common_models.dart';
import 'package:nexora/models/employee/employee_export_models.dart';
import 'package:nexora/models/employee/employee_list_models.dart';
import 'package:nexora/providers/employeeProviders/add_employee_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_bulk_providers.dart';
import 'package:nexora/providers/employeeProviders/employee_export_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_profile_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_provider_mixins.dart';
import 'package:nexora/providers/employeeProviders/employees_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/employee_app.dart';
import '../helpers/employee_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// Waits (in real time) until [done] holds, for the providers that poll on a
/// timer.
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 400 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(done(), isTrue, reason: 'the condition was never reached');
}

const _fast = Duration(milliseconds: 5);

/// A provider of Add Employee with the permission check done, inside an app (the
/// check needs a context to find the permissions provider in).
Future<AddEmployeeProvider> _addProvider(
  WidgetTester tester,
  EmployeeFakes fakes, {
  Set<String> denied = const {},
}) async {
  sizeForEmployees(tester);
  await tester.pumpWidget(
    employeeApp(
      fakes,
      denied: denied,
      home: const SizedBox(key: Key('host')),
    ),
  );
  final context = tester.element(find.byKey(const Key('host')));
  final provider = context.read<AddEmployeeProvider>();
  await provider.checkActionPermissions(context: context, forceRefresh: true);
  return provider;
}

Future<EmployeesProvider> _listProvider(
  WidgetTester tester,
  EmployeeFakes fakes, {
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) async {
  sizeForEmployees(tester);
  await tester.pumpWidget(
    employeeApp(
      fakes,
      denied: denied,
      deniedPairs: deniedPairs,
      home: const SizedBox(key: Key('host')),
    ),
  );
  final context = tester.element(find.byKey(const Key('host')));
  final provider = context.read<EmployeesProvider>();
  await provider.checkActionPermissions(context: context, forceRefresh: true);
  return provider;
}

void main() {
  group('employee list', () {
    test(
      'loads the utils, the first company\'s lookups and Active staff',
      () async {
        final repo = FakeEmployeeRepository();
        final provider = EmployeesProvider(repository: repo);

        await provider.fetchUtils();

        expect(provider.utilsStatus, DataUiStatus.loaded);
        expect(provider.listStatus, DataUiStatus.loaded);
        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedCompany?.name, 'Acme Ltd');
        expect(provider.selectedStatus, 'Active');
        expect(provider.items.map((e) => e.employeeId), ['EMP-001', 'EMP-002']);
        final query = repo.listQueries.single;
        expect(query['company_id'], 7);
        expect(query['status'], 'Active');
        expect(query['page'], 1);
        expect(query['page_size'], 20);
        expect(provider.locations.map((l) => l.id), [1, 2, 3]);
        expect(provider.departments.map((d) => d.id), [1, 2]);
        expect(provider.designations.map((d) => d.id), [1, 2]);
        expect(repo.locationQueries.single['company_id'], 7);
      },
    );

    test('the built-in statuses stand in until the utils answer', () {
      final provider = EmployeesProvider(repository: FakeEmployeeRepository());

      expect(provider.statuses, employeeDefaultStatuses);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('an account with no company has nothing to list', () async {
      final repo = FakeEmployeeRepository()
        ..utils = const EmployeeListUtils(
          companies: [],
          statuses: employeeDefaultStatuses,
        );
      final provider = EmployeesProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, isNull);
      expect(provider.listStatus, DataUiStatus.empty);
      expect(repo.listQueries, isEmpty);
    });

    test('a failed utils call reports the backend\'s message', () async {
      final repo = FakeEmployeeRepository()
        ..utilsError = employeeError('Not allowed');
      final provider = EmployeesProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(repo.listQueries, isEmpty);
    });

    test('a failed list call is a list error that a retry clears', () async {
      final repo = FakeEmployeeRepository()
        ..listError = employeeError('The server is down');
      final provider = EmployeesProvider(repository: repo);

      await provider.fetchUtils();
      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'The server is down');

      repo.listError = null;
      await provider.fetchEmployees(page: 1);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.listError, isNull);
    });

    test('utils are not asked for twice', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);

      await provider.fetchUtils();
      await provider.fetchUtils();

      expect(repo.listQueries, hasLength(1));
      await provider.fetchUtils(force: true);
      expect(repo.listQueries, hasLength(2));
    });

    test('the status filter narrows the list and "all" clears it', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectStatus('Resigned');
      expect(repo.listQueries.last['status'], 'Resigned');
      expect(provider.items.map((e) => e.employeeId), ['EMP-003']);
      expect(provider.hasActiveFilters, isTrue);

      await provider.selectStatus(null);
      expect(repo.listQueries.last['status'], isNull);
      expect(provider.items, hasLength(3));
      expect(provider.hasActiveFilters, isTrue);

      await provider.selectStatus('Active');
      expect(provider.hasActiveFilters, isFalse);
    });

    test('a filter that matches nothing is the empty state', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectStatus('Terminated');

      expect(provider.listStatus, DataUiStatus.empty);
      expect(provider.items, isEmpty);
    });

    test('picking the same filter again does not refetch', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      await provider.selectStatus('Active');
      await provider.selectCompany(7);
      await provider.selectLocation(null);
      await provider.selectDepartment(null);
      await provider.selectDesignation(null);

      expect(repo.listQueries, hasLength(asked));
    });

    test(
      'location, department and designation are sent and restart the pages',
      () async {
        final repo = FakeEmployeeRepository();
        final provider = EmployeesProvider(repository: repo);
        await provider.fetchUtils();

        await provider.selectDesignation(2);
        await provider.selectDepartment(1);
        await provider.selectLocation(3);

        final query = repo.listQueries.last;
        expect(query['location_id'], 3);
        // A new location empties the department that was picked under the old one.
        expect(query['department_id'], isNull);
        expect(query['designation_id'], 2);
        expect(query['page'], 1);
      },
    );

    test('a location narrows the departments on offer', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();
      expect(repo.departmentQueries.last['location_ids'], isEmpty);

      await provider.selectLocation(2);

      expect(repo.departmentQueries.last['location_ids'], [2]);
      expect(provider.selectedDepartmentId, isNull);
    });

    test('a new company starts the lookups over', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectLocation(2);
      await provider.selectDesignation(2);

      await provider.selectCompany(8);

      expect(provider.selectedCompanyId, 8);
      expect(provider.selectedLocationId, isNull);
      expect(provider.selectedDepartmentId, isNull);
      expect(provider.selectedDesignationId, isNull);
      expect(repo.listQueries.last['company_id'], 8);
      expect(repo.locationQueries.last['company_id'], 8);
      expect(repo.designationQueries.last['company_id'], 8);
    });

    test('search is trimmed, sent and starts at page one', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();

      await provider.handleSearch('  john ');

      expect(repo.listQueries.last['search'], 'john');
      expect(repo.listQueries.last['page'], 1);
      expect(provider.items.map((e) => e.employeeId), ['EMP-002']);
      expect(provider.isSearching, isTrue);

      final asked = repo.listQueries.length;
      await provider.handleSearch('john');
      expect(repo.listQueries, hasLength(asked));

      await provider.clearSearch();
      expect(provider.isSearching, isFalse);
      expect(provider.items, hasLength(2));
    });

    test(
      'resetting returns to the first company, Active and no search',
      () async {
        final repo = FakeEmployeeRepository();
        final provider = EmployeesProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectStatus(null);
        await provider.selectDesignation(2);
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedStatus, 'Active');
        expect(provider.selectedDesignationId, isNull);
        expect(provider.searchQuery, isEmpty);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['company_id'], 7);
        expect(repo.listQueries.last['status'], 'Active');
      },
    );

    test('pages are walked with the pagination helpers', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();
      await provider.changePageSize(1);

      expect(provider.totalPages, 2);
      expect(provider.currentPage, 1);
      expect(provider.canGoPrevious, isFalse);
      expect(provider.canGoNext, isTrue);
      expect(provider.items.map((e) => e.employeeId), ['EMP-001']);

      await provider.goToNextPage();
      expect(provider.currentPage, 2);
      expect(provider.items.map((e) => e.employeeId), ['EMP-002']);
      expect(provider.canGoNext, isFalse);

      await provider.goToFirstPage();
      expect(provider.currentPage, 1);

      await provider.goToLastPage();
      expect(provider.currentPage, 2);

      await provider.jumpToPage(9);
      expect(provider.currentPage, 2);
      await provider.jumpToPage(1);
      expect(provider.currentPage, 1);

      await provider.goToPreviousPage();
      expect(provider.currentPage, 1);
      expect(repo.listQueries.last['page_size'], 1);
    });

    test('lookups search on the server and load more', () async {
      final repo = FakeEmployeeRepository()..lookupPageSize = 2;
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();

      expect(provider.locations.map((l) => l.id), [1, 2]);
      expect(provider.locationsHasMore, isTrue);

      await provider.loadMoreLocations();
      expect(provider.locations.map((l) => l.id), [1, 2, 3]);
      expect(provider.locationsHasMore, isFalse);

      await provider.searchLocations('fac');
      expect(repo.locationQueries.last['search'], 'fac');
      expect(provider.locations.map((l) => l.name), ['Factory']);

      await provider.searchDepartments('hr');
      expect(provider.departments.map((d) => d.name), ['HR']);
      await provider.searchDesignations('man');
      expect(provider.designations.map((d) => d.title), ['Manager']);
    });

    testWidgets('permissions: the employee actions and the sidebar\'s own', (
      tester,
    ) async {
      final provider = await _listProvider(tester, EmployeeFakes());

      expect(provider.hasViewPermission, isTrue);
      expect(provider.hasCreatePermission, isTrue);
      expect(provider.hasDeletePermission, isTrue);
      expect(provider.hasAuditViewPermission, isTrue);
      expect(provider.hasAuditViewModelPermission, isTrue);
      expect(provider.hasPdfExportPermission, isTrue);
      expect(provider.hasExcelExportPermission, isTrue);
      expect(provider.hasBulkUploadPermission, isTrue);
      expect(provider.hasAnalysisPermission, isTrue);
      expect(provider.hasAttendanceReportsPermission, isTrue);
      expect(provider.permissionStatus, DataUiStatus.loaded);
    });

    testWidgets('permissions: each feature is told apart', (tester) async {
      final provider = await _listProvider(
        tester,
        EmployeeFakes(),
        deniedPairs: const {'employee|delete', 'employee-list|analysis'},
        denied: const {'excel_export'},
      );

      expect(provider.hasDeletePermission, isFalse);
      expect(provider.hasAnalysisPermission, isFalse);
      expect(provider.hasExcelExportPermission, isFalse);
      // PDF alone is enough to export.
      expect(provider.hasExportPermission, isTrue);
      expect(provider.hasViewPermission, isTrue);
      expect(provider.hasAttendanceReportsPermission, isTrue);
    });

    testWidgets('permissions: no export at all', (tester) async {
      final provider = await _listProvider(
        tester,
        EmployeeFakes(),
        denied: const {'export', 'excel_export'},
      );

      expect(provider.hasExportPermission, isFalse);
    });

    testWidgets('deleting reloads the list and says so', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.deleteEmployee(provider.items.first);

      expect(ok, isTrue);
      expect(repo.deleted, ['EMP-001']);
      expect(provider.items.map((e) => e.employeeId), ['EMP-002']);
      expect(provider.deleteStatus, DataUiStatus.loaded);
      await _showToasts(tester);
      expect(find.text('Employee deleted successfully'), findsOneWidget);
      await _settle(tester);
    });

    testWidgets('deleting the last row of a later page steps back', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();
      await provider.changePageSize(1);
      await provider.goToNextPage();
      expect(provider.currentPage, 2);

      await provider.deleteEmployee(provider.items.single);

      expect(provider.currentPage, 1);
      expect(provider.items.map((e) => e.employeeId), ['EMP-001']);
      await _settle(tester);
    });

    testWidgets('a refused delete leaves the list as it was', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeRepository()
        ..deleteError = employeeError('Employee has payroll records');
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.deleteEmployee(provider.items.first);

      expect(ok, isFalse);
      expect(provider.deleteStatus, DataUiStatus.error);
      expect(provider.items, hasLength(2));
      await _showToasts(tester);
      expect(find.text('Employee has payroll records'), findsOneWidget);
      await _settle(tester);
    });

    test('an employee\'s history is fetched by id', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);

      await provider.fetchHistoryById('EMP-001');

      expect(repo.historyRequests, ['EMP-001']);
      expect(provider.historyStatus, DataUiStatus.empty);
      expect(provider.historyById?.moduleData?.recordId, 'EMP-001');
    });

    test('resetting forgets everything', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectStatus(null);
      await provider.handleSearch('x');

      provider.resetDataAndState();

      expect(provider.utilsStatus, DataUiStatus.initial);
      expect(provider.listStatus, DataUiStatus.initial);
      expect(provider.items, isEmpty);
      expect(provider.selectedCompanyId, isNull);
      expect(provider.selectedStatus, 'Active');
      expect(provider.searchQuery, isEmpty);
      expect(provider.currentPage, isNull);
      expect(provider.permissionStatus, DataUiStatus.initial);
      expect(provider.locations, isEmpty);
    });
  });

  group('employee profile', () {
    test('loads one employee\'s detail', () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeeProfileProvider(repository: repo);

      await provider.load('EMP-001');

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.detail?.employeeId, 'EMP-001');
      expect(repo.detailRequests, ['EMP-001']);
    });

    test('a failure keeps the backend\'s message', () async {
      final repo = FakeEmployeeRepository()
        ..detailError = employeeError('Employee not found', statusCode: 404);
      final provider = EmployeeProfileProvider(repository: repo);

      await provider.load('EMP-404');

      expect(provider.status, DataUiStatus.error);
      expect(provider.error, 'Employee not found');
      expect(provider.detail, isNull);
    });

    test('a retry after a failure loads it', () async {
      final repo = FakeEmployeeRepository()
        ..detailError = employeeError('Server error', statusCode: 500);
      final provider = EmployeeProfileProvider(repository: repo);
      await provider.load('EMP-001');

      repo.detailError = null;
      await provider.load('EMP-001');

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.error, isNull);
    });
  });

  group('employee export', () {
    EmployeeExportProvider make(
      FakeEmployeeRepository repo, {
      List<String> statuses = const [],
    }) => EmployeeExportProvider(
      repository: repo,
      companyId: 7,
      initialStatuses: statuses,
    );

    test('loads the options and the first scope pages', () async {
      final repo = FakeEmployeeRepository();
      final provider = make(repo);

      await provider.load();

      expect(provider.optionsStatus, DataUiStatus.loaded);
      expect(repo.exportOptionRequests, [7]);
      expect(provider.reportTypes.keys, [
        'employee_summary',
        'employee_custom',
      ]);
      expect(provider.reportType, 'employee_summary');
      expect(provider.locationOptions, hasLength(3));
      expect(provider.departmentOptions, hasLength(2));
      expect(provider.customColumns.maxColumns, 2);
    });

    test('a report type the server does not offer is replaced', () async {
      final repo = FakeEmployeeRepository()
        ..exportOptions = const EmployeeExportOptions(
          reportTypes: {'employee_roster': 'Roster'},
        );
      final provider = make(repo);

      await provider.load();

      expect(provider.reportType, 'employee_roster');
    });

    test('options that fail to load say why', () async {
      final repo = _FailingExportRepository();
      final provider = make(repo);

      await provider.load();

      expect(provider.optionsStatus, DataUiStatus.error);
      expect(provider.optionsError, 'Export is unavailable');
      expect(provider.canExport, isFalse);
    });

    test('the filters the list was on start the scope', () async {
      final provider = make(FakeEmployeeRepository(), statuses: ['Active']);
      await provider.load();

      expect(provider.statuses, ['Active']);
      expect(provider.buildRequest(EmployeeExportFormat.pdf).statuses, [
        'Active',
      ]);
    });

    test('columns are kept in the order picked, up to the limit', () async {
      final provider = make(FakeEmployeeRepository());
      await provider.load();

      expect(provider.toggleColumn('b'), isTrue);
      expect(provider.toggleColumn('a'), isTrue);
      expect(provider.columns, ['b', 'a']);
      expect(provider.limitReached, isTrue);

      // The limit is two: a third is refused.
      expect(provider.toggleColumn('c'), isFalse);
      expect(provider.columns, ['b', 'a']);

      // Picking one again removes it, and room opens up.
      expect(provider.toggleColumn('b'), isTrue);
      expect(provider.columns, ['a']);
      expect(provider.toggleColumn('c'), isTrue);

      provider.clearColumns();
      expect(provider.columns, isEmpty);
    });

    test('the custom report cannot be exported without columns', () async {
      final provider = make(FakeEmployeeRepository());
      await provider.load();
      expect(provider.canExport, isTrue);

      provider.setReportType(employeeCustomReportType);
      expect(provider.isCustom, isTrue);
      expect(provider.canExport, isFalse);
      expect(
        provider.exportBlocker,
        'Please select at least one column for the custom report',
      );

      provider.toggleColumn('employee_bank_information.bank_name');
      expect(provider.canExport, isTrue);
      expect(provider.exportBlocker, isNull);
    });

    test('the request carries the scope', () async {
      final repo = FakeEmployeeRepository();
      final provider = make(repo);
      await provider.load();
      provider
        ..setReportType(employeeCustomReportType)
        ..toggleColumn('employee_bank_information.bank_name')
        ..setLocations([defaultLocations[0], defaultLocations[2]])
        ..setDepartments([defaultDepartments[1]])
        ..toggleStatus('Active')
        ..toggleStatus('Resigned')
        ..toggleStatus('Active')
        ..setHiringStart(DateTime(2025, 1, 1))
        ..setHiringEnd(DateTime(2025, 6, 30));

      final request = provider.buildRequest(EmployeeExportFormat.excel);

      expect(request.companyId, 7);
      expect(request.reportType, 'employee_custom');
      expect(request.columns, ['employee_bank_information.bank_name']);
      expect(request.locationIds, [1, 3]);
      expect(request.departmentIds, [2]);
      expect(request.statuses, ['Resigned']);
      expect(request.hiringStartDate, DateTime(2025, 1, 1));
      expect(request.hiringEndDate, DateTime(2025, 6, 30));

      provider.clearStatuses();
      expect(provider.statuses, isEmpty);
    });

    testWidgets('exporting saves the report and says so', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeRepository();
      final provider = make(repo);
      await provider.load();

      final saved = await provider.export(EmployeeExportFormat.pdf);

      expect(saved, isTrue);
      expect(repo.exports.single.format, EmployeeExportFormat.pdf);
      expect(provider.exportStatus, DataUiStatus.loaded);
      expect(provider.exportingFormat, isNull);
      await _showToasts(tester);
      expect(find.text('Report exported successfully as PDF'), findsOneWidget);
      await _settle(tester);
    });

    testWidgets('a blocked export asks nothing of the server', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeRepository();
      final provider = make(repo);
      await provider.load();
      provider.setReportType(employeeCustomReportType);

      final saved = await provider.export(EmployeeExportFormat.excel);

      expect(saved, isFalse);
      expect(repo.exports, isEmpty);
      await _showToasts(tester);
      expect(
        find.text('Please select at least one column for the custom report'),
        findsOneWidget,
      );
      await _settle(tester);
    });

    testWidgets('a hiring range that runs backwards is refused', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeRepository();
      final provider = make(repo);
      await provider.load();
      provider
        ..setHiringStart(DateTime(2025, 6, 1))
        ..setHiringEnd(DateTime(2025, 1, 1));

      final saved = await provider.export(EmployeeExportFormat.pdf);

      expect(saved, isFalse);
      expect(repo.exports, isEmpty);
      await _showToasts(tester);
      expect(
        find.text('The hiring end date cannot be before the start date'),
        findsOneWidget,
      );
      await _settle(tester);
    });

    testWidgets('a refused export shows the backend\'s words', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeRepository()
        ..exportError = employeeError('No employees match these filters');
      final provider = make(repo);
      await provider.load();

      final saved = await provider.export(EmployeeExportFormat.pdf);

      expect(saved, isFalse);
      expect(provider.exportStatus, DataUiStatus.error);
      await _showToasts(tester);
      expect(find.text('No employees match these filters'), findsOneWidget);
      await _settle(tester);
    });
  });

  group('bulk upload', () {
    EmployeeBulkUploadProvider make(
      FakeEmployeeBulkRepository repo, {
      void Function(EmployeeBulkJob)? onCompleted,
    }) => EmployeeBulkUploadProvider(
      repository: repo,
      companyId: 7,
      onCompleted: onCompleted,
      fastInterval: _fast,
      slowInterval: _fast,
    );

    test('loads the upload options for the company', () async {
      final repo = FakeEmployeeBulkRepository();
      final provider = make(repo);

      await provider.loadOptions();

      expect(provider.optionsStatus, DataUiStatus.loaded);
      expect(repo.optionRequests, [7]);
      expect(provider.spec?.key, 'employee_create');
      expect(provider.spec?.instructions, hasLength(2));
      expect(provider.stage, EmployeeBulkStage.choose);
    });

    test('options that fail say why', () async {
      final repo = FakeEmployeeBulkRepository()
        ..optionsError = employeeError('Not allowed', statusCode: 403);
      final provider = make(repo);

      await provider.loadOptions();

      expect(provider.optionsStatus, DataUiStatus.error);
      expect(provider.optionsError, 'Not allowed');
    });

    test('the file and the strict choice are held', () {
      final provider = make(FakeEmployeeBulkRepository());
      final file = TestEmployeeFile('staff.xlsx');

      provider
        ..setFile(file)
        ..setStrict(true);

      expect(provider.file, same(file));
      expect(provider.strict, isTrue);

      provider.setFile(null);
      expect(provider.file, isNull);
    });

    testWidgets('the template is downloaded', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeBulkRepository();
      final provider = make(repo);

      expect(await provider.downloadTemplate(), isTrue);

      expect(repo.templateDownloads, 1);
      expect(provider.isDownloadingTemplate, isFalse);
      await _showToasts(tester);
      expect(
        find.text('Template saved to your Downloads folder'),
        findsOneWidget,
      );
      await _settle(tester);
    });

    testWidgets('uploading with no file asks for one', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeBulkRepository();
      final provider = make(repo);

      expect(await provider.upload(), isFalse);

      expect(repo.uploads, isEmpty);
      await _showToasts(tester);
      expect(
        find.text('Please choose the filled-in template first'),
        findsOneWidget,
      );
      await _settle(tester);
    });

    test('an upload is polled until it waits for review', () async {
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'QUEUED')
        ..statuses = [
          bulkJob(status: 'PARSING', progress: 20),
          bulkJob(status: 'VALIDATING', progress: 60),
          bulkJob(
            status: 'VALIDATED',
            progress: 100,
            total: 5,
            valid: 4,
            invalid: 1,
          ),
        ];
      final provider = make(repo)..setFile(TestEmployeeFile('staff.xlsx'));
      await provider.loadOptions();

      expect(await provider.upload(), isTrue);
      expect(provider.stage, EmployeeBulkStage.working);
      expect(provider.isPolling, isTrue);
      expect(repo.uploads.single.fileName, 'staff.xlsx');
      expect(repo.uploads.single.specKey, 'employee_create');
      expect(repo.uploads.single.strict, isFalse);

      await _until(() => provider.stage == EmployeeBulkStage.review);

      expect(provider.job?.validRows, 4);
      expect(provider.job?.invalidRows, 1);
      expect(provider.isPolling, isFalse);
      // Polling stops by itself once the job waits on the user.
      final calls = repo.statusCalls;
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(repo.statusCalls, calls);
      expect(calls, 3);
    });

    test('strict mode is sent with the upload', () async {
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'VALIDATED');
      final provider = make(repo)
        ..setFile(TestEmployeeFile('staff.xlsx'))
        ..setStrict(true);

      await provider.upload();

      expect(repo.uploads.single.strict, isTrue);
      expect(provider.stage, EmployeeBulkStage.review);
      expect(provider.isPolling, isFalse);
    });

    testWidgets('a refused upload is toasted and can be retried', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeBulkRepository()
        ..uploadError = employeeError('The file is not a workbook');
      final provider = make(repo)..setFile(TestEmployeeFile('staff.xlsx'));

      expect(await provider.upload(), isFalse);

      expect(provider.stage, EmployeeBulkStage.choose);
      expect(provider.isBusy, isFalse);
      expect(provider.error, 'The file is not a workbook');
      expect(provider.file, isNotNull);
      await _showToasts(tester);
      expect(find.text('The file is not a workbook'), findsOneWidget);
      await _settle(tester);
    });

    test('importing the valid rows skips the invalid ones', () async {
      final completed = <EmployeeBulkJob>[];
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(
          status: 'VALIDATED',
          total: 5,
          valid: 4,
          invalid: 1,
        )
        ..commitResult = bulkJob(status: 'COMMITTING', total: 5, valid: 4)
        ..statuses = [
          bulkJob(status: 'COMMITTING', progress: 50),
          bulkJob(status: 'PARTIAL', committed: 3, failed: 1, invalid: 1),
        ];
      final provider = make(repo, onCompleted: completed.add)
        ..setFile(TestEmployeeFile('staff.xlsx'));
      await provider.upload();

      expect(await provider.commit(), isTrue);
      expect(repo.commits.single.skipInvalid, isTrue);
      expect(provider.stage, EmployeeBulkStage.working);

      await _until(() => provider.stage == EmployeeBulkStage.done);

      expect(provider.job?.committedRows, 3);
      expect(provider.job?.failedRows, 1);
      expect(completed, hasLength(1));
      expect(completed.single.status, 'PARTIAL');
      expect(provider.isPolling, isFalse);
    });

    test('strict mode imports all of it or nothing', () async {
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'VALIDATED', total: 5, valid: 5)
        ..statuses = [bulkJob(status: 'COMPLETED', committed: 5)];
      final completed = <EmployeeBulkJob>[];
      final provider = make(repo, onCompleted: completed.add)
        ..setFile(TestEmployeeFile('staff.xlsx'))
        ..setStrict(true);
      await provider.upload();

      await provider.commit();

      expect(repo.commits.single.skipInvalid, isFalse);
      await _until(() => provider.stage == EmployeeBulkStage.done);
      expect(completed.single.status, 'COMPLETED');
    });

    test('completion is reported once however long the job lingers', () async {
      final completed = <EmployeeBulkJob>[];
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'VALIDATED', valid: 2)
        ..commitResult = bulkJob(status: 'COMPLETED', committed: 2);
      final provider = make(repo, onCompleted: completed.add)
        ..setFile(TestEmployeeFile('staff.xlsx'));
      await provider.upload();

      await provider.commit();
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(provider.stage, EmployeeBulkStage.done);
      expect(completed, hasLength(1));
    });

    testWidgets('a refused import leaves the review in place', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'VALIDATED', valid: 2, invalid: 1)
        ..commitError = employeeError('Fix every row first');
      final provider = make(repo)
        ..setFile(TestEmployeeFile('staff.xlsx'))
        ..setStrict(true);
      await provider.upload();

      expect(await provider.commit(), isFalse);

      expect(provider.stage, EmployeeBulkStage.review);
      expect(provider.isBusy, isFalse);
      await _showToasts(tester);
      expect(find.text('Fix every row first'), findsOneWidget);
      await _settle(tester);
    });

    test('discarding cancels the job', () async {
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'VALIDATED', valid: 2);
      final provider = make(repo)..setFile(TestEmployeeFile('staff.xlsx'));
      await provider.upload();

      expect(await provider.cancel(), isTrue);

      expect(repo.cancelled, ['job-1']);
      expect(provider.stage, EmployeeBulkStage.failed);
      expect(provider.job?.status, 'CANCELLED');
      expect(provider.isPolling, isFalse);
    });

    test('a failed job is shown as failed', () async {
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'QUEUED')
        ..statuses = [
          bulkJob(status: 'FAILED', message: 'The workbook is empty'),
        ];
      final provider = make(repo)..setFile(TestEmployeeFile('staff.xlsx'));

      await provider.upload();
      await _until(() => provider.stage == EmployeeBulkStage.failed);

      expect(provider.job?.statusMessage, 'The workbook is empty');
      expect(provider.isPolling, isFalse);
    });

    testWidgets('losing contact while polling is reported', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'QUEUED')
        ..statusError = employeeError('Lost contact with the server');
      final provider = make(repo)..setFile(TestEmployeeFile('staff.xlsx'));

      await provider.upload();
      // The poll is a timer in the test's fake clock.
      await tester.pump(const Duration(milliseconds: 50));

      expect(provider.error, 'Lost contact with the server');
      expect(provider.isPolling, isFalse);
      await _settle(tester);
    });

    test('starting over forgets the job and the file', () async {
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'VALIDATED', valid: 2);
      final provider = make(repo)
        ..setFile(TestEmployeeFile('staff.xlsx'))
        ..setStrict(true);
      await provider.upload();

      provider.startOver();

      expect(provider.job, isNull);
      expect(provider.file, isNull);
      expect(provider.strict, isFalse);
      expect(provider.stage, EmployeeBulkStage.choose);
    });

    testWidgets('the error report is downloaded', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeBulkRepository()
        ..uploadResult = bulkJob(status: 'VALIDATED', invalid: 1);
      final provider = make(repo)..setFile(TestEmployeeFile('staff.xlsx'));
      await provider.upload();

      expect(await provider.downloadErrorReport(), isTrue);

      expect(repo.errorReports, ['job-1']);
      await _showToasts(tester);
      expect(
        find.text('Error report saved to your Downloads folder'),
        findsOneWidget,
      );
      await _settle(tester);
    });
  });

  group('bulk rows', () {
    test('loads the rows that need attention', () async {
      final repo = FakeEmployeeBulkRepository()
        ..rows = [bulkRow(rowNumber: 2), bulkRow(id: 2, rowNumber: 5)];
      final provider = EmployeeBulkRowsProvider(
        repository: repo,
        jobId: 'job-1',
      );

      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.rows.map((r) => r.rowNumber), [2, 5]);
      expect(provider.totalCount, 2);
      expect(provider.hasMore, isFalse);
      expect(repo.rowRequests, ['job-1:invalid:1']);
    });

    test('no rows is the empty state', () async {
      final provider = EmployeeBulkRowsProvider(
        repository: FakeEmployeeBulkRepository(),
        jobId: 'job-1',
      );

      await provider.load();

      expect(provider.status, DataUiStatus.empty);
    });

    test('more rows are loaded on request', () async {
      final repo = FakeEmployeeBulkRepository()
        ..rows = [
          for (var i = 1; i <= 30; i++) bulkRow(id: i, rowNumber: i + 1),
        ];
      final provider = EmployeeBulkRowsProvider(
        repository: repo,
        jobId: 'job-1',
      );

      await provider.load();
      expect(provider.rows, hasLength(25));
      expect(provider.hasMore, isTrue);

      await provider.loadMore();

      expect(provider.rows, hasLength(30));
      expect(provider.hasMore, isFalse);
      expect(repo.rowRequests.last, 'job-1:invalid:2');
    });
  });

  group('bulk upload history', () {
    EmployeeBulkHistoryProvider make(
      FakeEmployeeBulkRepository repo, {
      void Function(EmployeeBulkJob)? onCompleted,
    }) => EmployeeBulkHistoryProvider(
      repository: repo,
      companyId: 7,
      onCompleted: onCompleted,
      pollInterval: _fast,
    );

    test('loads the first page of past uploads', () async {
      final repo = FakeEmployeeBulkRepository()
        ..history = [
          bulkJob(id: 'b', status: 'COMPLETED', committed: 3),
          bulkJob(id: 'a', status: 'FAILED'),
        ];
      final provider = make(repo);

      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.jobs.map((j) => j.id), ['b', 'a']);
      expect(repo.historyRequests.single, {'company_id': 7, 'page': 1});
      expect(provider.totalPages, 1);
      provider.dispose();
    });

    test('no uploads is the empty state', () async {
      final provider = make(FakeEmployeeBulkRepository());

      await provider.load();

      expect(provider.status, DataUiStatus.empty);
      provider.dispose();
    });

    test('pages are walked', () async {
      final repo = FakeEmployeeBulkRepository()
        ..history = [
          for (var i = 0; i < 12; i++)
            bulkJob(id: 'job-$i', status: 'COMPLETED'),
        ];
      final provider = make(repo);
      await provider.load();

      expect(provider.jobs, hasLength(10));
      expect(provider.totalPages, 2);
      expect(provider.canGoNext, isTrue);
      expect(provider.canGoPrevious, isFalse);

      await provider.goToNextPage();
      expect(provider.page, 2);
      expect(provider.jobs, hasLength(2));
      expect(provider.canGoNext, isFalse);

      await provider.goToPreviousPage();
      expect(provider.page, 1);
      provider.dispose();
    });

    test('a failed load says why', () async {
      final provider = make(_FailingHistoryRepository());

      await provider.load();

      expect(provider.status, DataUiStatus.error);
      expect(provider.error, 'History is unavailable');
      provider.dispose();
    });

    test('a running job is watched until it finishes', () async {
      final completed = <EmployeeBulkJob>[];
      final repo = FakeEmployeeBulkRepository()
        ..history = [bulkJob(id: 'a', status: 'COMMITTING', progress: 40)];
      final provider = make(repo, onCompleted: completed.add);
      await provider.load();
      expect(provider.jobs.single.isWorking, isTrue);

      repo.history = [bulkJob(id: 'a', status: 'COMPLETED', committed: 5)];
      await _until(() => completed.isNotEmpty);

      expect(completed.single.id, 'a');
      expect(provider.jobs.single.status, 'COMPLETED');
      // Once nothing is running the watching stops.
      final asked = repo.historyRequests.length;
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(repo.historyRequests, hasLength(asked));
      provider.dispose();
    });

    test('a job that was already finished is not reported', () async {
      final completed = <EmployeeBulkJob>[];
      final repo = FakeEmployeeBulkRepository()
        ..history = [bulkJob(id: 'a', status: 'COMPLETED')];
      final provider = make(repo, onCompleted: completed.add);

      await provider.load();
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(completed, isEmpty);
      provider.dispose();
    });

    testWidgets('a checked job can be imported from here', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeBulkRepository()
        ..history = [
          bulkJob(id: 'a', status: 'VALIDATED', valid: 4, invalid: 1),
        ];
      final provider = make(repo);
      await provider.load();

      final started = await provider.commitJob(provider.jobs.single);

      expect(started, isTrue);
      expect(repo.commits.single.jobId, 'a');
      expect(repo.commits.single.skipInvalid, isTrue);
      expect(provider.committingId, isNull);
      // The page is read again so the job shows its new state.
      expect(repo.historyRequests, hasLength(2));
      await _showToasts(tester);
      expect(find.text('Importing 4 rows'), findsOneWidget);
      provider.dispose();
      await _settle(tester);
    });

    testWidgets('a refused import is toasted', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeBulkRepository()
        ..history = [bulkJob(id: 'a', status: 'VALIDATED', valid: 1)]
        ..commitError = employeeError('This job was already imported');
      final provider = make(repo);
      await provider.load();

      final started = await provider.commitJob(provider.jobs.single);

      expect(started, isFalse);
      await _showToasts(tester);
      expect(find.text('This job was already imported'), findsOneWidget);
      provider.dispose();
      await _settle(tester);
    });

    testWidgets('an old job\'s error report is downloadable', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeBulkRepository()
        ..history = [bulkJob(id: 'a', status: 'PARTIAL', failed: 2)];
      final provider = make(repo);
      await provider.load();

      expect(await provider.downloadErrorReport(provider.jobs.single), isTrue);

      expect(repo.errorReports, ['a']);
      provider.dispose();
      await _settle(tester);
    });
  });

  group('add employee: loading', () {
    test(
      'loads the companies, choices, lookups and picks the first company',
      () async {
        final fakes = EmployeeFakes();
        final provider = AddEmployeeProvider(
          formRepository: fakes.form,
          employeeRepository: fakes.employees,
        );

        await provider.load();

        expect(provider.loadStatus, DataUiStatus.loaded);
        expect(provider.companies.map((c) => c.id), [7, 8]);
        expect(provider.draft.companyId, 7);
        expect(provider.locations.map((l) => l.id), [1, 2, 3]);
        expect(provider.departments.map((d) => d.id), [1, 2]);
        expect(provider.designations.map((d) => d.id), [1, 2]);
        expect(provider.salaryStructures.map((s) => s.id), [11, 12]);
        expect(provider.workShifts.map((s) => s.id), [21, 22]);
        expect(provider.choices.genders, isNotEmpty);
        expect(provider.workShiftsFailed, isFalse);
      },
    );

    test('a failed utils call is a load error that a retry clears', () async {
      final fakes = EmployeeFakes();
      fakes.employees.utilsError = employeeError('Not allowed');
      final provider = AddEmployeeProvider(
        formRepository: fakes.form,
        employeeRepository: fakes.employees,
      );

      await provider.load();
      expect(provider.loadStatus, DataUiStatus.error);
      expect(provider.loadError, 'Not allowed');

      fakes.employees.utilsError = null;
      await provider.load(force: true);
      expect(provider.loadStatus, DataUiStatus.loaded);
    });

    test('work shifts that fail to load leave the form usable', () async {
      final fakes = EmployeeFakes();
      fakes.form.shiftsError = employeeError('Nope');
      final provider = AddEmployeeProvider(
        formRepository: fakes.form,
        employeeRepository: fakes.employees,
      );

      await provider.load();

      expect(provider.loadStatus, DataUiStatus.loaded);
      expect(provider.workShiftsFailed, isTrue);
      expect(provider.workShifts, isEmpty);
    });

    test(
      'a default the server\'s lists lack is replaced by their first',
      () async {
        final fakes = EmployeeFakes();
        fakes.form.choices = AddEmployeeChoices.defaults.copyWith(
          genders: {'M': 'Male', 'F': 'Female'},
          religions: {'Hindu': 'Hindu'},
          qualifications: {'BSc': 'BSc'},
        );
        final provider = AddEmployeeProvider(
          formRepository: fakes.form,
          employeeRepository: fakes.employees,
        );

        await provider.load();

        expect(provider.draft.gender, 'M');
        expect(provider.draft.degree, 'BSc');
        // An optional choice the server lacks is dropped rather than replaced.
        expect(provider.draft.religion, isNull);
        expect(provider.draft.nationality, 'Bangladeshi');
      },
    );

    test('the permissions are not granted until checked', () {
      final fakes = EmployeeFakes();
      final provider = AddEmployeeProvider(
        formRepository: fakes.form,
        employeeRepository: fakes.employees,
      );

      expect(provider.hasViewPermission, isFalse);
      expect(provider.hasCreatePermission, isFalse);
      expect(provider.canCreate, isFalse);
      expect(provider.permissionStatus, DataUiStatus.initial);
    });

    testWidgets('permissions: view and create on add-employee', (tester) async {
      final provider = await _addProvider(tester, EmployeeFakes());

      expect(provider.hasViewPermission, isTrue);
      expect(provider.hasCreatePermission, isTrue);
      expect(provider.permissionStatus, DataUiStatus.loaded);
    });

    testWidgets('permissions: create can be withheld', (tester) async {
      final provider = await _addProvider(
        tester,
        EmployeeFakes(),
        denied: const {'create'},
      );

      expect(provider.hasViewPermission, isTrue);
      expect(provider.hasCreatePermission, isFalse);
    });
  });

  group('add employee: editing', () {
    Future<(AddEmployeeProvider, EmployeeFakes)> loaded({
      EmployeeFakes? fakes,
    }) async {
      final f = fakes ?? EmployeeFakes();
      final provider = AddEmployeeProvider(
        formRepository: f.form,
        employeeRepository: f.employees,
      );
      await provider.load();
      return (provider, f);
    }

    test('a location and the company ask for the next employee id', () async {
      final (provider, fakes) = await loaded();

      await provider.setAppointmentLocation(1);

      expect(fakes.form.idQueries.single, {
        'company_id': 7,
        'location_id': 1,
        'department_id': null,
      });
      expect(provider.draft.employeeId, 'TCL-0001');
      expect(provider.idStatus, DataUiStatus.loaded);
    });

    test('the department is part of the id request once picked', () async {
      final (provider, fakes) = await loaded();
      await provider.setAppointmentLocation(1);

      fakes.form.nextId = 'TCL-0002';
      await provider.setDepartment(2);

      expect(fakes.form.idQueries.last['department_id'], 2);
      expect(provider.draft.employeeId, 'TCL-0002');
    });

    test(
      'the working location stands in when no appointment location is set',
      () async {
        final (provider, fakes) = await loaded();

        await provider.setWorkingLocation(2);

        expect(fakes.form.idQueries.single['location_id'], 2);
        expect(provider.canGenerateId, isTrue);
      },
    );

    test('without a location there is no id to ask for', () async {
      final (provider, fakes) = await loaded();

      await provider.setDepartment(1);

      expect(fakes.form.idQueries, isEmpty);
      expect(provider.canGenerateId, isFalse);
      expect(provider.draft.employeeId, isEmpty);
    });

    test(
      'an id that cannot be generated says why and leaves it empty',
      () async {
        final (provider, fakes) = await loaded();
        fakes.form.idError = employeeError('No ID settings for this company');

        await provider.setAppointmentLocation(1);

        expect(provider.idStatus, DataUiStatus.error);
        expect(provider.idError, 'No ID settings for this company');
        expect(provider.draft.employeeId, isEmpty);
      },
    );

    testWidgets('asking again for an id with nothing chosen warns', (
      tester,
    ) async {
      await _withToasts(tester);
      final (provider, fakes) = await loaded();

      await provider.regenerateEmployeeId();

      expect(fakes.form.idQueries, isEmpty);
      await _showToasts(tester);
      expect(
        find.text('Please select a company and a location first'),
        findsOneWidget,
      );
      await _settle(tester);
    });

    test('a new company empties what belonged to the old one', () async {
      final (provider, fakes) = await loaded();
      await provider.setAppointmentLocation(1);
      provider.edit((d) {
        d.workingLocationId = 2;
        d.departmentId = 1;
        d.designationId = 1;
        d.salaryStructureId = 11;
        d.workShiftId = 21;
      });

      await provider.setCompany(8);

      final d = provider.draft;
      expect(d.companyId, 8);
      expect(d.appointmentLocationId, isNull);
      expect(d.workingLocationId, isNull);
      expect(d.departmentId, isNull);
      expect(d.designationId, isNull);
      expect(d.salaryStructureId, isNull);
      expect(d.workShiftId, isNull);
      expect(d.employeeId, isEmpty);
      expect(fakes.employees.locationQueries.last['company_id'], 8);
      expect(fakes.form.structureQueries.last['company_id'], 8);
    });

    test('choosing the same company changes nothing', () async {
      final (provider, fakes) = await loaded();
      final asked = fakes.employees.locationQueries.length;

      await provider.setCompany(7);

      expect(fakes.employees.locationQueries, hasLength(asked));
    });

    test(
      'a picked option keeps its label after a search replaces the list',
      () async {
        final (provider, _) = await loaded();
        await provider.setWorkingLocation(3);
        expect(provider.locations.map((l) => l.id), contains(3));

        await provider.searchLocations('head');

        expect(provider.locations.map((l) => l.id), [3, 1]);
      },
    );

    test('a shift that no longer fits the placement is dropped', () async {
      final fakes = EmployeeFakes();
      fakes.form.shifts = const [
        EmployeeWorkShiftOption(id: 31, name: 'Anywhere'),
        EmployeeWorkShiftOption(id: 32, name: 'Factory', locationIds: [2]),
      ];
      final (provider, _) = await loaded(fakes: fakes);
      await provider.setWorkingLocation(2);
      provider.edit((d) => d.workShiftId = 32);
      expect(provider.workShifts.map((s) => s.id), [31, 32]);

      await provider.setWorkingLocation(3);

      expect(provider.workShifts.map((s) => s.id), [31]);
      expect(provider.draft.workShiftId, isNull);
    });

    test('a new status drops the old exit date', () async {
      final (provider, _) = await loaded();
      provider.setStatus('Resigned');
      provider.edit((d) => d.exitDate = DateTime(2026, 6, 1));

      provider.setStatus('Terminated');

      expect(provider.draft.status, 'Terminated');
      expect(provider.draft.exitDate, isNull);
    });

    test(
      'the joining date fills an empty effective from, and only that',
      () async {
        final (provider, _) = await loaded();

        provider.setJoiningDate(DateTime(2026, 2, 1));
        expect(provider.draft.effectiveFrom, DateTime(2026, 2, 1));

        provider.setJoiningDate(DateTime(2026, 3, 1));
        expect(provider.draft.joiningDate, DateTime(2026, 3, 1));
        expect(provider.draft.effectiveFrom, DateTime(2026, 2, 1));
      },
    );

    test('the permanent address can follow the present one', () async {
      final (provider, _) = await loaded();
      provider.setPresentAddress('House 1');

      provider.setPermanentSameAsPresent(true);
      expect(provider.draft.permanentAddress, 'House 1');

      provider.setPresentAddress('House 2');
      expect(provider.draft.permanentAddress, 'House 2');

      provider.setPermanentSameAsPresent(false);
      provider.setPresentAddress('House 3');
      expect(provider.draft.permanentAddress, 'House 2');
    });

    test('a status without a spouse forgets the spouse', () async {
      final (provider, _) = await loaded();
      provider.setMaritalStatus('Married');
      provider.edit((d) => d.spouseName = 'Fatema');

      provider.setMaritalStatus('Single');

      expect(provider.draft.spouseName, isEmpty);
    });

    test('a structure drops the override of the other kind', () async {
      final (provider, _) = await loaded();
      provider.edit((d) {
        d.customBaseSalary = '30000';
        d.customHourlyRate = '120';
      });

      provider.setSalaryStructure(12);
      expect(provider.draft.customBaseSalary, isEmpty);
      expect(provider.draft.customHourlyRate, '120');

      provider.setSalaryStructure(11);
      expect(provider.draft.customHourlyRate, isEmpty);
      expect(provider.selectedSalaryStructure?.name, 'Grade A');
    });

    testWidgets('emergency contacts stop at five and keep one', (tester) async {
      await _withToasts(tester);
      final (provider, _) = await loaded();

      for (var i = 0; i < 4; i++) {
        expect(provider.addEmergencyContact(), isTrue);
      }
      expect(provider.draft.emergencyContacts, hasLength(5));

      expect(provider.addEmergencyContact(), isFalse);
      await _showToasts(tester);
      expect(
        find.text('An employee can have at most 5 emergency contacts'),
        findsOneWidget,
      );
      await _settle(tester);

      final keys = provider.draft.emergencyContacts.map((c) => c.key).toList();
      for (final key in keys.skip(1)) {
        provider.removeEmergencyContact(key);
      }
      expect(provider.draft.emergencyContacts, hasLength(1));

      provider.removeEmergencyContact(keys.first);
      expect(provider.draft.emergencyContacts, hasLength(1));
      await _showToasts(tester);
      expect(
        find.text('At least one emergency contact is required'),
        findsOneWidget,
      );
      await _settle(tester);
    });
  });

  group('add employee: steps', () {
    Future<AddEmployeeProvider> loaded() async {
      final fakes = EmployeeFakes();
      final provider = AddEmployeeProvider(
        formRepository: fakes.form,
        employeeRepository: fakes.employees,
      );
      await provider.load();
      return provider;
    }

    test('starts on the first step', () async {
      final provider = await loaded();

      expect(provider.step, AddEmployeeStep.basic);
      expect(provider.isFirstStep, isTrue);
      expect(provider.isLastStep, isFalse);
      expect(provider.requiredStepCount, 7);
    });

    testWidgets('next is refused while the step has a problem', (tester) async {
      await _withToasts(tester);
      final provider = await loaded();

      expect(provider.goNext(), isFalse);

      expect(provider.step, AddEmployeeStep.basic);
      await _showToasts(tester);
      expect(
        find.textContaining('Please fill in required fields'),
        findsOneWidget,
      );
      await _settle(tester);
    });

    test('next moves on once the step is in order, back returns', () async {
      final provider = await loaded();
      fillValidEmployee(provider.draft);

      expect(provider.goNext(), isTrue);
      expect(provider.step, AddEmployeeStep.personal);

      provider.goBack();
      expect(provider.step, AddEmployeeStep.basic);
      provider.goBack();
      expect(provider.step, AddEmployeeStep.basic);
    });

    test('a step can be jumped to', () async {
      final provider = await loaded();

      provider.goToStep(AddEmployeeStep.bank);

      expect(provider.step, AddEmployeeStep.bank);
      expect(provider.stepIndex, 8);
    });

    test('skipping an optional step empties it and moves on', () async {
      final provider = await loaded();
      fillValidEmployee(provider.draft);
      provider.draft
        ..bankName = 'City Bank'
        ..branchName = 'Gulshan';
      provider.goToStep(AddEmployeeStep.bank);
      expect(
        provider.stateOf(AddEmployeeStep.bank),
        AddEmployeeStepState.incomplete,
      );

      provider.skipStep();

      expect(provider.draft.bankName, isEmpty);
      expect(provider.step, AddEmployeeStep.medical);
      expect(
        provider.stateOf(AddEmployeeStep.bank),
        AddEmployeeStepState.empty,
      );
    });

    test('a required step cannot be skipped', () async {
      final provider = await loaded();

      provider.skipStep();

      expect(provider.step, AddEmployeeStep.basic);
    });

    test('the last step has no next', () async {
      final provider = await loaded();
      fillValidEmployee(provider.draft);
      provider.goToStep(AddEmployeeStep.police);

      expect(provider.isLastStep, isTrue);
      expect(provider.goNext(), isFalse);
      expect(provider.step, AddEmployeeStep.police);
    });

    test('progress counts the required steps in order', () async {
      final provider = await loaded();
      expect(provider.completedRequiredSteps, 0);

      fillValidEmployee(provider.draft);
      provider.setSalaryStructure(11);

      expect(provider.completedRequiredSteps, 7);
    });

    testWidgets('create unlocks with the form and the permission', (
      tester,
    ) async {
      final provider = await _addProvider(tester, EmployeeFakes());
      await provider.load();
      expect(provider.canCreate, isFalse);

      fillValidEmployee(provider.draft);
      provider.setSalaryStructure(11);

      expect(provider.canCreate, isTrue);
    });

    testWidgets('create stays locked without the permission', (tester) async {
      final provider = await _addProvider(
        tester,
        EmployeeFakes(),
        denied: const {'create'},
      );
      await provider.load();

      fillValidEmployee(provider.draft);
      provider.setSalaryStructure(11);

      expect(provider.canCreate, isFalse);
    });
  });

  group('add employee: creating', () {
    Future<(AddEmployeeProvider, EmployeeFakes)> ready(
      WidgetTester tester, {
      EmployeeFakes? fakes,
      Set<String> denied = const {},
    }) async {
      await _withToasts(tester);
      final f = fakes ?? EmployeeFakes();
      final provider = await _addProvider(tester, f, denied: denied);
      await provider.load();
      fillValidEmployee(provider.draft);
      provider.setSalaryStructure(11);
      return (provider, f);
    }

    testWidgets('sends everything in one call and reports who was added', (
      tester,
    ) async {
      final (provider, fakes) = await ready(tester);

      final result = await provider.submit();

      expect(result?.employeeId, 'TCL-0001');
      expect(result?.name, 'Rahim Uddin');
      expect(result?.failedContacts, isEmpty);
      final created = fakes.form.created.single;
      expect(created.fields['employee_id'], 'TCL-0001');
      expect(created.fields['employee_company'], '7');
      expect(created.fields['salary_structure'], '11');
      expect(provider.submitStatus, DataUiStatus.loaded);
      await _showToasts(tester);
      expect(find.text('Employee created successfully'), findsOneWidget);
      await _settle(tester);
    });

    testWidgets('files the extra emergency contacts one by one', (
      tester,
    ) async {
      final (provider, fakes) = await ready(tester);
      provider.addEmergencyContact();
      provider.draft.emergencyContacts.last
        ..name = 'Amina'
        ..relationship = 'Mother'
        ..number = '01911112222';

      final result = await provider.submit();

      expect(result?.failedContacts, isEmpty);
      final filed = fakes.form.contacts.single;
      expect(filed['employee_id'], 'TCL-0001');
      expect(filed['employee_emergency_contact_name'], 'Amina');
      expect(filed['employee_emergency_contact_no'], '01911112222');
      // Only the first contact travelled with the create.
      expect(
        fakes.form.created.single.fields['employee_emergency_contact_name'],
        'Karim Uddin',
      );
      await _settle(tester);
    });

    testWidgets('an extra contact that is refused is reported, not fatal', (
      tester,
    ) async {
      final (provider, fakes) = await ready(tester);
      provider.addEmergencyContact();
      provider.draft.emergencyContacts.last
        ..name = 'Amina'
        ..relationship = 'Mother'
        ..number = '01911112222';
      fakes.form.contactErrors['Amina'] = employeeError(
        'Number already in use',
      );

      final result = await provider.submit();

      expect(result, isNotNull);
      expect(result?.failedContacts, ['Amina: Number already in use']);
      expect(fakes.form.created, hasLength(1));
      await _showToasts(tester);
      expect(
        find.textContaining('1 emergency contact was not added'),
        findsOneWidget,
      );
      await _settle(tester);
    });

    testWidgets('a refused create points at the step the backend names', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      fakes.form.createError = employeeError(
        'message: Validation failed | section: nationality_information | '
        'errors.employee_national_id: Already registered',
      );
      final (provider, _) = await ready(tester, fakes: fakes);

      final result = await provider.submit();

      expect(result, isNull);
      expect(provider.submitStatus, DataUiStatus.error);
      expect(provider.step, AddEmployeeStep.nationality);
      await _showToasts(tester);
      expect(
        find.text('Nationality: National ID: Already registered'),
        findsOneWidget,
      );
      // Everything typed is still there.
      expect(provider.draft.firstName, 'Rahim');
      await _settle(tester);
    });

    testWidgets('a step with a problem is shown before anything is sent', (
      tester,
    ) async {
      final (provider, fakes) = await ready(tester);
      provider.draft.institution = '';
      provider.goToStep(AddEmployeeStep.police);

      final result = await provider.submit();

      expect(result, isNull);
      expect(fakes.form.created, isEmpty);
      expect(provider.step, AddEmployeeStep.education);
      await _settle(tester);
    });

    testWidgets('a half-filled optional step blocks the create', (
      tester,
    ) async {
      final (provider, fakes) = await ready(tester);
      provider.draft.bankName = 'City Bank';

      final result = await provider.submit();

      expect(result, isNull);
      expect(fakes.form.created, isEmpty);
      expect(provider.step, AddEmployeeStep.bank);
      await _settle(tester);
    });

    testWidgets('without the permission nothing is sent', (tester) async {
      final (provider, fakes) = await ready(tester, denied: const {'create'});

      final result = await provider.submit();

      expect(result, isNull);
      expect(fakes.form.created, isEmpty);
      await _showToasts(tester);
      expect(
        find.text('You do not have permission to create employees'),
        findsOneWidget,
      );
      await _settle(tester);
    });

    testWidgets('another employee starts a blank form on the same company', (
      tester,
    ) async {
      final (provider, _) = await ready(tester);
      await provider.submit();
      provider.goToStep(AddEmployeeStep.bank);

      provider.startAnother();

      expect(provider.draft.companyId, 7);
      expect(provider.draft.firstName, isEmpty);
      expect(provider.draft.employeeId, isEmpty);
      expect(provider.step, AddEmployeeStep.basic);
      expect(provider.submitStatus, DataUiStatus.initial);
      expect(provider.canCreate, isFalse);
      await _settle(tester);
    });

    testWidgets('resetting forgets the form and the permissions', (
      tester,
    ) async {
      final (provider, _) = await ready(tester);

      provider.resetDataAndState();

      expect(provider.loadStatus, DataUiStatus.initial);
      expect(provider.draft.firstName, isEmpty);
      expect(provider.draft.companyId, isNull);
      expect(provider.companies, isEmpty);
      expect(provider.locations, isEmpty);
      expect(provider.permissionStatus, DataUiStatus.initial);
      expect(provider.hasCreatePermission, isFalse);
      await _settle(tester);
    });
  });

  group('shared bits', () {
    test('the network error is one fixed sentence', () {
      expect(employeeNetworkError, contains('Network error'));
    });
  });
}

Future<void> _settle(WidgetTester tester) => settleEmployeeToasts(tester);

/// A toast cannot be asserted after `pumpAndSettle` (its progress bar animates
/// until it closes), so let it appear a few frames at a time.
Future<void> _showToasts(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _FailingExportRepository extends FakeEmployeeRepository {
  @override
  Future<EmployeeExportOptions> fetchExportOptions({
    required int companyId,
  }) async => throw employeeError('Export is unavailable');
}

class _FailingHistoryRepository extends FakeEmployeeBulkRepository {
  @override
  Future<EmployeeBulkPage<EmployeeBulkJob>> fetchHistory({
    required int companyId,
    int page = 1,
    int pageSize = 10,
  }) async => throw employeeError('History is unavailable');
}
