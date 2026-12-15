import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_designation_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The `company-designation` feature's client. (The job-based bulk *upload* is
/// the shared `CompanyDesignationBulkRepository`.)
class CompanyDesignationRepository {
  final ApiService _apiService;
  final BackendSource backend;

  CompanyDesignationRepository({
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

  /// `GET /company-designation/utils/?static=true` → the companies the user can
  /// see.
  Future<CompanyDesignationUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.companyDesignationUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch filters');
    }
    return CompanyDesignationUtilsResponse.fromJson(_map(decoded));
  }

  /// `GET /company-designation/utils/?company_id=…&<flag>=true…`: the
  /// company-scoped lists in [lists], **in one request**. Each is paged and
  /// server-searched; [search] maps a list to its search text.
  ///
  /// [pageParams] is the `nextPageQueryParams` of an earlier answer. Its `next`
  /// URL repeats every flag of that request, so only the page param of each
  /// requested list is taken from it: loading more of one list never
  /// re-requests the others.
  Future<CompanyDesignationOptionsResponse> fetchOptions({
    required int companyId,
    required Set<DesignationOptionList> lists,
    Map<DesignationOptionList, String>? search,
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
      ApiEndpoints.companyDesignationUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch options');
    }
    return CompanyDesignationOptionsResponse.fromJson(_map(decoded));
  }

  /// `GET /company-designation/fetch-all/`, always paged. [companyId] is
  /// required by the API.
  /// [search] matches the title, code and description; [departmentId] keeps the
  /// designations that employees of that department hold.
  Future<CompanyDesignationListResponseModel> fetchDesignations({
    required int companyId,
    int? departmentId,
    bool? isManagement,
    bool? isExecutive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      // Without `paginated` (or a `page`) the route answers a bare array, not
      // the paged object, which would read as an empty list.
      'paginated': true,
      if (departmentId != null) 'department_id': departmentId,
      if (isManagement != null) 'is_management': isManagement,
      if (isExecutive != null) 'is_executive': isExecutive,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.companyDesignationFetch,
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
        'Failed to fetch company designations',
      );
    }
    return CompanyDesignationListResponseModel.fromJson(_map(decoded));
  }

  /// `GET /company-designation/{pk}/details/`.
  Future<CompanyDesignationDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyDesignationDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company designation',
      );
    }
    return CompanyDesignationDetailModel.fromJson(_map(decoded));
  }

  /// `POST /company-designation/create/` (JSON).
  Future<CompanyDesignationDetailModel> createDesignation(
    CompanyDesignationFormData data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.companyDesignationCreate,
      data: data.toJson(),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create company designation',
      );
    }
    return CompanyDesignationDetailModel.fromJson(_map(decoded));
  }

  /// `POST /company-designation/bulk-create/` with `{designations: […]}`: all
  /// or nothing. Returns how many were created.
  Future<int> bulkCreateDesignations(
    List<CompanyDesignationFormData> designations,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.companyDesignationBulkCreate,
      data: {
        'designations': [for (final d in designations) d.toJson()],
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create the designations',
      );
    }
    final created = decoded is Map<String, dynamic>
        ? decoded['created_designations']
        : null;
    return created is List ? created.length : designations.length;
  }

  /// `PATCH /company-designation/{pk}/update/` (JSON). Everything but the
  /// company is sent.
  Future<CompanyDesignationDetailModel> updateDesignation(
    int pk,
    CompanyDesignationFormData data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.companyDesignationUpdate(pk.toString()),
      data: data.toJson(forUpdate: true),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update company designation',
      );
    }
    return CompanyDesignationDetailModel.fromJson(_map(decoded));
  }

  /// `DELETE /company-designation/{pk}/delete/`. A success answers an empty
  /// body; a designation that employees (of any status) still hold is refused
  /// with a 400.
  Future<void> deleteDesignation(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.companyDesignationDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete company designation',
      );
    }
  }

  /// `POST /company-designation/bulk-assign/`: gives [employeeIds] (employee
  /// codes) the designation. An employee of another company is skipped, not
  /// refused. The route reads only `designation_id` and `employee_ids`.
  Future<DesignationEmployeeActionResult> assignEmployees({
    required int designationId,
    required List<String> employeeIds,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.companyDesignationBulkAssign,
      data: {'designation_id': designationId, 'employee_ids': employeeIds},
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
    return DesignationEmployeeActionResult.fromAssignJson(
      _map(decoded),
      totalRequested: employeeIds.length,
    );
  }

  /// `POST /company-designation/remove-employee-designation/` for each of
  /// [employees], one after the other: the backend removes a single employee
  /// per call. Each is left without a designation.
  ///
  /// One the server refuses is reported with its reason and the rest carry on.
  /// A failure that is not the server's answer (no connection) stops the run,
  /// and everyone not yet reached is reported as not attempted; those already
  /// removed stay removed.
  Future<DesignationEmployeeActionResult> removeEmployees({
    required int designationId,
    required List<DesignationEmployee> employees,
  }) async {
    var removed = 0;
    final skipped = <DesignationSkippedEmployee>[];
    String? stoppedBecause;

    for (final employee in employees) {
      DesignationSkippedEmployee skip(String reason) =>
          DesignationSkippedEmployee(
            employeeId: employee.employeeId,
            name: employee.displayName,
            reason: reason,
          );

      if (stoppedBecause != null) {
        skipped.add(skip(stoppedBecause));
        continue;
      }
      try {
        await _removeOne(designationId, employee.employeeId);
        removed++;
      } on ApiException catch (e) {
        skipped.add(skip(e.message ?? 'Failed to remove the employee'));
      } catch (_) {
        stoppedBecause = 'Not attempted: the connection was lost';
        skipped.add(skip('The connection was lost'));
      }
    }

    return DesignationEmployeeActionResult(
      totalRequested: employees.length,
      succeeded: removed,
      skipped: skipped,
    );
  }

  Future<void> _removeOne(int designationId, String employeeId) async {
    final response = await _apiService.post(
      ApiEndpoints.companyDesignationRemoveEmployee,
      data: {'employee_id': employeeId, 'designation_id': designationId},
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to remove the employee',
      );
    }
  }

  /// `GET /company-designation/{pk}/history/` — one record's audit trail.
  Future<AuditHistoryByIdResponse<CompanyDesignationHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyDesignationHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company designation history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid company designation history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: CompanyDesignationHistoryByIdData.fromJson,
    );
  }
}
