import '../../models/audit_history_models.dart';
import '../../models/investmentManagement/investment_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import 'investment_repository_base.dart';

/// HTTP client for the Employee Investment Management endpoints
/// (`/api/employee/employee/employee-investment-management/`, HRM backend) —
/// managing investment declarations for every employee.
///
/// Loading, listing, create / update / cancel / submit come from
/// [InvestmentRepositoryBase]; this adds the company's employee lookup and the
/// audit history.
class EmployeeInvestmentRepository extends InvestmentRepositoryBase {
  EmployeeInvestmentRepository({
    required ApiService apiService,
    BackendSource backend = BackendSource.hrm,
  }) : super(
         apiService: apiService,
         endpoints: InvestmentEndpoints.management,
         backend: backend,
       );

  /// `utils/?company_id=…&employee=true` — one page of [companyId]'s employees.
  /// [pageParams] is the previous page's `nextPageQueryParams` ("Load More"); the
  /// `next` URL names its own page parameter (`employees_page`), so it is passed
  /// through untouched.
  ///
  /// The doc lists no search param for this lookup; `employee_search` is assumed
  /// by analogy with every sibling feature's employee lookup (harmless if the
  /// backend ignores it).
  Future<UtilsPaginatedList<InvestmentEmployeeOptionModel>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final result = InvestmentUtilsResponse.fromJson(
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

  Future<AuditHistoryByIdResponse<InvestmentHistoryByIdData>> fetchHistoryById(
    int id,
  ) async {
    final response = await apiService.get(
      ApiEndpoints.employeeInvestmentHistoryById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: status,
          message: 'Invalid investment history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: InvestmentHistoryByIdData.fromJson,
      );
    }
    throw ApiException(
      statusCode: status,
      message:
          apiService.extractMessage(decoded) ??
          'Failed to fetch investment history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
