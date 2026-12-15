import 'package:dio/dio.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/employee_id_settings_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The `employee-id-settings` feature's client: the settings CRUD, the tools that
/// try them out (preview, generate, analyze, validate, sync) and the audit trail.
class EmployeeIdSettingsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  EmployeeIdSettingsRepository({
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

  /// Decodes a response, or throws the API's own message (else [fallback]) on a
  /// non-2xx status.
  Map<String, dynamic> _body(Response<dynamic> response, String fallback) {
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, fallback);
    }
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  /// `GET /utils/?static=true` → the companies the user can see and the ID
  /// format, padding and case choices.
  Future<EmployeeIdSettingsUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.employeeIdSettingsUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdSettingsUtilsResponse.fromJson(
      _body(response, 'Failed to fetch filters'),
    );
  }

  /// `GET /utils/?company_id=…&location=true&department=true`: the company's
  /// location and department pickers, either or both. They are paged (20) and
  /// searchable (`location_search` / `department_search`). [pageParams] is the
  /// previous page's `nextPageQueryParams`; only its page cursor is forwarded,
  /// so loading more of one list never re-requests the other.
  Future<EmployeeIdScopeOptions> fetchScopeOptions({
    required int companyId,
    bool locations = false,
    bool departments = false,
    String? locationSearch,
    String? departmentSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      if (locations) 'location': true,
      if (departments) 'department': true,
      if (locationSearch != null && locationSearch.isNotEmpty)
        'location_search': locationSearch,
      if (departmentSearch != null && departmentSearch.isNotEmpty)
        'department_search': departmentSearch,
    };
    if (pageParams != null) {
      final cursor = locations && !departments
          ? 'locations_page'
          : 'departments_page';
      final page = pageParams[cursor];
      if (page != null) params[cursor] = page;
    }

    final response = await _apiService.get(
      ApiEndpoints.employeeIdSettingsUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdScopeOptions.fromJson(
      _body(response, 'Failed to fetch locations and departments'),
    );
  }

  /// One page of the location picker; `null` on failure, so a failed search or
  /// "Load More" leaves what is already shown untouched.
  Future<UtilsPaginatedList<EmployeeIdLocationOption>?> fetchLocationOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    try {
      final result = await fetchScopeOptions(
        companyId: companyId,
        locations: true,
        locationSearch: search,
        pageParams: pageParams,
      );
      return result.locations;
    } catch (_) {
      return null;
    }
  }

  /// One page of the department picker; `null` on failure.
  Future<UtilsPaginatedList<EmployeeIdDepartmentOption>?>
  fetchDepartmentOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    try {
      final result = await fetchScopeOptions(
        companyId: companyId,
        departments: true,
        departmentSearch: search,
        pageParams: pageParams,
      );
      return result.departments;
    } catch (_) {
      return null;
    }
  }

  /// `GET /fetch-all/`. [companyId] is required by the API. [idFormat] filters
  /// on the stored template, [isActive] on the status. [search] matches the
  /// company name, the template, the case style and the separator.
  Future<EmployeeIdSettingsListResponseModel> fetchSettings({
    required int companyId,
    String? idFormat,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      if (idFormat != null && idFormat.isNotEmpty) 'id_format': idFormat,
      if (isActive != null) 'is_active': isActive,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.employeeIdSettingsFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    return EmployeeIdSettingsListResponseModel.fromJson(
      _body(response, 'Failed to fetch employee ID settings'),
    );
  }

  /// `GET /{pk}/details/`.
  Future<EmployeeIdSettingsDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeIdSettingsDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdSettingsDetailModel.fromJson(
      _body(response, 'Failed to fetch employee ID settings'),
    );
  }

  /// `POST /create/` (JSON). One record per company: a second one is a 400.
  Future<EmployeeIdSettingsDetailModel> createSettings(
    EmployeeIdSettingsFormData data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.employeeIdSettingsCreate,
      data: data.toJson(),
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdSettingsDetailModel.fromJson(
      _body(response, 'Failed to create employee ID settings'),
    );
  }

  /// `PATCH /{pk}/update/` (JSON). Every field is sent.
  Future<EmployeeIdSettingsDetailModel> updateSettings(
    int pk,
    EmployeeIdSettingsFormData data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.employeeIdSettingsUpdate(pk.toString()),
      data: data.toJson(),
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdSettingsDetailModel.fromJson(
      _body(response, 'Failed to update employee ID settings'),
    );
  }

  /// `DELETE /{pk}/delete/`.
  Future<void> deleteSettings(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.employeeIdSettingsDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    _body(response, 'Failed to delete employee ID settings');
  }

  // ── Tools ─────────────────────────────────────────────────────────────────

  /// `POST /preview/`: the next ID for a location (and department) without
  /// taking it. [settingId] pins which settings to use (else the location's
  /// company's).
  Future<EmployeeIdPreviewResult> preview({
    required int locationId,
    int? departmentId,
    int? companyId,
    int? settingId,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.employeeIdSettingsPreview,
      data: {
        'location_id': locationId,
        if (departmentId != null) 'department_id': departmentId,
        if (companyId != null) 'company_id': companyId,
        if (settingId != null) 'setting_id': settingId,
      },
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdPreviewResult.fromJson(
      _body(response, 'Failed to preview the employee ID'),
    );
  }

  /// `POST /generate-employee-id/`: the next free ID. The settings used are the
  /// location's company's; nothing is reserved.
  Future<EmployeeIdGenerateResult> generate({
    required int locationId,
    int? departmentId,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.employeeIdSettingsGenerate,
      data: {
        'location_id': locationId,
        if (departmentId != null) 'department_id': departmentId,
      },
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdGenerateResult.fromJson(
      _body(response, 'Failed to generate the employee ID'),
    );
  }

  /// `GET /{pk}/analyze-existing-ids/`: every combination's sequence.
  Future<EmployeeIdAnalysisResult> analyze(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeIdSettingsAnalyze(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdAnalysisResult.fromJson(
      _body(response, 'Failed to analyze the employee IDs'),
    );
  }

  /// `POST /analyze-specific-combination/`: one location / department.
  Future<EmployeeIdSpecificAnalysis> analyzeSpecific({
    required int locationId,
    int? departmentId,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.employeeIdSettingsAnalyzeSpecific,
      data: {
        'location_id': locationId,
        if (departmentId != null) 'department_id': departmentId,
      },
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdSpecificAnalysis.fromJson(
      _body(response, 'Failed to analyze the combination'),
    );
  }

  /// `POST /{pk}/validate-settings/`: the settings against the company's first
  /// five locations.
  Future<EmployeeIdValidationResult> validate(int pk) async {
    final response = await _apiService.post(
      ApiEndpoints.employeeIdSettingsValidate(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdValidationResult.fromJson(
      _body(response, 'Failed to validate the settings'),
    );
  }

  /// `POST /{pk}/sync-with-existing-data/`: re-reads the sequences from the
  /// employees that exist.
  Future<EmployeeIdSyncResult> sync(int pk) async {
    final response = await _apiService.post(
      ApiEndpoints.employeeIdSettingsSync(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return EmployeeIdSyncResult.fromJson(
      _body(response, 'Failed to synchronize the settings'),
    );
  }

  // ── History ───────────────────────────────────────────────────────────────

  /// `GET /{pk}/history/` — one record's audit trail.
  Future<AuditHistoryByIdResponse<EmployeeIdSettingsHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeIdSettingsHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch employee ID settings history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid employee ID settings history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: EmployeeIdSettingsHistoryByIdData.fromJson,
    );
  }
}
