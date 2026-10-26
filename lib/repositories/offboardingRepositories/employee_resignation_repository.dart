import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/resignation_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../utils/api_endpoints.dart';
import 'offboarding_repository_base.dart';
import 'resignation_repository_base.dart';

/// HTTP client for the Employee Resignation Management endpoints
/// (`/api/employee/employee/employee-resignation-management/`, HRM backend) —
/// managing resignations for every employee.
///
/// Loading, listing, create / update / cancel / submit and the notice-policy
/// lookup come from [ResignationRepositoryBase]; this adds the company's employee
/// lookup and the audit history.
class EmployeeResignationRepository extends ResignationRepositoryBase
    implements OffboardingEmployeeSource {
  EmployeeResignationRepository({required super.apiService, super.backend})
    : super(endpoints: ResignationEndpoints.management);

  /// `utils/?company_id=…&employee=true` — one page of [companyId]'s employees
  /// (active ones and those already marked resigned). [pageParams] is the
  /// previous page's `nextPageQueryParams` ("Load More").
  @override
  Future<UtilsPaginatedList<OffboardingEmployeeOption>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final result = ResignationUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: {
          ...?pageParams,
          'company_id': companyId,
          'employee': true,
          if (search != null && search.isNotEmpty) 'employee_search': search,
        },
        failureMessage: 'Failed to fetch employees',
      ),
    );
    return result.employees ?? UtilsPaginatedList.initial();
  }

  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>> fetchHistoryById(
    int id,
  ) {
    return getHistory(
      ApiEndpoints.employeeResignationHistoryById(id.toString()),
      failureMessage: 'Failed to fetch resignation history',
    );
  }
}
