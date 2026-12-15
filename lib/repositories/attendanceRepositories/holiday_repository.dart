import 'package:dio/dio.dart' show CancelToken;
import '../../models/attendance/holiday_models.dart';
import '../../models/audit_history_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class HolidayRepository {
  final ApiService _apiService;
  final BackendSource backend;

  HolidayRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  bool _ok(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;

  Map<String, dynamic> _map(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};

  Never _failure(int? statusCode, dynamic decoded, String fallback) {
    throw ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<CompanyHolidayUtilsResponse> fetchCompanyHolidayUtils({
    bool staticData = false,
    int? companyId,
    bool location = false,
    String? locationSearch,
    Map<String, dynamic>? locationPageParams,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.companyHolidayUtils,
      queryParams: {
        if (staticData) 'static': true,
        if (companyId != null) 'company_id': companyId,
        if (location) 'location': true,
        if (locationSearch != null && locationSearch.isNotEmpty)
          'location_search': locationSearch,
        ...?locationPageParams,
      },
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(response.statusCode, decoded, 'Failed to fetch holiday utils');
    }
    return CompanyHolidayUtilsResponse.fromJson(_map(decoded));
  }

  Future<CompanyHolidayListResponseModel> fetchCompanyHolidays({
    required int companyId,
    int? locationId,
    int? page,
    String? search,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.companyHolidayFetch,
      queryParams: {
        'company_id': companyId,
        if (locationId != null) 'location_id': locationId,
        if (page != null) 'page': page,
        if (search != null && search.isNotEmpty) 'search': search,
        'page_size': pageSize,
      },
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company holidays',
      );
    }
    return CompanyHolidayListResponseModel.fromJson(_map(decoded));
  }

  Future<CompanyHolidayDetailModel> fetchCompanyHolidayDetails(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.companyHolidayDetails(id.toString()),
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company holiday details',
      );
    }
    return CompanyHolidayDetailModel.fromJson(_map(decoded));
  }

  Future<CompanyHolidayDetailModel> createCompanyHoliday(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.companyHolidayCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to create company holiday',
      );
    }
    return CompanyHolidayDetailModel.fromJson(_map(decoded));
  }

  Future<CompanyHolidayDetailModel> updateCompanyHoliday(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.companyHolidayUpdate(id.toString()),
      data: data,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to update company holiday',
      );
    }
    return CompanyHolidayDetailModel.fromJson(_map(decoded));
  }

  Future<String?> deleteCompanyHoliday(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.companyHolidayDelete(id.toString()),
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to delete company holiday',
      );
    }
    return decoded is Map ? decoded['success']?.toString() : null;
  }

  Future<AuditHistoryByIdResponse<CompanyHolidayHistoryData>>
  fetchCompanyHolidayHistory(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.companyHolidayHistoryById(id.toString()),
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode) || decoded is! Map<String, dynamic>) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company holiday history',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: CompanyHolidayHistoryData.fromJson,
    );
  }

  Future<EmployeeHolidayUtilsResponse> fetchEmployeeHolidayUtils({
    bool staticData = false,
    int? companyId,
    int? locationId,
    int? departmentId,
    bool location = false,
    bool department = false,
    bool designation = false,
    bool employee = false,
    String? locationSearch,
    String? departmentSearch,
    String? designationSearch,
    String? employeeSearch,
    Map<String, dynamic>? locationPageParams,
    Map<String, dynamic>? departmentPageParams,
    Map<String, dynamic>? designationPageParams,
    Map<String, dynamic>? employeePageParams,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeSpecificHolidayUtils,
      queryParams: {
        if (staticData) 'static': true,
        if (companyId != null) 'company_id': companyId,
        if (locationId != null) 'location_id': locationId,
        if (departmentId != null) 'department_id': departmentId,
        if (location) 'location': true,
        if (department) 'department': true,
        if (designation) 'designation': true,
        if (employee) 'employee': true,
        if (locationSearch != null && locationSearch.isNotEmpty)
          'location_search': locationSearch,
        if (departmentSearch != null && departmentSearch.isNotEmpty)
          'department_search': departmentSearch,
        if (designationSearch != null && designationSearch.isNotEmpty)
          'designation_search': designationSearch,
        if (employeeSearch != null && employeeSearch.isNotEmpty)
          'employee_search': employeeSearch,
        ...?locationPageParams,
        ...?departmentPageParams,
        ...?designationPageParams,
        ...?employeePageParams,
      },
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to fetch employee holiday utils',
      );
    }
    return EmployeeHolidayUtilsResponse.fromJson(_map(decoded));
  }

  Future<EmployeeHolidayListResponseModel> fetchEmployeeHolidays({
    int? companyId,
    int? locationId,
    int? departmentId,
    int? designationId,
    String? employeeId,
    int? page,
    String? search,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeSpecificHolidayFetch,
      queryParams: {
        if (companyId != null) 'company_id': companyId,
        if (locationId != null) 'location_id': locationId,
        if (departmentId != null) 'department_id': departmentId,
        if (designationId != null) 'designation_id': designationId,
        if (employeeId != null && employeeId.isNotEmpty)
          'employee_id': employeeId,
        if (page != null) 'page': page,
        if (search != null && search.isNotEmpty) 'search': search,
        'page_size': pageSize,
      },
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to fetch employee specific holidays',
      );
    }
    return EmployeeHolidayListResponseModel.fromJson(_map(decoded));
  }

  Future<EmployeeSpecificHolidayModel> createEmployeeHoliday(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.employeeSpecificHolidayCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to create employee specific holiday',
      );
    }
    return EmployeeSpecificHolidayModel.fromJson(_map(decoded));
  }

  Future<EmployeeSpecificHolidayModel> updateEmployeeHoliday(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.employeeSpecificHolidayUpdate(id.toString()),
      data: data,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to update employee specific holiday',
      );
    }
    return EmployeeSpecificHolidayModel.fromJson(_map(decoded));
  }

  Future<String?> deleteEmployeeHoliday(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.employeeSpecificHolidayDelete(id.toString()),
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to delete employee specific holiday',
      );
    }
    return decoded is Map ? decoded['success']?.toString() : null;
  }

  Future<EmployeeHolidayBulkResult> bulkUpdateEmployeeHolidays(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.employeeSpecificHolidayBulkUpdate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode)) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to bulk update employee holidays',
      );
    }
    return EmployeeHolidayBulkResult.fromJson(_map(decoded));
  }

  Future<AuditHistoryByIdResponse<EmployeeHolidayHistoryData>>
  fetchEmployeeHolidayHistory(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.employeeSpecificHolidayHistoryById(id.toString()),
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_ok(response.statusCode) || decoded is! Map<String, dynamic>) {
      _failure(
        response.statusCode,
        decoded,
        'Failed to fetch employee holiday history',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: EmployeeHolidayHistoryData.fromJson,
    );
  }
}
