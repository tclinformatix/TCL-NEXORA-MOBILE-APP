import 'package:dio/dio.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_group_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import '../leaveManagementRepositories/leave_multipart_request.dart'
    show toMultipartFile;

class CompanyGroupRepository {
  final ApiService _apiService;
  final BackendSource backend;

  CompanyGroupRepository({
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

  /// `GET /company-group/fetch-all/`. [search] matches the name or the website
  /// (not the city, whatever the web's placeholder says).
  Future<CompanyGroupListResponseModel> fetchCompanyGroups({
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
      ApiEndpoints.companyGroupFetch,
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
        'Failed to fetch company groups',
      );
    }
    return CompanyGroupListResponseModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET /company-group/{pk}/detail/`.
  Future<CompanyGroupDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyGroupDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company group',
      );
    }
    return CompanyGroupDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `POST /company-group/create/` — multipart: `name` (required) plus the
  /// optional text fields and image parts that have a value.
  Future<CompanyGroupDetailModel> createCompanyGroup(
    CompanyGroupFormData data,
  ) async {
    final decoded = await _sendMultipart(
      ApiEndpoints.companyGroupCreate,
      method: 'POST',
      data: data,
      failureMessage: 'Failed to create company group',
    );
    return CompanyGroupDetailModel.fromJson(decoded);
  }

  /// `PATCH /company-group/{pk}/update/` — multipart. Every text field is sent
  /// (an empty one clears the value); an image only when a new one was picked,
  /// because the API cannot remove a stored image, only replace it.
  Future<CompanyGroupDetailModel> updateCompanyGroup(
    int pk,
    CompanyGroupFormData data,
  ) async {
    final decoded = await _sendMultipart(
      ApiEndpoints.companyGroupUpdate(pk.toString()),
      method: 'PATCH',
      data: data,
      failureMessage: 'Failed to update company group',
    );
    return CompanyGroupDetailModel.fromJson(decoded);
  }

  /// `ApiService` has no multipart helper (the leave, investment and
  /// offboarding repositories each do this themselves).
  Future<Map<String, dynamic>> _sendMultipart(
    String endpoint, {
    required String method,
    required CompanyGroupFormData data,
    required String failureMessage,
  }) async {
    final formData = FormData();
    formData.fields.addAll(data.toFields(forUpdate: method == 'PATCH').entries);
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

  /// `DELETE /company-group/{pk}/delete/` — no body. The backend refuses (400)
  /// a group that still has companies and says why in `error`.
  Future<void> deleteCompanyGroup(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.companyGroupDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete company group',
      );
    }
  }

  Future<AuditHistoryByIdResponse<CompanyGroupHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyGroupHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company group history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid company group history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: CompanyGroupHistoryByIdData.fromJson,
    );
  }
}
