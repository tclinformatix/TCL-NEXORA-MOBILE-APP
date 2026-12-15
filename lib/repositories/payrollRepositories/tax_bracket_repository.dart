import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/payroll/tax_bracket_models.dart';
import '../../models/payroll/tax_common_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class TaxBracketRepository {
  final ApiService _apiService;
  final BackendSource backend;

  TaxBracketRepository({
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

  /// `GET tax-brackets/utils/?static=true` — the companies the user may use.
  Future<TaxCompaniesUtils> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.taxBracketUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch tax bracket filters',
      );
    }
    return TaxCompaniesUtils.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET tax-brackets/fetch-all/`. `company_id` is mandatory server-side;
  /// `search` matches the bracket name and gender.
  Future<TaxBracketListResponse> fetchBrackets({
    required int companyId,
    String? gender,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.taxBracketFetch,
      queryParams: {
        'company_id': companyId,
        if (gender != null && gender.isNotEmpty) 'gender': gender,
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch tax brackets',
      );
    }
    return TaxBracketListResponse.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `POST tax-brackets/create/`.
  Future<TaxBracketModel> createBracket(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.taxBracketCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create tax bracket',
      );
    }
    return TaxBracketModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `PATCH tax-brackets/{pk}/update/`. Despite the verb the view's serializer
  /// is not `partial`, so the whole record goes, `company` included (the
  /// overlap check is skipped without it).
  Future<TaxBracketModel> updateBracket(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.taxBracketUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update tax bracket',
      );
    }
    return TaxBracketModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `DELETE tax-brackets/{pk}/delete/` — answers 204.
  Future<void> deleteBracket(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.taxBracketDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete tax bracket',
      );
    }
  }

  Future<AuditHistoryByIdResponse<TaxHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.taxBracketHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch tax bracket history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid tax bracket history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: TaxHistoryByIdData.fromJson,
    );
  }
}
