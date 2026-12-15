import 'package:dio/dio.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import '../leaveManagementRepositories/leave_multipart_request.dart'
    show toMultipartFile;

/// The `company` feature's own client. (`BusinessCompanyRepository` is a
/// different, read-only "list every company" client for other screens'
/// pickers.)
class CompanyRepository {
  final ApiService _apiService;
  final BackendSource backend;

  CompanyRepository({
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

  /// `GET /company/utils/`. Any combination of flags is answered in one call:
  /// [staticData] → the company types and statuses, [companyGroup] → a page of
  /// groups, [industry] → a page of industries.
  ///
  /// [companyGroupSearch] / [industrySearch] narrow those pages on the server.
  /// [pageParams] is the previous page's `nextPageQueryParams`; only the keys
  /// of the list being paged (`company_group*` / `industry*`) are forwarded, so
  /// "Load More" on one list never re-requests the other or the static data.
  Future<CompanyUtilsResponse> fetchUtils({
    bool staticData = false,
    bool companyGroup = false,
    bool industry = false,
    String? companyGroupSearch,
    String? industrySearch,
    Map<String, dynamic>? pageParams,
  }) async {
    final params = <String, dynamic>{
      if (staticData) 'static': true,
      if (companyGroup) 'company_group': true,
      if (industry) 'industry': true,
      if (companyGroupSearch != null && companyGroupSearch.isNotEmpty)
        'company_group_search': companyGroupSearch,
      if (industrySearch != null && industrySearch.isNotEmpty)
        'industry_search': industrySearch,
    };
    if (pageParams != null) {
      for (final entry in pageParams.entries) {
        final prefix = companyGroup ? 'company_group' : 'industry';
        if (entry.key.startsWith(prefix)) params[entry.key] = entry.value;
      }
    }

    final response = await _apiService.get(
      ApiEndpoints.companyUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch filters');
    }
    return CompanyUtilsResponse.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// One page of the form's company group picker. `null` on failure, so a
  /// failed search or "Load More" leaves what is already shown untouched.
  Future<UtilsPaginatedList<CompanyGroupOption>?> fetchCompanyGroupOptions({
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    try {
      final result = await fetchUtils(
        companyGroup: true,
        companyGroupSearch: search,
        pageParams: pageParams,
      );
      return result.companyGroups;
    } catch (_) {
      return null;
    }
  }

  /// One page of the form's industry picker; `null` on failure.
  Future<UtilsPaginatedList<CompanyIndustryOption>?> fetchIndustryOptions({
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    try {
      final result = await fetchUtils(
        industry: true,
        industrySearch: search,
        pageParams: pageParams,
      );
      return result.industries;
    } catch (_) {
      return null;
    }
  }

  /// `GET /company/fetch-all/`. [search] matches the name, short name, city
  /// and — as the stored codes — the company type, country and status.
  Future<CompanyListResponseModel> fetchCompanies({
    String? companyType,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      if (companyType != null && companyType.isNotEmpty)
        'company_type': companyType,
      if (status != null && status.isNotEmpty) 'status': status,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.companyFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch companies');
    }
    return CompanyListResponseModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET /company/{pk}/details/`.
  Future<CompanyDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch company');
    }
    return CompanyDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `POST /company/create/` — multipart: `name` and `company_type` (required)
  /// plus the optional text fields and image parts that have a value.
  Future<CompanyDetailModel> createCompany(CompanyFormData data) async {
    final decoded = await _sendMultipart(
      ApiEndpoints.companyCreate,
      method: 'POST',
      data: data,
      failureMessage: 'Failed to create company',
    );
    return CompanyDetailModel.fromJson(decoded);
  }

  /// `PATCH /company/{pk}/update/` — multipart. Every text field is sent (an
  /// empty one clears the value); an image only when a new one was picked,
  /// because the API cannot remove a stored image, only replace it.
  Future<CompanyDetailModel> updateCompany(int pk, CompanyFormData data) async {
    final decoded = await _sendMultipart(
      ApiEndpoints.companyUpdate(pk.toString()),
      method: 'PATCH',
      data: data,
      failureMessage: 'Failed to update company',
    );
    return CompanyDetailModel.fromJson(decoded);
  }

  /// `ApiService` has no multipart helper (the leave, investment, offboarding
  /// and company group repositories each do this themselves).
  Future<Map<String, dynamic>> _sendMultipart(
    String endpoint, {
    required String method,
    required CompanyFormData data,
    required String failureMessage,
  }) async {
    final formData = FormData();
    formData.fields.addAll(data.toFields(forUpdate: method == 'PATCH'));
    for (final entry in data.files.entries) {
      formData.files.add(
        MapEntry(entry.key.field, await toMultipartFile(entry.value)),
      );
    }

    final options = Options(
      contentType: 'multipart/form-data',
      extra: {'requiresAuth': true, 'backend': backend},
    );
    final url = _apiService.absoluteUrl(backend: backend, endpoint: endpoint);
    final response = method == 'PATCH'
        ? await _apiService.dio.patch<dynamic>(
            url,
            data: formData,
            options: options,
          )
        : await _apiService.dio.post<dynamic>(
            url,
            data: formData,
            options: options,
          );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, failureMessage);
    }
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  Future<AuditHistoryByIdResponse<CompanyHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.companyHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid company history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: CompanyHistoryByIdData.fromJson,
    );
  }
}
