import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/payroll/manual_tax_models.dart';
import '../../models/payroll/tax_common_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class ManualTaxRepository {
  final ApiService _apiService;
  final BackendSource backend;

  ManualTaxRepository({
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

  Future<dynamic> _get(
    String endpoint,
    String fallbackMessage, {
    Map<String, dynamic>? queryParams,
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
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, fallbackMessage);
    }
    return decoded;
  }

  /// `GET manual-tax/utils/?static=true` — the companies the user may use.
  Future<TaxCompaniesUtils> fetchUtils() async {
    final decoded = await _get(
      ApiEndpoints.manualTaxUtils,
      'Failed to fetch manual tax filters',
      queryParams: {'static': true},
    );
    return TaxCompaniesUtils.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET manual-tax/utils/?company_id=…&<flag>=true…` — any of the four
  /// pickers in one call, 20 a page. [locationId] narrows the departments and
  /// employees, [departmentId] the employees (the designation list is never
  /// narrowed). [search] and [pageParams] are for **one** list only, so they
  /// are applied when exactly one kind is asked for; only that list's page
  /// cursor of [pageParams] is forwarded, so loading more of one never
  /// re-requests another.
  Future<ManualTaxOptionsResponse> fetchOptions({
    required int companyId,
    required Set<ManualTaxOptionKind> kinds,
    int? locationId,
    int? departmentId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      for (final kind in kinds) kind.flag: true,
      if (locationId != null) 'location_id': locationId,
      if (departmentId != null) 'department_id': departmentId,
    };
    if (kinds.length == 1) {
      final kind = kinds.single;
      if (search != null && search.isNotEmpty) {
        params[kind.searchParam] = search;
      }
      final page = pageParams?[kind.pageParam];
      if (page != null) params[kind.pageParam] = page;
    }

    final decoded = await _get(
      ApiEndpoints.manualTaxUtils,
      'Failed to fetch the manual tax pickers',
      queryParams: params,
    );
    return ManualTaxOptionsResponse.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET manual-tax/fetch-all/`. `company_id` is mandatory server-side;
  /// `search` matches the employee's name and code.
  Future<ManualTaxListResponse> fetchManualTaxes({
    required int companyId,
    int? locationId,
    int? departmentId,
    int? designationId,
    String? employeeId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final decoded = await _get(
      ApiEndpoints.manualTaxFetch,
      'Failed to fetch manual taxes',
      queryParams: {
        'company_id': companyId,
        if (locationId != null) 'location_id': locationId,
        if (departmentId != null) 'department_id': departmentId,
        if (designationId != null) 'designation_id': designationId,
        if (employeeId != null && employeeId.isNotEmpty)
          'employee_id': employeeId,
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      cancelToken: cancelToken,
    );
    return ManualTaxListResponse.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `POST manual-tax/create/` — `company`, `employee` (the code), `amount`.
  Future<void> createManualTax(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.manualTaxCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to create manual tax',
      );
    }
  }

  /// `PATCH manual-tax/{pk}/update/` — only `amount` can change.
  Future<void> updateManualTax(int pk, Map<String, dynamic> data) async {
    final response = await _apiService.patch(
      ApiEndpoints.manualTaxUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to update manual tax',
      );
    }
  }

  /// `DELETE manual-tax/{pk}/delete/` — answers 204.
  Future<void> deleteManualTax(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.manualTaxDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete manual tax',
      );
    }
  }

  Future<AuditHistoryByIdResponse<TaxHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final decoded = await _get(
      ApiEndpoints.manualTaxHistoryById(pk.toString()),
      'Failed to fetch manual tax history',
    );
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(message: 'Invalid manual tax history response');
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: TaxHistoryByIdData.fromJson,
    );
  }
}
