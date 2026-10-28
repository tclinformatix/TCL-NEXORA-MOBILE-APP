import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/employeeProviders/employee_salary_structure_details_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_salary_structure_form_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_salary_structures_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/employee_salary_structure_fixtures.dart';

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
  group('EmployeeSalaryStructuresProvider', () {
    test('selects the first company and loads its assignments', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructuresProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.assignments.map((a) => a.id), [3, 2, 1]);
      expect(repo.listQueries.single['company_id'], 7);
      expect(repo.listQueries.single['page_size'], 20);
    });

    test('loads the employee and structure options in one call', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructuresProvider(repository: repo);

      await provider.fetchUtils();

      expect(repo.scopedQueries, hasLength(1));
      expect(repo.scopedQueries.single['employees'], isTrue);
      expect(repo.scopedQueries.single['structures'], isTrue);
      expect(provider.employeeOptions.map((e) => e.employeeId), [
        'EMP-001',
        'EMP-002',
      ]);
      expect(provider.structureOptions.map((s) => s.id), [3, 4]);
      expect(provider.optionsStatus, DataUiStatus.loaded);
    });

    test('every filter and the search are sent', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructuresProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectEmployee('EMP-002');
      await provider.selectStructure(4);
      await provider.selectStatus(false);
      await provider.handleSearch('  crew ');

      final last = repo.listQueries.last;
      expect(last['employee_id'], 'EMP-002');
      expect(last['structure_id'], 4);
      expect(last['is_active'], false);
      expect(last['search'], 'crew');
      expect(last['page'], 1);
      expect(provider.hasActiveFilters, isTrue);
    });

    test('a change of filter goes back to the first page', () async {
      final repo = FakeEmployeeSalaryStructureRepository(
        assignments: [
          for (var i = 1; i <= 7; i++) assignment(id: i, employeeId: 'EMP-$i'),
        ],
      );
      final provider = EmployeeSalaryStructuresProvider(repository: repo);
      await provider.fetchUtils();
      await provider.changePageSize(5);
      await provider.goToNextPage();
      expect(provider.currentPage, 2);

      await provider.selectStatus(true);

      expect(repo.listQueries.last['page'], 1);
      expect(provider.currentPage, 1);
    });

    test('a new company drops the employee and structure picks', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructuresProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectEmployee('EMP-001');
      await provider.selectStructure(3);
      repo.scopedQueries.clear();

      await provider.selectCompany(8);

      expect(provider.selectedCompanyId, 8);
      expect(provider.selectedEmployeeId, isNull);
      expect(provider.selectedStructureId, isNull);
      expect(repo.listQueries.last['company_id'], 8);
      expect(repo.listQueries.last['employee_id'], isNull);
      expect(repo.listQueries.last['structure_id'], isNull);
      expect(repo.scopedQueries.single['company_id'], 8);
    });

    test(
      'reset filters returns to the first company and clears the rest',
      () async {
        final repo = FakeEmployeeSalaryStructureRepository();
        final provider = EmployeeSalaryStructuresProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectStatus(true);
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedStatus, isNull);
        expect(provider.searchQuery, isEmpty);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['company_id'], 7);
        expect(repo.listQueries.last['is_active'], isNull);
      },
    );

    test('an empty page is reported as empty', () async {
      final repo = FakeEmployeeSalaryStructureRepository(assignments: const []);
      final provider = EmployeeSalaryStructuresProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
      expect(provider.assignments, isEmpty);
    });

    test('a failed list is an error with the backend message', () async {
      final repo = FakeEmployeeSalaryStructureRepository()
        ..listError = apiError('Company ID is required');
      final provider = EmployeeSalaryStructuresProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('a failed utils call is an error and loads no list', () async {
      final repo = FakeEmployeeSalaryStructureRepository()
        ..utilsError = apiError('No access', statusCode: 403);
      final provider = EmployeeSalaryStructuresProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'No access');
      expect(repo.listQueries, isEmpty);
    });

    test('page size is sent and kept across pages', () async {
      final repo = FakeEmployeeSalaryStructureRepository(
        assignments: [
          for (var i = 1; i <= 12; i++) assignment(id: i, employeeId: 'EMP-$i'),
        ],
      );
      final provider = EmployeeSalaryStructuresProvider(repository: repo);
      await provider.fetchUtils();

      await provider.changePageSize(5);
      await provider.goToNextPage();

      expect(repo.listQueries.last['page_size'], 5);
      expect(repo.listQueries.last['page'], 2);
      expect(provider.currentPage, 2);
      expect(provider.totalPages, 3);
      expect(provider.assignments, hasLength(5));
    });

    test('refresh after a delete steps back when the page emptied', () async {
      final repo = FakeEmployeeSalaryStructureRepository(
        assignments: [
          for (var i = 1; i <= 6; i++) assignment(id: i, employeeId: 'EMP-$i'),
        ],
      );
      final provider = EmployeeSalaryStructuresProvider(repository: repo);
      await provider.fetchUtils();
      await provider.changePageSize(5);
      await provider.goToNextPage();
      expect(provider.assignments, hasLength(1));
      repo.assignments = repo.assignments.take(5).toList();

      await provider.refreshList(afterDelete: true);

      expect(repo.listQueries.last['page'], 1);
      expect(provider.currentPage, 1);
    });

    testWidgets('assigning sends the payload and shows page one again', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructuresProvider(repository: repo);
      await provider.fetchUtils();
      final listCalls = repo.listQueries.length;

      final ok = await provider.createAssignment({
        'employee': 'EMP-002',
        'salary_structure': 3,
      });

      expect(ok, isTrue);
      expect(repo.created.single['employee'], 'EMP-002');
      expect(repo.listQueries.length, listCalls + 1);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused assignment is false and keeps the list', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructuresProvider(repository: repo);
      await provider.fetchUtils();
      final listCalls = repo.listQueries.length;
      repo.mutationError = apiError('Employee already has a structure');

      final ok = await provider.createAssignment({'employee': 'EMP-001'});

      expect(ok, isFalse);
      expect(repo.created, isEmpty);
      expect(repo.listQueries.length, listCalls);
      await _settleToasts(tester);
    });

    test('history is requested by the assignment id', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructuresProvider(repository: repo);

      await provider.fetchHistoryById('2', force: true);

      expect(repo.historyRequests, ['2']);
      expect(provider.historyStatus, DataUiStatus.empty);
    });
  });

  group('EmployeeSalaryStructureDetailsProvider', () {
    test('loads the assignment', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructureDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.id, 5);
      expect(repo.detailRequests, [5]);
    });

    test('a failed load keeps the backend message', () async {
      final repo = FakeEmployeeSalaryStructureRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      final provider = EmployeeSalaryStructureDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
      expect(provider.details, isNull);
    });

    testWidgets('an update is sent and the record read again', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      final ok = await provider.updateAssignment(5, {'remarks': 'Raise'});

      expect(ok, isTrue);
      expect(repo.updated.single.id, 5);
      expect(repo.updated.single.data['remarks'], 'Raise');
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('a refused update is false and does not reload', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(5);
      repo.mutationError = apiError('Selected salary structure is inactive.');

      final ok = await provider.updateAssignment(5, {'salary_structure': 9});

      expect(ok, isFalse);
      expect(repo.detailRequests, [5]);
      await _settleToasts(tester);
    });

    testWidgets('delete reports whether it worked', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructureDetailsProvider(repository: repo);

      expect(await provider.deleteAssignment(2), isTrue);
      expect(repo.deleted, [2]);

      repo.mutationError = apiError('Cannot delete');
      expect(await provider.deleteAssignment(1), isFalse);
      expect(repo.deleted, [2]);
      await _settleToasts(tester);
    });

    test('reset forgets the record', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      provider.resetState();

      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
      expect(provider.permissionStatus, DataUiStatus.initial);
    });
  });

  group('EmployeeSalaryStructureFormProvider', () {
    test('loads both lists for the company in one call', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructureFormProvider(
        repository: repo,
        companyId: 7,
      );

      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      expect(repo.scopedQueries.single['company_id'], 7);
      expect(repo.scopedQueries.single['employees'], isTrue);
      expect(repo.scopedQueries.single['structures'], isTrue);
      expect(provider.employees, hasLength(2));
      expect(provider.structures, hasLength(2));
    });

    test('an edit does not load employees', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructureFormProvider(
        repository: repo,
        companyId: 7,
        employeeFixed: true,
      );

      await provider.load();

      expect(repo.scopedQueries.single['employees'], isFalse);
      expect(provider.employees, isEmpty);
      expect(provider.structures, hasLength(2));
    });

    test('searching goes to the server with the typed text', () async {
      final repo = FakeEmployeeSalaryStructureRepository();
      final provider = EmployeeSalaryStructureFormProvider(
        repository: repo,
        companyId: 7,
      );
      await provider.load();

      await provider.searchEmployees('jane');
      await provider.searchStructures('crew');

      expect(repo.scopedQueries[1]['employee_search'], 'jane');
      expect(repo.scopedQueries[2]['structure_search'], 'crew');
    });
  });
}
