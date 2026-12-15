import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/salary/bonus_type_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class BonusTypeRepository {
  final ApiService _apiService;
  final BackendSource backend;

  BonusTypeRepository({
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

  /// `GET /bonus-types/utils/?static=true` — the companies the user may use and
  /// the calculation types.
  Future<SalaryTypeUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.bonusTypeUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch bonus type filters',
      );
    }
    return SalaryTypeUtilsResponse.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET /bonus-types/fetch-all/`. `company_id` is mandatory server-side.
  Future<BonusTypesListResponseModel> fetchBonusTypes({
    required int companyId,
    String? calculationType,
    bool? isTaxable,
    bool? isRecurring,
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
      if (isRecurring != null) 'is_recurring': isRecurring,
      if (isActive != null) 'is_active': isActive,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.bonusTypeFetch,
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
        'Failed to fetch bonus types',
      );
    }
    return BonusTypesListResponseModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET /bonus-types/{pk}/details/`.
  Future<BonusTypeDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.bonusTypeDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch bonus type details',
      );
    }
    return BonusTypeDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `POST /bonus-types/create/` — `company`, `bonus_name`, `calculation_type`,
  /// `default_amount`, `percentage`, `is_taxable`, `is_recurring`, `is_active`,
  /// `description`. The code is generated.
  Future<BonusTypeDetailModel> createBonusType(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.bonusTypeCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create bonus type',
      );
    }
    return BonusTypeDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `PATCH /bonus-types/{pk}/update/`. Neither the company nor the code can be
  /// changed.
  Future<BonusTypeDetailModel> updateBonusType(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.bonusTypeUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update bonus type',
      );
    }
    return BonusTypeDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `DELETE /bonus-types/{pk}/delete/`. Refused while any bonus record uses the
  /// type. Answers `{"detail": ...}`, which `extractMessage` does not read, so
  /// this reports no message of its own.
  Future<void> deleteBonusType(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.bonusTypeDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete bonus type',
      );
    }
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.bonusTypeHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch bonus type history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid bonus type history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );
  }
}
