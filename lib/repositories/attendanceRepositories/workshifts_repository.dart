import 'package:dio/dio.dart' show CancelToken;
import 'package:nexora/models/attendance/workshifts_models.dart';

import '../../models/audit_history_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class WorkshiftsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  WorkshiftsRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  /// Fetches `GET /workshifts/utils/`. Each optional flag/param only
  /// contributes the corresponding data to the response.
  ///
  /// [pageParams], when provided (typically
  /// `UtilsPaginatedList.nextPageQueryParams` from a previous page), are
  /// merged in verbatim to request the next page of a paginated sub-list
  /// without hardcoding its page-param name.
  Future<WorkshiftsUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool location = false,
    bool department = false,
    String? locationSearch,
    int? locationId,
    String? departmentSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    final params = <String, dynamic>{
      if (static_) 'static': true,
      if (companyId != null) 'company_id': companyId,
      if (location) 'location': true,
      if (department) 'department': true,
      if (locationSearch != null && locationSearch.isNotEmpty)
        'location_search': locationSearch,
      if (locationId != null) 'location_id': locationId,
      if (departmentSearch != null && departmentSearch.isNotEmpty)
        'department_search': departmentSearch,
      ...?pageParams,
    };

    final response = await _apiService.get(
      ApiEndpoints.attendanceWorkshiftsUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return WorkshiftsUtilsResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch workshifts utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<WorkshiftsListResponseModel> fetchWorkshifts({
    int? companyId,
    int? locationId,
    int? departmentId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      if (companyId != null) 'company_id': companyId,
      if (locationId != null) 'location_id': locationId,
      if (departmentId != null) 'department_id': departmentId,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.attendanceWorkshiftsFetch,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return WorkshiftsListResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ?? 'Failed to fetch workshifts',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<WorkshiftDetailModel> fetchWorkshiftDetail(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceWorkshiftsDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return WorkshiftDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch workshift details',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<WorkshiftEmployeesResponseModel> fetchWorkshiftEmployees({
    required int workshiftId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.attendanceWorkshiftsEmployees(workshiftId.toString()),
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return WorkshiftEmployeesResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch workshift employees',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<WorkshiftDetailModel> createWorkshift(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.attendanceWorkshiftsCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return WorkshiftDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ?? 'Failed to create workshift',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<WorkshiftDetailModel> updateWorkshift(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.attendanceWorkshiftsUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return WorkshiftDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ?? 'Failed to update workshift',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteWorkshift(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.attendanceWorkshiftsDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) {
        final success = decoded['success'];
        if (success is String && success.isNotEmpty) return success;
      }
      return _apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ?? 'Failed to delete workshift',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<WorkshiftsHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceWorkshiftsHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid workshift history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: WorkshiftsHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch workshift history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}
