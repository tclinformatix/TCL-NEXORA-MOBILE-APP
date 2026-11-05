import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/payroll_disbursement_settings_models.dart';
import 'package:nexora/providers/payrollProviders/attendance_pay_preview_provider.dart';
import 'package:nexora/providers/payrollProviders/attendance_pay_rule_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_disbursement_settings_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_settings_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/payroll_settings_fixtures.dart';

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
  group('PayrollSettingsProvider', () {
    test('selects the first company and loads its settings', () async {
      final repo = FakePayrollSettingsRepository();
      final provider = PayrollSettingsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 7);
      expect(provider.selectedCompany?.name, 'Tanvir Constructions');
      expect(provider.settingsStatus, DataUiStatus.loaded);
      expect(provider.settings?.id, 5);
      expect(provider.frequencyChoices['MONTHLY'], 'Monthly');
      expect(repo.settingsRequests, [7]);
    });

    test(
      'a company without settings is the empty state, not an error',
      () async {
        final repo = FakePayrollSettingsRepository(byCompany: {});
        final provider = PayrollSettingsProvider(repository: repo);

        await provider.fetchUtils();

        expect(provider.settingsStatus, DataUiStatus.empty);
        expect(provider.settings, isNull);
        expect(provider.settingsError, isNull);
      },
    );

    test('switching company loads that company\'s settings', () async {
      final repo = FakePayrollSettingsRepository(
        byCompany: {7: payrollSettings()},
      );
      final provider = PayrollSettingsProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectCompany(8);

      expect(provider.selectedCompanyId, 8);
      expect(repo.settingsRequests, [7, 8]);
      expect(provider.settingsStatus, DataUiStatus.empty);
      expect(provider.settings, isNull);
    });

    test('choosing the same company again asks for nothing', () async {
      final repo = FakePayrollSettingsRepository();
      final provider = PayrollSettingsProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectCompany(7);

      expect(repo.settingsRequests, [7]);
    });

    test('a failed utils call reports the message and loads nothing', () async {
      final repo = FakePayrollSettingsRepository()
        ..utilsError = apiError('Not allowed');
      final provider = PayrollSettingsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(repo.settingsRequests, isEmpty);
    });

    test('a failed settings call is a settings error', () async {
      final repo = FakePayrollSettingsRepository()
        ..settingsError = apiError('Company ID is required');
      final provider = PayrollSettingsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.settingsStatus, DataUiStatus.error);
      expect(provider.settingsError, 'Company ID is required');
    });

    test('reset forgets the company and the settings', () async {
      final provider = PayrollSettingsProvider(
        repository: FakePayrollSettingsRepository(),
      );
      await provider.fetchUtils();

      provider.resetDataAndState();

      expect(provider.utilsStatus, DataUiStatus.initial);
      expect(provider.selectedCompanyId, isNull);
      expect(provider.settings, isNull);
      expect(provider.permissionStatus, DataUiStatus.initial);
    });

    testWidgets('create sends the body and then shows what the server holds', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakePayrollSettingsRepository(byCompany: {});
      final provider = PayrollSettingsProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createSettings({
        'company': 7,
        'currency': 'USD',
      });
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.created.single['currency'], 'USD');
      expect(provider.settingsStatus, DataUiStatus.loaded);
      expect(provider.settings?.currency, 'USD');
    });

    testWidgets('update goes to the record\'s id with the whole body', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakePayrollSettingsRepository();
      final provider = PayrollSettingsProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.updateSettings({
        'company': 7,
        'currency': 'USD',
      });
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.updated.single.id, '5');
      expect(repo.updated.single.data, {'company': 7, 'currency': 'USD'});
      expect(provider.settings?.currency, 'USD');
    });

    testWidgets('a failed update keeps showing the saved settings', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakePayrollSettingsRepository()
        ..mutationError = apiError('Pay period end day must be after start');
      final provider = PayrollSettingsProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.updateSettings({'company': 7});
      await _settleToasts(tester);

      expect(ok, isFalse);
      expect(provider.settingsStatus, DataUiStatus.loaded);
      expect(provider.settings?.currency, 'BDT');
      expect(repo.updated, isEmpty);
    });

    testWidgets('reset deletes the record and the company is unconfigured', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakePayrollSettingsRepository();
      final provider = PayrollSettingsProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.deleteSettings();
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.deleted, ['5']);
      expect(provider.settingsStatus, DataUiStatus.empty);
    });

    test('update with nothing loaded does nothing', () async {
      final repo = FakePayrollSettingsRepository(byCompany: {});
      final provider = PayrollSettingsProvider(repository: repo);

      expect(await provider.deleteSettings(), isFalse);
      expect(repo.deleted, isEmpty);
    });
  });

  group('PayrollDisbursementSettingsProvider', () {
    test('loads the defaults, the layouts and both account lists', () async {
      final provider = PayrollDisbursementSettingsProvider(
        repository: FakePayrollDisbursementSettingsRepository(),
      );

      await provider.load(7);

      expect(provider.settingsStatus, DataUiStatus.loaded);
      expect(provider.settings?.defaultPaymentMethod, 'BANK');
      expect(provider.templates.single.label, 'Standard Letter (default)');
      expect(provider.bankAccounts.map((a) => a.id), ['bank-1', 'bank-2']);
      expect(provider.bankAccountsStatus, DataUiStatus.loaded);
      expect(provider.cashAccounts.single.id, 'cash-1');
    });

    test('a layout list that fails does not block the form', () async {
      final provider = PayrollDisbursementSettingsProvider(
        repository: FakePayrollDisbursementSettingsRepository()
          ..templatesError = apiError('No layouts for you'),
      );

      await provider.load(7);

      expect(provider.settingsStatus, DataUiStatus.loaded);
      expect(provider.templates, isEmpty);
      expect(provider.templatesError, 'No layouts for you');
    });

    test('a refused bank account list is shown, not fatal', () async {
      final provider = PayrollDisbursementSettingsProvider(
        repository: FakePayrollDisbursementSettingsRepository()
          ..bankAccountsError = apiError('You do not have permission'),
      );

      await provider.load(7);

      expect(provider.settingsStatus, DataUiStatus.loaded);
      expect(provider.bankAccountsStatus, DataUiStatus.error);
      expect(provider.bankAccountsError, 'You do not have permission');
      expect(provider.cashAccountsStatus, DataUiStatus.loaded);
    });

    test('a failed read is an error the form can retry', () async {
      final provider = PayrollDisbursementSettingsProvider(
        repository: FakePayrollDisbursementSettingsRepository()
          ..settingsError = apiError('Company ID is required'),
      );

      await provider.load(7);

      expect(provider.settingsStatus, DataUiStatus.error);
      expect(provider.settingsError, 'Company ID is required');
      expect(provider.bankAccounts, isEmpty);
    });

    testWidgets('an unconfigured company is created, with the company added', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakePayrollDisbursementSettingsRepository(
        settings: PayrollDisbursementSettingsModel.fromJson(
          disbursementSettingsJson(id: null, method: 'PER_EMPLOYEE'),
        ),
      );
      final provider = PayrollDisbursementSettingsProvider(repository: repo);
      await provider.load(7);

      final ok = await provider.save({'default_payment_method': 'CASH'});
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.saved.single.id, isNull);
      expect(repo.saved.single.body, {
        'company': 7,
        'default_payment_method': 'CASH',
      });
      expect(provider.settings?.id, 99);
    });

    testWidgets('a configured company is updated by the id the read gave', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakePayrollDisbursementSettingsRepository();
      final provider = PayrollDisbursementSettingsProvider(repository: repo);
      await provider.load(7);

      final ok = await provider.save({'default_payment_method': 'CHEQUE'});
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.saved.single.id, 3);
      expect(provider.settings?.defaultPaymentMethod, 'CHEQUE');
    });

    testWidgets('a refused save leaves the form to try again', (tester) async {
      await _withToasts(tester);
      final repo = FakePayrollDisbursementSettingsRepository()
        ..saveError = apiError('Malformed pattern');
      final provider = PayrollDisbursementSettingsProvider(repository: repo);
      await provider.load(7);

      final ok = await provider.save({'bank_advice_ref_pattern': '{x'});
      await _settleToasts(tester);

      expect(ok, isFalse);
      expect(provider.saving, isFalse);
      expect(
        provider.settings?.bankAdviceRefPattern,
        '{company_short}/{serial:04d}',
      );
    });
  });

  group('AttendancePayRuleProvider', () {
    test(
      'opens on the first company and loads its rules and pickers',
      () async {
        final repo = FakeAttendancePayRuleRepository();
        final provider = AttendancePayRuleProvider(repository: repo);

        await provider.fetchUtils();

        expect(provider.selectedCompanyId, 7);
        expect(provider.listStatus, DataUiStatus.loaded);
        expect(provider.rules.map((r) => r.id), [1, 2, 3]);
        expect(provider.statusChoices['late'], 'Late');
        expect(provider.locationOptions.items.map((o) => o.id), [4, 5]);
        expect(provider.departmentOptions.items.map((o) => o.id), [11, 12]);
        expect(repo.ruleQueries.single['company_id'], 7);
        expect(repo.ruleQueries.single['status'], isNull);
      },
    );

    test('opens on the company the settings screen was on', () async {
      final repo = FakeAttendancePayRuleRepository();
      final provider = AttendancePayRuleProvider(repository: repo);

      await provider.fetchUtils(preferredCompanyId: 8);

      expect(provider.selectedCompanyId, 8);
      expect(repo.ruleQueries.single['company_id'], 8);
    });

    test('a company the user cannot see falls back to the first', () async {
      final repo = FakeAttendancePayRuleRepository();
      final provider = AttendancePayRuleProvider(repository: repo);

      await provider.fetchUtils(preferredCompanyId: 99);

      expect(provider.selectedCompanyId, 7);
    });

    test('no rules is the empty state, not an error', () async {
      final provider = AttendancePayRuleProvider(
        repository: FakeAttendancePayRuleRepository(rules: []),
      );

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
      expect(provider.rules, isEmpty);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('a failed list call is a list error', () async {
      final provider = AttendancePayRuleProvider(
        repository: FakeAttendancePayRuleRepository()
          ..rulesError = apiError('company_id is required'),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'company_id is required');
    });

    test('each filter is sent with the list request', () async {
      final repo = FakeAttendancePayRuleRepository();
      final provider = AttendancePayRuleProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectStatus('late');
      await provider.selectLocation(4);
      await provider.selectDepartment(11);
      await provider.selectActive(false);
      await provider.handleSearch('  half ');

      expect(repo.ruleQueries.last, {
        'company_id': 7,
        'status': 'late',
        'location_id': 4,
        'department_id': 11,
        'is_active': false,
        'search': 'half',
      });
      expect(provider.hasActiveFilters, isTrue);
    });

    test('picking what is already picked asks for nothing', () async {
      final repo = FakeAttendancePayRuleRepository();
      final provider = AttendancePayRuleProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectStatus('late');
      final asked = repo.ruleQueries.length;

      await provider.selectStatus('late');
      await provider.selectLocation(null);
      await provider.handleSearch('   ');

      expect(repo.ruleQueries.length, asked);
    });

    test(
      'a new company drops the location and department filters only',
      () async {
        final repo = FakeAttendancePayRuleRepository();
        final provider = AttendancePayRuleProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectStatus('late');
        await provider.selectLocation(4);
        await provider.selectDepartment(11);

        await provider.selectCompany(8);

        expect(provider.selectedLocationId, isNull);
        expect(provider.selectedDepartmentId, isNull);
        expect(provider.selectedStatus, 'late');
        expect(repo.ruleQueries.last['company_id'], 8);
        expect(repo.ruleQueries.last['location_id'], isNull);
      },
    );

    test(
      'reset clears every filter and goes back to the first company',
      () async {
        final repo = FakeAttendancePayRuleRepository();
        final provider = AttendancePayRuleProvider(repository: repo);
        await provider.fetchUtils(preferredCompanyId: 8);
        await provider.selectStatus('late');
        await provider.handleSearch('half');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedStatus, isNull);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.ruleQueries.last, {
          'company_id': 7,
          'status': null,
          'location_id': null,
          'department_id': null,
          'is_active': null,
          'search': null,
        });
      },
    );

    test('searching a picker asks the server and replaces its list', () async {
      final repo = FakeAttendancePayRuleRepository();
      final provider = AttendancePayRuleProvider(repository: repo);
      await provider.fetchUtils();

      await provider.searchLocations('Head');

      expect(repo.locationSearches, ['Head']);
      expect(provider.locationOptions.items.map((o) => o.label), [
        'Head Office',
      ]);
    });

    testWidgets('create sends the body and refreshes the list', (tester) async {
      await _withToasts(tester);
      final repo = FakeAttendancePayRuleRepository();
      final provider = AttendancePayRuleProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createRule({'company': 7, 'status': 'absent'});
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.created.single, {'company': 7, 'status': 'absent'});
      expect(provider.rules.length, 4);
      expect(repo.ruleQueries.length, 2);
    });

    testWidgets('a refused create keeps the list as it was', (tester) async {
      await _withToasts(tester);
      final repo = FakeAttendancePayRuleRepository()
        ..mutationError = apiError('A rule for this status already exists');
      final provider = AttendancePayRuleProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createRule({'company': 7});
      await _settleToasts(tester);

      expect(ok, isFalse);
      expect(repo.created, isEmpty);
      expect(repo.ruleQueries.length, 1);
    });

    testWidgets('update and delete go by the rule\'s id', (tester) async {
      await _withToasts(tester);
      final repo = FakeAttendancePayRuleRepository();
      final provider = AttendancePayRuleProvider(repository: repo);
      await provider.fetchUtils();

      expect(await provider.updateRule(2, {'is_active': false}), isTrue);
      expect(await provider.deleteRule(3), isTrue);
      await _settleToasts(tester);

      expect(repo.updated.single.id, '2');
      expect(repo.updated.single.data, {'is_active': false});
      expect(repo.deleted, ['3']);
      expect(provider.rules.map((r) => r.id), [1, 2]);
    });
  });

  group('AttendancePayPreviewProvider', () {
    AttendancePayPreviewProvider build(FakeAttendancePayRuleRepository repo) =>
        AttendancePayPreviewProvider(repository: repo, companyId: 7);

    test('loads both pickers', () async {
      final provider = build(FakeAttendancePayRuleRepository());

      await provider.loadOptions();

      expect(provider.optionsStatus, DataUiStatus.loaded);
      expect(provider.employees.items.single.employeeId, 'TCL10125');
      expect(provider.payPeriods.items.single.name, 'October 2026');
    });

    test('cannot run until an employee and a pay period are chosen', () async {
      final repo = FakeAttendancePayRuleRepository();
      final provider = build(repo);
      await provider.loadOptions();
      expect(provider.canRun, isFalse);

      provider.selectEmployee('TCL10125');
      expect(provider.canRun, isFalse);
      await provider.run();
      expect(repo.previews, isEmpty);

      provider.selectPayPeriod(21);
      expect(provider.canRun, isTrue);
    });

    test('runs the dry run and keeps the result', () async {
      final repo = FakeAttendancePayRuleRepository();
      final provider = build(repo);
      provider
        ..selectEmployee('TCL10125')
        ..selectPayPeriod(21);

      await provider.run();

      expect(repo.previews.single, (employeeId: 'TCL10125', payPeriodId: 21));
      expect(provider.resultStatus, DataUiStatus.loaded);
      expect(provider.result?.total, 1666.67);
    });

    test(
      'changing the selection drops the result it no longer answers',
      () async {
        final provider = build(FakeAttendancePayRuleRepository());
        provider
          ..selectEmployee('TCL10125')
          ..selectPayPeriod(21);
        await provider.run();

        provider.selectPayPeriod(22);

        expect(provider.result, isNull);
        expect(provider.resultStatus, DataUiStatus.initial);
      },
    );

    test('a refusal is shown with the backend\'s reason', () async {
      final provider = build(
        FakeAttendancePayRuleRepository()
          ..previewError = apiError(
            'This employee has no salary structure covering that pay period.',
          ),
      );
      provider
        ..selectEmployee('TCL10125')
        ..selectPayPeriod(21);

      await provider.run();

      expect(provider.resultStatus, DataUiStatus.error);
      expect(
        provider.resultError,
        'This employee has no salary structure covering that pay period.',
      );
      expect(provider.result, isNull);
    });
  });
}
