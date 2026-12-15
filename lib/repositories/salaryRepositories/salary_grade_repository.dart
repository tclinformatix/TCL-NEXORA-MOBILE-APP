import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/salary/salary_grade_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class SalaryGradeRepository {
  final ApiService _apiService;
  final BackendSource backend;

  SalaryGradeRepository({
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

  /// `GET /salary-grades/utils/?static=true` — the companies the user may use.
  Future<SalaryGradesUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.salaryGradeUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary grade filters',
      );
    }
    return SalaryGradesUtilsResponse.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET /salary-grades/fetch-all/`. `company_id` is mandatory server-side.
  /// [minSalary] / [maxSalary] are passed through as typed: the backend keeps
  /// grades whose minimum is at least [minSalary] and whose maximum is at most
  /// [maxSalary].
  Future<SalaryGradesListResponseModel> fetchSalaryGrades({
    required int companyId,
    bool? isActive,
    String? minSalary,
    String? maxSalary,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      if (isActive != null) 'is_active': isActive,
      if (minSalary != null && minSalary.isNotEmpty) 'min_salary': minSalary,
      if (maxSalary != null && maxSalary.isNotEmpty) 'max_salary': maxSalary,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.salaryGradeFetch,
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
        'Failed to fetch salary grades',
      );
    }
    return SalaryGradesListResponseModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `POST /salary-grades/create/` — `company`, `grade_name`, `min_salary`,
  /// `max_salary`, `description`, `is_active`. The code is generated.
  Future<SalaryGradeModel> createSalaryGrade(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.salaryGradeCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create salary grade',
      );
    }
    return SalaryGradeModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `PATCH /salary-grades/{pk}/update/`. The code cannot be changed.
  Future<SalaryGradeModel> updateSalaryGrade(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.salaryGradeUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update salary grade',
      );
    }
    return SalaryGradeModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `POST /salary-grades/{pk}/clone/` with an empty body: a straight copy into
  /// the same company (any field in the body would override the source's).
  Future<SalaryGradeModel> cloneSalaryGrade(int pk) async {
    final response = await _apiService.post(
      ApiEndpoints.salaryGradeClone(pk.toString()),
      data: const {},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to clone salary grade',
      );
    }
    return SalaryGradeModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `DELETE /salary-grades/{pk}/delete/`. Answers `{"detail": ...}`, which
  /// `extractMessage` does not read, so this reports no message of its own.
  Future<void> deleteSalaryGrade(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.salaryGradeDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete salary grade',
      );
    }
  }

  Future<AuditHistoryByIdResponse<SalaryGradeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryGradeHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary grade history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid salary grade history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: SalaryGradeHistoryByIdData.fromJson,
    );
  }
}
