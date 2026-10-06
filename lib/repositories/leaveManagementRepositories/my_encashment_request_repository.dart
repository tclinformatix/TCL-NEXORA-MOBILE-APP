import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// HTTP client for the self-service My Encashment Requests endpoints
/// (`/api/service_leave_management/leave-encashment-requests/`, HRM backend).
class MyEncashmentRequestRepository {
  final ApiService _apiService;
  final BackendSource backend;

  MyEncashmentRequestRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  /// `utils/?static=true` — the status choices for the list filter.
  Future<MyEncashmentUtilsResponse> fetchStaticUtils() {
    return _fetchUtils(
      params: const {'static': true},
      failureMessage: 'Failed to fetch encashment filters',
    );
  }

  /// `utils/?encashable=true` — the encashment summary for [year] (the backend
  /// default, the current year, when null). [encashmentId] is passed while
  /// editing so the request being edited isn't counted against itself.
  Future<MyEncashableModel> fetchEncashable({
    int? year,
    int? encashmentId,
  }) async {
    final result = await _fetchUtils(
      params: {
        'encashable': true,
        if (year != null) 'year': year,
        if (encashmentId != null) 'encashment_id': encashmentId,
      },
      failureMessage: 'Failed to fetch encashment summary',
    );
    final encashable = result.encashable;
    if (encashable == null) {
      throw ApiException(message: 'Encashment summary is not available');
    }
    return encashable;
  }

  Future<MyEncashmentListResponse> fetchRequests({
    String? status,
    int? year,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.myEncashmentFetch,
      queryParams: {
        if (status != null && status.isNotEmpty) 'status': status,
        if (year != null) 'year': year,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return MyEncashmentListResponse.fromJson(_asMap(decoded));
    }
    throw _error(
      response.statusCode,
      decoded,
      'Failed to fetch your encashment requests',
    );
  }

  Future<MyEncashmentDetailModel> fetchDetail(int requestId) async {
    final response = await _apiService.get(
      ApiEndpoints.myEncashmentDetail(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return MyEncashmentDetailModel.fromJson(_asMap(decoded));
    }
    throw _error(
      response.statusCode,
      decoded,
      'Failed to fetch encashment request details',
    );
  }

  Future<MyEncashmentDetailModel> createRequest({
    required int numberOfDays,
    required String employeeComments,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.myEncashmentCreate,
      data: {
        'number_of_days_requested': numberOfDays,
        'employee_comments': employeeComments,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return MyEncashmentDetailModel.fromJson(_asMap(decoded));
    }
    throw _error(
      response.statusCode,
      decoded,
      'Failed to create encashment request',
    );
  }

  Future<MyEncashmentDetailModel> updateRequest({
    required int requestId,
    required int numberOfDays,
    required String employeeComments,
  }) async {
    final response = await _apiService.patch(
      ApiEndpoints.myEncashmentUpdate(requestId.toString()),
      data: {
        'number_of_days_requested': numberOfDays,
        'employee_comments': employeeComments,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return MyEncashmentDetailModel.fromJson(_asMap(decoded));
    }
    throw _error(
      response.statusCode,
      decoded,
      'Failed to update encashment request',
    );
  }

  /// The response is only `{"successful": "..."}`, so nothing is returned.
  Future<void> cancelRequest(int requestId) async {
    final response = await _apiService.patch(
      ApiEndpoints.myEncashmentCancel(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    if (_isSuccessful(response.statusCode)) return;
    throw _error(
      response.statusCode,
      _apiService.safeDecode(response.data),
      'Failed to cancel encashment request',
    );
  }

  Future<MyEncashmentDetailModel> submitRequest(int requestId) async {
    final response = await _apiService.post(
      ApiEndpoints.myEncashmentSubmit(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return MyEncashmentDetailModel.fromJson(_asMap(decoded));
    }
    throw _error(
      response.statusCode,
      decoded,
      'Failed to submit encashment request',
    );
  }

  Future<MyEncashmentUtilsResponse> _fetchUtils({
    required Map<String, dynamic> params,
    required String failureMessage,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.myEncashmentUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (_isSuccessful(response.statusCode)) {
      return MyEncashmentUtilsResponse.fromJson(_asMap(decoded));
    }
    throw _error(response.statusCode, decoded, failureMessage);
  }

  ApiException _error(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Map<String, dynamic> _asMap(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : const {};

  bool _isSuccessful(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;
}
