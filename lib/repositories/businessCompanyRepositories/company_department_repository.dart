import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_department_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The `company-department` feature's client. (The job-based bulk *upload* is
/// the shared `CompanyDepartmentBulkRepository`.)
class CompanyDepartmentRepository {
  final ApiService _apiService;
  final BackendSource backend;

  CompanyDepartmentRepository({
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

  Map<String, dynamic> _map(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : {};

  /// `GET /company-department/utils/?static=true` → the companies the user can
  /// see.
  Future<CompanyDepartmentUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.companyDepartmentUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch filters');
    }
    return CompanyDepartmentUtilsResponse.fromJson(_map(decoded));
  }

  /// `GET /company-department/utils/?company_id=…&<flag>=true…`: the
  /// company-scoped lists in [lists], **in one request**. Each is paged and
  /// server-searched; [search] maps a list to its search text.
  ///
  /// [pageParams] is the `nextPageQueryParams` of an earlier answer. Its `next`
  /// URL repeats every flag of that request, so only the page param of each
  /// requested list is taken from it: loading more of one list never
  /// re-requests the others.
  Future<CompanyDepartmentOptionsResponse> fetchOptions({
    required int companyId,
    required Set<DepartmentOptionList> lists,
    Map<DepartmentOptionList, String>? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final params = <String, dynamic>{'company_id': companyId};
    for (final list in lists) {
      params[list.flag] = true;
      final text = search?[list];
      if (text != null && text.isNotEmpty) params[list.searchKey] = text;
      final page = pageParams?[list.pageKey];
      if (page != null) params[list.pageKey] = page;
    }

    final response = await _apiService.get(
      ApiEndpoints.companyDepartmentUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch options');
    }
    return CompanyDepartmentOptionsResponse.fromJson(_map(decoded));
  }

  /// `GET /company-department/fetch-all/`. [companyId] is required by the API.
  /// [search] matches the name, code, ID prefix, location and department type.
  Future<CompanyDepartmentListResponseModel> fetchDepartments({
    required int companyId,
    int? locationId,
    int? departmentTypeId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      if (locationId != null) 'location_id': locationId,
      if (departmentTypeId != null) 'department_type_id': departmentTypeId,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.companyDepartmentFetch,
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
        'Failed to fetch company departments',
      );
    }
    return CompanyDepartmentListResponseModel.fromJson(_map(decoded));
  }

  /// `GET /company-department/{pk}/details/`.
  Future<CompanyDepartmentDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyDepartmentDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company department',
      );
    }
    return CompanyDepartmentDetailModel.fromJson(_map(decoded));
  }

  /// `POST /company-department/create/` (JSON).
  Future<CompanyDepartmentDetailModel> createDepartment(
    CompanyDepartmentFormData data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.companyDepartmentCreate,
      data: data.toJson(),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create company department',
      );
    }
    return CompanyDepartmentDetailModel.fromJson(_map(decoded));
  }

  /// `POST /company-department/bulk-create/` with `{departments: […]}`: all or
  /// nothing. Returns how many were created.
  Future<int> bulkCreateDepartments(
    List<CompanyDepartmentFormData> departments,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.companyDepartmentBulkCreate,
      data: {
        'departments': [for (final d in departments) d.toJson()],
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create the departments',
      );
    }
    return decoded is List ? decoded.length : departments.length;
  }

  /// `PATCH /company-department/{pk}/update/` (JSON). Everything but the
  /// company is sent.
  Future<CompanyDepartmentDetailModel> updateDepartment(
    int pk,
    CompanyDepartmentFormData data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.companyDepartmentUpdate(pk.toString()),
      data: data.toJson(forUpdate: true),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update company department',
      );
    }
    return CompanyDepartmentDetailModel.fromJson(_map(decoded));
  }

  /// `DELETE /company-department/{pk}/delete/`. A success answers an empty
  /// body; a department that still has employees is refused with a 400.
  Future<void> deleteDepartment(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.companyDepartmentDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete company department',
      );
    }
  }

  /// `POST /company-department/bulk-assign/`: moves [employeeIds] (employee
  /// codes) into the department, optionally giving them [designationId] too.
  /// An employee of another company is skipped, not refused.
  Future<DepartmentEmployeeActionResult> assignEmployees({
    required int companyId,
    required int departmentId,
    required List<String> employeeIds,
    int? designationId,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.companyDepartmentBulkAssign,
      data: {
        'company_id': companyId,
        'department_id': departmentId,
        'employee_ids': employeeIds,
        'designation_id': designationId,
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to assign the employees',
      );
    }
    return DepartmentEmployeeActionResult.fromJson(
      _map(decoded),
      succeededKey: 'successfully_updated',
    );
  }

  /// `POST /company-department/remove-employees/`: leaves [employeeIds]
  /// without a department. One that is not in this department is skipped.
  Future<DepartmentEmployeeActionResult> removeEmployees({
    required int departmentId,
    required List<String> employeeIds,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.companyDepartmentRemoveEmployees,
      data: {'department_id': departmentId, 'employee_ids': employeeIds},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to remove the employees',
      );
    }
    return DepartmentEmployeeActionResult.fromJson(
      _map(decoded),
      succeededKey: 'successfully_removed',
    );
  }

  /// `GET /company-department/{pk}/history/` — one record's audit trail.
  Future<AuditHistoryByIdResponse<CompanyDepartmentHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyDepartmentHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company department history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid company department history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: CompanyDepartmentHistoryByIdData.fromJson,
    );
  }
}
