import '../../models/audit_history_models.dart';
import '../../models/salaryAdvance/employee_early_payout_models.dart';
import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import 'early_payout_repository_base.dart';

/// HTTP client for the Employee Early Payouts endpoints
/// (`/api/service_payroll/payroll-payment-collection/`, HRM backend) — managing
/// early payouts for every employee.
///
/// Loading, listing, update / submit / delete and the PDF come from
/// [EarlyPayoutRepositoryBase]; this adds the payroll run's employee lookup,
/// creating a request for an employee, mark-as-paid and the audit history.
class EmployeeEarlyPayoutRepository extends EarlyPayoutRepositoryBase {
  EmployeeEarlyPayoutRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    BackendSource backend = BackendSource.hrm,
  }) : super(
         apiService: apiService,
         downloadManager: downloadManager,
         endpoints: EarlyPayoutEndpoints.management,
         backend: backend,
       );

  /// `utils/?company_id=…&payroll_run_id=…&employee=true` — one page of the
  /// run's employees (the lookup is scoped on the payroll run, so it needs one).
  Future<UtilsPaginatedList<EarlyPayoutEmployeeOptionModel>> fetchEmployees({
    required int companyId,
    required int payrollRunId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final json = await getJson(
      endpoints.utils,
      queryParams: {
        'company_id': companyId,
        'payroll_run_id': payrollRunId,
        'employee': true,
        if (search != null && search.isNotEmpty) 'employee_search': search,
        ...?pageParams,
      },
      failureMessage: 'Failed to fetch employees',
    );
    return parseEarlyPayoutEmployees(json) ?? UtilsPaginatedList.initial();
  }

  /// The doc's sample shows `"company_id": "1"` and `"payroll_run": "334"` as
  /// strings, but every other endpoint of the feature uses integers, so they are
  /// sent as integers (the employee is the string employee id).
  Future<MyEarlyPayoutDetailModel> createRequest({
    required int companyId,
    required String employeeId,
    required int payrollRunId,
    required String reason,
    String remarks = '',
  }) async {
    final response = await apiService.post(
      endpoints.create,
      data: {
        'company_id': companyId,
        'employee': employeeId,
        'payroll_run': payrollRunId,
        'reason': reason,
        'remarks': remarks,
      },
      requiresAuth: true,
      backend: backend,
    );
    return MyEarlyPayoutDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to create early payout request'),
    );
  }

  Future<MyEarlyPayoutDetailModel> markAsPaid(int id) => postForDetail(
    ApiEndpoints.employeeEarlyPayoutMarkAsPaid(id.toString()),
    'Failed to mark early payout as paid',
  );

  Future<AuditHistoryByIdResponse<EarlyPayoutHistoryByIdData>> fetchHistoryById(
    int id,
  ) async {
    final response = await apiService.get(
      ApiEndpoints.employeeEarlyPayoutHistoryById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: status,
          message: 'Invalid early payout history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: EarlyPayoutHistoryByIdData.fromJson,
      );
    }
    throw ApiException(
      statusCode: status,
      message:
          apiService.extractMessage(decoded) ??
          'Failed to fetch early payout history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
