import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart' show protected;

import '../../models/audit_history_models.dart';
import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The endpoint set of one salary increment API family. Employee Salary
/// Increment Management (`salary-increment-management/`) and My Salary
/// Increment Requests (`salary-appraisal/`) expose the same operations under
/// different base URLs, so one repository base serves both.
class SalaryIncrementEndpoints {
  final String utils;
  final String currentSalary;
  final String fetch;
  final String create;
  final String Function(String pk) detail;
  final String Function(String pk) update;
  final String Function(String pk) cancel;
  final String Function(String pk) submit;

  const SalaryIncrementEndpoints({
    required this.utils,
    required this.currentSalary,
    required this.fetch,
    required this.create,
    required this.detail,
    required this.update,
    required this.cancel,
    required this.submit,
  });

  static const management = SalaryIncrementEndpoints(
    utils: ApiEndpoints.salaryIncrementManagementUtils,
    currentSalary: ApiEndpoints.salaryIncrementManagementCurrentSalary,
    fetch: ApiEndpoints.salaryIncrementManagementFetch,
    create: ApiEndpoints.salaryIncrementManagementCreate,
    detail: ApiEndpoints.salaryIncrementManagementDetails,
    update: ApiEndpoints.salaryIncrementManagementUpdate,
    cancel: ApiEndpoints.salaryIncrementManagementCancel,
    submit: ApiEndpoints.salaryIncrementManagementSubmit,
  );

  static const self = SalaryIncrementEndpoints(
    utils: ApiEndpoints.mySalaryIncrementUtils,
    currentSalary: ApiEndpoints.mySalaryIncrementCurrentSalary,
    fetch: ApiEndpoints.mySalaryIncrementFetch,
    create: ApiEndpoints.mySalaryIncrementCreate,
    detail: ApiEndpoints.mySalaryIncrementDetails,
    update: ApiEndpoints.mySalaryIncrementUpdate,
    cancel: ApiEndpoints.mySalaryIncrementCancel,
    submit: ApiEndpoints.mySalaryIncrementSubmit,
  );
}

/// What a form that picks a designation, salary structure, location and
/// department (and, for HR, an employee) needs from a repository: a company's
/// paged utils lists, answered in one call. The salary increment and salary
/// appraisal repositories all serve it.
abstract interface class SalaryIncrementOptionsSource {
  /// `GET utils/?company_id=…` with any of the paged lists switched on.
  /// [pageParams] is the previous page's `nextPageQueryParams`.
  Future<SalaryIncrementUtilsResponse> fetchOptions({
    required int companyId,
    bool designations = false,
    bool salaryStructures = false,
    bool locations = false,
    bool departments = false,
    bool employees = false,
    String? designationSearch,
    String? salaryStructureSearch,
    String? locationSearch,
    String? departmentSearch,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  });
}

/// A repository that can tell what an employee is paid today, which a form
/// shows above the percentage it asks for. Not every options source can (the
/// automated appraisal approval starts from the figure on the record).
abstract interface class SalaryIncrementCurrentSalarySource {
  Future<SalaryIncrementCurrentSalary> fetchCurrentSalary({String? employeeId});
}

