import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/payroll_cost_center_models.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';
import 'package:nexora/models/payroll/payroll_run_models.dart';
import 'package:nexora/models/payroll/payroll_run_simulation_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/bank_advice_generate_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_cost_center_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_run_details_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_run_form_providers.dart';
import 'package:nexora/providers/payrollProviders/payroll_run_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_run_repository.dart';
import 'package:nexora/repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bank_advice_fixtures.dart' show FeatureGatedPermissions;
import '../helpers/my_advance_fixtures.dart' show FakeAuthProvider;
import '../helpers/payroll_run_fixtures.dart';

/// A tree with toasts and a permissions provider, and the context to run the
/// permission checks with.
Future<BuildContext> _pumpApp(
  WidgetTester tester, {
  Set<String> denied = const {},
  Set<String> deniedFeatures = const {},
}) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FeatureGatedPermissions(
            denied: denied,
            deniedFeatures: deniedFeatures,
          ),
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

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// Lets the fake repository's answers land. Microtasks only, so it works
/// under a widget test's fake clock too (a real timer would never fire there).
Future<void> _flush() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.value();
  }
}

PayrollRunProvider _listProvider(
  FakePayrollRunRepository repo, [
  FakePayrollCostCenterRepository? costCenters,
]) => PayrollRunProvider(
  repository: repo,
  costCenterRepository: costCenters ?? FakePayrollCostCenterRepository(),
);

