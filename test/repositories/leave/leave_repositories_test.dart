import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/repositories/leaveManagementRepositories/employee_encashment_management_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/employee_leave_management_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/encashment_request_repository_base.dart';
import 'package:nexora/repositories/leaveManagementRepositories/leave_balance_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/leave_policy_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/my_encashment_request_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/signatory_layer_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/repository_harness.dart';

DownloadManager _downloads(ApiService api) =>
    DownloadManager(dio: api.dio, notifications: QuietNotificationService());

/// What the self-service and HR encashment repositories share, each on its
/// own endpoint family.
List<ApiCase<R>> _encashmentShared<R extends EncashmentRequestRepositoryBase>(
  EncashmentEndpoints e,
) => [
  ApiCase<R>(
    'fetchDetail',
    (r) => r.fetchDetail(4),
    method: 'GET',
    path: e.detail('4'),
  ),
  ApiCase<R>(
    'updateRequest',
    (r) =>
        r.updateRequest(requestId: 4, numberOfDays: 3, employeeComments: 'Eid'),
    method: 'PATCH',
    path: e.update('4'),
    body: {'number_of_days_requested': 3, 'employee_comments': 'Eid'},
  ),
  ApiCase<R>(
    'cancelRequest',
    (r) => r.cancelRequest(4),
    method: 'PATCH',
    path: e.cancel('4'),
  ),
  ApiCase<R>(
    'submitRequest',
    (r) => r.submitRequest(4),
    method: 'POST',
    path: e.submit('4'),
  ),
];

