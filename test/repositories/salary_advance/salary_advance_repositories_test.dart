import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/early_payout_repository_base.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/employee_early_payout_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_early_payout_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/repository_harness.dart';

DownloadManager _downloads(ApiService api) =>
    DownloadManager(dio: api.dio, notifications: QuietNotificationService());

final _quietNull = completion(isNull);

const _rows = [
  EmergencyAdvanceBulkRow(employeeId: 'E1', payPeriodId: 5, amount: '2000'),
];

List<ApiCase<R>> _earlyPayoutShared<R extends EarlyPayoutRepositoryBase>(
  EarlyPayoutEndpoints e,
) => [
  ApiCase<R>(
    'fetchStaticUtils',
    (r) => r.fetchStaticUtils(),
    method: 'GET',
    path: e.utils,
    query: {'static': 'true'},
  ),
  ApiCase<R>(
    'fetchPayrollRuns',
    (r) => r.fetchPayrollRuns(companyId: 3, search: 'oct'),
    method: 'GET',
    path: e.utils,
    query: {
      'company_id': '3',
      'payroll_run': 'true',
      'payroll_run_search': 'oct',
    },
  ),
  ApiCase<R>(
    'fetchRequests',
    (r) => r.fetchRequests(companyId: 3, payrollRunId: 4, status: 'DRAFT'),
    method: 'GET',
    path: e.fetch,
    query: {'company_id': '3', 'payroll_run_id': '4', 'status': 'DRAFT'},
    ok: emptyPage,
  ),
  ApiCase<R>(
    'fetchDetail',
    (r) => r.fetchDetail(6),
    method: 'GET',
    path: e.detail('6'),
  ),
  ApiCase<R>(
    'updateRequest',
    (r) => r.updateRequest(6, reason: 'school fees', remarks: 'urgent'),
    method: 'PATCH',
    path: e.update('6'),
    body: {'reason': 'school fees', 'remarks': 'urgent'},
  ),
  ApiCase<R>(
    'submitRequest',
    (r) => r.submitRequest(6),
    method: 'POST',
    path: e.submit('6'),
  ),
  ApiCase<R>(
    'deleteRequest',
    (r) => r.deleteRequest(6),
    method: 'DELETE',
    path: e.delete('6'),
    ok: '',
  ),
];

