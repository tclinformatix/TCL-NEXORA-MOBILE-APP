import 'package:dio/dio.dart' show CancelToken;
import '../../models/attendance/employee_regularization_models.dart';
import '../../models/attendance/my_regularization_request_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class MyRegularizationRequestRepository {
  final ApiService _apiService;
  final BackendSource backend;

  MyRegularizationRequestRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  Future<MyRegularizationRequestUtilsModel> fetchStaticUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.myRegularizationRequestUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode)) {
      return MyRegularizationRequestUtilsModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch regularization request utils',
    );
  }

  Future<MyRegularizationLeaveOptionsList> fetchLeaveOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.myRegularizationRequestUtils,
      queryParams: {
        'company_id': companyId,
        'leave': true,
        if (search != null && search.isNotEmpty) 'leave_search': search,
        ...?pageParams,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode)) {
      return UtilsPaginatedList.fromJson(
        _asMap(decoded)['leave'],
        MyRegularizationLeaveOptionModel.fromJson,
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch leave options',
    );
  }

  Future<EmployeeRegularizationListResponseModel> fetchRequests({
    int? companyId,
    String? requestedStatus,
    String? status,
    DateTime? startDate,
    DateTime? endDate,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    String apiDate(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';

    final response = await _apiService.get(
      ApiEndpoints.myRegularizationRequestFetch,
      queryParams: {
        if (companyId != null) 'company_id': companyId,
        if (requestedStatus != null && requestedStatus.isNotEmpty)
          'requested_status': requestedStatus,
        if (status != null && status.isNotEmpty) 'status': status,
        if (startDate != null) 'start_date': apiDate(startDate),
        if (endDate != null) 'end_date': apiDate(endDate),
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
      'Failed to fetch regularization requests',
    );
  }

  Future<EmployeeRegularizationDetailModel> fetchDetails(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.myRegularizationRequestDetails(id.toString()),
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
      'Failed to fetch regularization request details',
    );
  }

  /// Fetches the current employee's attendance for one day, used by the
  /// create form to reveal the rest of the fields once a date (and company)
  /// is picked. Both "not found" (`{"error": "..."}`) and any real HTTP
  /// failure surface as an [ApiException] so callers can drive a single
  /// error state off one try/catch, per the standard provider fetch pattern.
  Future<MyRegularizationAttendanceModel> fetchAttendance({
    required int companyId,
    required DateTime date,
  }) async {
    final apiDate =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final response = await _apiService.get(
      ApiEndpoints.myRegularizationRequestFetchAttendance,
      queryParams: {'company_id': companyId, 'date': apiDate},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode) &&
        decoded is Map<String, dynamic> &&
        decoded['error'] == null) {
      return MyRegularizationAttendanceModel.fromJson(decoded);
    }
    throw _exception(
      response.statusCode,
      decoded,
      'No attendance record exists on this date for the current employee.',
    );
  }

  Future<EmployeeRegularizationDetailModel> createRequest(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.myRegularizationRequestCreate,
      data: data,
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
      'Failed to create regularization request',
    );
  }

  Future<EmployeeRegularizationDetailModel?> updateRequest(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.myRegularizationRequestUpdate(id.toString()),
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
      'Failed to update regularization request',
    );
  }

  Future<String> deleteRequest(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.myRegularizationRequestDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccessful(response.statusCode)) {
      return decoded is Map<String, dynamic>
          ? decoded['message']?.toString() ??
                'Regularization request deleted successfully'
          : 'Regularization request deleted successfully';
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to delete regularization request',
    );
  }

  Future<EmployeeRegularizationDetailModel?> submitRequest(int id) async {
    final response = await _apiService.patch(
      ApiEndpoints.myRegularizationRequestSubmit(id.toString()),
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
      'Failed to submit regularization request',
    );
  }

  Future<AuditHistoryByIdResponse<EmployeeRegularizationHistoryDataModel>>
  fetchHistoryById(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.myRegularizationRequestHistoryById(id.toString()),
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
      'Failed to fetch regularization request history',
    );
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return value.cast<String, dynamic>();
    return const <String, dynamic>{};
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
