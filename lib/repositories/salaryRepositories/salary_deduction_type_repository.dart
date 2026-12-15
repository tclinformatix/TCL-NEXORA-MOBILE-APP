import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/salary/salary_deduction_type_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class SalaryDeductionTypeRepository {
  final ApiService _apiService;
  final BackendSource backend;

  SalaryDeductionTypeRepository({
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

  /// `GET /deduction-types/utils/?static=true` — the companies the user may
  /// use, the calculation types and the categories.
  Future<SalaryTypeUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.salaryDeductionTypeUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary deduction type filters',
      );
    }
    return SalaryTypeUtilsResponse.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET /deduction-types/fetch-all/`. `company_id` is mandatory server-side.
  Future<SalaryDeductionTypesListResponseModel> fetchDeductionTypes({
    required int companyId,
    String? category,
    String? calculationType,
    bool? isMandatory,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      if (category != null && category.isNotEmpty) 'category': category,
      if (calculationType != null && calculationType.isNotEmpty)
        'calculation_type': calculationType,
      if (isMandatory != null) 'is_mandatory': isMandatory,
      if (isActive != null) 'is_active': isActive,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.salaryDeductionTypeFetch,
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
        'Failed to fetch salary deduction types',
      );
    }
    return SalaryDeductionTypesListResponseModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET /deduction-types/{pk}/details/`.
  Future<SalaryDeductionTypeDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryDeductionTypeDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary deduction type details',
      );
    }
    return SalaryDeductionTypeDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `POST /deduction-types/create/` — `company`, `deduction_name`,
  /// `category`, `calculation_type`, `default_amount`, `max_deduction_amount`
  /// (`null` for no cap), `is_mandatory`, `is_active`, `description`. The code
  /// is generated.
  Future<SalaryDeductionTypeDetailModel> createDeductionType(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.salaryDeductionTypeCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create salary deduction type',
      );
    }
    return SalaryDeductionTypeDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `PATCH /deduction-types/{pk}/update/`. Neither the company nor the code
  /// can be changed; `max_deduction_amount: null` clears the cap.
  Future<SalaryDeductionTypeDetailModel> updateDeductionType(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.salaryDeductionTypeUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update salary deduction type',
      );
    }
    return SalaryDeductionTypeDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `DELETE /deduction-types/{pk}/delete/`. Answers `{"detail": ...}`, which
  /// `extractMessage` does not read, so this reports no message of its own.
  Future<void> deleteDeductionType(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.salaryDeductionTypeDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete salary deduction type',
      );
    }
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryDeductionTypeHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary deduction type history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid salary deduction type history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );
  }
}
