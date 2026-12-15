import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'employee_repository_base.dart';

/// HTTP client for Employee Hierarchy (`/api/employee/employee-hierarchy/…`, HRM
/// backend, permission feature `employee-hierarchy`): the reporting lines and
/// their create / update / delete / deactivate, the two bulk operations, the org
/// graph, the analytics and integrity reports and the audit history.
class EmployeeHierarchyRepository extends EmployeeRepositoryBase {
  EmployeeHierarchyRepository({required super.apiService, super.backend});

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// `utils/?static=true` — the companies the user may use.
  Future<HierarchyUtils> fetchStaticUtils() async {
    return HierarchyUtils.fromJson(
      await getJson(
        ApiEndpoints.employeeHierarchyUtils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch employee hierarchy filters',
      ),
    );
  }

  /// `utils/?company_id=…` — the company's locations, departments, designations
  /// and employees (the endpoint answers all four at once). [locationIds] narrows
  /// the departments and the employees, [departmentIds] the employees; each list
  /// is searched by its own text. [pageParams] is the previous page's
  /// `nextPageQueryParams`, passed through unchanged for "Load More".
  Future<HierarchyUtils> fetchScopedUtils({
    required int companyId,
    List<int> locationIds = const [],
    List<int> departmentIds = const [],
    String? locationSearch,
    String? departmentSearch,
    String? designationSearch,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    String? text(String? value) =>
        value == null || value.isEmpty ? null : value;
    return HierarchyUtils.fromJson(
      await getJson(
        ApiEndpoints.employeeHierarchyUtils,
        queryParams: {
          ...?pageParams,
          'company_id': companyId,
          if (locationIds.isNotEmpty) 'location_id': locationIds.join(','),
          if (departmentIds.isNotEmpty)
            'department_id': departmentIds.join(','),
          if (text(locationSearch) != null) 'location_search': locationSearch,
          if (text(departmentSearch) != null)
            'department_search': departmentSearch,
          if (text(designationSearch) != null)
            'designation_search': designationSearch,
          if (text(employeeSearch) != null) 'employee_search': employeeSearch,
        },
        failureMessage: 'Failed to fetch employee hierarchy options',
      ),
    );
  }

  // ── Reporting lines ───────────────────────────────────────────────────────

  /// `fetch-all/`. `company_id` is mandatory server-side; [search] matches the
  /// employee's and the manager's ID and name.
  Future<HierarchyLinesPage> fetchLines({
    required int companyId,
    int? locationId,
    int? departmentId,
    int? designationId,
    String? employeeId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return EmployeePage.fromJson(
      await getJson(
        ApiEndpoints.employeeHierarchyFetch,
        queryParams: {
          'company_id': companyId,
          if (locationId != null) 'location_id': locationId,
          if (departmentId != null) 'department_id': departmentId,
          if (designationId != null) 'designation_id': designationId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch reporting lines',
        cancelToken: cancelToken,
      ),
      HierarchyLine.fromJson,
    );
  }

  /// `create/` — `employee`, `manager` (null for none), `hierarchy_level`,
  /// `is_primary`, `is_active`, `effective_from`.
  Future<HierarchyLine> createLine(Map<String, dynamic> data) async {
    return HierarchyLine.fromJson(
      await postJson(
        ApiEndpoints.employeeHierarchyCreate,
        data: data,
        failureMessage: 'Failed to create the reporting line',
      ),
    );
  }

  /// `PATCH {pk}/update/`.
  Future<HierarchyLine> updateLine(int id, Map<String, dynamic> data) async {
    return HierarchyLine.fromJson(
      await patchJson(
        ApiEndpoints.employeeHierarchyUpdate('$id'),
        data: data,
        failureMessage: 'Failed to update the reporting line',
      ),
    );
  }

  /// `DELETE {pk}/delete/`.
  Future<void> deleteLine(int id) => deleteRecord(
    ApiEndpoints.employeeHierarchyDelete('$id'),
    failureMessage: 'Failed to delete the reporting line',
  );

  /// `POST {pk}/deactivate/` — retires the line without deleting it. Answers
  /// the backend's confirmation.
  Future<String?> deactivateLine(int id) async {
    final json = await postJson(
      ApiEndpoints.employeeHierarchyDeactivate('$id'),
      failureMessage: 'Failed to deactivate the reporting line',
    );
    return employeeNullableString(json['success']);
  }

  /// `bulk-assign/` — [assignments] (`employee_id`, `manager_id`,
  /// `hierarchy_level`, `is_primary`). All or nothing: one invalid row refuses the
  /// lot and the refusal names the row. Answers the backend's summary.
  Future<String?> bulkAssign(List<Map<String, dynamic>> assignments) async {
    final json = await postJson(
      ApiEndpoints.employeeHierarchyBulkAssign,
      data: {'assignments': assignments},
      failureMessage: 'Failed to assign the managers',
    );
    return employeeNullableString(json['success']);
  }

  /// `reassign-manager/` — moves every direct report of [fromManagerId] to
  /// [toManagerId] (null leaves them without a manager).
  Future<String?> reassignManager({
    required String fromManagerId,
    String? toManagerId,
  }) async {
    final json = await postJson(
      ApiEndpoints.employeeHierarchyReassignManager,
      data: {'from_manager_id': fromManagerId, 'to_manager_id': toManagerId},
      failureMessage: 'Failed to reassign the direct reports',
    );
    return employeeNullableString(json['success']);
  }

  // ── Graph, analytics, integrity ───────────────────────────────────────────

  /// `graph/` — the whole company, a location / department slice of it, or (with
  /// [employeeId]) that employee's managers and reports. [direction] and [depth]
  /// only mean something with an employee.
  Future<HierarchyGraph> fetchGraph({
    required int companyId,
    int? locationId,
    int? departmentId,
    String? employeeId,
    HierarchyDirection direction = HierarchyDirection.both,
    int? depth,
    bool includeInactive = false,
  }) async {
    final focused = employeeId != null && employeeId.isNotEmpty;
    return HierarchyGraph.fromJson(
      await getJson(
        ApiEndpoints.employeeHierarchyGraph,
        queryParams: {
          'company_id': companyId,
          if (locationId != null) 'location_id': locationId,
          if (departmentId != null) 'department_id': departmentId,
          if (focused) 'employee_id': employeeId,
          if (focused) 'direction': direction.apiValue,
          if (focused && depth != null) 'depth': depth,
          if (includeInactive) 'include_inactive': true,
        },
        failureMessage: 'Failed to load the org chart',
      ),
    );
  }

  /// `analytics/` — needs the `analysis` permission.
  Future<HierarchyAnalytics> fetchAnalytics({required int companyId}) async {
    return HierarchyAnalytics.fromJson(
      await getJson(
        ApiEndpoints.employeeHierarchyAnalytics,
        queryParams: {'company_id': companyId},
        failureMessage: 'Failed to load the reporting analytics',
      ),
    );
  }

  /// `integrity/` — needs the `analysis` permission. Every section comes back in
  /// each answer, at the page [pages] names for it (the first by default) and
  /// [pageSize] rows long.
  Future<HierarchyIntegrity> fetchIntegrity({
    required int companyId,
    int pageSize = PaginationUtils.defaultPageSize,
    Map<HierarchyIssueKind, int> pages = const {},
  }) async {
    return HierarchyIntegrity.fromJson(
      await getJson(
        ApiEndpoints.employeeHierarchyIntegrity,
        queryParams: {
          'company_id': companyId,
          'issue_page_size': pageSize,
          for (final entry in pages.entries)
            '${entry.key.key}_page': entry.value,
        },
        failureMessage: 'Failed to run the integrity check',
      ),
    );
  }

  // ── Audit ─────────────────────────────────────────────────────────────────

  /// `{pk}/history/` — the line's audit trail.
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String id,
  ) => getHistory(
    ApiEndpoints.employeeHierarchyHistoryById(id),
    failureMessage: 'Failed to fetch the reporting line history',
  );
}
