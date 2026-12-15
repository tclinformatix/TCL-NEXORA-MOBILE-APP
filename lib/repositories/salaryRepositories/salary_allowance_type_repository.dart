import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/salary/salary_allowance_type_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class SalaryAllowanceTypeRepository {
  final ApiService _apiService;
  final BackendSource backend;

  SalaryAllowanceTypeRepository({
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

  /// `GET /allowance-types/utils/?static=true` — the companies the user may
  /// use and the calculation types.
  Future<SalaryTypeUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.salaryAllowanceTypeUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary allowance type filters',
      );
    }
    return SalaryTypeUtilsResponse.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET /allowance-types/fetch-all/`. `company_id` is mandatory server-side.
  Future<SalaryAllowanceTypesListResponseModel> fetchAllowanceTypes({
    required int companyId,
    String? calculationType,
    bool? isTaxable,
    bool? isMandatory,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      if (calculationType != null && calculationType.isNotEmpty)
        'calculation_type': calculationType,
      if (isTaxable != null) 'is_taxable': isTaxable,
      if (isMandatory != null) 'is_mandatory': isMandatory,
      if (isActive != null) 'is_active': isActive,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.salaryAllowanceTypeFetch,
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
        'Failed to fetch salary allowance types',
      );
    }
    return SalaryAllowanceTypesListResponseModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET /allowance-types/{pk}/details/`.
  Future<SalaryAllowanceTypeDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryAllowanceTypeDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary allowance type details',
      );
    }
    return SalaryAllowanceTypeDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `POST /allowance-types/create/` — `company`, `allowance_name`,
  /// `calculation_type`, `default_amount`, `is_taxable`, `is_mandatory`,
  /// `is_active`, `description`. The code is generated.
  Future<SalaryAllowanceTypeDetailModel> createAllowanceType(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.salaryAllowanceTypeCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create salary allowance type',
      );
    }
    return SalaryAllowanceTypeDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `PATCH /allowance-types/{pk}/update/`. Neither the company nor the code
  /// can be changed.
  Future<SalaryAllowanceTypeDetailModel> updateAllowanceType(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.salaryAllowanceTypeUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update salary allowance type',
      );
    }
    return SalaryAllowanceTypeDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `DELETE /allowance-types/{pk}/delete/`. Answers `{"detail": ...}`, which
  /// `extractMessage` does not read, so this reports no message of its own.
  Future<void> deleteAllowanceType(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.salaryAllowanceTypeDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete salary allowance type',
      );
    }
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryAllowanceTypeHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary allowance type history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid salary allowance type history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );
  }
}
