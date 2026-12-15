import 'package:dio/dio.dart' show CancelToken;
import '../../models/attendance/employee_regularization_models.dart';
import '../../models/audit_history_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class EmployeeRegularizationRepository {
  final ApiService _apiService;
  final BackendSource backend;

  EmployeeRegularizationRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  Future<EmployeeRegularizationUtilsModel> fetchUtils({
    bool staticData = false,
    int? companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceEmployeeRegularizationUtils,
      queryParams: {
        if (staticData) 'static': true,
        if (companyId != null) 'company_id': companyId,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode)) {
      return EmployeeRegularizationUtilsModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch employee regularization utils',
    );
  }

  Future<EmployeeRegularizationListResponseModel> fetchRegularizations({
    int? companyId,
    String? requestedStatus,
    String? status,
    String? employeeId,
    DateTime? startDate,
    DateTime? endDate,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    String apiDate(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';

    final response = await _apiService.get(
      ApiEndpoints.attendanceEmployeeRegularizationFetch,
      queryParams: {
        if (companyId != null) 'company_id': companyId,
        if (requestedStatus != null && requestedStatus.isNotEmpty)
          'requested_status': requestedStatus,
        if (status != null && status.isNotEmpty) 'status': status,
        if (employeeId != null && employeeId.isNotEmpty)
          'employee_id': employeeId,
        if (startDate != null) 'start_date': apiDate(startDate),
        if (endDate != null) 'end_date': apiDate(endDate),
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode)) {
      return EmployeeRegularizationListResponseModel.fromJson(decoded);
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch employee regularizations',
    );
  }

  Future<EmployeeRegularizationDetailModel> fetchDetails(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceEmployeeRegularizationDetails(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode) && decoded is Map<String, dynamic>) {
      return EmployeeRegularizationDetailModel.fromJson(decoded);
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch employee regularization details',
    );
  }

  Future<EmployeeRegularizationDetailModel?> updateRegularization(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.attendanceEmployeeRegularizationUpdate(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode)) {
      return decoded is Map<String, dynamic> && decoded.containsKey('id')
          ? EmployeeRegularizationDetailModel.fromJson(decoded)
          : null;
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to update employee regularization',
    );
  }

  Future<AuditHistoryByIdResponse<EmployeeRegularizationHistoryDataModel>>
  fetchHistoryById(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceEmployeeRegularizationHistoryById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode) && decoded is Map<String, dynamic>) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: EmployeeRegularizationHistoryDataModel.fromJson,
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch employee regularization history',
    );
  }

  bool _isSuccessful(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;

  ApiException _exception(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
