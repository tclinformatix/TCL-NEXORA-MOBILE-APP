import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/leave_policy_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class LeavePolicyRepository {
  final ApiService _apiService;
  final BackendSource backend;

  LeavePolicyRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  Future<LeavePolicyUtilsModel> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.leavePolicyUtils,
      queryParams: const {'static': true},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode)) {
      return LeavePolicyUtilsModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch leave policy filters',
    );
  }

  Future<LeavePolicyListResponseModel> fetchLeavePolicies({
    required int companyId,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.leavePolicyFetch,
      queryParams: {
        'company_id': companyId,
        if (isActive != null) 'is_active': isActive,
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode)) {
      return LeavePolicyListResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch leave policies',
    );
  }

  Future<LeavePolicyDetailModel> fetchDetail(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.leavePolicyDetail(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to fetch leave policy details',
    );
  }

  Future<LeavePolicyDetailModel> create(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.leavePolicyCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to create leave policy',
    );
  }

  Future<LeavePolicyDetailModel> update(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.leavePolicyUpdate(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to update leave policy',
    );
  }

  Future<void> delete(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.leavePolicyDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _exception(
        response.statusCode,
        decoded,
        'Failed to delete leave policy',
      );
    }
  }

  Future<AuditHistoryByIdResponse<LeavePolicyHistoryByIdData>> fetchHistoryById(
    int id,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.leavePolicyHistoryById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode) && decoded is Map<String, dynamic>) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: LeavePolicyHistoryByIdData.fromJson,
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch leave policy history',
    );
  }

  LeavePolicyDetailModel _detailResponse(
    int? statusCode,
    dynamic data,
    String fallback,
  ) {
    final decoded = _apiService.safeDecode(data);
    if (_isSuccess(statusCode)) {
      return LeavePolicyDetailModel.fromJson(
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
