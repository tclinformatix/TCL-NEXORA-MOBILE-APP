import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_salary_structure_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'employee_repository_base.dart';

/// HTTP client for Employee Salary Structures (`/api/service_payroll/
/// employee-salary-structures/…`, HRM backend).
class EmployeeSalaryStructureRepository extends EmployeeRepositoryBase {
  EmployeeSalaryStructureRepository({required super.apiService, super.backend});

  /// `utils/?static=true` — the companies the user may use.
  Future<EmployeeSalaryStructureUtilsResponse> fetchUtils() async {
    return EmployeeSalaryStructureUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.employeeSalaryStructureAssignmentUtils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch employee salary structure filters',
      ),
    );
  }

  /// `utils/?company_id=…` with either paged list (`employee`,
  /// `salary_structure`) switched on, so a first load can batch them into one
  /// call. [pageParams] is the previous page's `nextPageQueryParams`, passed
  /// through unchanged for "Load More".
  Future<EmployeeSalaryStructureUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool employees = false,
    bool structures = false,
    String? employeeSearch,
    String? structureSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    return EmployeeSalaryStructureUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.employeeSalaryStructureAssignmentUtils,
        queryParams: {
          'company_id': companyId,
          if (employees) 'employee': true,
          if (structures) 'salary_structure': true,
          if (employeeSearch != null && employeeSearch.isNotEmpty)
            'employee_search': employeeSearch,
          if (structureSearch != null && structureSearch.isNotEmpty)
            'salary_structure_search': structureSearch,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch employee salary structure options',
      ),
    );
  }

  /// `fetch-all/`. `company_id` is mandatory server-side; [employeeId] is the
  /// employee's code and [search] matches the name, the code and the structure.
  Future<EmployeeSalaryStructuresPage> fetchAssignments({
    required int companyId,
    String? employeeId,
    int? structureId,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return EmployeePage.fromJson(
      await getJson(
        ApiEndpoints.employeeSalaryStructureAssignmentFetch,
        queryParams: {
          'company_id': companyId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (structureId != null) 'salary_structure_id': structureId,
          if (isActive != null) 'is_active': isActive,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch employee salary structures',
        cancelToken: cancelToken,
      ),
      EmployeeSalaryStructureModel.fromJson,
    );
  }

  /// `{pk}/details/` — the assignment with its salary breakdown for today.
  Future<EmployeeSalaryStructureDetailModel> fetchDetails(int pk) async {
    return EmployeeSalaryStructureDetailModel.fromJson(
      await getJson(
        ApiEndpoints.employeeSalaryStructureAssignmentDetails(pk.toString()),
        failureMessage: 'Failed to fetch employee salary structure details',
      ),
    );
  }

  /// `create/` — `employee` (code), `salary_structure`, `effective_from`,
  /// `effective_to`, `custom_base_salary`, `custom_hourly_rate`, `is_active`,
  /// `remarks`. An employee holds one assignment; a second is refused.
  Future<EmployeeSalaryStructureDetailModel> createAssignment(
    Map<String, dynamic> data,
  ) async {
    return EmployeeSalaryStructureDetailModel.fromJson(
      await postJson(
        ApiEndpoints.employeeSalaryStructureAssignmentCreate,
        data: data,
        failureMessage: 'Failed to assign the salary structure',
      ),
    );
  }

  /// `PATCH {pk}/update/`. Partial: only the keys sent change, and the employee
  /// never does. At most one of the two custom pay keys may hold a value.
  Future<EmployeeSalaryStructureDetailModel> updateAssignment(
    int pk,
    Map<String, dynamic> data,
  ) async {
    return EmployeeSalaryStructureDetailModel.fromJson(
      await patchJson(
        ApiEndpoints.employeeSalaryStructureAssignmentUpdate(pk.toString()),
        data: data,
        failureMessage: 'Failed to update the salary structure assignment',
      ),
    );
  }

  /// `DELETE {pk}/delete/`.
  Future<void> deleteAssignment(int pk) => deleteRecord(
    ApiEndpoints.employeeSalaryStructureAssignmentDelete(pk.toString()),
    failureMessage: 'Failed to delete the salary structure assignment',
  );

  /// `{pk}/history/` — the assignment's audit trail.
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String id,
  ) => getHistory(
    ApiEndpoints.employeeSalaryStructureAssignmentHistoryById(id),
    failureMessage: 'Failed to fetch the salary structure assignment history',
  );
}
