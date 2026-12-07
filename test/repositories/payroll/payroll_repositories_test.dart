import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_group_models.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_record_repository.dart';
import 'package:nexora/repositories/payrollRepositories/bank_advice_repository.dart';
import 'package:nexora/repositories/payrollRepositories/pay_period_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_cost_center_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_disbursement_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_group_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_run_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/repository_harness.dart';

DownloadManager _downloads(ApiService api) =>
    DownloadManager(dio: api.dio, notifications: QuietNotificationService());

const _list = <dynamic>[];

void main() {
  group('PayrollRecordRepository', () {
    testRepository<PayrollRecordRepository>(
      (api) => PayrollRecordRepository(apiService: api),
      [
        ApiCase(
          'fetchRuns',
          (r) => r.fetchRuns(page: 2, search: 'may'),
          method: 'GET',
          path: ApiEndpoints.payrollRunFetchAll,
          query: {'page': '2', 'page_size': '20', 'search': 'may'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchRecords',
          (r) => r.fetchRecords(7, search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.payrollRecordsFetchAll,
          query: {'payroll_run_id': '7', 'page': '1', 'search': 'ra'},
          ok: emptyPage,
        ),
      ],
    );
  });

  group('BankAdviceRepository', () {
    testRepository<BankAdviceRepository>(
      (api) => BankAdviceRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchCompanies',
          (r) => r.fetchCompanies(),
          method: 'GET',
          path: ApiEndpoints.bankAdviceCompanies,
          ok: {'companies': _list},
        ),
        ApiCase(
          'fetchAdvices',
          (r) =>
              r.fetchAdvices(companyId: 3, payrollRunId: 4, status: 'ISSUED'),
          method: 'GET',
          path: ApiEndpoints.bankAdviceList,
          query: {'company_id': '3', 'payroll_run_id': '4', 'status': 'ISSUED'},
          ok: _list,
        ),
        ApiCase(
          'fetchAdvice',
          (r) => r.fetchAdvice(5),
          method: 'GET',
          path: ApiEndpoints.bankAdviceDetail('5'),
        ),
        ApiCase(
          'issue',
          (r) => r.issue(5),
          method: 'POST',
          path: ApiEndpoints.bankAdviceIssue(5),
        ),
        ApiCase(
          'cancel',
          (r) => r.cancel(5),
          method: 'POST',
          path: ApiEndpoints.bankAdviceCancel(5),
        ),
        ApiCase(
          'deleteAdvice',
          (r) => r.deleteAdvice(5),
          method: 'DELETE',
          path: ApiEndpoints.bankAdviceDetail('5'),
        ),
        ApiCase(
          'fetchEligibleEmployees',
          (r) => r.fetchEligibleEmployees(4),
          method: 'GET',
          path: ApiEndpoints.bankAdviceEligibleEmployees,
          query: {'payroll_run_id': '4'},
        ),
        ApiCase(
          'fetchLayoutOptions',
          (r) => r.fetchLayoutOptions(3),
          method: 'GET',
          path: ApiEndpoints.bankAdviceTemplateOptions,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchErpBankAccounts',
          (r) => r.fetchErpBankAccounts(3, search: 'city'),
          method: 'GET',
          path: ApiEndpoints.bankAdviceErpBankAccounts,
          query: {'company_id': '3', 'search': 'city'},
          ok: _list,
        ),
        ApiCase(
          'generate',
          (r) => r.generate({'payroll_run': 4}),
          method: 'POST',
          path: ApiEndpoints.bankAdviceGenerate,
          body: {'payroll_run': 4},
        ),
        ApiCase(
          'fetchTemplates',
          (r) => r.fetchTemplates(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.bankAdviceTemplates,
          query: {'company_id': '3'},
          ok: _list,
        ),
        ApiCase(
          'fetchCatalogue',
          (r) => r.fetchCatalogue(),
          method: 'GET',
          path: ApiEndpoints.bankAdviceTemplatePlaceholders,
        ),
        ApiCase(
          'createTemplate',
          (r) => r.createTemplate({'name': 'City Bank'}),
          method: 'POST',
          path: ApiEndpoints.bankAdviceTemplates,
          body: {'name': 'City Bank'},
        ),
        ApiCase(
          'updateTemplate',
          (r) => r.updateTemplate(2, {'name': 'City Bank'}),
          method: 'PATCH',
          path: ApiEndpoints.bankAdviceTemplateDetail(2),
        ),
        ApiCase(
          'deleteTemplate',
          (r) => r.deleteTemplate(2),
          method: 'DELETE',
          path: ApiEndpoints.bankAdviceTemplateDetail(2),
        ),
        ApiCase(
          'setDefault',
          (r) => r.setDefault(2),
          method: 'POST',
          path: ApiEndpoints.bankAdviceTemplateSetDefault(2),
        ),
        ApiCase(
          'duplicate',
          (r) => r.duplicate(2),
          method: 'POST',
          path: ApiEndpoints.bankAdviceTemplateDuplicate(2),
        ),
        ApiCase(
          'previewDraft',
          (r) => r.previewDraft({'body': '{{name}}'}),
          method: 'POST',
          path: ApiEndpoints.bankAdviceTemplatePreviewDraft,
          body: {'body': '{{name}}'},
        ),
      ],
    );
  });

  group('PayPeriodRepository', () {
    testRepository<PayPeriodRepository>(
      (api) => PayPeriodRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.payPeriodUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchPayPeriods',
          (r) => r.fetchPayPeriods(companyId: 3, status: 'OPEN'),
          method: 'GET',
          path: ApiEndpoints.payPeriodFetch,
          query: {'company_id': '3', 'status': 'OPEN'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(5),
          method: 'GET',
          path: ApiEndpoints.payPeriodDetails('5'),
        ),
        ApiCase(
          'fetchDashboard',
          (r) => r.fetchDashboard(5),
          method: 'GET',
          path: ApiEndpoints.payPeriodDashboard('5'),
        ),
        ApiCase(
          'createPayPeriod',
          (r) => r.createPayPeriod({'name': 'Dec 2026'}),
          method: 'POST',
          path: ApiEndpoints.payPeriodCreate,
          body: {'name': 'Dec 2026'},
        ),
        ApiCase(
          'updatePayPeriod',
          (r) => r.updatePayPeriod(5, {'name': 'Dec 2026'}),
          method: 'PUT',
          path: ApiEndpoints.payPeriodUpdate('5'),
        ),
        ApiCase(
          'deletePayPeriod',
          (r) => r.deletePayPeriod(5),
          method: 'DELETE',
          path: ApiEndpoints.payPeriodDelete('5'),
        ),
        ApiCase(
          'generatePeriods',
          (r) => r.generatePeriods({'year': 2027}),
          method: 'POST',
          path: ApiEndpoints.payPeriodGenerate,
          body: {'year': 2027},
        ),
        ApiCase(
          'bulkStatusUpdate',
          (r) => r.bulkStatusUpdate(periodIds: [5, 6], status: 'CLOSED'),
          method: 'PATCH',
          path: ApiEndpoints.payPeriodBulkStatusUpdate,
          body: {
            'period_ids': [5, 6],
            'status': 'CLOSED',
          },
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(5),
          method: 'GET',
          path: ApiEndpoints.payPeriodHistoryById('5'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('PayrollCostCenterRepository', () {
    testRepository<PayrollCostCenterRepository>(
      (api) => PayrollCostCenterRepository(apiService: api),
      [
        ApiCase(
          'fetchUnassigned',
          (r) => r.fetchUnassigned(3),
          method: 'GET',
          path: ApiEndpoints.payrollCostCenterUnassigned,
          backend: BackendSource.erp,
          query: {'company_reference_id': '3'},
        ),
        ApiCase(
          'fetchAssignments',
          (r) => r.fetchAssignments(3),
          method: 'GET',
          path: ApiEndpoints.payrollCostCenterAssignments,
          backend: BackendSource.erp,
          query: {'company_reference_id': '3'},
          ok: _list,
        ),
        ApiCase(
          'bulkAssign',
          (r) => r.bulkAssign(
            erpCompanyId: 'C1',
            assignments: [
              {'location': 4},
            ],
          ),
          method: 'POST',
          path: ApiEndpoints.payrollCostCenterBulkAssign,
          backend: BackendSource.erp,
          body: {
            'company': 'C1',
            'assignments': [
              {'location': 4},
            ],
          },
        ),
        ApiCase(
          'updateAssignment',
          (r) => r.updateAssignment('A1', 'CC9'),
          method: 'PUT',
          path: ApiEndpoints.payrollCostCenterUpdateAssignment('A1'),
          body: {'cost_center': 'CC9'},
        ),
        ApiCase(
          'deactivateAssignment',
          (r) => r.deactivateAssignment('A1'),
          method: 'POST',
          path: ApiEndpoints.payrollCostCenterDeactivateAssignment('A1'),
        ),
      ],
    );
  });

  group('PayrollDisbursementRepository', () {
    testRepository<PayrollDisbursementRepository>(
      (api) => PayrollDisbursementRepository(apiService: api),
      [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopedUtils',
          (r) => r.fetchScopedUtils(
            companyId: 3,
            payPeriod: true,
            payPeriodSearch: 'oct',
          ),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementUtils,
          query: {
            'company_id': '3',
            'pay_period': 'true',
            'pay_period_search': 'oct',
          },
        ),
        ApiCase(
          'fetchRuns',
          (r) => r.fetchRuns(companyId: 3, payPeriodId: 5),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementRuns,
          query: {'company_id': '3', 'pay_period_id': '5'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchSummary',
          (r) => r.fetchSummary(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementSummary,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchSettings',
          (r) => r.fetchSettings(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementSettingsRead,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchRun',
          (r) => r.fetchRun(4),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementRun('4'),
        ),
        ApiCase(
          'fetchEmergencyRecords',
          (r) => r.fetchEmergencyRecords(4),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutForRun,
          query: {'payroll_run_id': '4'},
        ),
        ApiCase(
          'fetchRecords',
          (r) => r.fetchRecords(4, payrollGroupId: 2, search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementRecords('4'),
          query: {'payroll_group_id': '2', 'search': 'ra'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchPayments',
          (r) => r.fetchPayments(4, page: 2),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementPayments('4'),
          query: {'page': '2'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchHolds',
          (r) => r.fetchHolds(runId: 4, status: 'HELD'),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementHolds,
          query: {'run_id': '4', 'status': 'HELD'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchPayrollGroups',
          (r) => r.fetchPayrollGroups(3),
          method: 'GET',
          path: ApiEndpoints.payrollGroupOptions,
          query: {'company_id': '3'},
          ok: _list,
        ),
        ApiCase(
          'fetchHoldCategories',
          (r) => r.fetchHoldCategories(),
          method: 'GET',
          path: ApiEndpoints.payrollDisbursementHoldCategories,
          ok: _list,
        ),
        ApiCase(
          'fetchErpReadiness',
          (r) => r.fetchErpReadiness(3),
          method: 'GET',
          path: ApiEndpoints.payrollRunErpAccountingStatus,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchBankAdvices',
          (r) => r.fetchBankAdvices(4),
          method: 'GET',
          path: ApiEndpoints.bankAdviceList,
          query: {'payroll_run_id': '4'},
          ok: _list,
        ),
        ApiCase(
          'fetchBankAdviceLines',
          (r) => r.fetchBankAdviceLines(5),
          method: 'GET',
          path: ApiEndpoints.bankAdviceDetail('5'),
        ),
        ApiCase(
          'disburse',
          (r) => r.disburse(4, {
            'record_ids': [1],
          }),
          method: 'POST',
          path: ApiEndpoints.payrollDisbursementDisburse('4'),
          body: {
            'record_ids': [1],
          },
        ),
        ApiCase(
          'holdSalaries',
          (r) => r.holdSalaries(4, {
            'record_ids': [1],
          }),
          method: 'POST',
          path: ApiEndpoints.payrollDisbursementHold('4'),
          ok: {'message': 'Held'},
        ),
        ApiCase(
          'releaseHolds',
          (r) => r.releaseHolds({
            'hold_ids': [1],
          }),
          method: 'POST',
          path: ApiEndpoints.payrollDisbursementReleaseHolds,
          ok: {'message': 'Released'},
        ),
        ApiCase(
          'fetchErpBankAccounts',
          (r) => r.fetchErpBankAccounts(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.payrollRunErpBankAccounts,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchErpCashAccounts',
          (r) => r.fetchErpCashAccounts(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.payrollRunErpCashAccounts,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchErpChequeBooks',
          (r) => r.fetchErpChequeBooks(companyId: 3, bankAccountId: 'B1'),
          method: 'GET',
          path: ApiEndpoints.payrollRunErpChequeBooks,
          query: {'company_id': '3', 'bank_account_id': 'B1'},
        ),
        ApiCase(
          'fetchErpChequeLeaves',
          (r) => r.fetchErpChequeLeaves(companyId: 3, chequeBookId: 'CB1'),
          method: 'GET',
          path: ApiEndpoints.payrollRunErpChequeLeaves,
          query: {'company_id': '3', 'cheque_book_id': 'CB1'},
        ),
      ],
    );
  });

  group('PayrollGroupRepository', () {
    const form = PayrollGroupFormData(
      companyId: 3,
      name: 'Site crew',
      employeeIds: ['E1'],
    );
    testRepository<PayrollGroupRepository>(
      (api) => PayrollGroupRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.payrollGroupUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchGroups',
          (r) => r.fetchGroups(companyId: 3, isActive: true),
          method: 'GET',
          path: ApiEndpoints.payrollGroupFetch,
          query: {'company_id': '3', 'is_active': 'true'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchGroup',
          (r) => r.fetchGroup(2),
          method: 'GET',
          path: ApiEndpoints.payrollGroupDetail('2'),
        ),
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(3),
          method: 'GET',
          path: ApiEndpoints.payrollGroupEmployees,
          query: {'company_id': '3'},
          ok: _list,
        ),
        ApiCase(
          'createGroup',
          (r) => r.createGroup(form),
          method: 'POST',
          path: ApiEndpoints.payrollGroupCreate,
          body: form.toJson(),
        ),
        ApiCase(
          'updateGroup',
          (r) => r.updateGroup(2, form),
          method: 'PATCH',
          path: ApiEndpoints.payrollGroupUpdate('2'),
          body: form.toJson(forUpdate: true),
        ),
        ApiCase(
          'deleteGroup',
          (r) => r.deleteGroup(2),
          method: 'DELETE',
          path: ApiEndpoints.payrollGroupDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.payrollGroupHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('PayrollRunRepository', () {
    testRepository<PayrollRunRepository>(
      (api) => PayrollRunRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.payrollRunUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopedUtils',
          (r) => r.fetchScopedUtils(companyId: 3, payrollRun: true),
          method: 'GET',
          path: ApiEndpoints.payrollRunUtils,
          query: {'company_id': '3', 'payroll_run': 'true'},
        ),
        ApiCase(
          'fetchRuns',
          (r) => r.fetchRuns(companyId: 3, status: 'DRAFT', page: 2),
          method: 'GET',
          path: ApiEndpoints.payrollRunFetch,
          query: {'company_id': '3', 'status': 'DRAFT', 'page': '2'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchStatusSummary',
          (r) => r.fetchStatusSummary(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.payrollRunStatusSummary,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(4),
          method: 'GET',
          path: ApiEndpoints.payrollRunDetails('4'),
        ),
        ApiCase(
          'createRun',
          (r) => r.createRun({'pay_period': 5}),
          method: 'POST',
          path: ApiEndpoints.payrollRunCreate,
          body: {'pay_period': 5},
          ok: {'id': 4},
        ),
        ApiCase(
          'updateRun',
          (r) => r.updateRun(4, {'name': 'Dec'}),
          method: 'PATCH',
          path: ApiEndpoints.payrollRunUpdate('4'),
        ),
        ApiCase(
          'deleteRun',
          (r) => r.deleteRun(4),
          method: 'DELETE',
          path: ApiEndpoints.payrollRunDelete('4'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(4),
          method: 'GET',
          path: ApiEndpoints.payrollRunHistoryById('4'),
          ok: historyOk,
        ),
        ApiCase(
          'verify',
          (r) => r.verify(companyId: 3, payPeriodId: 5, locationIds: [1, 2]),
          method: 'GET',
          path: ApiEndpoints.payrollRunVerify,
          query: {
            'company_id': '3',
            'pay_period_id': '5',
            'location_ids': '1,2',
          },
        ),
        ApiCase(
          'fetchExcluded',
          (r) => r.fetchExcluded(
            companyId: 3,
            payPeriodId: 5,
            locationIds: [1],
            search: 'ra',
          ),
          method: 'GET',
          path: ApiEndpoints.payrollRunVerifyExcluded,
          query: {
            'company_id': '3',
            'location_ids': '1',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'fetchRecoveryPreview',
          (r) => r.fetchRecoveryPreview(4),
          method: 'GET',
          path: ApiEndpoints.payrollRunRecoveryPreview('4'),
        ),
        ApiCase(
          'fetchRosterEmployees',
          (r) => r.fetchRosterEmployees(4),
          method: 'GET',
          path: ApiEndpoints.payrollRunEmployees,
          query: {'payroll_run_id': '4'},
          ok: _list,
        ),
        ApiCase(
          'calculate',
          (r) => r.calculate(4, {
            'record_ids': [1],
          }),
          method: 'POST',
          path: ApiEndpoints.payrollRunCalculate('4'),
        ),
        ApiCase(
          'finalize',
          (r) => r.finalize(4),
          method: 'POST',
          path: ApiEndpoints.payrollRunFinalize('4'),
        ),
        ApiCase(
          'fetchVouchers',
          (r) => r.fetchVouchers(4),
          method: 'GET',
          path: ApiEndpoints.payrollRunErpVouchers('4'),
        ),
        ApiCase(
          'retryVouchers',
          (r) => r.retryVouchers(4),
          method: 'POST',
          path: ApiEndpoints.payrollRunRetryVouchers('4'),
        ),
        ApiCase(
          'fetchCoverage',
          (r) => r.fetchCoverage(4),
          method: 'GET',
          path: ApiEndpoints.payrollRunCostCenterCoverage('4'),
        ),
        ApiCase(
          'fetchPayrollGroups',
          (r) => r.fetchPayrollGroups(3),
          method: 'GET',
          path: ApiEndpoints.payrollGroupOptions,
          query: {'company_id': '3'},
          ok: _list,
        ),
        ApiCase(
          'fetchErpReadiness',
          (r) => r.fetchErpReadiness(3),
          method: 'GET',
          path: ApiEndpoints.payrollRunErpAccountingStatus,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchAdvices',
          (r) => r.fetchAdvices(4),
          method: 'GET',
          path: ApiEndpoints.bankAdviceList,
          query: {'payroll_run_id': '4'},
          ok: _list,
        ),
        ApiCase(
          'fetchSkips',
          (r) => r.fetchSkips(4),
          method: 'GET',
          path: ApiEndpoints.payrollCalculationSkipsForRun,
          query: {'payroll_run_id': '4'},
        ),
        ApiCase(
          'dismissSkip',
          (r) => r.dismissSkip(9, 'ignore'),
          method: 'POST',
          path: ApiEndpoints.payrollCalculationSkipDismiss('9'),
          body: {'mode': 'ignore'},
        ),
        ApiCase(
          'fetchSyncIssues',
          (r) => r.fetchSyncIssues(4),
          method: 'GET',
          path: ApiEndpoints.payrollSyncIssuesForRun,
          query: {'payroll_run_id': '4'},
        ),
        ApiCase(
          'dismissSyncIssue',
          (r) => r.dismissSyncIssue(9, 'ignore'),
          method: 'POST',
          path: ApiEndpoints.payrollSyncIssueDismiss('9'),
          body: {'mode': 'ignore'},
        ),
        ApiCase(
          'recalculateRecords',
          (r) => r.recalculateRecords([1, 2]),
          method: 'POST',
          path: ApiEndpoints.payrollRecordsRecalculate,
          body: {
            'payroll_record_ids': [1, 2],
          },
        ),
        ApiCase(
          'fetchEmergencyRecords',
          (r) => r.fetchEmergencyRecords(4),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutForRun,
          query: {'payroll_run_id': '4'},
        ),
        ApiCase(
          'fetchRunSummary',
          (r) => r.fetchRunSummary(4),
          method: 'GET',
          path: ApiEndpoints.payrollRunSummary('4'),
        ),
        ApiCase(
          'fetchSheetRecords',
          (r) => r.fetchSheetRecords(4),
          method: 'GET',
          path: ApiEndpoints.payrollRecordsFetchAll,
          query: {'payroll_run_id': '4'},
          ok: _list,
        ),
        ApiCase(
          'updateSheetRecords',
          (r) => r.updateSheetRecords([
            {'id': 1, 'bonus': '0'},
          ]),
          method: 'PATCH',
          path: ApiEndpoints.payrollRecordsUpdate,
          body: {
            'payroll_records': [
              {'id': 1, 'bonus': '0'},
            ],
          },
          ok: _list,
        ),
        ApiCase(
          'deleteRecord',
          (r) => r.deleteRecord(1),
          method: 'DELETE',
          path: ApiEndpoints.payrollRecordDelete('1'),
        ),
        ApiCase(
          'fetchAddableEmployees',
          (r) => r.fetchAddableEmployees(4, locationId: 2, search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.payrollRunAddableEmployees('4'),
          query: {'location_ids': '2', 'search': 'ra'},
          ok: _list,
        ),
        ApiCase(
          'addEmployees',
          (r) => r.addEmployees(4, ['E1']),
          method: 'POST',
          path: ApiEndpoints.payrollRunAddEmployees('4'),
          body: {
            'employee_ids': ['E1'],
          },
        ),
        ApiCase(
          'simulate',
          (r) => r.simulate({'pay_period': 5}),
          method: 'POST',
          path: ApiEndpoints.payrollRunSimulate,
        ),
        ApiCase(
          'saveSimulation',
          (r) => r.saveSimulation({'pay_period': 5}),
          method: 'POST',
          path: ApiEndpoints.payrollRunSimulations,
        ),
        ApiCase(
          'fetchSimulations',
          (r) => r.fetchSimulations(companyId: 3, payPeriodId: 5),
          method: 'GET',
          path: ApiEndpoints.payrollRunSimulations,
          query: {'company_id': '3', 'pay_period_id': '5'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchSimulation',
          (r) => r.fetchSimulation(8),
          method: 'GET',
          path: ApiEndpoints.payrollRunSimulation('8'),
        ),
        ApiCase(
          'deleteSimulation',
          (r) => r.deleteSimulation(8),
          method: 'DELETE',
          path: ApiEndpoints.payrollRunSimulation('8'),
        ),
      ],
    );
  });
}
