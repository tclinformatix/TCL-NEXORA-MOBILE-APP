import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/salary/salary_structure_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class SalaryStructureRepository {
  final ApiService _apiService;
  final BackendSource backend;

  SalaryStructureRepository({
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

  Future<Map<String, dynamic>> _postJson(
    String endpoint, {
    required Map<String, dynamic> data,
    required String failureMessage,
  }) async {
    final response = await _apiService.post(
      endpoint,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, failureMessage);
    }
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  /// `GET /salary-structures/utils/?static=true` — the companies the user may
  /// use and the salary types.
  Future<SalaryStructureUtilsResponse> fetchUtils() async {
    return SalaryStructureUtilsResponse.fromJson(
      await _getJson(
        ApiEndpoints.salaryStructureUtils,
        queryParams: {'static': true},
        failureMessage: 'Failed to fetch salary structure filters',
      ),
    );
  }

  /// `GET /salary-structures/utils/?company_id=…` with any of the four paged
  /// lists (`salary_grade`, `allowance_type`, `deduction_type`, `employee`)
  /// switched on, so a first load can batch them into one call. [pageParams] is
  /// the previous page's `nextPageQueryParams`, passed through unchanged for
  /// "Load More".
  Future<SalaryStructureUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool grades = false,
    bool allowanceTypes = false,
    bool deductionTypes = false,
    bool employees = false,
    String? gradeSearch,
    String? allowanceTypeSearch,
    String? deductionTypeSearch,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    return SalaryStructureUtilsResponse.fromJson(
      await _getJson(
        ApiEndpoints.salaryStructureUtils,
        queryParams: {
          'company_id': companyId,
          if (grades) 'salary_grade': true,
          if (allowanceTypes) 'allowance_type': true,
          if (deductionTypes) 'deduction_type': true,
          if (employees) 'employee': true,
          if (gradeSearch != null && gradeSearch.isNotEmpty)
            'salary_grade_search': gradeSearch,
          if (allowanceTypeSearch != null && allowanceTypeSearch.isNotEmpty)
            'allowance_type_search': allowanceTypeSearch,
          if (deductionTypeSearch != null && deductionTypeSearch.isNotEmpty)
            'deduction_type_search': deductionTypeSearch,
          if (employeeSearch != null && employeeSearch.isNotEmpty)
            'employee_search': employeeSearch,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch salary structure options',
      ),
    );
  }

  /// `GET /salary-structures/fetch-all/`. `company_id` is mandatory
  /// server-side; [salaryType] is `BASE_SALARY` or `HOURLY_RATE`.
  Future<SalaryStructuresListResponseModel> fetchStructures({
    required int companyId,
    int? salaryGradeId,
    String? salaryType,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return SalaryStructuresListResponseModel.fromJson(
      await _getJson(
        ApiEndpoints.salaryStructureFetch,
        queryParams: {
          'company_id': companyId,
          if (salaryGradeId != null) 'salary_grade_id': salaryGradeId,
          if (salaryType != null && salaryType.isNotEmpty)
            'salary_type': salaryType,
          if (isActive != null) 'is_active': isActive,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch salary structures',
        cancelToken: cancelToken,
      ),
    );
  }

  /// `GET /salary-structures/{pk}/details/`.
  Future<SalaryStructureDetailModel> fetchDetails(int pk) async {
    return SalaryStructureDetailModel.fromJson(
      await _getJson(
        ApiEndpoints.salaryStructureDetails(pk.toString()),
        failureMessage: 'Failed to fetch salary structure details',
      ),
    );
  }

  /// `POST /salary-structures/create/` — `company`, `structure_name`,
  /// `salary_grade`, exactly one of `base_salary` / `hourly_rate`,
  /// `allowances`, `deductions`, `is_active`, `description`.
  Future<SalaryStructureDetailModel> createStructure(
    Map<String, dynamic> data,
  ) async {
    return SalaryStructureDetailModel.fromJson(
      await _postJson(
        ApiEndpoints.salaryStructureCreate,
        data: data,
        failureMessage: 'Failed to create salary structure',
      ),
    );
  }

  /// `PATCH /salary-structures/{pk}/update/`. Partial: only the keys sent
  /// change (the company never does). Sending `allowances` / `deductions`
  /// replaces the whole list.
  Future<SalaryStructureDetailModel> updateStructure(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.salaryStructureUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update salary structure',
      );
    }
    return SalaryStructureDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `DELETE /salary-structures/{pk}/delete/`. Refused while employees are
  /// assigned. Answers `{"detail": ...}`, which `extractMessage` does not read.
  Future<void> deleteStructure(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.salaryStructureDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete salary structure',
      );
    }
  }

  /// `POST /salary-structures/{pk}/clone/`. Any key in [data] overrides the
  /// source; the app sends only the new `structure_name`.
  Future<SalaryStructureDetailModel> cloneStructure(
    int pk,
    Map<String, dynamic> data,
  ) async {
    return SalaryStructureDetailModel.fromJson(
      await _postJson(
        ApiEndpoints.salaryStructureClone(pk.toString()),
        data: data,
        failureMessage: 'Failed to clone salary structure',
      ),
    );
  }

  /// `GET /salary-structures/{pk}/breakdown/`. [baseSalary] or [hourlyRate]
  /// (never both) prices a custom salary instead of the structure's own.
  Future<SalaryStructureBreakdownResponse> fetchBreakdown(
    int pk, {
    String? baseSalary,
    String? hourlyRate,
  }) async {
    return SalaryStructureBreakdownResponse.fromJson(
      await _getJson(
        ApiEndpoints.salaryStructureBreakdown(pk.toString()),
        queryParams: {
          if (baseSalary != null && baseSalary.isNotEmpty)
            'base_salary': baseSalary,
          if (hourlyRate != null && hourlyRate.isNotEmpty)
            'hourly_rate': hourlyRate,
        },
        failureMessage: 'Failed to calculate the salary breakdown',
      ),
    );
  }

  /// `GET /salary-structures/{pk}/validate/`.
  Future<SalaryStructureValidation> validateStructure(int pk) async {
    return SalaryStructureValidation.fromJson(
      await _getJson(
        ApiEndpoints.salaryStructureValidate(pk.toString()),
        failureMessage: 'Failed to validate the salary structure',
      ),
    );
  }

  /// `POST /salary-structures/compare/` — two or more structure ids, and an
  /// optional [baseSalary] that prices them all.
  Future<SalaryStructureComparison> compareStructures({
    required List<int> structureIds,
    String? baseSalary,
  }) async {
    return SalaryStructureComparison.fromJson(
      await _postJson(
        ApiEndpoints.salaryStructureCompare,
        data: {
          'structures': structureIds,
          if (baseSalary != null && baseSalary.isNotEmpty)
            'base_salary': baseSalary,
        },
        failureMessage: 'Failed to compare the salary structures',
      ),
    );
  }

  /// `GET /salary-structures/summary/` — every structure of the company, priced.
  Future<SalaryStructureSummary> fetchSummary({
    required int companyId,
    bool includeInactive = true,
  }) async {
    return SalaryStructureSummary.fromJson(
      await _getJson(
        ApiEndpoints.salaryStructureSummary,
        queryParams: {
          'company_id': companyId,
          'include_inactive': includeInactive,
        },
        failureMessage: 'Failed to fetch the salary structure summary',
      ),
    );
  }

  /// `GET /salary-structures/{pk}/employees/` — the employees assigned to it.
  Future<SalaryStructureEmployeesResponseModel> fetchEmployees(
    int pk, {
    String? search,
    bool? isActive,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return SalaryStructureEmployeesResponseModel.fromJson(
      await _getJson(
        ApiEndpoints.salaryStructureEmployees(pk.toString()),
        queryParams: {
          if (search != null && search.isNotEmpty) 'search': search,
          if (isActive != null) 'is_active': isActive,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch the assigned employees',
        cancelToken: cancelToken,
      ),
    );
  }

  /// `POST /salary-structures/{pk}/assign-employees/` — all or nothing.
  /// `employees` are employee codes; `effective_from` is required. An employee
  /// who already has an assignment is moved onto this structure.
  Future<SalaryStructureAssignResult> assignEmployees(
    int pk,
    Map<String, dynamic> data,
  ) async {
    return SalaryStructureAssignResult.fromJson(
      await _postJson(
        ApiEndpoints.salaryStructureAssignEmployees(pk.toString()),
        data: data,
        failureMessage: 'Failed to assign the employees',
      ),
    );
  }

  /// `POST /salary-structures/{pk}/remove-employees/` — all or nothing.
  /// `effective_to` ends each assignment on that date and keeps it as inactive
  /// history; without it the assignment is deleted.
  Future<SalaryStructureRemoveResult> removeEmployees(
    int pk,
    Map<String, dynamic> data,
  ) async {
    return SalaryStructureRemoveResult.fromJson(
      await _postJson(
        ApiEndpoints.salaryStructureRemoveEmployees(pk.toString()),
        data: data,
        failureMessage: 'Failed to remove the employees',
      ),
    );
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryStructureHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch salary structure history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid salary structure history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );
  }
}
