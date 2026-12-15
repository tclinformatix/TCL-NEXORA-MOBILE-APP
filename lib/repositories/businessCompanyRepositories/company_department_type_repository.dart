import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_department_type_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The `company-department-type` feature's client.
class CompanyDepartmentTypeRepository {
  final ApiService _apiService;
  final BackendSource backend;

  CompanyDepartmentTypeRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  bool _isSuccess(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;

  ApiException _failure(
    int? statusCode,
    dynamic decoded,
    String fallbackMessage,
  ) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallbackMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Map<String, dynamic> _map(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : {};

  /// `GET /company-department-type/utils/?static=true` → the companies the
  /// user can see.
  Future<DepartmentTypeUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.companyDepartmentTypeUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch filters');
    }
    return DepartmentTypeUtilsResponse.fromJson(_map(decoded));
  }

  /// `GET /company-department-type/fetch-all/`. [companyId] is required by the
  /// API; [search] matches the type's name.
  Future<DepartmentTypeListResponseModel> fetchDepartmentTypes({
    required int companyId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.companyDepartmentTypeFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch department types',
      );
    }
    return DepartmentTypeListResponseModel.fromJson(_map(decoded));
  }

  /// `POST /company-department-type/create/` (JSON).
  Future<DepartmentTypeModel> createDepartmentType(
    DepartmentTypeFormData data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.companyDepartmentTypeCreate,
      data: data.toJson(),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create department type',
      );
    }
    return DepartmentTypeModel.fromJson(_map(decoded));
  }

  /// `PATCH /company-department-type/{pk}/update/` (JSON): the type and the
  /// description. The company is not sent.
  Future<DepartmentTypeModel> updateDepartmentType(
    int pk,
    DepartmentTypeFormData data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.companyDepartmentTypeUpdate(pk.toString()),
      data: data.toJson(forUpdate: true),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update department type',
      );
    }
    return DepartmentTypeModel.fromJson(_map(decoded));
  }

  /// `DELETE /company-department-type/{pk}/delete/`. A success answers an empty
  /// body.
  Future<void> deleteDepartmentType(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.companyDepartmentTypeDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete department type',
      );
    }
  }

  /// `GET /company-department-type/{pk}/history/` — one record's audit trail.
  Future<AuditHistoryByIdResponse<DepartmentTypeHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyDepartmentTypeHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch department type history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid department type history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: DepartmentTypeHistoryByIdData.fromJson,
    );
  }
}
