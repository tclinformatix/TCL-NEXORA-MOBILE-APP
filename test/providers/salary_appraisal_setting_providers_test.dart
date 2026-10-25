import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAppraisal/salary_appraisal_models.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_employee_picker_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_setting_details_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_setting_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/salary_appraisal_fixtures.dart';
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
    test('a setting list row reads the fields it is sent', () {
      final setting = SalaryAppraisalSettingModel.fromJson(
        settingJson(policy: '7.50', date: 15, month: 3, skipCount: 2),
      );

      expect(setting.companyId, 1);
      expect(setting.policy, 7.5);
      expect(setting.date, 15);
      expect(setting.monthName, 'March');
      expect(setting.skipEmployeesCount, 2);
    });

    test('the details name every exempted employee', () {
      final detail = SalaryAppraisalSettingDetailModel.fromJson({
        'id': 5,
        'company': 1,
        'company_details': {'id': 1, 'name': 'Tanvir Constructions'},
        'policy': '5.00',
        'date': 1,
        'month': 7,
        'skip_employees': ['TCL001', 'TCL002'],
        'skip_employees_details': [
          exemptedJson('TCL001', 'Amina Rahman'),
          exemptedJson('TCL002', ''),
        ],
      });

      expect(detail.company?.name, 'Tanvir Constructions');
      expect(detail.skipEmployeeCodes, ['TCL001', 'TCL002']);
      // An employee the backend could not name falls back to the code.
      expect(detail.skipEmployees.last.displayName, 'TCL002');
    });

    test('the exempted search matches the name or the code', () {
      const employee = SalaryAppraisalExemptedEmployee(
        employeeId: 'TCL001',
        fullName: 'Amina Rahman',
      );

      expect(employee.matches('amina'), isTrue);
      expect(employee.matches('tcl0'), isTrue);
      expect(employee.matches('  '), isTrue);
      expect(employee.matches('bilal'), isFalse);
    });

    test('February has 28 days, the way the backend counts it', () {
      expect(salaryAppraisalDaysInMonth(2), 28);
      expect(salaryAppraisalDaysInMonth(4), 30);
      expect(salaryAppraisalDaysInMonth(12), 31);
      expect(salaryAppraisalMonthName(13), '—');
    });
  });

  group('SalaryAppraisalSettingProvider', () {
    test('selects the first company and loads its settings', () async {
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 1);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.settings.single.id, 5);
      expect(repo.listCompanyQueries, [1]);
    });

    test('changing company reloads for that company', () async {
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectCompany(2);

      expect(repo.listCompanyQueries, [1, 2]);
      await provider.resetFilters();
      expect(provider.selectedCompanyId, 1);
    });

    test('a company with no setting is an empty list', () async {
      final repo = FakeSalaryAppraisalSettingRepository(settings: []);
      final provider = SalaryAppraisalSettingProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed list is an error with the backend message', () async {
      final repo = FakeSalaryAppraisalSettingRepository()
        ..listError = apiError('Company ID is required');
      final provider = SalaryAppraisalSettingProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    testWidgets('creating returns the new id and reloads page one', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingProvider(repository: repo);
      await provider.fetchUtils();

      final id = await provider.createSetting({
        'company': 2,
        'policy': '4.00',
        'date': 1,
        'month': 1,
        'skip_employees': <String>[],
      });

      expect(id, 9);
      expect(repo.created.single['company'], 2);
      // The list follows the company the setting was made for.
      expect(provider.selectedCompanyId, 2);
      expect(repo.listCompanyQueries.last, 2);
      await _settleToasts(tester);
    });

    testWidgets('a refused create returns null and keeps the list', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingProvider(repository: repo);
      await provider.fetchUtils();
      repo.mutationError = apiError('Settings already exist for this company.');

      final id = await provider.createSetting({'company': 1});

      expect(id, isNull);
      expect(repo.listCompanyQueries, [1]);
      await _settleToasts(tester);
    });
  });

  group('SalaryAppraisalSettingDetailsProvider', () {
    test('loads the setting with its exempted employees', () async {
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.allExempted, hasLength(4));
    });

    test('the search is local and keeps the backend order', () async {
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      provider.setExemptSearch('tcl00');
      expect(provider.exemptedEmployees, hasLength(4));

      provider.setExemptSearch('bilal');
      expect(provider.exemptedEmployees.map((e) => e.employeeId), ['TCL002']);
      expect(provider.exemptFiltered, isTrue);
      // The search never reaches the server.
      expect(repo.detailRequests, [5]);
    });

    testWidgets('adding sends the whole list, old and new', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      final ok = await provider.addExemptedEmployees(
        5,
        employeeCodes: ['TCL005', 'TCL001'],
      );

      expect(ok, isTrue);
      // TCL001 is already exempted: it is not repeated (the backend refuses a
      // repeat).
      expect(repo.updated.single.data, {
        'skip_employees': ['TCL001', 'TCL002', 'TCL003', 'TCL004', 'TCL005'],
      });
      expect(provider.allExempted, hasLength(5));
      await _settleToasts(tester);
    });

    testWidgets('removing sends what is left', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      final ok = await provider.removeExemptedEmployees(
        5,
        employeeCodes: ['TCL002', 'TCL003'],
      );

      expect(ok, isTrue);
      expect(repo.updated.single.data, {
        'skip_employees': ['TCL001', 'TCL004'],
      });
      await _settleToasts(tester);
    });

    testWidgets('a refused update leaves the list as it was', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);
      repo.mutationError = apiError('Employees TCL009 do not belong.');

      final ok = await provider.removeExemptedEmployees(
        5,
        employeeCodes: ['TCL001'],
      );

      expect(ok, isFalse);
      expect(provider.allExempted, hasLength(4));
      await _settleToasts(tester);
    });

    test('removal selection starts with everyone selected', () async {
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      provider.startRemovalSelection();

      expect(provider.isSelectionMode, isTrue);
      expect(provider.selectedCount, 4);
      expect(provider.allExemptedSelected, isTrue);

      provider.toggleSelection('TCL001');
      expect(provider.allExemptedSelected, isFalse);
      expect(provider.selectedEmployees.map((e) => e.employeeId), [
        'TCL002',
        'TCL003',
        'TCL004',
      ]);

      provider.toggleSelectAllExempted();
      expect(provider.allExemptedSelected, isTrue);
      provider.toggleSelectAllExempted();
      expect(provider.selectedCount, 0);

      provider.cancelRemovalSelection();
      expect(provider.isSelectionMode, isFalse);
    });

    test('the selection spans the search, not just what it shows', () async {
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);
      provider.setExemptSearch('amina');

      provider.startRemovalSelection();

      expect(provider.exemptedEmployees, hasLength(1));
      expect(provider.selectedCount, 4);
    });

    test('nobody exempted means no selection mode', () async {
      final repo = FakeSalaryAppraisalSettingRepository(
        detail: settingDetail(exempted: const []),
      );
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      provider.startRemovalSelection();

      expect(provider.isSelectionMode, isFalse);
    });

    testWidgets('a successful removal ends selection mode', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);
      provider.startRemovalSelection();

      await provider.removeExemptedEmployees(
        5,
        employeeCodes: ['TCL001', 'TCL002', 'TCL003', 'TCL004'],
      );

      expect(provider.isSelectionMode, isFalse);
      expect(provider.allExempted, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a failed removal keeps the selection', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);
      provider.startRemovalSelection();
      repo.mutationError = apiError('Nope');

      await provider.removeExemptedEmployees(5, employeeCodes: ['TCL001']);

      expect(provider.isSelectionMode, isTrue);
      expect(provider.selectedCount, 4);
      await _settleToasts(tester);
    });

    testWidgets('editing the policy sends only the schedule fields', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      await provider.updateSetting(5, {
        'policy': '6.00',
        'date': 2,
        'month': 8,
      });

      expect(repo.updated.single.data.containsKey('skip_employees'), isFalse);
      await _settleToasts(tester);
    });

    testWidgets('deleting reports the backend refusal', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryAppraisalSettingRepository()
        ..mutationError = apiError(
          'Cannot delete settings that salary increment requests belong to.',
        );
      final provider = SalaryAppraisalSettingDetailsProvider(repository: repo);

      expect(await provider.deleteSetting(5), isFalse);
      repo.mutationError = null;
      expect(await provider.deleteSetting(5), isTrue);
      expect(repo.deleted, [5]);
      await _settleToasts(tester);
    });
  });

  group('SalaryAppraisalEmployeePickerProvider', () {
    test('loads a company\'s employees and searches on the server', () async {
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalEmployeePickerProvider(
        repository: repo,
        companyId: 1,
      );

      await provider.load();
      expect(provider.employees, hasLength(4));

      await provider.search('eshita');
      expect(provider.employees.map((e) => e.employeeId), ['TCL005']);
      expect(repo.employeeQueries.last.search, 'eshita');
    });

    test('another company starts the list over', () async {
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalEmployeePickerProvider(
        repository: repo,
        companyId: 1,
      );
      await provider.load();

      await provider.setCompany(2);

      expect(repo.employeeQueries.last.companyId, 2);
    });

    test('without a company nothing is requested', () async {
      final repo = FakeSalaryAppraisalSettingRepository();
      final provider = SalaryAppraisalEmployeePickerProvider(repository: repo);

      await provider.load();

      expect(repo.employeeQueries, isEmpty);
    });
  });
}