void main() {
  group('EmergencyAdvancePayoutRepository', () {
    testRepository<EmergencyAdvancePayoutRepository>(
      (api) => EmergencyAdvancePayoutRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopedOptions',
          (r) => r.fetchScopedOptions(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutUtils,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(companyId: 3, search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutUtils,
          query: {
            'company_id': '3',
            'employee': 'true',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'fetchPayPeriods',
          (r) =>
              r.fetchPayPeriods(companyId: 3, employeeId: 'E1', search: 'oct'),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutUtils,
          query: {
            'company_id': '3',
            'pay_period': 'true',
            'employee_id': 'E1',
            'pay_period_search': 'oct',
          },
        ),
        ApiCase(
          'fetchEmployeeContext',
          (r) => r.fetchEmployeeContext(companyId: 3, employeeId: 'E1'),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutEmployeeContext,
          query: {'company_id': '3', 'employee_id': 'E1'},
        ),
        ApiCase(
          'fetchCreationState',
          (r) => r.fetchCreationState(
            companyId: 3,
            employeeId: 'E1',
            payPeriodId: 5,
          ),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutCreationState,
          query: {'company_id': '3', 'employee_id': 'E1', 'pay_period_id': '5'},
        ),
        ApiCase(
          'fetchRecords',
          (r) =>
              r.fetchRecords(companyId: 3, route: 'PAYROLL', nextAction: 'PAY'),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutFetch,
          query: {'company_id': '3', 'route': 'PAYROLL', 'next_action': 'PAY'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchSummary',
          (r) => r.fetchSummary(companyId: 3, payPeriodId: 5),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutSummary,
          query: {'company_id': '3', 'pay_period_id': '5'},
        ),
        ApiCase(
          'fetchDetail',
          (r) => r.fetchDetail(8),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutDetail('8'),
        ),
        ApiCase(
          'create',
          (r) => r.create(
            companyId: 3,
            employeeId: 'E1',
            payPeriodId: 5,
            amount: 2000,
            reason: 'medical',
          ),
          method: 'POST',
          path: ApiEndpoints.emergencyAdvancePayoutCreate,
          body: {
            'company_id': 3,
            'employee': 'E1',
            'pay_period': 5,
            'reason': 'medical',
          },
        ),
        ApiCase(
          'previewBulkCreate',
          (r) =>
              r.previewBulkCreate(companyId: 3, reason: 'flood', rows: _rows),
          method: 'POST',
          path: ApiEndpoints.emergencyAdvancePayoutBulkCreate,
          query: {'preview': 'true'},
        ),
        ApiCase(
          'bulkCreate',
          (r) => r.bulkCreate(companyId: 3, reason: 'flood', rows: _rows),
          method: 'POST',
          path: ApiEndpoints.emergencyAdvancePayoutBulkCreate,
        ),
        ApiCase(
          'resolveViaPayroll',
          (r) => r.resolveViaPayroll(8, payment: {'method': 'CASH'}),
          method: 'POST',
          path: ApiEndpoints.emergencyAdvancePayoutResolvePayroll('8'),
        ),
        ApiCase(
          'startAdvance',
          (r) => r.startAdvance(8, amount: 1500, submitNow: false),
          method: 'POST',
          path: ApiEndpoints.emergencyAdvancePayoutResolveAdvance('8'),
          body: {'submit_now': false},
        ),
        ApiCase(
          'fetchBulkResolution',
          (r) => r.fetchBulkResolution(companyId: 3, ids: [8, 9]),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutBulkResolution,
          query: {'company_id': '3', 'ids': '8,9'},
        ),
        ApiCase(
          'bulkResolveViaPayroll',
          (r) => r.bulkResolveViaPayroll(
            ids: [8, 9],
            payment: {'payment_date': '2026-12-14'},
          ),
          method: 'POST',
          path: ApiEndpoints.emergencyAdvancePayoutBulkResolvePayroll,
          body: {
            'ids': [8, 9],
            'payment_date': '2026-12-14',
          },
        ),
        ApiCase(
          'bulkStartAdvance',
          (r) => r.bulkStartAdvance(
            items: [(id: 8, amount: 1500)],
            remarks: 'flood',
          ),
          method: 'POST',
          path: ApiEndpoints.emergencyAdvancePayoutBulkResolveAdvance,
          body: {'remarks': 'flood'},
        ),
        ApiCase(
          'update',
          (r) => r.update(
            8,
            amount: 2500,
            reason: 'medical',
            acknowledgeOverCap: true,
          ),
          method: 'PATCH',
          path: ApiEndpoints.emergencyAdvancePayoutUpdate('8'),
          body: {'reason': 'medical', 'acknowledge_over_cap': true},
        ),
        // The over-cap acknowledgement belongs to an amount; without one it is not sent.
        ApiCase(
          'update without an amount',
          (r) => r.update(8, reason: 'medical', acknowledgeOverCap: true),
          method: 'PATCH',
          path: ApiEndpoints.emergencyAdvancePayoutUpdate('8'),
          body: isNot(contains('acknowledge_over_cap')),
          skipRefusal: true,
        ),
        ApiCase(
          'delete',
          (r) => r.delete(8),
          method: 'DELETE',
          path: ApiEndpoints.emergencyAdvancePayoutDelete('8'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(8),
          method: 'GET',
          path: ApiEndpoints.emergencyAdvancePayoutHistoryById('8'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('EmployeeEarlyPayoutRepository', () {
    const e = EarlyPayoutEndpoints.management;
    testRepository<EmployeeEarlyPayoutRepository>(
      (api) => EmployeeEarlyPayoutRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ..._earlyPayoutShared(e),
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(companyId: 3, payrollRunId: 4, search: 'ra'),
          method: 'GET',
          path: e.utils,
          query: {
            'company_id': '3',
            'payroll_run_id': '4',
            'employee': 'true',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'createRequest',
          (r) => r.createRequest(
            companyId: 3,
            employeeId: 'E1',
            payrollRunId: 4,
            reason: 'fees',
          ),
          method: 'POST',
          path: e.create,
          body: {
            'company_id': 3,
            'employee': 'E1',
            'payroll_run': 4,
            'reason': 'fees',
          },
        ),
        ApiCase(
          'markAsPaid',
          (r) => r.markAsPaid(6),
          method: 'POST',
          path: ApiEndpoints.employeeEarlyPayoutMarkAsPaid('6'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(6),
          method: 'GET',
          path: ApiEndpoints.employeeEarlyPayoutHistoryById('6'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('MyEarlyPayoutRepository', () {
    const e = EarlyPayoutEndpoints.self;
    testRepository<MyEarlyPayoutRepository>(
      (api) => MyEarlyPayoutRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ..._earlyPayoutShared(e),
        ApiCase(
          'createRequest',
          (r) =>
              r.createRequest(payrollRunId: 4, reason: 'fees', remarks: 'soon'),
          method: 'POST',
          path: e.create,
          body: {'payroll_run': 4, 'reason': 'fees', 'remarks': 'soon'},
        ),
      ],
    );
  });

  group('MyAdvanceRepository', () {
    testRepository<MyAdvanceRepository>(
      (api) => MyAdvanceRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchPortfolio',
          (r) => r.fetchPortfolio(),
          method: 'GET',
          path: ApiEndpoints.myAdvancePortfolio,
        ),
        ApiCase(
          'fetchPayPeriods',
          (r) => r.fetchPayPeriods(companyId: 3, search: 'oct'),
          method: 'GET',
          path: ApiEndpoints.myAdvanceUtils,
          query: {
            'company_id': '3',
            'pay_period': 'true',
            'pay_period_search': 'oct',
          },
        ),
        ApiCase(
          'fetchAdvanceHeadroom',
          (r) => r.fetchAdvanceHeadroom(payPeriodId: 5, excludeAdvanceId: 9),
          method: 'GET',
          path: ApiEndpoints.myAdvanceHeadroom,
          query: {'recovery_start_period': '5', 'exclude_advance': '9'},
          ok: {'scenario': 'within_cap'},
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(9),
          method: 'GET',
          path: ApiEndpoints.myAdvanceDetails('9'),
        ),
        ApiCase(
          'createAdvance',
          (r) => r.createAdvance({'amount': '2000'}),
          method: 'POST',
          path: ApiEndpoints.myAdvanceCreate,
          body: {'amount': '2000'},
        ),
        ApiCase(
          'updateAdvance',
          (r) => r.updateAdvance(9, {'amount': '2500'}),
          method: 'PUT',
          path: ApiEndpoints.myAdvanceUpdate('9'),
          body: {'amount': '2500'},
        ),
        ApiCase(
          'submitAdvance',
          (r) => r.submitAdvance(9),
          method: 'POST',
          path: ApiEndpoints.myAdvanceSubmit('9'),
        ),
        ApiCase(
          'deleteAdvance',
          (r) => r.deleteAdvance(9),
          method: 'DELETE',
          path: ApiEndpoints.myAdvanceDelete('9'),
          okStatus: 204,
          ok: '',
        ),
        ApiCase(
          'fetchApplicationTemplates',
          (r) => r.fetchApplicationTemplates(9),
          method: 'GET',
          path: ApiEndpoints.myAdvanceApplicationTemplates('9'),
          refused: _quietNull,
        ),
      ],
    );
  });

  group('SalaryAdvanceManagementRepository', () {
    testRepository<SalaryAdvanceManagementRepository>(
      (api) => SalaryAdvanceManagementRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(companyId: 3, employee: true),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementUtils,
        ),
        ApiCase(
          'fetchSalaryAdvances',
          (r) => r.fetchSalaryAdvances(companyId: 3, status: 'APPROVED'),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'createSalaryAdvance',
          (r) => r.createSalaryAdvance({'employee': 'E1'}),
          method: 'POST',
          path: ApiEndpoints.salaryAdvanceManagementCreate,
          body: {'employee': 'E1'},
        ),
        ApiCase(
          'deleteSalaryAdvance',
          (r) => r.deleteSalaryAdvance(9),
          method: 'DELETE',
          path: ApiEndpoints.salaryAdvanceManagementDelete('9'),
          okStatus: 204,
          ok: '',
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(9),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementHistoryById('9'),
          ok: historyOk,
        ),
        ApiCase(
          'fetchErpBankAccounts',
          (r) => r.fetchErpBankAccounts(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementErpBankAccounts,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchErpCashAccounts',
          (r) => r.fetchErpCashAccounts(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementErpCashAccounts,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchErpChequeBooks',
          (r) => r.fetchErpChequeBooks(companyId: 3, bankAccountId: 'B1'),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementErpChequeBooks,
          query: {'company_id': '3', 'bank_account_id': 'B1'},
        ),
        ApiCase(
          'fetchErpChequeLeaves',
          (r) => r.fetchErpChequeLeaves(companyId: 3, chequeBookId: 'CB1'),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementErpChequeLeaves,
          query: {'company_id': '3', 'cheque_book_id': 'CB1'},
        ),
        ApiCase(
          'disburseBatch',
          (r) => r.disburseBatch({
            'advance_ids': [9],
          }),
          method: 'POST',
          path: ApiEndpoints.salaryAdvanceManagementDisburseBatch,
          body: {
            'advance_ids': [9],
          },
        ),
        ApiCase(
          'fetchOverview',
          (r) => r.fetchOverview(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementOverview,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchAdvanceHeadroom',
          (r) => r.fetchAdvanceHeadroom(employeeId: 'E1', payPeriodId: 5),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementAdvanceHeadroom,
          query: {'employee': 'E1', 'recovery_start_period': '5'},
          ok: {'scenario': 'within_cap'},
        ),
        ApiCase(
          'fetchPayPeriodStatistics',
          (r) => r.fetchPayPeriodStatistics(companyId: 3, payPeriodId: 5),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementCompanyStatistics,
          query: {'company_id': '3', 'pay_period_id': '5'},
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(9),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementDetails('9'),
        ),
        ApiCase(
          'fetchEmployeeStatistics',
          (r) => r.fetchEmployeeStatistics(9),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementEmployeeStatistics,
          query: {'advance_id': '9'},
        ),
        ApiCase(
          'fetchDisbursements',
          (r) => r.fetchDisbursements(9),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementDisbursements('9'),
        ),
        ApiCase(
          'updateSalaryAdvance',
          (r) => r.updateSalaryAdvance(9, {'amount': '1'}),
          method: 'PUT',
          path: ApiEndpoints.salaryAdvanceManagementUpdate('9'),
        ),
        ApiCase(
          'submitSalaryAdvance',
          (r) => r.submitSalaryAdvance(9),
          method: 'POST',
          path: ApiEndpoints.salaryAdvanceManagementSubmit('9'),
        ),
        ApiCase(
          'disburseSalaryAdvance',
          (r) => r.disburseSalaryAdvance(9, {'method': 'BANK'}),
          method: 'POST',
          path: ApiEndpoints.salaryAdvanceManagementDisburse('9'),
          body: {'method': 'BANK'},
        ),
        ApiCase(
          'convertToSalaryPayment',
          (r) => r.convertToSalaryPayment(9),
          method: 'POST',
          path: ApiEndpoints.salaryAdvanceManagementConvertToSalaryPayment('9'),
        ),
        ApiCase(
          'voidDisbursement',
          (r) => r.voidDisbursement(11, reason: 'dup'),
          method: 'POST',
          path: ApiEndpoints.salaryAdvanceManagementVoidDisbursement('11'),
          body: {'reason': 'dup'},
        ),
        ApiCase(
          'fetchApplicationTemplates',
          (r) => r.fetchApplicationTemplates(9),
          method: 'GET',
          path: ApiEndpoints.salaryAdvanceManagementApplicationTemplates('9'),
          refused: _quietNull,
        ),
      ],
    );
  });
}