void main() {
  group('PayrollRunPermissions', () {
    testWidgets('paying is granted by either feature', (tester) async {
      final context = await _pumpApp(
        tester,
        deniedFeatures: {PermissionFeature.payrollDisbursement},
      );
      final permissions = PayrollRunPermissions();
      await permissions.check(context, forceRefresh: true);

      expect(permissions.view, isTrue);
      expect(permissions.markAsPay, isTrue);
      expect(permissions.disbursementMarkAsPay, isFalse);
      expect(permissions.canPay, isTrue);
      expect(permissions.canGenerateAdvice, isTrue);
    });

    testWidgets('a denied action is off, and the rest stay on', (tester) async {
      final context = await _pumpApp(
        tester,
        denied: {PermissionAction.simulate, PermissionAction.finalize},
      );
      final permissions = PayrollRunPermissions();
      await permissions.check(context, forceRefresh: true);

      expect(permissions.simulate, isFalse);
      expect(permissions.finalize, isFalse);
      expect(permissions.calculate, isTrue);
      expect(permissions.canExport, isTrue);
    });
  });

  group('PayrollRunProvider', () {
    test(
      'selects the first company and loads list, totals and options',
      () async {
        final repo = FakePayrollRunRepository();
        final provider = _listProvider(repo);

        await provider.fetchUtils();

        expect(provider.utilsStatus, DataUiStatus.loaded);
        expect(provider.selectedCompanyId, 7);
        expect(provider.runs, hasLength(3));
        expect(provider.filterLocations, hasLength(2));
        expect(provider.filterPayPeriods, hasLength(2));
        expect(provider.summary!.totalCount, 3);
        expect(provider.summary!.stage('APPROVED').net, 900000);
        expect(repo.listQueries.single['company_id'], 7);
      },
    );

    test(
      'a pay period filter brings its dates, and clearing drops them',
      () async {
        final repo = FakePayrollRunRepository();
        final provider = _listProvider(repo);
        await provider.fetchUtils();

        await provider.selectPayPeriod(32);
        expect(provider.startDate, DateTime(2026, 2, 1));
        expect(provider.endDate, DateTime(2026, 2, 28));
        expect(repo.listQueries.last['pay_period_id'], 32);
        expect(repo.listQueries.last['start_date'], '2026-02-01');
        expect(repo.listQueries.last['end_date'], '2026-02-28');
        expect(provider.activeFilterCount, 3);

        await provider.selectPayPeriod(null);
        expect(provider.startDate, isNull);
        expect(provider.endDate, isNull);
        expect(provider.activeFilterCount, 0);
      },
    );

    test(
      'a pipeline stage toggles the status filter without new totals',
      () async {
        final repo = FakePayrollRunRepository();
        final provider = _listProvider(repo);
        await provider.fetchUtils();
        final summaries = repo.summaryQueries.length;

        await provider.toggleStatus('APPROVED');
        expect(provider.selectedStatus, 'APPROVED');
        expect(provider.runs.single.runName, 'February Payroll');
        expect(repo.summaryQueries.length, summaries);

        await provider.toggleStatus('APPROVED');
        expect(provider.selectedStatus, isNull);
        expect(provider.runs, hasLength(3));
      },
    );

    test('changing company clears every filter', () async {
      final repo = FakePayrollRunRepository();
      final provider = _listProvider(repo);
      await provider.fetchUtils();
      await provider.selectLocation(2);
      await provider.selectStatus('PAID');

      await provider.selectCompany(8);

      expect(provider.selectedLocationId, isNull);
      expect(provider.selectedStatus, isNull);
      expect(repo.listQueries.last['company_id'], 8);
    });

    test(
      'counts the unassigned employees, and survives ERP being away',
      () async {
        final costCenters = FakePayrollCostCenterRepository(
          unassigned: const [
            PayrollCoverageEmployee(employeeId: 'E1'),
            PayrollCoverageEmployee(employeeId: 'E2'),
          ],
        );
        final provider = _listProvider(FakePayrollRunRepository(), costCenters);
        await provider.fetchUtils();
        expect(provider.unassignedCostCenterCount, 2);

        costCenters.failure = runApiError('ERP unreachable', statusCode: 502);
        await provider.refreshAccountingStatus();
        expect(provider.unassignedCostCenterCount, 0);
        expect(provider.listStatus, DataUiStatus.loaded);
      },
    );

    test('a failed list keeps the filters usable', () async {
      final repo = FakePayrollRunRepository()..failing.add('fetchRuns');
      final provider = _listProvider(repo);
      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'fetchRuns failed');
    });

    testWidgets('create answers the new id and reloads', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository();
      final provider = _listProvider(repo);
      await provider.fetchUtils();
      final loads = repo.listQueries.length;

      final id = await provider.createRun({'run_name': 'New'});

      expect(id, 99);
      expect(repo.created.single['run_name'], 'New');
      expect(repo.listQueries.length, loads + 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create answers null', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository()..failing.add('createRun');
      final provider = _listProvider(repo);
      await provider.fetchUtils();

      expect(await provider.createRun({'run_name': 'New'}), isNull);
      await _settleToasts(tester);
    });

    testWidgets('delete removes the row', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository();
      final provider = _listProvider(repo);
      await provider.fetchUtils();

      expect(await provider.deleteRun(3), isTrue);
      expect(provider.runs.map((r) => r.id), [2, 1]);
      await _settleToasts(tester);
    });

    testWidgets('exports the pay period summary', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository();
      final provider = _listProvider(repo);
      await provider.fetchUtils();

      final ok = await provider.exportPayPeriodSummary(
        payPeriodId: 31,
        systemGenerated: true,
        format: TaxExportFormat.excel,
      );

      expect(ok, isTrue);
      expect(
        repo.exportUrls.single,
        'summary?company=7&pay_period=31&system_generated=true&type=excel',
      );
      expect(provider.exportingFormat, isNull);
      await _settleToasts(tester);
    });
  });

  group('PayrollRunEmployeeSelection', () {
    Future<(PayrollRunEmployeeSelection, FakePayrollRunRepository)>
    ready() async {
      final repo = FakePayrollRunRepository();
      final selection = PayrollRunEmployeeSelection(
        repository: repo,
        companyId: 7,
      );
      selection.setScope(payPeriodId: 31, locations: payrollRunLocations);
      await _flush();
      return (selection, repo);
    }

    test('is not ready until both a period and a location are picked', () {
      final selection = PayrollRunEmployeeSelection(
        repository: FakePayrollRunRepository(),
        companyId: 7,
      );
      expect(selection.isReady, isFalse);
      selection.setScope(payPeriodId: 31, locations: const []);
      expect(selection.isReady, isFalse);
    });

    test('loads the eligible and the excluded lists', () async {
      final (selection, _) = await ready();
      expect(selection.includedEmployeeIds, ['EMP-001', 'EMP-002']);
      expect(selection.visibleExcluded.single.employeeId, 'EMP-003');
      expect(selection.visibleExcludedCount, 1);
    });

    test('excluding an eligible employee moves them, with a reason', () async {
      final (selection, _) = await ready();
      selection.exclude(selection.allIncluded.first);

      expect(selection.includedEmployeeIds, ['EMP-002']);
      final moved = selection.visibleExcluded.firstWhere(
        (e) => e.employeeId == 'EMP-001',
      );
      expect(moved.excludedReason, 'Removed from this run by you');
      expect(selection.visibleExcludedCount, 2);

      selection.include(moved);
      expect(selection.includedEmployeeIds, ['EMP-001', 'EMP-002']);
      expect(selection.visibleExcludedCount, 1);
    });

    test('including an excluded employee marks them manually added', () async {
      final (selection, _) = await ready();
      selection.include(selection.visibleExcluded.single);

      expect(selection.includedEmployeeIds, ['EMP-001', 'EMP-002', 'EMP-003']);
      expect(selection.allIncluded.last.manuallyIncluded, isTrue);
      expect(selection.manuallyIncludedCount, 1);
      expect(selection.visibleExcluded, isEmpty);
      expect(selection.visibleExcludedCount, 0);
    });

    test('bulk moves act on the rows shown', () async {
      final (selection, _) = await ready();
      selection.setIncludedSearch('anika');
      selection.excludeAllShown();
      expect(selection.includedEmployeeIds, ['EMP-002']);

      selection.setIncludedSearch('');
      selection.includeAllShown();
      expect(selection.includedEmployeeIds.toSet(), {
        'EMP-001',
        'EMP-002',
        'EMP-003',
      });
    });

    test('the location filter narrows each list its own way', () async {
      final (selection, repo) = await ready();
      selection.toggleIncludedLocation(2);
      expect(selection.filteredIncluded.single.employeeId, 'EMP-002');
      // Still everyone: a filter only changes what is shown.
      expect(selection.includedEmployeeIds, hasLength(2));

      await selection.toggleExcludedLocation(1);
      expect(repo.excludedLocationQueries.last, [1]);
    });

    test('a new scope drops every manual move', () async {
      final (selection, _) = await ready();
      selection.exclude(selection.allIncluded.first);
      selection.setScope(payPeriodId: 32, locations: payrollRunLocations);
      await _flush();
      expect(selection.includedEmployeeIds, ['EMP-001', 'EMP-002']);
    });
  });

  group('PayrollRunScopeForm', () {
    test('loads options and feeds the selection from the picks', () async {
      final repo = FakePayrollRunRepository();
      final form = PayrollRunScopeForm(repository: repo, companyId: 7);
      await form.loadOptions();

      expect(form.locationOptions, hasLength(2));
      form.toggleLocation(payrollRunLocations.first);
      expect(form.selection.isReady, isFalse);
      form.selectPayPeriod(31);
      expect(form.selection.isReady, isTrue);
      expect(form.selectedLocationIds, [1]);

      form.setAllLocations(true);
      expect(form.selectedLocationIds, [1, 2]);
      form.setAllLocations(false);
      expect(form.selectedLocationIds, isEmpty);
      form.dispose();
    });

    test('a preset pay period is kept', () {
      final form = PayrollRunScopeForm(
        repository: FakePayrollRunRepository(),
        companyId: 7,
      );
      form.presetPayPeriod(payrollRunPayPeriods.last);
      expect(form.payPeriodId, 32);
      form.dispose();
    });
  });

  group('PayrollRunSimulationProvider', () {
    Future<(PayrollRunSimulationProvider, FakePayrollRunRepository)>
    ready() async {
      final repo = FakePayrollRunRepository();
      final provider = PayrollRunSimulationProvider(
        repository: repo,
        companyId: 7,
      );
      await provider.form.loadOptions();
      provider.form.selectPayPeriod(31);
      provider.form.toggleLocation(payrollRunLocations.first);
      await _flush();
      return (provider, repo);
    }

    test('cannot run without a selection', () {
      final provider = PayrollRunSimulationProvider(
        repository: FakePayrollRunRepository(),
        companyId: 7,
      );
      expect(provider.canSimulate, isFalse);
      provider.dispose();
    });

    testWidgets('runs, goes stale when the options change, and saves', (
      tester,
    ) async {
      await _pumpApp(tester);
      final (provider, repo) = await ready();
      expect(provider.canSimulate, isTrue);

      await provider.simulate();
      expect(provider.result!.records, hasLength(2));
      expect(provider.isStale, isFalse);
      expect(repo.simulated.single['employees'], ['EMP-001', 'EMP-002']);
      expect(repo.simulated.single['location'], [1]);

      provider.setOption((o) => o.includeLoans = false);
      expect(provider.isStale, isTrue);
      expect(await provider.save(name: 'Jan', notes: ''), isFalse);

      provider.setOption((o) => o.includeLoans = true);
      expect(provider.isStale, isFalse);
      expect(await provider.save(name: ' Jan ', notes: 'n'), isTrue);
      expect(provider.savedName, 'Jan');
      expect(repo.savedSimulations.single['name'], 'Jan');
      expect(
        repo.savedSimulations.single['expected_total_net_pay'],
        '78000.00',
      );
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('the rebate list only holds people the run would pay', (
      tester,
    ) async {
      await _pumpApp(tester);
      final (provider, _) = await ready();
      provider.setAllRebateEmployees(true);
      expect(provider.options.rebateEmployeeIds, {'EMP-001', 'EMP-002'});

      provider.form.selection.exclude(provider.form.selection.allIncluded[0]);
      expect(provider.options.rebateEmployeeIds, {'EMP-002'});
      expect(provider.payload['apply_rebate_for_employees'], ['EMP-002']);

      provider.setOption((o) => o.overrideRebateRequirement = false);
      expect(provider.payload['apply_rebate_for_employees'], isEmpty);
      provider.dispose();
    });

    testWidgets('a failed run reports instead of keeping a result', (
      tester,
    ) async {
      await _pumpApp(tester);
      final (provider, repo) = await ready();
      repo.failing.add('simulate');
      await provider.simulate();
      expect(provider.result, isNull);
      expect(provider.simulateError, 'simulate failed');
      provider.dispose();
    });

    testWidgets('opens and deletes a saved simulation', (tester) async {
      await _pumpApp(tester);
      final (provider, repo) = await ready();
      repo.simulations = [
        const PayrollSimulationRow(id: 70, name: 'Saved one'),
      ];
      await provider.ensureHistory();
      expect(provider.history.single.name, 'Saved one');

      await provider.openSaved(70);
      expect(provider.viewing!.id, 70);

      expect(await provider.deleteSaved(70), isTrue);
      expect(provider.viewing, isNull);
      expect(provider.history, isEmpty);
      provider.dispose();
      await _settleToasts(tester);
    });
  });

  group('PayrollRunDetailsProvider', () {
    PayrollRunDetailsProvider make(FakePayrollRunRepository repo) =>
        PayrollRunDetailsProvider(repository: repo, runId: 5);

    test('loads the run and everything beside it', () async {
      final repo = FakePayrollRunRepository();
      final provider = make(repo);
      await provider.load();

      expect(provider.details!.runName, 'January Payroll');
      expect(provider.vouchersStatus, DataUiStatus.loaded);
      expect(provider.advicesStatus, DataUiStatus.empty);
      expect(
        repo.calls,
        containsAll([
          'fetchVouchers',
          'fetchAdvices',
          'fetchErpReadiness',
          'fetchCoverage',
          'fetchSkips',
          'fetchSyncIssues',
          'fetchEmergencyRecords',
        ]),
      );
      provider.dispose();
    });

    test('a failed secondary read does not fail the page', () async {
      final repo = FakePayrollRunRepository()
        ..failing.addAll(['fetchVouchers', 'fetchCoverage', 'fetchSkips']);
      final provider = make(repo);
      await provider.load();

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.vouchers, isNull);
      expect(provider.coverage, isNull);
      expect(provider.skips, isNull);
      provider.dispose();
    });

    test('a draft is not checked for cost centres or changed inputs', () async {
      final repo = FakePayrollRunRepository(
        detailJson: payrollRunDetailJson(status: 'DRAFT'),
      );
      final provider = make(repo);
      await provider.load();

      expect(repo.calls, isNot(contains('fetchCoverage')));
      expect(repo.calls, isNot(contains('fetchSyncIssues')));
      provider.dispose();
    });

    test('a failed first load is the error view', () async {
      final repo = FakePayrollRunRepository()..failing.add('fetchDetails');
      final provider = make(repo);
      await provider.load();
      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.details, isNull);
      provider.dispose();
    });

    test('the voucher tile reports the worst news first', () async {
      final repo = FakePayrollRunRepository();
      final provider = make(repo);
      String money(num v) => v.toStringAsFixed(0);

      await provider.load();
      expect(provider.voucherSummary(money).value, 'None');

      repo.vouchers = PayrollRunVouchers.fromJson({
        'accrual': {'voucher_no': 'JV-1', 'status': 'SUBMITTED'},
        'awaiting_posting_count': 1,
        'total_awaiting_posting': '500',
      });
      await provider.fetchVouchers();
      expect(provider.voucherSummary(money).value, '1 pending');
      expect(provider.voucherSummary(money).tone, 'warning');

      repo.vouchers = PayrollRunVouchers.fromJson({
        'accrual': {'voucher_no': 'JV-1', 'status': 'POSTED'},
        'total_posted': '900',
      });
      await provider.fetchVouchers();
      expect(provider.voucherSummary(money).value, '1 posted');

      repo.vouchers = PayrollRunVouchers.fromJson({
        'accrual': {'status': 'FAILED'},
        'has_failure': true,
      });
      await provider.fetchVouchers();
      expect(provider.voucherSummary(money).tone, 'danger');
      provider.dispose();
    });

    test('ERP readiness blocks only on an explicit no', () async {
      final repo = FakePayrollRunRepository();
      final provider = make(repo);
      await provider.load();
      expect(provider.cannotDisburse, isFalse);

      repo.readiness = const PayrollErpReadiness(
        disbursementReady: false,
        blockers: ['No bank account mapped.'],
      );
      await provider.fetchReadiness();
      expect(provider.cannotDisburse, isTrue);
      expect(provider.disbursementBlockers, ['No bank account mapped.']);
      provider.dispose();
    });

    testWidgets('calculate keeps the run-level notices and reloads', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository()
        ..calculationResult = const PayrollRunCalculationResult(
          skipped: ['EMP-9 skipped'],
          warnings: ['Mess sheet not finalized'],
        );
      final provider = make(repo);
      await provider.load();

      final ok = await provider.calculate(
        PayrollRunCalculationOptions(skipLoanEmployeeIds: {'EMP-002'}),
        isRecalculate: true,
      );

      expect(ok, isTrue);
      expect(provider.calculationNotices, ['Mess sheet not finalized']);
      expect(repo.calculated.single['skip_loans_for_employees'], ['EMP-002']);
      expect(repo.calls.where((c) => c == 'fetchDetails').length, 2);

      provider.dismissCalculationNotices();
      expect(provider.calculationNotices, isEmpty);
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('a refused finalize re-reads the cost-centre coverage', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository()..failing.add('finalize');
      final provider = make(repo);
      await provider.load();
      final before = repo.calls.where((c) => c == 'fetchCoverage').length;

      expect(await provider.finalize(), isFalse);
      expect(repo.calls.where((c) => c == 'fetchCoverage').length, before + 1);
      expect(provider.details!.status, 'CALCULATED');
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('finalize moves the run on', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository();
      final provider = make(repo);
      await provider.load();

      expect(await provider.finalize(), isTrue);
      expect(provider.details!.status, 'FINALIZED');
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('update re-sends the scope with the new name', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository();
      final provider = make(repo);
      await provider.load();

      await provider.updateRun(runName: 'Renamed', notes: '');

      expect(repo.updated.single, {
        'company': 7,
        'location': [1, 2],
        'pay_period': 31,
        'run_name': 'Renamed',
        'notes': '',
      });
      expect(provider.details!.runName, 'Renamed');
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('dismissing a skip sends the mode and reloads them', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository()
        ..skips = const PayrollCalculationSkips(
          skipCount: 1,
          skips: [PayrollCalculationSkip(id: 4, employeeName: 'A')],
        );
      final provider = make(repo);
      await provider.load();
      expect(provider.skips!.skipCount, 1);

      await provider.dismissSkip(4, snooze: true);

      expect(repo.calls, contains('dismissSkip:snooze'));
      expect(provider.skips!.isEmpty, isTrue);
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('recalculates only the records that would pick something up', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository()
        ..syncIssues = const PayrollSyncIssues(
          issueCount: 2,
          employeeCount: 2,
          employees: [
            PayrollSyncEmployee(
              employeeId: 'E1',
              payrollRecordId: 91,
              recalculable: true,
            ),
            PayrollSyncEmployee(employeeId: 'E2', payrollRecordId: 92),
          ],
        );
      final provider = make(repo);
      await provider.load();

      expect(await provider.recalculateAffected(), isTrue);
      expect(repo.calls, contains('recalculateRecords:91'));
      expect(provider.syncIssues!.isEmpty, isTrue);
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('exports a run report with what was chosen', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayrollRunRepository();
      final provider = make(repo);
      await provider.load();

      final file = await provider.exportRun(
        type: PayrollRunExportType.payroll,
        format: TaxExportFormat.pdf,
        systemGenerated: false,
        locationIds: const [1],
        excludeEmployeeIds: const ['EMP-002'],
      );

      expect(file, isNotNull);
      expect(
        repo.exportUrls.single,
        'payroll?run=5&locations=1&employee_ids=&exclude=EMP-002'
        '&compare=&type=pdf',
      );
      provider.dispose();
      await _settleToasts(tester);
    });

    test('polls a processing run until it settles', () async {
      final repo = FakePayrollRunRepository(
        detailJson: payrollRunDetailJson(status: 'PROCESSING'),
      );
      final provider = PayrollRunDetailsProvider(
        repository: repo,
        runId: 5,
        pollInterval: const Duration(milliseconds: 20),
      );
      await provider.load();
      expect(provider.actionsLocked, isTrue);

      repo.detailJson = payrollRunDetailJson();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(provider.details!.isCalculating, isFalse);
      expect(provider.actionsLocked, isFalse);
      final reads = repo.calls.where((c) => c == 'fetchDetails').length;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(repo.calls.where((c) => c == 'fetchDetails').length, reads);
      provider.dispose();
    });
  });

  group('PayrollCostCenterProvider', () {
    const unassigned = [
      PayrollCoverageEmployee(
        employeeId: 'E1',
        employeeName: 'Anika',
        reason: 'NO_COST_CENTER',
      ),
      PayrollCoverageEmployee(employeeId: 'E2', employeeName: 'Babul'),
    ];

    testWidgets('assigns the chosen employees and reports who is left', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakePayrollCostCenterRepository(unassigned: unassigned);
      final provider = PayrollCostCenterProvider(
        repository: repo,
        companyId: 7,
      );
      await provider.loadUnassigned();
      expect(provider.employees, hasLength(2));

      provider.select('E1', 'cc-1');
      expect(provider.chosenCount, 1);
      expect(await provider.submit(), 1);

      expect(repo.assigned.single.single, {
        'employee': 'E1',
        'cost_center': 'cc-1',
        'assignment_reason': 'NO_COST_CENTER',
      });
      expect(provider.employees.single.employeeId, 'E2');
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('one centre can be applied to everyone shown', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayrollCostCenterRepository(unassigned: unassigned);
      final provider = PayrollCostCenterProvider(
        repository: repo,
        companyId: 7,
      );
      await provider.loadUnassigned();

      provider.applyToAll('cc-2', provider.filteredEmployees(''));
      expect(await provider.submit(), 0);
      expect(repo.assigned.single, hasLength(2));
      expect(repo.assigned.single.last['assignment_reason'], 'MANUAL_OVERRIDE');
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('submitting nothing is refused locally', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayrollCostCenterRepository(unassigned: unassigned);
      final provider = PayrollCostCenterProvider(
        repository: repo,
        companyId: 7,
      );
      await provider.loadUnassigned();
      expect(await provider.submit(), isNull);
      expect(repo.assigned, isEmpty);
      provider.dispose();
      await _settleToasts(tester);
    });

    test(
      'a run\'s own leavers are added, unless ERP never received them',
      () async {
        final provider = PayrollCostCenterProvider(
          repository: FakePayrollCostCenterRepository(unassigned: unassigned),
          companyId: 7,
          extraEmployees: const [
            PayrollCoverageEmployee(employeeId: 'E1'),
            PayrollCoverageEmployee(employeeId: 'E9', employeeName: 'Leaver'),
            PayrollCoverageEmployee(
              employeeId: 'E8',
              reason: 'EMPLOYEE_NOT_SYNCED',
            ),
          ],
        );
        await provider.loadUnassigned();
        expect(provider.employees.map((e) => e.employeeId), ['E9', 'E1', 'E2']);
        provider.dispose();
      },
    );

    testWidgets('changes and removes an assignment', (tester) async {
      await _pumpApp(tester);
      const row = PayrollCostCenterAssignment(
        id: 'a1',
        employeeId: 'E5',
        costCenterId: 'cc-1',
      );
      final repo = FakePayrollCostCenterRepository(assignments: const [row]);
      final provider = PayrollCostCenterProvider(
        repository: repo,
        companyId: 7,
      );
      await provider.ensureAssignments();

      expect(await provider.changeAssignment(row, 'cc-1'), isFalse);
      expect(await provider.changeAssignment(row, 'cc-2'), isTrue);
      expect(repo.changed.single, ('a1', 'cc-2'));

      expect(await provider.removeAssignment(row), 0);
      expect(provider.assignments, isEmpty);
      provider.dispose();
      await _settleToasts(tester);
    });
  });

  group('BankAdviceGenerateProvider', () {
    Future<(BankAdviceGenerateProvider, FakeBankAdviceGenerateRepository)>
    ready({
      Set<String>? initialSelection,
      Map<String, String> amounts = const {},
      bool offerIssue = false,
      FakeBankAdviceGenerateRepository? repository,
    }) async {
      final repo = repository ?? FakeBankAdviceGenerateRepository();
      final provider = BankAdviceGenerateProvider(
        repository: repo,
        runId: 5,
        companyId: 7,
        initialSelection: initialSelection,
        amounts: amounts,
        offerIssue: offerIssue,
      );
      await provider.load();
      return (provider, repo);
    }

    test(
      'ticks the clean rows and shows the flagged ones with reasons',
      () async {
        final (provider, _) = await ready();
        expect(provider.selectedCount, 2);
        expect(provider.selectedTotal, 78000);
        // Flagged people are visible before anything is raised, not discovered
        // as warnings afterwards — and every location opens expanded.
        expect(provider.showFlagged, isTrue);
        expect(provider.visible, hasLength(4));
        expect(provider.flaggedCount, 2);
        expect(provider.byLocation.keys, [1, 2]);
        expect(provider.isExpanded(1), isTrue);
        expect(provider.isExpanded(2), isTrue);
        expect(provider.defaultAccount!.bankName, 'Trust Bank Ltd');
        expect(provider.defaultLayoutId, 3);

        provider.setShowFlagged(false);
        expect(provider.visible.map((e) => e.employeeId), [
          'EMP-001',
          'EMP-002',
        ]);
      },
    );

    test('raised from a batch it opens ticked on exactly that batch', () async {
      final (provider, _) = await ready(
        // EMP-003 has no bank account (refused outright); EMP-004 is only
        // flagged; EMP-002 is clean but not in the batch.
        initialSelection: {'EMP-001', 'EMP-003', 'EMP-004'},
      );

      expect(provider.isSelected('EMP-001'), isTrue);
      expect(provider.isSelected('EMP-002'), isFalse);
      expect(provider.isSelected('EMP-003'), isFalse);
      expect(provider.isSelected('EMP-004'), isTrue);
      expect(provider.selectedCount, 2);
    });

    test('a part-payment is shown and totalled as the part', () async {
      final (provider, _) = await ready(amounts: {'EMP-001': '20000.00'});
      final anika = provider.employees.first;
      final babul = provider.employees[1];

      expect(provider.isPartLine(anika), isTrue);
      expect(provider.amountFor(anika), 20000);
      expect(provider.isPartLine(babul), isFalse);
      expect(provider.amountFor(babul), 36000);
      expect(provider.selectedTotal, 20000 + 36000);

      // Taken off the letter, it is no longer a part-payment line.
      provider.toggleEmployee(anika);
      expect(provider.isPartLine(anika), isFalse);
      expect(provider.selectedTotal, 36000);
    });

    test('a refused row can never be ticked; a flagged one can', () async {
      final (provider, _) = await ready();
      provider.setShowFlagged(true);
      final blocked = provider.employees[2];
      final flagged = provider.employees[3];

      provider.toggleEmployee(blocked);
      expect(provider.isSelected(blocked.employeeId), isFalse);
      provider.toggleEmployee(flagged);
      expect(provider.isSelected(flagged.employeeId), isTrue);

      provider.deselectAllVisible();
      expect(provider.selectedCount, 0);
      provider.selectAllVisible();
      expect(provider.selectedCount, 3);
    });

    test('someone approved as cash stays off, even from a batch', () async {
      final repo = FakeBankAdviceGenerateRepository()
        ..eligibility = adviceEligibilityWithCashJson();
      final provider = BankAdviceGenerateProvider(
        repository: repo,
        runId: 10,
        companyId: 7,
        initialSelection: {'EMP-001', 'EMP-002'},
      );
      addTearDown(provider.dispose);
      await provider.load();

      final cash = provider.employees[1];
      expect(provider.isSelected('EMP-002'), isFalse);
      provider.toggleEmployee(cash);
      provider.selectAllVisible();
      expect(provider.isSelected('EMP-002'), isFalse);
      expect(provider.isSelected('EMP-001'), isTrue);
    });

    test('a location ticks and clears its tickable rows', () async {
      final (provider, _) = await ready();
      provider.setShowFlagged(true);
      final plant = provider.byLocation[2]!;
      expect(provider.locationState(plant), isTrue);
      expect(provider.tickableIn(plant), 1);

      provider.toggleLocation(plant);
      expect(provider.locationState(plant), isFalse);

      final office = provider.byLocation[1]!;
      expect(provider.locationState(office), isNull);
      provider.toggleLocation(office);
      expect(provider.locationState(office), isTrue);
    });

    testWidgets('needs a bank and someone ticked, then sends the codes', (
      tester,
    ) async {
      await _pumpApp(tester);
      final (provider, repo) = await ready();

      expect(await provider.generate({'bank_name': ' '}), isNull);
      expect(repo.generated, isEmpty);

      final advice = await provider.generate({'bank_name': 'Trust Bank Ltd'});
      expect(advice!.referenceNo, 'TBL/2026/01');
      expect(repo.generated.single['payroll_run_id'], 5);
      expect(repo.generated.single['employee_ids'], ['EMP-001', 'EMP-002']);
      // A whole-salary letter names no amounts, and is not issued unasked.
      expect(repo.generated.single.containsKey('amounts'), isFalse);
      expect(repo.issued, isEmpty);
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('sends the part-payments of the people on the letter only', (
      tester,
    ) async {
      await _pumpApp(tester);
      final (provider, repo) = await ready(
        amounts: {'EMP-001': '20000.00', 'EMP-002': '10000.00'},
      );
      provider.toggleEmployee(provider.employees[1]); // EMP-002 comes off

      await provider.generate({'bank_name': 'Trust Bank Ltd'});

      expect(repo.generated.single['employee_ids'], ['EMP-001']);
      expect(repo.generated.single['amounts'], {'EMP-001': '20000.00'});
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('"Issue now" raises the letter and then issues it', (
      tester,
    ) async {
      await _pumpApp(tester);
      final (provider, repo) = await ready(offerIssue: true);
      expect(provider.issueNow, isTrue);

      final advice = await provider.generate({'bank_name': 'Trust Bank Ltd'});

      expect(advice!.id, 40);
      expect(repo.issued, [40]);
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('turned off, the letter stays a draft', (tester) async {
      await _pumpApp(tester);
      final (provider, repo) = await ready(offerIssue: true);
      provider.setIssueNow(false);

      final advice = await provider.generate({'bank_name': 'Trust Bank Ltd'});

      expect(advice, isNotNull);
      expect(repo.issued, isEmpty);
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('not offered, nothing is issued even if the switch is on', (
      tester,
    ) async {
      await _pumpApp(tester);
      final (provider, repo) = await ready();

      await provider.generate({'bank_name': 'Trust Bank Ltd'});

      expect(provider.issueNow, isTrue);
      expect(repo.issued, isEmpty);
      provider.dispose();
      await _settleToasts(tester);
    });

    testWidgets('a refused issue still leaves the raised letter', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakeBankAdviceGenerateRepository()
        ..issueFailure = runApiError('You may not issue letters.');
      final (provider, _) = await ready(offerIssue: true, repository: repo);

      final advice = await provider.generate({'bank_name': 'Trust Bank Ltd'});

      // Raised and usable: a draft is issued when it is paid.
      expect(advice!.referenceNo, 'TBL/2026/01');
      expect(repo.generated, hasLength(1));
      expect(repo.issued, isEmpty);
      provider.dispose();
      await _settleToasts(tester);
    });
  });
}
