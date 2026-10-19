import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salary/salary_structure_models.dart';
import 'package:nexora/providers/salaryProviders/salary_structure_analysis_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_structure_details_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_structure_form_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_structure_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/salary_structure_fixtures.dart';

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
  group('SalaryStructureProvider', () {
    test('selects the first company and loads its structures', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.structures.map((s) => s.id), [3, 2, 1]);
      expect(provider.salaryTypes.map((c) => c.value), [
        'BASE_SALARY',
        'HOURLY_RATE',
      ]);
      expect(repo.listQueries.single['company_id'], 7);
    });

    test('the grade list for the drawer loads with the list', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.optionsStatus, DataUiStatus.loaded);
      expect(provider.gradeOptions.map((g) => g.id), [21, 22]);
      expect(repo.optionQueries.single['grades'], isTrue);
      expect(repo.optionQueries.single['employees'], isFalse);
    });

    test('every filter and the search are sent', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectGrade(22);
      await provider.selectSalaryType('HOURLY_RATE');
      await provider.selectStatus(true);
      await provider.handleSearch('labour');

      final last = repo.listQueries.last;
      expect(last['salary_grade_id'], 22);
      expect(last['salary_type'], 'HOURLY_RATE');
      expect(last['is_active'], true);
      expect(last['search'], 'labour');
      expect(provider.hasActiveFilters, isTrue);
    });

    test('a grade search goes to the server', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureProvider(repository: repo);
      await provider.fetchUtils();

      await provider.searchGrades('jun');

      expect(repo.optionQueries.last['grade_search'], 'jun');
      expect(provider.gradeSearchText, 'jun');
    });

    test('changing company drops the grade filter and its options', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectGrade(22);
      await provider.selectStatus(false);

      await provider.selectCompany(8);

      expect(provider.selectedGradeId, isNull);
      // Status isn't company-scoped, so it stays.
      expect(provider.selectedStatus, false);
      expect(repo.listQueries.last['company_id'], 8);
      expect(repo.listQueries.last['salary_grade_id'], isNull);
      expect(repo.optionQueries.last['company_id'], 8);
    });

    test(
      'reset clears every filter and returns to the first company',
      () async {
        final repo = FakeSalaryStructureRepository();
        final provider = SalaryStructureProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectSalaryType('BASE_SALARY');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedSalaryType, isNull);
        expect(provider.hasActiveFilters, isFalse);
      },
    );

    test('a failed list is an error state, not a crash', () async {
      final repo = FakeSalaryStructureRepository()
        ..listError = apiError('Company ID is required');
      final provider = SalaryStructureProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('no structures is the empty state', () async {
      final repo = FakeSalaryStructureRepository(structures: []);
      final provider = SalaryStructureProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('the page size is kept across navigation', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureProvider(repository: repo);
      await provider.fetchUtils();

      await provider.changePageSize(5);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 5);
    });

    testWidgets('create refreshes the first page and reports success', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createStructure({'structure_name': 'Driver'});

      expect(ok, isTrue);
      expect(repo.created.single['structure_name'], 'Driver');
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create reports failure and keeps the list', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureProvider(repository: repo);
      await provider.fetchUtils();
      final queries = repo.listQueries.length;
      repo.mutationError = apiError('Salary grade must belong to the company.');

      final ok = await provider.createStructure({'structure_name': 'Driver'});

      expect(ok, isFalse);
      expect(repo.listQueries.length, queries);
      await _settleToasts(tester);
    });

    testWidgets('clone sends only the new name and shows the copy', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.cloneStructure(3, 'Site Supervisor (Copy)');

      expect(ok, isTrue);
      expect(repo.cloned.single.id, 3);
      expect(repo.cloned.single.data, {
        'structure_name': 'Site Supervisor (Copy)',
      });
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    test('refreshList steps back a page when a delete empties it', () async {
      final repo = FakeSalaryStructureRepository(
        structures: [for (var i = 1; i <= 3; i++) structure(id: i)],
      );
      final provider = SalaryStructureProvider(repository: repo);
      await provider.fetchUtils();
      await provider.changePageSize(5);
      // Pretend the user is on page 2 with a single row.
      repo.structures = [for (var i = 1; i <= 6; i++) structure(id: i)];
      await provider.fetchStructures(page: 2);
      expect(provider.currentPage, 2);
      expect(provider.structures.length, 1);

      repo.structures = repo.structures.take(5).toList();
      await provider.refreshList(afterDelete: true);

      expect(repo.listQueries.last['page'], 1);
    });
  });

  group('SalaryStructureDetailsProvider', () {
    test('loads the record', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.structureName, 'Site Supervisor');
      expect(provider.allowanceIds, {31, 32});
      expect(provider.deductionIds, {41});
    });

    test('a failed load is an error state', () async {
      final repo = FakeSalaryStructureRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      final provider = SalaryStructureDetailsProvider(repository: repo);

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
    });

    test('a silent refresh keeps the record on screen', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(3);
      final statuses = <DataUiStatus>[];
      provider.addListener(() => statuses.add(provider.detailsStatus));

      await provider.fetchDetails(3, force: true, silent: true);

      expect(statuses, everyElement(DataUiStatus.loaded));
    });

    test('a silent refresh that fails does not blank the page', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(3);
      repo.detailsError = apiError('Boom');

      await provider.fetchDetails(3, force: true, silent: true);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details, isNotNull);
    });

    testWidgets('adding allowances sends the whole new list, alone', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final ok = await provider.addAllowances(3, [33]);

      expect(ok, isTrue);
      expect(repo.updated.single.data, {
        'allowances': [31, 32, 33],
      });
      expect(provider.addingComponents, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('removing a deduction sends the list without it', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final ok = await provider.removeDeduction(3, 41);

      expect(ok, isTrue);
      expect(repo.updated.single.data, {'deductions': <int>[]});
      expect(provider.busyComponent, isNull);
      await _settleToasts(tester);
    });

    testWidgets('a refused component change reports failure', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(3);
      repo.mutationError = apiError("Allowance 'Mobile' is inactive.");

      final ok = await provider.addAllowances(3, [33]);

      expect(ok, isFalse);
      expect(provider.componentsBusy, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete reports failure', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);

      expect(await provider.deleteStructure(3), isTrue);
      repo.mutationError = apiError(
        'Salary structure is assigned to 3 employee(s).',
      );
      expect(await provider.deleteStructure(2), isFalse);
      expect(repo.deleted, [3]);
      await _settleToasts(tester);
    });

    testWidgets('clone returns the copy\'s id', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);

      final id = await provider.cloneStructure(3, 'Copy');

      expect(id, 201);
      repo.mutationError = apiError('Name already exists');
      expect(await provider.cloneStructure(3, 'Copy'), isNull);
      await _settleToasts(tester);
    });

    test(
      'the employees tab pages, searches and filters on the server',
      () async {
        final repo = FakeSalaryStructureRepository();
        final provider = SalaryStructureDetailsProvider(repository: repo);

        await provider.fetchEmployees(3);
        expect(provider.employeesStatus, DataUiStatus.loaded);
        expect(provider.employees.map((e) => e.employeeCode), [
          'EMP-001',
          'EMP-002',
        ]);
        expect(provider.employeesCount, 2);

        await provider.searchEmployees(3, 'john');
        expect(repo.employeeQueries.last['search'], 'john');
        expect(provider.employees.map((e) => e.employeeCode), ['EMP-002']);
        expect(provider.employeesFiltered, isTrue);

        await provider.selectEmployeeStatus(3, true);
        expect(repo.employeeQueries.last['is_active'], true);
        expect(provider.employeesStatus, DataUiStatus.empty);

        await provider.clearEmployeeFilters(3);
        expect(provider.employeesFiltered, isFalse);
        expect(provider.employees, hasLength(2));
      },
    );

    test('the employees page size is kept', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchEmployees(3);

      await provider.changeEmployeesPageSize(3, 5);

      expect(repo.employeeQueries.last['page'], 1);
      expect(repo.employeeQueries.last['page_size'], 5);
    });

    test('a failed employees load is an error state', () async {
      final repo = FakeSalaryStructureRepository()
        ..employeesError = apiError('No access');
      final provider = SalaryStructureDetailsProvider(repository: repo);

      await provider.fetchEmployees(3);

      expect(provider.employeesStatus, DataUiStatus.error);
      expect(provider.employeesError, 'No access');
    });

    test('removal selection starts with every employee selected', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);

      final started = await provider.startRemovalSelection(3);

      expect(started, isTrue);
      expect(provider.isSelectionMode, isTrue);
      expect(provider.selectedCount, 2);
      expect(provider.allAssignedSelected, isTrue);

      provider.toggleSelection('EMP-001');
      expect(provider.allAssignedSelected, isFalse);
      expect(provider.selectedEmployees.map((e) => e.employeeCode), [
        'EMP-002',
      ]);

      provider.toggleSelectAllAssigned();
      expect(provider.allAssignedSelected, isTrue);
      provider.toggleSelectAllAssigned();
      expect(provider.selectedCount, 0);

      provider.cancelRemovalSelection();
      expect(provider.isSelectionMode, isFalse);
      expect(provider.allAssignedEmployees, isEmpty);
    });

    test('no employees means no selection mode', () async {
      final repo = FakeSalaryStructureRepository(employees: []);
      final provider = SalaryStructureDetailsProvider(repository: repo);

      expect(await provider.startRemovalSelection(3), isFalse);
      expect(provider.isSelectionMode, isFalse);
    });

    testWidgets('a successful removal ends selection mode', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchEmployees(3);
      await provider.startRemovalSelection(3);

      await provider.removeEmployees(3, employeeCodes: ['EMP-001', 'EMP-002']);

      expect(provider.isSelectionMode, isFalse);
      await _settleToasts(tester);
    });

    test('fetchAllAssignedEmployees pages through every employee', () async {
      final repo = FakeSalaryStructureRepository(
        employees: [
          for (var i = 1; i <= 250; i++)
            SalaryStructureEmployeeModel.fromJson(
              assignedEmployeeJson(id: i, code: 'EMP-$i', name: 'Employee $i'),
            ),
        ],
      );
      final provider = SalaryStructureDetailsProvider(repository: repo);

      final all = await provider.fetchAllAssignedEmployees(3);

      expect(all, hasLength(250));
      // Three pages of 100, ignoring any search or filter on the tab.
      expect(repo.employeeQueries.map((q) => q['page']), [1, 2, 3]);
      expect(repo.employeeQueries.map((q) => q['page_size']), [100, 100, 100]);
      expect(repo.employeeQueries.every((q) => q['search'] == null), isTrue);
    });

    testWidgets('assigning sends the draft and reloads the tab', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(3);
      await provider.fetchEmployees(3);
      final loads = repo.employeeQueries.length;

      final ok = await provider.assignEmployees(
        3,
        employeeCodes: ['EMP-010', 'EMP-011'],
        effectiveFrom: '2026-10-19',
        customBaseSalary: '42000.00',
        remarks: 'New hires',
      );

      expect(ok, isTrue);
      expect(repo.assigned.single.data, {
        'employees': ['EMP-010', 'EMP-011'],
        'effective_from': '2026-10-19',
        'effective_to': null,
        'custom_base_salary': '42000.00',
        'custom_hourly_rate': null,
        'remarks': 'New hires',
      });
      expect(repo.employeeQueries.length, greaterThan(loads));
      await _settleToasts(tester);
    });

    testWidgets('removing sends the codes and the end date', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(3);
      await provider.fetchEmployees(3);

      final ok = await provider.removeEmployees(
        3,
        employeeCodes: ['EMP-001'],
        effectiveTo: '2026-10-31',
      );

      expect(ok, isTrue);
      expect(repo.removed.single.data, {
        'employees': ['EMP-001'],
        'effective_to': '2026-10-31',
      });
      expect(provider.employees.map((e) => e.employeeCode), ['EMP-002']);
      await _settleToasts(tester);
    });

    testWidgets('a refused removal reports failure and keeps the list', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchEmployees(3);
      repo.mutationError = apiError('Employee is not assigned.');

      final ok = await provider.removeEmployees(3, employeeCodes: ['EMP-009']);

      expect(ok, isFalse);
      expect(provider.employees, hasLength(2));
      await _settleToasts(tester);
    });

    test('the history loads by id', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);

      await provider.fetchHistoryById(3);

      expect(repo.historyRequests, [3]);
      expect(provider.historyStatus, DataUiStatus.empty);
    });

    test('resetState empties everything', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureDetailsProvider(repository: repo);
      await provider.fetchDetails(3);
      await provider.fetchEmployees(3);
      await provider.searchEmployees(3, 'jane');

      provider.resetState();

      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
      expect(provider.employees, isEmpty);
      expect(provider.employeesSearch, isNull);
      expect(provider.permissionStatus, DataUiStatus.initial);
    });
  });

  group('SalaryStructureFormProvider', () {
    test('loads the grades and component types in one call', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureFormProvider(
        repository: repo,
        companyId: 7,
      );

      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.grades.map((g) => g.id), [21, 22]);
      expect(provider.allowanceTypes.map((a) => a.id), [31, 32, 33]);
      expect(provider.deductionTypes.map((d) => d.id), [41, 42]);
      expect(repo.optionQueries, hasLength(1));
      expect(repo.optionQueries.single['grades'], isTrue);
      expect(repo.optionQueries.single['allowance_types'], isTrue);
      expect(repo.optionQueries.single['deduction_types'], isTrue);
    });

    test('the edit form only asks for the grades', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureFormProvider(
        repository: repo,
        companyId: 7,
        withComponents: false,
      );

      await provider.load();

      expect(repo.optionQueries.single['allowance_types'], isFalse);
      expect(repo.optionQueries.single['deduction_types'], isFalse);
      expect(provider.allowanceTypes, isEmpty);
    });

    test('changing company starts the lists over', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureFormProvider(
        repository: repo,
        companyId: 7,
      );
      await provider.load();

      await provider.setCompany(8);

      expect(provider.companyId, 8);
      expect(repo.optionQueries.last['company_id'], 8);
      expect(provider.grades, isNotEmpty);
    });

    test('each list searches on its own server param', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureFormProvider(
        repository: repo,
        companyId: 7,
      );
      await provider.load();

      await provider.searchAllowanceTypes('rent');
      expect(repo.optionQueries.last['allowance_search'], 'rent');
      expect(repo.optionQueries.last['grades'], isFalse);

      await provider.searchDeductionTypes('tax');
      expect(repo.optionQueries.last['deduction_search'], 'tax');

      await provider.searchGrades('sen');
      expect(repo.optionQueries.last['grade_search'], 'sen');
    });
  });

  group('SalaryStructurePickerProvider', () {
    test('an employee picker asks for the company\'s employees', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructurePickerProvider(
        repository: repo,
        companyId: 7,
        kind: SalaryStructurePickerKind.employees,
      );

      await provider.load();
      await provider.search('jane');

      expect(provider.employees.map((e) => e.employeeId), [
        'EMP-001',
        'EMP-002',
      ]);
      expect(repo.optionQueries.first['employees'], isTrue);
      expect(repo.optionQueries.last['employee_search'], 'jane');
    });

    test('a component picker asks only for its own kind', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructurePickerProvider(
        repository: repo,
        companyId: 7,
        kind: SalaryStructurePickerKind.deductions,
      );

      await provider.load();

      expect(provider.components.map((c) => c.id), [41, 42]);
      expect(repo.optionQueries.single['deduction_types'], isTrue);
      expect(repo.optionQueries.single['allowance_types'], isFalse);
    });
  });

  group('SalaryStructureAnalysisProvider', () {
    test('loads the company summary', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureAnalysisProvider(repository: repo);

      await provider.fetchSummary(7);

      expect(provider.summaryStatus, DataUiStatus.loaded);
      expect(provider.summary?.totalStructures, 3);
    });

    test('a failed summary is an error state', () async {
      final repo = FakeSalaryStructureRepository()
        ..analysisError = apiError('Permission denied', statusCode: 403);
      final provider = SalaryStructureAnalysisProvider(repository: repo);

      await provider.fetchSummary(7);

      expect(provider.summaryStatus, DataUiStatus.error);
      expect(provider.summaryError, 'Permission denied');
    });

    test('the breakdown prices the structure or a simulated salary', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureAnalysisProvider(repository: repo);

      await provider.fetchBreakdown(3);
      expect(provider.breakdown?.isCustom, isFalse);

      await provider.fetchBreakdown(3, baseSalary: '50000.00');
      expect(repo.breakdowns.last.baseSalary, '50000.00');
      expect(repo.breakdowns.last.hourlyRate, isNull);
      expect(provider.breakdown?.isCustom, isTrue);

      await provider.fetchBreakdown(3, hourlyRate: '200.00');
      expect(repo.breakdowns.last.hourlyRate, '200.00');
      expect(repo.breakdowns.last.baseSalary, isNull);
    });

    test('validates a structure', () async {
      final repo = FakeSalaryStructureRepository()
        ..validation = validationResult(
          valid: false,
          errors: ['Net salary is zero or negative.'],
        );
      final provider = SalaryStructureAnalysisProvider(repository: repo);

      await provider.validate(3);

      expect(repo.validations, [3]);
      expect(provider.validation?.isValid, isFalse);
      expect(provider.validationStatus, DataUiStatus.loaded);
    });

    test('compares the chosen structures on an optional base salary', () async {
      final repo = FakeSalaryStructureRepository();
      final provider = SalaryStructureAnalysisProvider(repository: repo);

      await provider.compare([3, 2], baseSalary: '45000.00');

      expect(repo.compares.single.ids, [3, 2]);
      expect(repo.compares.single.baseSalary, '45000.00');
      expect(provider.comparison?.structures, hasLength(2));
    });

    test('a failed comparison is an error and can be cleared', () async {
      final repo = FakeSalaryStructureRepository()
        ..analysisError = apiError('Salary structures not found: 9.');
      final provider = SalaryStructureAnalysisProvider(repository: repo);

      await provider.compare([3, 9]);
      expect(provider.compareStatus, DataUiStatus.error);
      expect(provider.compareError, 'Salary structures not found: 9.');

      provider.clearComparison();
      expect(provider.compareStatus, DataUiStatus.initial);
      expect(provider.comparison, isNull);
    });
  });
}
