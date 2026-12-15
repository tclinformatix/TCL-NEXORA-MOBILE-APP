import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/signatory_layer_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class SignatoryLayerRepository {
  final ApiService _apiService;
  final BackendSource backend;

  SignatoryLayerRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  /// Any combination of flags can be requested in a single call. For a
  /// single list's "Load More", pass the previous page's
  /// `nextPageQueryParams` as [pageParams] together with just that list's flag.
  Future<SignatoryLayerUtilsModel> fetchUtils({
    bool staticData = false,
    int? companyId,
    int? locationId,
    bool leave = false,
    String? leaveSearch,
    bool location = false,
    String? locationSearch,
    bool department = false,
    String? departmentSearch,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    String? nonEmpty(String? value) =>
        value == null || value.isEmpty ? null : value;
    final response = await _apiService.get(
      ApiEndpoints.leaveSignatoryLayerUtils,
      queryParams: {
        ...?pageParams,
        if (staticData) 'static': true,
        if (companyId != null) 'company_id': companyId,
        if (locationId != null) 'location_id': locationId,
        if (leave) 'leave': true,
        if (nonEmpty(leaveSearch) != null) 'leave_search': leaveSearch,
        if (location) 'location': true,
        if (nonEmpty(locationSearch) != null) 'location_search': locationSearch,
        if (department) 'department': true,
        if (nonEmpty(departmentSearch) != null)
          'department_search': departmentSearch,
        if (employee) 'employee': true,
        if (nonEmpty(employeeSearch) != null) 'employee_search': employeeSearch,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode)) {
      return SignatoryLayerUtilsModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch signatory layer options',
    );
  }

  Future<SignatoryLayerPageModel<SignatoryLayerCompanyModel>> fetchCompanies({
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) {
    return _fetchPage(
      ApiEndpoints.leaveSignatoryLayerFetchCompanies,
      queryParams: {
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      parser: SignatoryLayerCompanyModel.fromJson,
      fallback: 'Failed to fetch companies',
      cancelToken: cancelToken,
    );
  }

  Future<SignatoryLayerPageModel<SignatoryLayerLocationModel>> fetchLocations({
    required int companyId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) {
    return _fetchPage(
      ApiEndpoints.leaveSignatoryLayerFetchLocations,
      queryParams: {
        'company_id': companyId,
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      parser: SignatoryLayerLocationModel.fromJson,
      fallback: 'Failed to fetch locations',
      cancelToken: cancelToken,
    );
  }

  Future<SignatoryLayerPageModel<SignatoryLayerLeaveTypeModel>>
  fetchLeaveTypes({
    required int companyId,
    required int locationId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) {
    return _fetchPage(
      ApiEndpoints.leaveSignatoryLayerFetchLeaveTypes,
      queryParams: {
        'company_id': companyId,
        'location_id': locationId,
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      parser: SignatoryLayerLeaveTypeModel.fromJson,
      fallback: 'Failed to fetch leave types',
      cancelToken: cancelToken,
    );
  }

  /// [departmentId] is the layer list's only filter. The API doc lists no
  /// department query param for `fetch/`; `department_id` is assumed by
  /// analogy with `company_id` / `location_id` / `policy_id`.
  Future<SignatoryLayerPageModel<SignatoryLayerListItemModel>> fetchLayers({
    required int companyId,
    required int locationId,
    required int policyId,
    int? departmentId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) {
    return _fetchPage(
      ApiEndpoints.leaveSignatoryLayerFetch,
      queryParams: {
        'company_id': companyId,
        'location_id': locationId,
        'policy_id': policyId,
        if (departmentId != null) 'department_id': departmentId,
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      parser: SignatoryLayerListItemModel.fromJson,
      fallback: 'Failed to fetch signatory layers',
      cancelToken: cancelToken,
    );
  }

  Future<SignatoryLayerDetailModel> fetchDetail(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.leaveSignatoryLayerDetail(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to fetch signatory layer details',
    );
  }

  Future<SignatoryLayerDetailModel> create(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.leaveSignatoryLayerCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to create signatory layer',
    );
  }

  /// The doc says the bulk response is "the same as the detail response",
  /// which can't hold for several layers at once, so only the status is used.
  Future<void> bulkCreate(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.leaveSignatoryLayerBulkCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _exception(
        response.statusCode,
        decoded,
        'Failed to bulk create signatory layers',
      );
    }
  }

  Future<SignatoryLayerDetailModel> update(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.put(
      ApiEndpoints.leaveSignatoryLayerUpdate(id.toString()),
      data,
      requiresAuth: true,
      backend: backend,
    );
    return _detailResponse(
      response.statusCode,
      response.data,
      'Failed to update signatory layer',
    );
  }

  Future<void> delete(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.leaveSignatoryLayerDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _exception(
        response.statusCode,
        decoded,
        'Failed to delete signatory layer',
      );
    }
  }

  Future<AuditHistoryByIdResponse<SignatoryLayerHistoryByIdData>>
  fetchHistoryById(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.leaveSignatoryLayerHistoryById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode) && decoded is Map<String, dynamic>) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: SignatoryLayerHistoryByIdData.fromJson,
      );
    }
    throw _exception(
      response.statusCode,
      decoded,
      'Failed to fetch signatory layer history',
    );
  }

  Future<SignatoryLayerPageModel<T>> _fetchPage<T>(
    String endpoint, {
    required Map<String, dynamic> queryParams,
    required T Function(Map<String, dynamic>) parser,
    required String fallback,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (_isSuccess(response.statusCode)) {
      return SignatoryLayerPageModel<T>.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
        parser,
      );
    }
    throw _exception(response.statusCode, decoded, fallback);
  }

  SignatoryLayerDetailModel _detailResponse(
    int? statusCode,
    dynamic data,
    String fallback,
  ) {
    final decoded = _apiService.safeDecode(data);
    if (_isSuccess(statusCode)) {
      return SignatoryLayerDetailModel.fromJson(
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
