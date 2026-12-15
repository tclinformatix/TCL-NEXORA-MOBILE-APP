import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/leave_balance_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class LeaveBalanceRepository {
  final ApiService _apiService;
  final BackendSource backend;

  LeaveBalanceRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  Future<LeaveBalanceUtilsModel> fetchUtils({
    bool staticData = false,
    int? companyId,
    bool leave = false,
    String? leaveSearch,
    Map<String, dynamic>? leavePageParams,
    bool employee = false,
    Map<String, dynamic>? employeePageParams,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.leaveBalanceUtils,
      queryParams: {
        ...?leavePageParams,
        ...?employeePageParams,
        if (staticData) 'static': true,
        if (companyId != null) 'company_id': companyId,
        if (leave) 'leave': true,
        if (leaveSearch != null && leaveSearch.isNotEmpty)
          'leave_search': leaveSearch,
        if (employee) 'employee': true,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode)) {
      return LeaveBalanceUtilsModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch leave balance options',
    );
  }

  Future<LeaveBalanceListResponseModel> fetchLeaveBalances({
    required int companyId,
    int? year,
    int? leavePolicyId,
    String? employeeId,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    String? search,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.leaveBalanceFetch,
      queryParams: {
        'company_id': companyId,
        if (year != null) 'year': year,
        if (leavePolicyId != null) 'leave_policy_id': leavePolicyId,
        if (employeeId != null && employeeId.isNotEmpty)
          'employee_id': employeeId,
        if (page != null) 'page': page,
        'page_size': pageSize,
        if (search != null && search.isNotEmpty) 'search': search,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode)) {
      return LeaveBalanceListResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch leave balances',
    );
  }

  Future<LeaveBalanceDetailModel> fetchDetail(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.leaveBalanceDetail(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to fetch leave balance details',
    );
  }

  Future<LeaveBalanceDetailModel> create(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.leaveBalanceCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to create leave balance',
    );
  }

  Future<LeaveBalanceDetailModel> update(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.leaveBalanceUpdate(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to update leave balance',
    );
  }

  Future<LeaveBalanceDetailModel> carryForward(int id) async {
    final response = await _apiService.post(
      ApiEndpoints.leaveBalanceCarryForward(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to carry forward leave balance',
    );
  }

  Future<LeaveBalanceDetailModel> bulkCarryForward({
    required int companyId,
    required int year,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.leaveBalanceBulkCarryForward,
      data: {'company_id': companyId, 'year': year},
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to carry forward leave balances',
    );
  }

  Future<AuditHistoryByIdResponse<LeaveBalanceHistoryByIdData>>
  fetchHistoryById(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.leaveBalanceHistoryById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode) && decoded is Map<String, dynamic>) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: LeaveBalanceHistoryByIdData.fromJson,
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch leave balance history',
    );
  }

  LeaveBalanceDetailModel _detailResponse(
    int? statusCode,
    dynamic data,
    String fallback,
  ) {
    final decoded = _apiService.safeDecode(data);
    if (_isSuccess(statusCode)) {
      return LeaveBalanceDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw _exception(statusCode, decoded, fallback);
  }

  bool _isSuccess(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;

  ApiException _exception(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