/// What the two salary increment repositories share: the utils lookups, the
/// current salary, loading a request and the four calls that change one
/// (create, update, cancel, submit). Listing differs per feature (HR is
/// company-scoped and searchable) and lives in the subclasses.
abstract class SalaryIncrementRepositoryBase
    implements
        SalaryIncrementOptionsSource,
        SalaryIncrementCurrentSalarySource {
  @protected
  final ApiService apiService;
  @protected
  final SalaryIncrementEndpoints endpoints;
  final BackendSource backend;

  SalaryIncrementRepositoryBase({
    required this.apiService,
    required this.endpoints,
    required this.backend,
  });

  /// `GET utils/?static=true` — the companies the user may use and the status
  /// choices.
  Future<SalaryIncrementUtilsResponse> fetchStaticUtils() async {
    return SalaryIncrementUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: {'static': true},
        failureMessage: 'Failed to fetch salary increment filters',
      ),
    );
  }

  /// `GET utils/?company_id=…` with any of the paged lists switched on, so a
  /// first load can batch them into one call. [pageParams] is the previous
  /// page's `nextPageQueryParams`, passed through unchanged for "Load More".
  /// `employees` is only answered by the HR endpoint.
  @override
  Future<SalaryIncrementUtilsResponse> fetchOptions({
    required int companyId,
    bool designations = false,
    bool salaryStructures = false,
    bool locations = false,
    bool departments = false,
    bool employees = false,
    String? designationSearch,
    String? salaryStructureSearch,
    String? locationSearch,
    String? departmentSearch,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    bool has(String? s) => s != null && s.isNotEmpty;
    return SalaryIncrementUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: {
          'company_id': companyId,
          if (designations) 'designation': true,
          if (salaryStructures) 'salary_structure': true,
          if (locations) 'location': true,
          if (departments) 'department': true,
          if (employees) 'employee': true,
          if (has(designationSearch)) 'designation_search': designationSearch,
          if (has(salaryStructureSearch))
            'salary_structure_search': salaryStructureSearch,
          if (has(locationSearch)) 'location_search': locationSearch,
          if (has(departmentSearch)) 'department_search': departmentSearch,
          if (has(employeeSearch)) 'employee_search': employeeSearch,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch the options',
      ),
    );
  }

  /// `GET current-salary/` — the salary assignment in force today. HR names the
  /// employee ([employeeId]); the employee's own endpoint needs nothing.
  @override
  Future<SalaryIncrementCurrentSalary> fetchCurrentSalary({
    String? employeeId,
  }) async {
    return SalaryIncrementCurrentSalary.fromJson(
      await getJson(
        endpoints.currentSalary,
        queryParams: {if (employeeId != null) 'employee_id': employeeId},
        failureMessage: 'Failed to fetch the current salary',
      ),
    );
  }

  Future<SalaryIncrementDetailModel> fetchDetail(int requestId) async {
    return SalaryIncrementDetailModel.fromJson(
      await getJson(
        endpoints.detail(requestId.toString()),
        failureMessage: 'Failed to fetch salary increment request details',
      ),
    );
  }

  /// `POST create/`. Always produces a draft; HR also sends `employee`.
  Future<SalaryIncrementDetailModel> createRequest(
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.post(
      endpoints.create,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryIncrementDetailModel.fromJson(
      _decoded(response.statusCode, response.data, 'create'),
    );
  }

  /// `PATCH {pk}/update/`. Partial; draft requests only.
  Future<SalaryIncrementDetailModel> updateRequest(
    int requestId,
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.patch(
      endpoints.update(requestId.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryIncrementDetailModel.fromJson(
      _decoded(response.statusCode, response.data, 'update'),
    );
  }

  /// `PATCH {pk}/cancel/`. The response is only `{"successful": "..."}`.
  Future<void> cancelRequest(int requestId) async {
    final response = await apiService.patch(
      endpoints.cancel(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    _decoded(response.statusCode, response.data, 'cancel');
  }

  /// `POST {pk}/submit/` — sends the draft for approval.
  Future<SalaryIncrementDetailModel> submitRequest(int requestId) async {
    final response = await apiService.post(
      endpoints.submit(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return SalaryIncrementDetailModel.fromJson(
      _decoded(response.statusCode, response.data, 'submit'),
    );
  }

  Map<String, dynamic> _decoded(int? statusCode, dynamic data, String verb) {
    final decoded = apiService.safeDecode(data);
    if (isSuccessful(statusCode)) return asMap(decoded);
    throw error(
      statusCode,
      decoded,
      'Failed to $verb the salary increment request',
    );
  }

  @protected
  Future<Map<String, dynamic>> getJson(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String failureMessage,
    CancelToken? cancelToken,
  }) async {
    final response = await apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = apiService.safeDecode(response.data);
    if (isSuccessful(response.statusCode)) return asMap(decoded);
    throw error(response.statusCode, decoded, failureMessage);
  }

  @protected
  ApiException error(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  @protected
  Map<String, dynamic> asMap(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : const {};

  @protected
  bool isSuccessful(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;
}

/// Employee Salary Increment Management (`employee-salary-increment-
/// management`): HR's view of every request in the user's companies and
/// locations, and the requests HR raises for an employee.
class SalaryIncrementManagementRepository
    extends SalaryIncrementRepositoryBase {
  SalaryIncrementManagementRepository({
    required super.apiService,
    super.backend = BackendSource.hrm,
  }) : super(endpoints: SalaryIncrementEndpoints.management);

  /// `GET fetch/`. `company_id` is mandatory server-side; [search] matches the
  /// employee's name or code.
  Future<SalaryIncrementListResponse> fetchRequests({
    required int companyId,
    String? status,
    String? employeeId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return SalaryIncrementListResponse.fromJson(
      await getJson(
        endpoints.fetch,
        queryParams: {
          'company_id': companyId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch salary increment requests',
        cancelToken: cancelToken,
      ),
    );
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int requestId,
  ) async {
    final response = await apiService.get(
      ApiEndpoints.salaryIncrementManagementHistoryById(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);
    if (!isSuccessful(response.statusCode)) {
      throw error(
        response.statusCode,
        decoded,
        'Failed to fetch salary increment request history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid salary increment request history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );
  }
}

/// My Salary Increment Requests (`employee-salary-increment-request`): the
/// signed-in employee's own requests. The backend has no audit routes for this
/// feature.
class MySalaryIncrementRepository extends SalaryIncrementRepositoryBase {
  MySalaryIncrementRepository({
    required super.apiService,
    super.backend = BackendSource.hrm,
  }) : super(endpoints: SalaryIncrementEndpoints.self);

  /// `GET fetch/`. Only the employee's own requests, newest first; the company
  /// plays no part.
  Future<SalaryIncrementListResponse> fetchRequests({
    String? status,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return SalaryIncrementListResponse.fromJson(
      await getJson(
        endpoints.fetch,
        queryParams: {
          if (status != null && status.isNotEmpty) 'status': status,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch your salary increment requests',
        cancelToken: cancelToken,
      ),
    );
  }
}
