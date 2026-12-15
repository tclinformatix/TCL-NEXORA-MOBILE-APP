import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/employee_encashment_management_models.dart';
import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import 'encashment_request_repository_base.dart';

/// HTTP client for Employee Encashment Management — HR managing other
/// employees' earned-leave encashment requests
/// (`/api/service_leave_management/leave-encashment-management/`, HRM backend).
///
/// Loading a request and the update / cancel / submit actions come from
/// [EncashmentRequestRepositoryBase]; this class adds the company / employee
/// scoped list, create, utils lookups and the audit history.
class EmployeeEncashmentManagementRepository
    extends EncashmentRequestRepositoryBase {
  EmployeeEncashmentManagementRepository({
    required ApiService apiService,
    BackendSource backend = BackendSource.hrm,
  }) : super(
         apiService: apiService,
         endpoints: EncashmentEndpoints.management,
         backend: backend,
       );

  /// `utils/?static=true` — the companies and the status choices.
  Future<EmployeeEncashmentUtilsResponse> fetchStaticUtils() async {
    return EmployeeEncashmentUtilsResponse.fromJson(
      await fetchUtilsJson(
        params: const {'static': true},
        failureMessage: 'Failed to fetch encashment filters',
      ),
    );
  }

  /// `utils/?company_id=…&employee=true` — one page of [companyId]'s
  /// employees. [pageParams] is the previous page's `nextPageQueryParams`
  /// ("Load More"); the `next` URL names its own page parameter, so it is passed
  /// through untouched.
  Future<UtilsPaginatedList<EmployeeLeaveEmployeeOptionModel>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final result = EmployeeEncashmentUtilsResponse.fromJson(
      await fetchUtilsJson(
        params: {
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

  /// `utils/?encashable=true&employee_id=…` — the encashment summary of
  /// [employeeId] for [year] (the backend default, the current year, when
  /// null). [encashmentId] is passed while editing so the request being edited
  /// isn't counted against itself.
  Future<MyEncashableModel> fetchEncashable({
    required String employeeId,
    int? companyId,
    int? year,
    int? encashmentId,
  }) async {
    final result = EmployeeEncashmentUtilsResponse.fromJson(
      await fetchUtilsJson(
        params: {
          'encashable': true,
          'employee_id': employeeId,
          if (companyId != null) 'company_id': companyId,
          if (year != null) 'year': year,
          if (encashmentId != null) 'encashment_id': encashmentId,
        },
        failureMessage: 'Failed to fetch encashment summary',
      ),
    );
    final encashable = result.encashable;
    if (encashable == null) {
      throw ApiException(message: 'Encashment summary is not available');
    }
    return encashable;
  }

  Future<MyEncashmentListResponse> fetchRequests({
    int? companyId,
    String? employeeId,
    String? status,
    int? year,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    String? search,
    CancelToken? cancelToken,
  }) async {
    final response = await apiService.get(
      endpoints.fetch,
      queryParams: {
        if (companyId != null) 'company_id': companyId,
        if (employeeId != null && employeeId.isNotEmpty)
          'employee_id': employeeId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (year != null) 'year': year,
        if (page != null) 'page': page,
        'page_size': pageSize,
        if (search != null && search.isNotEmpty) 'search': search,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = apiService.safeDecode(response.data);

    if (isSuccessful(response.statusCode)) {
      return MyEncashmentListResponse.fromJson(asMap(decoded));
    }
    throw error(
      response.statusCode,
      decoded,
      'Failed to fetch employee encashment requests',
    );
  }

  Future<MyEncashmentDetailModel> createRequest({
    required String employeeId,
    required int numberOfDays,
    required String employeeComments,
  }) async {
    final response = await apiService.post(
      endpoints.create,
      data: {
        'employee': employeeId,
        'number_of_days_requested': numberOfDays,
        'employee_comments': employeeComments,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);

    if (isSuccessful(response.statusCode)) {
      return MyEncashmentDetailModel.fromJson(asMap(decoded));
    }
    throw error(
      response.statusCode,
      decoded,
      'Failed to create encashment request',
    );
  }

  Future<AuditHistoryByIdResponse<EmployeeEncashmentHistoryByIdData>>
  fetchHistoryById(int requestId) async {
    final response = await apiService.get(
      ApiEndpoints.employeeEncashmentHistoryById(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);

    if (isSuccessful(response.statusCode)) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid encashment request history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: EmployeeEncashmentHistoryByIdData.fromJson,
      );
    }
    throw error(
      response.statusCode,
      decoded,
      'Failed to fetch encashment request history',
    );
  }
}
