import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/salary/bonus_record_models.dart' show BonusEmployeeOption;
import '../../models/salaryAppraisal/salary_appraisal_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// Company Salary Appraisal Settings (`company-salary-appraisal-settings/`).
class SalaryAppraisalSettingRepository {
  final ApiService _apiService;
  final BackendSource backend;

  SalaryAppraisalSettingRepository({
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

  Future<Map<String, dynamic>> _getJson(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String failureMessage,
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
      throw _failure(response.statusCode, decoded, failureMessage);
    }
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  /// `GET utils/?static=true` — the companies the user may use.
  Future<List<SalaryTypeCompanyModel>> fetchCompanies() async {
    final json = await _getJson(
      ApiEndpoints.salaryAppraisalSettingUtils,
      queryParams: {'static': true},
      failureMessage: 'Failed to fetch salary appraisal filters',
    );
    return SalaryAppraisalSettingUtilsResponse.fromJson(json).companies;
  }

  /// `GET utils/?employee=true&company_id=…` — a company's active employees,
  /// 20 a page. [pageParams] is the previous page's `nextPageQueryParams`,
  /// passed through unchanged for "Load More".
  Future<UtilsPaginatedList<BonusEmployeeOption>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final json = await _getJson(
      ApiEndpoints.salaryAppraisalSettingUtils,
      queryParams: {
        'company_id': companyId,
        'employee': true,
        if (search != null && search.isNotEmpty) 'employee_search': search,
        ...?pageParams,
      },
      failureMessage: 'Failed to fetch employees',
    );
    return SalaryAppraisalSettingUtilsResponse.fromJson(json).employees ??
        UtilsPaginatedList<BonusEmployeeOption>.initial();
  }

  /// `GET fetch/`. `company_id` is mandatory server-side; there is no search.
  Future<SalaryAppraisalSettingsListResponse> fetchSettings({
    required int companyId,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return SalaryAppraisalSettingsListResponse.fromJson(
      await _getJson(
        ApiEndpoints.salaryAppraisalSettingFetch,
        queryParams: {
          'company_id': companyId,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch salary appraisal settings',
        cancelToken: cancelToken,
      ),
    );
  }

  /// `GET {pk}/details/`.
  Future<SalaryAppraisalSettingDetailModel> fetchDetails(int pk) async {
    return SalaryAppraisalSettingDetailModel.fromJson(
      await _getJson(
        ApiEndpoints.salaryAppraisalSettingDetails(pk.toString()),
        failureMessage: 'Failed to fetch salary appraisal setting details',
      ),
    );
  }

  /// `POST create/` — `company`, `policy`, `date`, `month` and the
  /// `skip_employees` codes. One setting per company.
  Future<SalaryAppraisalSettingDetailModel> createSetting(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.salaryAppraisalSettingCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create salary appraisal setting',
      );
    }
    return SalaryAppraisalSettingDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `PATCH {pk}/update/`. Partial: only the keys sent change (the company never
  /// does). `skip_employees` replaces the whole exempted list.
  Future<SalaryAppraisalSettingDetailModel> updateSetting(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.salaryAppraisalSettingUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update salary appraisal setting',
      );
    }
    return SalaryAppraisalSettingDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `DELETE {pk}/delete/`. Refused once increment requests belong to it.
  Future<void> deleteSetting(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.salaryAppraisalSettingDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete salary appraisal setting',
      );
    }
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryAppraisalSettingHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary appraisal setting history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid salary appraisal setting history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );
  }
}
