import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAppraisal/salary_increment_models.dart';
import 'package:nexora/providers/salaryAppraisalProviders/my_salary_increments_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_increment_details_providers.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_increment_form_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_increment_management_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/salary_increment_fixtures.dart';
import '../helpers/salary_structure_fixtures.dart' show apiError;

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
  group('models', () {
    test('a list row reads the employee and the money', () {
      final item = SalaryIncrementListItem.fromJson(incrementListJson());

      expect(item.employee?.displayName, 'Amina Rahman');
      expect(item.currentSalary, 40000);
      expect(item.incrementPercentage, 10);
      expect(item.effectiveFrom, DateTime(2027, 1, 1));
      expect(item.effectiveTo, isNull);
      expect(item.canEdit, isTrue);
    });

    test('the details compare current and proposed assignments', () {
      final detail = incrementDetail();

      expect(detail.finalIncrement, 4000);
      expect(detail.remarks, 'Annual review');
      final byLabel = {for (final c in detail.changes) c.label: c};
      expect(byLabel['Designation']!.changed, isTrue);
      expect(byLabel['Working Location']!.changed, isTrue);
      expect(byLabel['Salary Structure']!.changed, isFalse);
      expect(byLabel['Department']!.changed, isFalse);
    });

    test('blank remarks and missing refs stay empty', () {
      final json = incrementDetailJson()
        ..['remarks'] = '  '
        ..['final_department_details'] = null;
      final detail = SalaryIncrementDetailModel.fromJson(json);

      expect(detail.remarks, isNull);
      expect(detail.finalDepartment, isNull);
      expect(
        detail.changes.firstWhere((c) => c.label == 'Department').changed,
        isFalse,
      );
    });

    test('the current salary is a month, or an hourly rate', () {
      expect(currentSalary().amount, 40000);
      expect(currentSalary().isHourly, isFalse);
      expect(currentSalary(hourly: true).amount, 250);
      expect(currentSalary(hourly: true).isHourly, isTrue);
    });

    test('the preview needs a salary and a percentage above zero', () {
      final preview = SalaryIncrementPreview.of(salary: 40000, percentage: 10)!;
      expect(preview.incrementAmount, 4000);
      expect(preview.finalSalary, 44000);
      expect(SalaryIncrementPreview.of(salary: 40000, percentage: 0), isNull);
      expect(SalaryIncrementPreview.of(salary: null, percentage: 5), isNull);
    });

    test('utils parse the status map and each paged list', () {
      final utils = SalaryIncrementUtilsResponse.fromJson({
        'companies': [
          {'id': 1, 'name': 'A'},
        ],
        'status': {'draft': 'Draft', 'pending': 'Pending'},
        'departments': {
          'count': 1,
          'next': null,
          'results': [
            {'id': 9, 'name': 'Store', 'location__name': 'Ashulia'},
          ],
        },
        'salary_structure': {
          'count': 1,
          'next': null,
          'results': [
            {
              'id': 5,
              'structure_name': 'Junior',
              'base_salary': '40000.00',
              'hourly_rate': null,
            },
          ],
        },
      });

      expect(utils.statuses.map((s) => s.value), ['draft', 'pending']);
      expect(utils.departments!.results.single.display, 'Store (Ashulia)');
      expect(utils.salaryStructures!.results.single.caption, 'Base 40000.00');
      expect(utils.designations, isNull);
    });
  });

  group('SalaryIncrementManagementProvider', () {
    test(
      'selects the first company, loads its employees and the list',
      () async {
        final repo = FakeSalaryIncrementManagementRepository();
        final provider = SalaryIncrementManagementProvider(repository: repo);

        await provider.fetchUtils();

        expect(provider.selectedCompanyId, 1);
        expect(provider.listStatus, DataUiStatus.loaded);
        expect(provider.items, hasLength(2));
        expect(provider.filterEmployees, hasLength(2));
        expect(repo.listQueries.single['company_id'], 1);
        expect(repo.optionQueries.single['employees'], isTrue);
      },
    );

    test('every filter and the search are sent', () async {
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementManagementProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectEmployee('TCL002');
      await provider.selectStatus('approved');
      await provider.handleSearch(' bilal ');

      final last = repo.listQueries.last;
      expect(last['employee_id'], 'TCL002');
      expect(last['status'], 'approved');
      expect(last['search'], 'bilal');
      expect(provider.hasActiveFilters, isTrue);
    });

    test('changing company drops the employee filter and reloads', () async {
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementManagementProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectEmployee('TCL001');

      await provider.selectCompany(2);

      expect(provider.selectedEmployeeId, isNull);
      expect(repo.listQueries.last['company_id'], 2);
      expect(repo.listQueries.last['employee_id'], isNull);
    });

    test('resetting goes back to the first company, unfiltered', () async {
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementManagementProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectCompany(2);
      await provider.selectStatus('draft');
      await provider.handleSearch('x');

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 1);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('an employee search goes to the server', () async {
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementManagementProvider(repository: repo);
      await provider.fetchUtils();

      await provider.searchFilterEmployees('bilal');

      expect(repo.optionQueries.last['employee_search'], 'bilal');
      expect(provider.filterEmployees.single.employeeId, 'TCL002');
    });

    test('a failed list is an error with the backend message', () async {
      final repo = FakeSalaryIncrementManagementRepository()
        ..listError = apiError('Company Id is required');
      final provider = SalaryIncrementManagementProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company Id is required');
    });

    testWidgets('creating returns the draft id and reloads page one', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementManagementProvider(repository: repo);
      await provider.fetchUtils();

      final id = await provider.createRequest({'employee': 'TCL001'});

      expect(id, 99);
      expect(repo.created.single['employee'], 'TCL001');
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create returns null', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementManagementProvider(repository: repo);
      await provider.fetchUtils();
      repo.mutationError = apiError(
        'Employee already has a salary increment request in Draft status.',
      );

      expect(await provider.createRequest({'employee': 'TCL001'}), isNull);
      await _settleToasts(tester);
    });
  });

  group('MySalaryIncrementsProvider', () {
    test('loads the companies and the employee\'s own list', () async {
      final repo = FakeMySalaryIncrementRepository();
      final provider = MySalaryIncrementsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.defaultCompanyId, 1);
      expect(provider.listStatus, DataUiStatus.loaded);
      // No company is ever sent: the backend lists only their own requests.
      expect(repo.listQueries.single.containsKey('company_id'), isFalse);
    });

    test('the status filter reloads and resets', () async {
      final repo = FakeMySalaryIncrementRepository();
      final provider = MySalaryIncrementsProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectStatus('pending');
      expect(repo.listQueries.last['status'], 'pending');

      await provider.resetFilters();
      expect(provider.selectedStatus, isNull);
      expect(repo.listQueries.last['status'], isNull);
    });

    test('no requests is an empty list', () async {
      final repo = FakeMySalaryIncrementRepository()..requests = [];
      final provider = MySalaryIncrementsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
    });
  });

  group('details providers', () {
    testWidgets('submitting reloads the record in place', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementManagementDetailsProvider(
        repository: repo,
      );
      await provider.fetchDetails(11);
      expect(provider.details!.canSubmit, isTrue);

      final ok = await provider.submitRequest(11);

      expect(ok, isTrue);
      expect(repo.submitted, [11]);
      expect(provider.details!.status, 'pending');
      expect(provider.details!.canSubmit, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('updating sends the payload', (tester) async {
      await _withToasts(tester);
      final repo = FakeMySalaryIncrementRepository();
      final provider = MySalaryIncrementDetailsProvider(repository: repo);
      await provider.fetchDetails(11);

      await provider.updateRequest(11, {'increment_percentage': '12.00'});

      expect(repo.updated.single.data['increment_percentage'], '12.00');
      await _settleToasts(tester);
    });

    testWidgets('a refused action says so and keeps the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMySalaryIncrementRepository();
      final provider = MySalaryIncrementDetailsProvider(repository: repo);
      await provider.fetchDetails(11);
      repo.mutationError = apiError('Only draft status can be submitted');

      expect(await provider.submitRequest(11), isFalse);
      expect(provider.details!.status, 'draft');
      expect(await provider.cancelRequest(11), isFalse);
      await _settleToasts(tester);
    });

    test('a failed load is an error', () async {
      final repo = FakeMySalaryIncrementRepository()
        ..detailsError = apiError('Permission Denied');
      final provider = MySalaryIncrementDetailsProvider(repository: repo);

      await provider.fetchDetails(11);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Permission Denied');
    });

    test('HR can load the record\'s history', () async {
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementManagementDetailsProvider(
        repository: repo,
      );

      await provider.fetchHistoryById(11);

      expect(repo.historyRequests, [11]);
      expect(provider.historyStatus, DataUiStatus.empty);
    });
  });

  group('SalaryIncrementFormProvider', () {
    test('loads every list in one call', () async {
      final repo = FakeMySalaryIncrementRepository();
      final provider = SalaryIncrementFormProvider(
        repository: repo,
        companyId: 1,
      );

      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.designations, hasLength(2));
      expect(provider.salaryStructures, hasLength(2));
      expect(provider.locations, hasLength(2));
      expect(provider.departments, hasLength(2));
      expect(repo.optionQueries, hasLength(1));
      expect(repo.optionQueries.single['employees'], isFalse);
    });

    test('HR\'s form also loads the company\'s employees', () async {
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementFormProvider(
        repository: repo,
        companyId: 1,
        withEmployees: true,
      );

      await provider.load();

      expect(provider.employees, hasLength(2));
    });

    test('a designation search goes to the server', () async {
      final repo = FakeMySalaryIncrementRepository();
      final provider = SalaryIncrementFormProvider(
        repository: repo,
        companyId: 1,
      );
      await provider.load();

      await provider.searchDesignations('senior');

      expect(repo.optionQueries.last['designation_search'], 'senior');
      expect(provider.designations.single.label, 'Senior Engineer');
    });

    test('another company starts the lists over', () async {
      final repo = FakeMySalaryIncrementRepository();
      final provider = SalaryIncrementFormProvider(
        repository: repo,
        companyId: 1,
      );
      await provider.load();

      await provider.setCompany(2);

      expect(repo.optionQueries.last['company_id'], 2);
    });

    test('loads the current salary, for an employee or for oneself', () async {
      final repo = FakeSalaryIncrementManagementRepository();
      final provider = SalaryIncrementFormProvider(
        repository: repo,
        companyId: 1,
        withEmployees: true,
      );

      await provider.loadCurrentSalary(employeeId: 'TCL001');

      expect(provider.currentSalaryStatus, DataUiStatus.loaded);
      expect(provider.currentSalary!.amount, 40000);
      expect(repo.salaryQueries, ['TCL001']);

      provider.clearCurrentSalary();
      expect(provider.currentSalary, isNull);

      await provider.loadCurrentSalary();
      expect(repo.salaryQueries.last, isNull);
    });

    test('an employee with no salary structure is an error', () async {
      final repo = FakeMySalaryIncrementRepository()
        ..salaryError = apiError('No active salary structure found');
      final provider = SalaryIncrementFormProvider(
        repository: repo,
        companyId: 1,
      );

      await provider.loadCurrentSalary();

      expect(provider.currentSalaryStatus, DataUiStatus.error);
      expect(provider.currentSalaryError, 'No active salary structure found');
    });
  });
}
