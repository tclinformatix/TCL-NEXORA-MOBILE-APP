import '../../models/audit_history_models.dart';
import '../../models/payroll/attendance_pay_rule_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// Attendance pay rules (`payroll-settings/attendance-rules/`), plus the
/// location / department / employee / pay period pickers its forms use.
class AttendancePayRuleRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AttendancePayRuleRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  bool _isOk(int? status) => status != null && status >= 200 && status < 300;

  ApiException _failure(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Map<String, dynamic> _body(dynamic response, String fallback) {
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      throw _failure(response.statusCode as int?, decoded, fallback);
    }
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  /// `GET attendance-rules/utils/?static=true`: companies plus the status and
  /// rule-type choices.
  Future<AttendancePayRuleUtils> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.attendancePayRulesUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );
    return AttendancePayRuleUtils.fromJson(
      _body(response, 'Failed to fetch attendance pay rule filters'),
    );
  }

  /// `GET attendance-rules/utils/?company_id=…&location=true&department=true`:
  /// the scope pickers, either or both, 20 a page and server-searched
  /// (`location_search` / `department_search`). Only the page cursor of
  /// [pageParams] is forwarded, so loading more of one list never re-requests
  /// the other. Locations and departments are independent here — the
  /// department list is deliberately *not* narrowed by a chosen location.
  Future<AttendancePayRuleScopeUtils> fetchScopeOptions({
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
      ApiEndpoints.attendancePayRulesUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    return AttendancePayRuleScopeUtils.fromJson(
      _body(response, 'Failed to fetch locations and departments'),
    );
  }

  /// One page of the location picker; `null` on failure, so a failed search or
  /// "Load More" leaves what is already shown untouched.
  Future<UtilsPaginatedList<AttendancePayRuleScopeOption>?>
  fetchLocationOptions({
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
  Future<UtilsPaginatedList<AttendancePayRuleScopeOption>?>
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

  /// One page of the preview's employee picker (active employees); `null` on
  /// failure.
  Future<UtilsPaginatedList<AttendancePayPreviewEmployeeOption>?>
  fetchEmployeeOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    try {
      final params = <String, dynamic>{
        'company_id': companyId,
        'employee': true,
        if (search != null && search.isNotEmpty) 'employee_search': search,
      };
      final page = pageParams?['employees_page'];
      if (page != null) params['employees_page'] = page;

      final response = await _apiService.get(
        ApiEndpoints.attendancePayRulesUtils,
        queryParams: params,
        requiresAuth: true,
        backend: backend,
      );
      return AttendancePayPreviewUtils.fromJson(
        _body(response, 'Failed to fetch employees'),
      ).employees;
    } catch (_) {
      return null;
    }
  }

  /// One page of the preview's pay period picker; `null` on failure.
  Future<UtilsPaginatedList<AttendancePayPreviewPeriodOption>?>
  fetchPayPeriodOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    try {
      final params = <String, dynamic>{
        'company_id': companyId,
        'pay_period': true,
        if (search != null && search.isNotEmpty) 'pay_period_search': search,
      };
      final page = pageParams?['payperiods_page'];
      if (page != null) params['payperiods_page'] = page;

      final response = await _apiService.get(
        ApiEndpoints.attendancePayRulesUtils,
        queryParams: params,
        requiresAuth: true,
        backend: backend,
      );
      return AttendancePayPreviewUtils.fromJson(
        _body(response, 'Failed to fetch pay periods'),
      ).payPeriods;
    } catch (_) {
      return null;
    }
  }

  /// `GET attendance-rules/?company_id=…`: the company's whole rule set, **not
  /// paginated** — a narrower rule only reads correctly next to the one it
  /// overrides. [search] matches status, scope and rule type server-side.
  Future<List<AttendancePayRuleModel>> fetchRules({
    required int companyId,
    String? status,
    int? locationId,
    int? departmentId,
    bool? isActive,
    String? search,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.attendancePayRulesFetch,
      queryParams: {
        'company_id': companyId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (locationId != null) 'location_id': locationId,
        if (departmentId != null) 'department_id': departmentId,
        if (isActive != null) 'is_active': isActive,
        if (search != null && search.isNotEmpty) 'search': search,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch attendance pay rules',
      );
    }
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(AttendancePayRuleModel.fromJson)
        .toList(growable: false);
  }

  Future<AttendancePayRuleModel> createRule(Map<String, dynamic> body) async {
    final response = await _apiService.post(
      ApiEndpoints.attendancePayRulesCreate,
      data: body,
      requiresAuth: true,
      backend: backend,
    );
    return AttendancePayRuleModel.fromJson(
      _body(response, 'Failed to create the attendance pay rule'),
    );
  }

  /// `PATCH {id}/update/` — a true partial update here (unlike payroll
  /// settings), though the form sends everything it edits.
  Future<AttendancePayRuleModel> updateRule(
    String pk,
    Map<String, dynamic> body,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.attendancePayRulesUpdate(pk),
      data: body,
      requiresAuth: true,
      backend: backend,
    );
    return AttendancePayRuleModel.fromJson(
      _body(response, 'Failed to update the attendance pay rule'),
    );
  }

  /// Deleting a company-wide rule makes its status "paid in full" again unless
  /// a broader rule covers it; the API says so in its `success` message.
  Future<String?> deleteRule(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.attendancePayRulesDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to delete the attendance pay rule',
      );
    }
    if (decoded is Map<String, dynamic>) {
      final success = decoded['success'];
      if (success is String && success.isNotEmpty) return success;
    }
    return null;
  }

  /// `GET preview/`: a dry run of the rules in force for the pay period against
  /// the employee's real attendance. Writes nothing.
  Future<AttendancePayPreviewResult> fetchPreview({
    required String employeeId,
    required int payPeriodId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.attendancePayRulesPreview,
      queryParams: {'employee_id': employeeId, 'pay_period_id': payPeriodId},
      requiresAuth: true,
      backend: backend,
    );
    return AttendancePayPreviewResult.fromJson(
      _body(response, 'Failed to preview the attendance deductions'),
    );
  }

  Future<AuditHistoryByIdResponse<AttendancePayRuleHistoryByIdData>>
  fetchHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.attendancePayRulesHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch the attendance pay rule history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid attendance pay rule history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: AttendancePayRuleHistoryByIdData.fromJson,
    );
  }
}
