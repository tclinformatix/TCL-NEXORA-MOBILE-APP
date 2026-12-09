// Asset details, accounting configuration, attendance records and leave
// management, through the app's own providers and repositories, on sample
// data and on a failing server.
import 'package:nexora/models/accounting/configuration/accounting_config_fiscal_models.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fxrate_model.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_model.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_details_provider.dart';
import 'package:nexora/providers/attendanceProviders/attendance_record_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_leave_management_provider.dart';

import '../helpers/provider_world.dart';

void main() {
  providerTest(
    'asset details: the asset and its readings, fuel, work and plans',
    (w, backend) async {
      final p = w.read<AssetDetailsProvider>();
      p.resetDataAndState(companyId: 'c-1', assetId: 'A1');
      await w.attempt(
        () => p.checkActionPermissions(context: w.context, forceRefresh: true),
      );
      await w.attempt(() => p.fetchAssetDetails(id: 'A1', force: true));
      await w.attempt(p.fetchUtils);
      await w.attempt(() => p.fetchUtilsForModal('c-1', categoryId: 'K1'));
      await w.attempt(() => p.updateAsset('A1', {'name': 'Excavator'}));
      await w.attempt(() => p.changeAssetStatus('A1', 'ACTIVE'));
      await w.attempt(() => p.fetchHistoryById(id: 'A1', force: true));

      await w.attempt(() => p.fetchMeterReadings(page: 1, search: 'x'));
      await w.attempt(() => p.createMeterReading({'reading': 10}));
      await w.attempt(() => p.updateMeterReading(1, {'reading': 11}));
      await w.attempt(() => p.deleteMeterReading('1'));
      await w.attempt(() => p.fetchMeterHistoryById(id: '1', force: true));
      await w.attempt(() => p.fetchMeterUtilsForModal('c-1'));
      await w.attempt(() => p.fetchMeterDetailById('1'));
      for (final go in [
        p.goMeterNext,
        p.goMeterLast,
        p.goMeterPrevious,
        p.goMeterFirst,
      ]) {
        await w.attempt(go);
      }
      await w.attempt(() => p.goMeterToPage(2));
      await w.attempt(() => p.changeMeterPageSize(50));

      await w.attempt(() => p.fetchFuelLogs(page: 1, search: 'x'));
      await w.attempt(() => p.createFuelLog({'quantity': 10}));
      await w.attempt(() => p.updateFuelLog(1, {'quantity': 11}));
      await w.attempt(() => p.deleteFuelLog('1'));
      await w.attempt(() => p.fetchFuelHistoryById(id: '1', force: true));
      await w.attempt(() => p.fetchFuelUtilsForModal('c-1'));
      await w.attempt(() => p.fetchFuelDetailById('1'));
      for (final go in [
        p.goFuelNext,
        p.goFuelLast,
        p.goFuelPrevious,
        p.goFuelFirst,
      ]) {
        await w.attempt(go);
      }
      await w.attempt(() => p.goFuelToPage(2));
      await w.attempt(() => p.changeFuelPageSize(50));

      await w.attempt(() => p.fetchWorkLogs(page: 1, search: 'x'));
      await w.attempt(() => p.createWorkLog({'hours': 4}));
      await w.attempt(() => p.updateWorkLog(1, {'hours': 5}));
      await w.attempt(() => p.deleteWorkLog('1'));
      await w.attempt(() => p.fetchWorkHistoryById(id: '1', force: true));
      await w.attempt(
        () => p.fetchWorkUtilsForModal(companyId: 'c-1', assetId: 1),
      );
      await w.attempt(() => p.fetchWorkDetailById(1));
      await w.attempt(() => p.fetchWorkRelatedMeterReading(1));
      await w.attempt(() => p.fetchWorkRelatedFuelLog(1));
      for (final go in [
        p.goWorkNext,
        p.goWorkLast,
        p.goWorkPrevious,
        p.goWorkFirst,
      ]) {
        await w.attempt(go);
      }
      await w.attempt(() => p.goWorkToPage(2));
      await w.attempt(() => p.changeWorkPageSize(50));

      await w.attempt(() => p.fetchMaintenancePlans(page: 1, search: 'x'));
      await w.attempt(() => p.createMaintenancePlan({'name': 'Oil change'}));
      await w.attempt(() => p.updateMaintenancePlan(1, {'name': 'Oil change'}));
      await w.attempt(() => p.deleteMaintenancePlan('1'));
      await w.attempt(() => p.fetchPlanHistoryById(id: '1', force: true));
      await w.attempt(() => p.fetchPlanUtilsForModal(companyId: 'c-1'));
      await w.attempt(() => p.fetchPlanDetailById(1));
      for (final go in [
        p.goPlanNext,
        p.goPlanLast,
        p.goPlanPrevious,
        p.goPlanFirst,
      ]) {
        await w.attempt(go);
      }
      await w.attempt(() => p.goPlanToPage(2));
      await w.attempt(() => p.changePlanPageSize(50));
      p.resetDataAndState();
    },
  );

  providerTest(
    'accounting configuration: currencies, FX rates, fiscal years and periods',
    (w, backend) async {
      final p = w.read<AccountingConfigurationProvider>();
      p.setPermissions(
        viewPermission: true,
        createPermission: true,
        editPermission: true,
        deletePermission: true,
        auditViewPermission: true,
      );
      p.setHasViewPermission(true);
      p.setHasCreatePermission(true);
      p.setHasEditPermission(true);
      p.setHasDeletePermission(true);
      p.setHasAuditViewPermission(true);
      for (final tab in [0, 1, 2, 3, 4]) {
        p.updateTabIndex(tab);
      }
      await w.attempt(() => p.fetchUtils(force: true));
      await w.attempt(() => p.selectCompany('c-1'));
      await w.attempt(p.fetchCurrencies);
      await w.attempt(p.fetchFxRates);
      await w.attempt(p.fetchFiscalYears);
      await w.attempt(p.fetchFiscalPeriods);

      final currency = CurrencyModel.fromJson(const {
        'id': 1,
        'company': 'c-1',
        'code': 'BDT',
        'name': 'Taka',
        'symbol': '৳',
        'precision': 2,
      });
      p.setSelectedCurrencyFilter(currency);
      p.setSelectedCurrencyFilter(null);
      await w.attempt(() => p.createCurrency(currency: currency));
      await w.attempt(
        () => p.updateCurrency(existing: currency, currency: currency),
      );
      await w.attempt(() => p.deleteCurrency(1));

      final fx = FxRateModel.fromJson(const {
        'id': 'fx-1',
        'from_currency': 1,
        'to_currency': 2,
        'from_currency_code': 'USD',
        'to_currency_code': 'BDT',
        'rate': '121.5',
        'date': '2026-12-01',
        'company': 'c-1',
      });
      await w.attempt(() => p.createFxRate(fxRate: fx));
      await w.attempt(
        () => p.updateFxRate(fxRateUuid: 'fx-1', oldRate: 121.5, newRate: 122),
      );
      await w.attempt(() => p.deleteFxRate('fx-1'));

      final start = DateTime(2026, 7, 1);
      final end = DateTime(2027, 6, 30);
      await w.attempt(
        () => p.createFiscalYear(
          companyUuid: 'c-1',
          startDate: start,
          endDate: end,
          isActive: true,
          isClosed: false,
        ),
      );
      await w.attempt(
        () => p.updateFiscalYear(
          fiscalYearId: 'fy-1',
          startDate: start,
          endDate: end,
          isActive: true,
          isClosed: false,
        ),
      );
      await w.attempt(() => p.deleteFiscalYear(fiscalYearId: 'fy-1'));
      await w.attempt(
        () => p.createFiscalPeriod(
          companyUuid: 'c-1',
          fiscalYearUuid: 'fy-1',
          startDate: start,
          endDate: DateTime(2026, 7, 31),
          name: 'July',
          status: FiscalPeriodStatus.values.first,
        ),
      );
      await w.attempt(() => p.deleteFiscalPeriod(fiscalPeriodUuid: 'fp-1'));

      await w.attempt(() => p.fetchConfig(primaryKey: 'cfg-1'));
      final config = AccountingConfig.fromJson(const {
        'id': 'cfg-1',
        'company': 'c-1',
        'company_name': 'Tanvir Constructions',
      });
      await w.attempt(() => p.createConfig(config: config));
      await w.attempt(
        () => p.updateConfig(primaryKey: 'cfg-1', newConfig: config),
      );
      await w.attempt(() => p.deleteConfig(primaryKey: 'cfg-1'));

      await w.attempt(() => p.fetchHistoryById(id: 'cfg-1', force: true));
      await w.attempt(
        () => p.fetchCurrencyHistoryById(currencyId: '1', force: true),
      );
      await w.attempt(
        () => p.fetchFxRateHistoryById(fxRateId: 'fx-1', force: true),
      );
      await w.attempt(
        () => p.fetchFiscalYearHistoryById(fiscalYearId: 'fy-1', force: true),
      );
      await w.attempt(
        () =>
            p.fetchFiscalPeriodHistoryById(fiscalPeriodId: 'fp-1', force: true),
      );
      p.historyByIdError();
      p.clearHistoryById();
    },
  );

  providerTest('attendance records: filters, reports, locks and sync', (
    w,
    backend,
  ) async {
    final p = w.read<AttendanceRecordProvider>();
    await w.attempt(
      () => p.checkActionPermissions(context: w.context, forceRefresh: true),
    );
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectLocation(1));
    await w.attempt(() => p.searchFilterLocations('Dhaka'));
    await w.attempt(p.loadMoreFilterLocations);
    await w.attempt(() => p.selectDepartment(1));
    await w.attempt(() => p.searchFilterDepartments('Eng'));
    await w.attempt(p.loadMoreFilterDepartments);
    await w.attempt(() => p.selectStatus('present'));
    await w.attempt(() => p.selectDate(DateTime(2026, 12, 1)));
    await w.attempt(() => p.handleSearch('Rahim'));
    await w.attempt(p.clearSearch);
    await w.attempt(() => p.fetchRecords(page: 1));
    for (final go in [
      p.goToNextPage,
      p.goToLastPage,
      p.goToPreviousPage,
      p.goToFirstPage,
    ]) {
      await w.attempt(go);
    }
    await w.attempt(() => p.jumpToPage(2));
    await w.attempt(() => p.changePageSize(50));
    await w.attempt(() => p.fetchAttendanceAnalytics(force: true));

    p.setAttendanceReportCompanyId(1);
    p.setAttendanceReportEmployeeId('TCL-0001');
    p.setAttendanceReportDate(DateTime(2026, 12, 1));
    p.setAttendanceReportDateFrom(DateTime(2026, 11, 1));
    p.setAttendanceReportDateTo(DateTime(2026, 11, 30));
    final day = DateTime(2026, 12, 1);
    await w.attempt(
      () => p.fetchDailyReport(companyId: 1, employeeId: 'TCL-0001', date: day),
    );
    await w.attempt(
      () => p.fetchPeriodReport(
        companyId: 1,
        employeeId: 'TCL-0001',
        date: day,
        monthly: true,
      ),
    );
    await w.attempt(
      () => p.fetchPeriodReport(
        companyId: 1,
        employeeId: 'TCL-0001',
        date: day,
        monthly: false,
      ),
    );
    await w.attempt(
      () => p.fetchEmployeeDailyReport(
        companyId: 1,
        employeeId: 'TCL-0001',
        date: day,
      ),
    );
    await w.attempt(
      () => p.fetchEmployeePeriodReport(
        companyId: 1,
        employeeId: 'TCL-0001',
        date: day,
        monthly: true,
      ),
    );
    await w.attempt(() => p.fetchRecordDetail(1));
    await w.attempt(
      () => p.saveAttendanceDays(
        companyId: 1,
        employeeId: 'TCL-0001',
        remarks: 'Corrected',
        rows: const [
          {'date': '2026-12-01', 'status': 'present'},
        ],
      ),
    );

    final from = DateTime(2026, 11, 1);
    final to = DateTime(2026, 11, 30);
    await w.attempt(() => p.lockAttendance(startDate: from, endDate: to));
    await w.attempt(() => p.unlockAttendance(startDate: from, endDate: to));
    await w.attempt(
      () => p.syncBiotime(startDate: from, endDate: to, locationId: 1),
    );
    await w.attempt(p.fetchIngestHealth);
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    p.clearHistoryById();
    await w.attempt(p.resetFilters);
    p.restoreNavigationState(const {'page': 2, 'search': 'R'});
    p.resetDataAndState();
  });

  providerTest(
    'leave management: filters, selection, bulk decisions and the create form',
    (w, backend) async {
      final p = w.read<EmployeeLeaveManagementProvider>();
      await w.attempt(
        () => p.checkActionPermissions(context: w.context, forceRefresh: true),
      );
      await w.attempt(() => p.fetchUtils(force: true));
      await w.attempt(() => p.selectCompany(1));
      await w.attempt(() => p.searchFilterLocations('Dhaka'));
      await w.attempt(p.loadMoreFilterLocations);
      await w.attempt(
        () => p.selectLocations([
          EmployeeLeaveLocationModel.fromJson(const {
            'id': 1,
            'name': 'Dhaka',
            'location_code': 'DHK',
          }),
        ]),
      );
      await w.attempt(() => p.searchFilterEmployees('Rahim'));
      await w.attempt(p.loadMoreFilterEmployees);
      await w.attempt(() => p.searchFilterLeavePolicies('Casual'));
      await w.attempt(p.loadMoreFilterLeavePolicies);
      await w.attempt(() => p.selectEmployee('TCL-0001'));
      await w.attempt(() => p.selectLeavePolicy(4));
      await w.attempt(() => p.selectStatus('pending'));
      await w.attempt(() => p.selectStartDate('2026-12-01'));
      await w.attempt(() => p.selectEndDate('2026-12-31'));
      await w.attempt(() => p.handleSearch('Rahim'));
      await w.attempt(p.clearSearch);
      await w.attempt(() => p.fetchLeaveRequests(page: 1));
      for (final go in [
        p.goToNextPage,
        p.goToLastPage,
        p.goToPreviousPage,
        p.goToFirstPage,
      ]) {
        await w.attempt(go);
      }
      await w.attempt(() => p.jumpToPage(2));
      await w.attempt(() => p.changePageSize(50));

      p.startBulkSelection();
      p.toggleSelectAll();
      for (final item in p.leaveRequests.take(2)) {
        p.isItemSelectable(item);
        p.toggleItemSelection(item);
        p.startSelectionMode(item);
      }
      p.toggleSelectAll();
      for (final action in EmployeeLeaveBulkAction.values) {
        await w.attempt(
          () => p.performBulkAction(action: action, comments: 'ok'),
        );
      }
      p.cancelSelectionMode();

      await w.attempt(() => p.fetchHistoryById(leaveRequestId: 1, force: true));
      p.clearHistory();
      await w.attempt(() => p.prepareExportLocations(1));
      await w.attempt(() => p.searchExportLocations('Dhaka'));
      await w.attempt(p.loadMoreExportLocations);

      await w.attempt(() => p.loadFormEmployees(companyId: 1));
      await w.attempt(
        () => p.searchFormEmployees(companyId: 1, query: 'Rahim'),
      );
      await w.attempt(() => p.loadMoreFormEmployees(companyId: 1));
      await w.attempt(
        () => p.fetchEligiblePolicies(companyId: 1, employeeId: 'TCL-0001'),
      );
      await w.attempt(
        () => p.fetchPolicyBreakdown(
          companyId: 1,
          leavePolicyId: 4,
          employeeId: 'TCL-0001',
        ),
      );
      p.clearPolicyBreakdown();
      await w.attempt(
        () => p.fetchPreview(
          leavePolicyId: 4,
          employeeId: 'TCL-0001',
          leaveStartDate: '2026-12-10',
          leaveEndDate: '2026-12-11',
        ),
      );
      p.clearPreview();
      await w.attempt(
        () => p.createLeaveRequest(
          employeeId: 'TCL-0001',
          leavePolicyId: 4,
          leaveStartDate: '2026-12-10',
          leaveEndDate: '2026-12-11',
          leaveReason: 'Family event',
        ),
      );
      p.resetFormState();
      await w.attempt(p.resetFilters);
      p.restoreNavigationState(const {'page': 2, 'search': 'R'});
      p.resetDataAndState();
    },
  );
}