void main() {
  group('EmployeeEncashmentManagementRepository', () {
    const e = EncashmentEndpoints.management;
    testRepository<EmployeeEncashmentManagementRepository>(
      (api) => EmployeeEncashmentManagementRepository(apiService: api),
      [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: e.utils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(companyId: 3, search: 'ra'),
          method: 'GET',
          path: e.utils,
          query: {
            'company_id': '3',
            'employee': 'true',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'fetchEncashable',
          (r) => r.fetchEncashable(employeeId: 'E1', companyId: 3, year: 2026),
          method: 'GET',
          path: e.utils,
          query: {'year': '2026'},
          ok: {'encashable': <String, dynamic>{}},
        ),
        ApiCase(
          'fetchRequests',
          (r) => r.fetchRequests(
            companyId: 3,
            employeeId: 'E1',
            status: 'DRAFT',
            year: 2026,
          ),
          method: 'GET',
          path: e.fetch,
          query: {
            'company_id': '3',
            'employee_id': 'E1',
            'status': 'DRAFT',
            'year': '2026',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'createRequest',
          (r) => r.createRequest(
            employeeId: 'E1',
            numberOfDays: 2,
            employeeComments: 'cash',
          ),
          method: 'POST',
          path: e.create,
          body: {
            'employee': 'E1',
            'number_of_days_requested': 2,
            'employee_comments': 'cash',
          },
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(4),
          method: 'GET',
          path: ApiEndpoints.employeeEncashmentHistoryById('4'),
          ok: historyOk,
        ),
        ..._encashmentShared(e),
      ],
    );
  });

  group('MyEncashmentRequestRepository', () {
    const e = EncashmentEndpoints.self;
    testRepository<MyEncashmentRequestRepository>(
      (api) => MyEncashmentRequestRepository(apiService: api),
      [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: e.utils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchEncashable',
          (r) => r.fetchEncashable(year: 2026, encashmentId: 4),
          method: 'GET',
          path: e.utils,
          query: {'encashable': 'true', 'year': '2026', 'encashment_id': '4'},
          ok: {'encashable': <String, dynamic>{}},
        ),
        ApiCase(
          'fetchRequests',
          (r) => r.fetchRequests(status: 'DRAFT', year: 2026),
          method: 'GET',
          path: e.fetch,
          query: {'status': 'DRAFT', 'year': '2026'},
          ok: emptyPage,
        ),
        ApiCase(
          'createRequest',
          (r) => r.createRequest(numberOfDays: 2, employeeComments: 'cash'),
          method: 'POST',
          path: e.create,
          body: {'number_of_days_requested': 2, 'employee_comments': 'cash'},
        ),
        ..._encashmentShared(e),
      ],
    );
  });

  group('EmployeeLeaveManagementRepository', () {
    testRepository<EmployeeLeaveManagementRepository>(
      (api) => EmployeeLeaveManagementRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(companyId: 3, location: true),
          method: 'GET',
          path: ApiEndpoints.employeeLeaveManagementUtils,
        ),
        ApiCase(
          'fetchLeaveRequests',
          (r) => r.fetchLeaveRequests(
            companyId: 3,
            employeeId: 'E1',
            status: 'PENDING',
          ),
          method: 'GET',
          path: ApiEndpoints.employeeLeaveManagementFetch,
          query: {'company_id': '3', 'employee_id': 'E1', 'status': 'PENDING'},
          ok: emptyPage,
        ),
        ApiCase(
          'performBulkAction',
          (r) => r.performBulkAction(
            action: EmployeeLeaveBulkAction.approve,
            leaveRequestIds: [1, 2],
            comments: 'ok',
          ),
          method: 'POST',
          path: ApiEndpoints.employeeLeaveManagementBulkAction,
          body: {
            'action': 'approve',
            'leave_request_ids': [1, 2],
            'comments': 'ok',
          },
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(9),
          method: 'GET',
          path: ApiEndpoints.employeeLeaveManagementHistoryById('9'),
          ok: historyOk,
        ),
        ApiCase(
          'fetchDetail',
          (r) => r.fetchDetail(9),
          method: 'GET',
          path: ApiEndpoints.employeeLeaveManagementDetail('9'),
        ),
        ApiCase(
          'fetchEligiblePolicies',
          (r) => r.fetchEligiblePolicies(companyId: 3, employeeId: 'E1'),
          method: 'GET',
          path: ApiEndpoints.employeeLeaveManagementEligiblePolicies,
          query: {'company_id': '3', 'employee_id': 'E1'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchPolicyBreakdown',
          (r) => r.fetchPolicyBreakdown(
            companyId: 3,
            leavePolicyId: 2,
            employeeId: 'E1',
          ),
          method: 'GET',
          path: ApiEndpoints.employeeLeaveManagementPolicyBreakdown,
          query: {
            'company_id': '3',
            'leave_policy_id': '2',
            'employee_id': 'E1',
          },
        ),
        ApiCase(
          'fetchPreview',
          (r) => r.fetchPreview(
            leavePolicyId: 2,
            employeeId: 'E1',
            leaveStartDate: '2026-12-01',
            leaveEndDate: '2026-12-02',
          ),
          method: 'GET',
          path: ApiEndpoints.employeeLeaveManagementPreview,
          query: {
            'leave_start_date': '2026-12-01',
            'leave_end_date': '2026-12-02',
          },
        ),
        ApiCase(
          'createLeaveRequest',
          (r) => r.createLeaveRequest(
            employeeId: 'E1',
            leavePolicyId: 2,
            leaveStartDate: '2026-12-01',
            leaveEndDate: '2026-12-02',
            leaveReason: 'Fever',
          ),
          method: 'POST',
          path: ApiEndpoints.employeeLeaveManagementCreate,
          body: {'employee': 'E1', 'leave_policy': 2, 'leave_reason': 'Fever'},
        ),
        ApiCase(
          'createLeaveRequest with a document',
          (r) => r.createLeaveRequest(
            employeeId: 'E1',
            leavePolicyId: 2,
            leaveStartDate: '2026-12-01',
            leaveEndDate: '2026-12-02',
            leaveReason: 'Fever',
            documents: [tempUpload('note.pdf')],
          ),
          method: 'POST',
          path: ApiEndpoints.employeeLeaveManagementCreate,
          body: allOf(contains('note.pdf'), contains('Fever')),
        ),
        ApiCase(
          'updateLeaveRequest',
          (r) => r.updateLeaveRequest(
            leaveRequestId: 9,
            employeeId: 'E1',
            leavePolicyId: 2,
            leaveStartDate: '2026-12-01',
            leaveEndDate: '2026-12-02',
            leaveReason: 'Fever',
            removedDocumentIds: [5],
          ),
          method: 'PATCH',
          path: ApiEndpoints.employeeLeaveManagementUpdate('9'),
        ),
        ApiCase(
          'cancelLeaveRequest',
          (r) => r.cancelLeaveRequest(9),
          method: 'PATCH',
          path: ApiEndpoints.employeeLeaveManagementCancel('9'),
        ),
        for (final (action, path) in [
          (
            EmployeeLeaveApprovalAction.approve,
            ApiEndpoints.employeeLeaveManagementApprove('12'),
          ),
          (
            EmployeeLeaveApprovalAction.reject,
            ApiEndpoints.employeeLeaveManagementReject('12'),
          ),
          (
            EmployeeLeaveApprovalAction.overrideApprove,
            ApiEndpoints.employeeLeaveManagementOverrideApprove('12'),
          ),
          (
            EmployeeLeaveApprovalAction.overrideReject,
            ApiEndpoints.employeeLeaveManagementOverrideReject('12'),
          ),
        ])
          ApiCase(
            'decideApproval ${action.name}',
            (r) => r.decideApproval(
              approvalId: 12,
              action: action,
              comments: ' because ',
            ),
            method: 'POST',
            path: path,
          ),
      ],
    );

    test('the leave summary link carries the filters', () {
      final harness = RepositoryHarness();
      final repo = EmployeeLeaveManagementRepository(
        apiService: harness.api,
        downloadManager: _downloads(harness.api),
      );
      final url = Uri.parse(
        repo.buildLeaveSummaryUrl(
          companyId: 3,
          startDate: '2026-12-01',
          endDate: '2026-12-31',
        ),
      );
      expect(url.queryParameters, containsPair('company_id', '3'));
      expect(url.queryParameters, containsPair('start_date', '2026-12-01'));
      harness.dispose();
    });
  });

  group('LeaveBalanceRepository', () {
    testRepository<LeaveBalanceRepository>(
      (api) => LeaveBalanceRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(companyId: 3, leave: true, leaveSearch: 'sick'),
          method: 'GET',
          path: ApiEndpoints.leaveBalanceUtils,
          query: {'company_id': '3', 'leave': 'true', 'leave_search': 'sick'},
        ),
        ApiCase(
          'fetchLeaveBalances',
          (r) =>
              r.fetchLeaveBalances(companyId: 3, year: 2026, employeeId: 'E1'),
          method: 'GET',
          path: ApiEndpoints.leaveBalanceFetch,
          query: {'company_id': '3', 'year': '2026', 'employee_id': 'E1'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetail',
          (r) => r.fetchDetail(6),
          method: 'GET',
          path: ApiEndpoints.leaveBalanceDetail('6'),
        ),
        ApiCase(
          'create',
          (r) => r.create({'employee': 'E1'}),
          method: 'POST',
          path: ApiEndpoints.leaveBalanceCreate,
          body: {'employee': 'E1'},
        ),
        ApiCase(
          'update',
          (r) => r.update(6, {'days': 4}),
          method: 'PATCH',
          path: ApiEndpoints.leaveBalanceUpdate('6'),
          body: {'days': 4},
        ),
        ApiCase(
          'carryForward',
          (r) => r.carryForward(6),
          method: 'POST',
          path: ApiEndpoints.leaveBalanceCarryForward('6'),
        ),
        ApiCase(
          'bulkCarryForward',
          (r) => r.bulkCarryForward(companyId: 3, year: 2026),
          method: 'POST',
          path: ApiEndpoints.leaveBalanceBulkCarryForward,
          body: {'company_id': 3, 'year': 2026},
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(6),
          method: 'GET',
          path: ApiEndpoints.leaveBalanceHistoryById('6'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('LeavePolicyRepository', () {
    testRepository<LeavePolicyRepository>(
      (api) => LeavePolicyRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.leavePolicyUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchLeavePolicies',
          (r) => r.fetchLeavePolicies(
            companyId: 3,
            isActive: true,
            search: 'sick',
          ),
          method: 'GET',
          path: ApiEndpoints.leavePolicyFetch,
          query: {'company_id': '3', 'is_active': 'true', 'search': 'sick'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetail',
          (r) => r.fetchDetail(2),
          method: 'GET',
          path: ApiEndpoints.leavePolicyDetail('2'),
        ),
        ApiCase(
          'create',
          (r) => r.create({'name': 'Sick'}),
          method: 'POST',
          path: ApiEndpoints.leavePolicyCreate,
          body: {'name': 'Sick'},
        ),
        ApiCase(
          'update',
          (r) => r.update(2, {'name': 'Sick'}),
          method: 'PATCH',
          path: ApiEndpoints.leavePolicyUpdate('2'),
        ),
        ApiCase(
          'delete',
          (r) => r.delete(2),
          method: 'DELETE',
          path: ApiEndpoints.leavePolicyDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.leavePolicyHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('MyLeaveRequestRepository', () {
    testRepository<MyLeaveRequestRepository>(
      (api) => MyLeaveRequestRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(companyId: 3, leave: true),
          method: 'GET',
          path: ApiEndpoints.myLeaveRequestUtils,
        ),
        ApiCase(
          'fetchLeaveRequests',
          (r) =>
              r.fetchLeaveRequests(status: 'PENDING', startDate: '2026-12-01'),
          method: 'GET',
          path: ApiEndpoints.myLeaveRequestFetch,
          query: {'status': 'PENDING', 'start_date': '2026-12-01'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetail',
          (r) => r.fetchDetail(9),
          method: 'GET',
          path: ApiEndpoints.myLeaveRequestDetail('9'),
        ),
        ApiCase(
          'fetchPolicyBreakdown',
          (r) => r.fetchPolicyBreakdown(companyId: 3, leavePolicyId: 2),
          method: 'GET',
          path: ApiEndpoints.myLeaveRequestPolicyBreakdown,
          query: {'company_id': '3', 'leave_policy_id': '2'},
        ),
        ApiCase(
          'fetchPreview',
          (r) => r.fetchPreview(
            leavePolicyId: 2,
            leaveStartDate: '2026-12-01',
            leaveEndDate: '2026-12-02',
            leaveRequestId: 9,
          ),
          method: 'GET',
          path: ApiEndpoints.myLeaveRequestPreview,
          query: {'leave_policy_id': '2', 'leave_request_id': '9'},
        ),
        ApiCase(
          'createLeaveRequest',
          (r) => r.createLeaveRequest(
            leavePolicyId: 2,
            leaveStartDate: '2026-12-01',
            leaveEndDate: '2026-12-02',
            leaveReason: 'Fever',
          ),
          method: 'POST',
          path: ApiEndpoints.myLeaveRequestCreate,
          body: {'leave_policy': 2, 'leave_reason': 'Fever'},
        ),
        ApiCase(
          'createLeaveRequest with a document',
          (r) => r.createLeaveRequest(
            leavePolicyId: 2,
            leaveStartDate: '2026-12-01',
            leaveEndDate: '2026-12-02',
            leaveReason: 'Fever',
            documents: [tempUpload('note.pdf')],
          ),
          method: 'POST',
          path: ApiEndpoints.myLeaveRequestCreate,
          body: contains('note.pdf'),
        ),
        ApiCase(
          'updateLeaveRequest',
          (r) => r.updateLeaveRequest(
            leaveRequestId: 9,
            leavePolicyId: 2,
            leaveStartDate: '2026-12-01',
            leaveEndDate: '2026-12-02',
            leaveReason: 'Fever',
            newDocuments: [tempUpload('note.pdf')],
          ),
          method: 'PATCH',
          path: ApiEndpoints.myLeaveRequestUpdate('9'),
          body: contains('note.pdf'),
        ),
        ApiCase(
          'cancelLeaveRequest',
          (r) => r.cancelLeaveRequest(9),
          method: 'PATCH',
          path: ApiEndpoints.myLeaveRequestCancel('9'),
        ),
        ApiCase(
          'fetchLeaveBalances',
          (r) => r.fetchLeaveBalances(year: 2026, companyId: 3),
          method: 'GET',
          path: ApiEndpoints.myLeaveRequestLeaveBalance,
          query: {'year': '2026', 'company_id': '3'},
          ok: <dynamic>[],
        ),
      ],
    );
  });

  group('SignatoryLayerRepository', () {
    testRepository<SignatoryLayerRepository>(
      (api) => SignatoryLayerRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(companyId: 3, leave: true, leaveSearch: 'sick'),
          method: 'GET',
          path: ApiEndpoints.leaveSignatoryLayerUtils,
          query: {'company_id': '3', 'leave': 'true', 'leave_search': 'sick'},
        ),
        ApiCase(
          'fetchCompanies',
          (r) => r.fetchCompanies(search: 'tan', page: 2),
          method: 'GET',
          path: ApiEndpoints.leaveSignatoryLayerFetchCompanies,
          query: {'search': 'tan', 'page': '2'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchLocations',
          (r) => r.fetchLocations(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.leaveSignatoryLayerFetchLocations,
          query: {'company_id': '3'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchLeaveTypes',
          (r) => r.fetchLeaveTypes(companyId: 3, locationId: 4),
          method: 'GET',
          path: ApiEndpoints.leaveSignatoryLayerFetchLeaveTypes,
          query: {'company_id': '3', 'location_id': '4'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchLayers',
          (r) => r.fetchLayers(companyId: 3, locationId: 4, policyId: 2),
          method: 'GET',
          path: ApiEndpoints.leaveSignatoryLayerFetch,
          query: {'company_id': '3'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetail',
          (r) => r.fetchDetail(7),
          method: 'GET',
          path: ApiEndpoints.leaveSignatoryLayerDetail('7'),
        ),
        ApiCase(
          'create',
          (r) => r.create({'layer': 1}),
          method: 'POST',
          path: ApiEndpoints.leaveSignatoryLayerCreate,
          body: {'layer': 1},
        ),
        ApiCase(
          'bulkCreate',
          (r) => r.bulkCreate({'layers': []}),
          method: 'POST',
          path: ApiEndpoints.leaveSignatoryLayerBulkCreate,
        ),
        ApiCase(
          'update',
          (r) => r.update(7, {'layer': 2}),
          method: 'PUT',
          path: ApiEndpoints.leaveSignatoryLayerUpdate('7'),
        ),
        ApiCase(
          'delete',
          (r) => r.delete(7),
          method: 'DELETE',
          path: ApiEndpoints.leaveSignatoryLayerDelete('7'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(7),
          method: 'GET',
          path: ApiEndpoints.leaveSignatoryLayerHistoryById('7'),
          ok: historyOk,
        ),
      ],
    );
  });
}
