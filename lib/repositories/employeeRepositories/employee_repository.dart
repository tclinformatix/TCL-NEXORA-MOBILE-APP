import 'package:dio/dio.dart' show CancelToken;
import 'package:file_saver/file_saver.dart';

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_export_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'employee_repository_base.dart';

/// What a filter, the export report and the Add Employee form need to list a
/// company's locations, departments and designations (paged, server-searched).
abstract interface class EmployeeScopeSource {
  Future<UtilsPaginatedList<EmployeeLocationOption>> fetchLocations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  });

  Future<UtilsPaginatedList<EmployeeDepartmentOption>> fetchDepartments({
    required int companyId,
    List<int> locationIds = const [],
    String? search,
    Map<String, dynamic>? pageParams,
  });

  Future<UtilsPaginatedList<EmployeeDesignationOption>> fetchDesignations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  });
}

/// HTTP client for the Employee List endpoints (`/api/employee/employee/…`,
/// HRM backend): the paginated list and its filters, one employee's details,
/// delete, the audit history and the export report.
class EmployeeRepository extends EmployeeDownloadingRepositoryBase
    implements EmployeeScopeSource {
  EmployeeRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// `employee-basic-utils/?static=true` — the companies and employment statuses.
  Future<EmployeeListUtils> fetchStaticUtils() async {
    return EmployeeListUtils.fromJson(
      await getJson(
        ApiEndpoints.employeesUtils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch employee filters',
      ),
    );
  }

  /// `employee-basic-utils/?company_id=…&location=true` — one page of
  /// [companyId]'s locations. [pageParams] is the previous page's
  /// `nextPageQueryParams` ("Load More").
  @override
  Future<UtilsPaginatedList<EmployeeLocationOption>> fetchLocations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final json = await getJson(
      ApiEndpoints.employeesUtils,
      queryParams: {
        ...?pageParams,
        'company_id': companyId,
        'location': true,
        if (search != null && search.isNotEmpty) 'location_search': search,
      },
      failureMessage: 'Failed to fetch locations',
    );
    return UtilsPaginatedList.fromJson(
      json['locations'],
      EmployeeLocationOption.fromJson,
    );
  }

  /// `employee-basic-utils/?company_id=…&department=true` — one page of
  /// [companyId]'s departments, narrowed to [locationIds] when given.
  @override
  Future<UtilsPaginatedList<EmployeeDepartmentOption>> fetchDepartments({
    required int companyId,
    List<int> locationIds = const [],
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final json = await getJson(
      ApiEndpoints.employeesUtils,
      queryParams: {
        ...?pageParams,
        'company_id': companyId,
        'department': true,
        if (locationIds.isNotEmpty) 'location_id': locationIds.join(','),
        if (search != null && search.isNotEmpty) 'department_search': search,
      },
      failureMessage: 'Failed to fetch departments',
    );
    return UtilsPaginatedList.fromJson(
      json['departments'],
      EmployeeDepartmentOption.fromJson,
    );
  }

  /// `employee-basic-utils/?company_id=…&designation=true` — one page of
  /// [companyId]'s designations.
  @override
  Future<UtilsPaginatedList<EmployeeDesignationOption>> fetchDesignations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final json = await getJson(
      ApiEndpoints.employeesUtils,
      queryParams: {
        ...?pageParams,
        'company_id': companyId,
        'designation': true,
        if (search != null && search.isNotEmpty) 'designation_search': search,
      },
      failureMessage: 'Failed to fetch designations',
    );
    return UtilsPaginatedList.fromJson(
      json['designations'],
      EmployeeDesignationOption.fromJson,
    );
  }

  /// `employee-basic-utils/?company_id=…&export_type=true` — the report types and
  /// the custom report's column catalogue.
  Future<EmployeeExportOptions> fetchExportOptions({
    required int companyId,
  }) async {
    return EmployeeExportOptions.fromJson(
      await getJson(
        ApiEndpoints.employeesUtils,
        queryParams: {'company_id': companyId, 'export_type': true},
        failureMessage: 'Failed to fetch export options',
      ),
    );
  }

  /// `fetch-employees/` — one page of [companyId]'s employees. Every filter is
  /// optional; the backend takes several values of a filter as a comma list, the
  /// app sends one.
  Future<EmployeePage<EmployeeListItem>> fetchEmployees({
    required int companyId,
    int? locationId,
    int? departmentId,
    int? designationId,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return EmployeePage.fromJson(
      await getJson(
        ApiEndpoints.employeesFetch,
        cancelToken: cancelToken,
        queryParams: {
          'company_id': companyId,
          if (locationId != null) 'location_id': locationId,
          if (departmentId != null) 'department_id': departmentId,
          if (designationId != null) 'designation_id': designationId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch employees',
      ),
      EmployeeListItem.fromJson,
    );
  }

  Future<EmployeeDetail> fetchDetail(String employeeId) async {
    return EmployeeDetail.fromJson(
      await getJson(
        ApiEndpoints.employeeDetail(employeeId),
        failureMessage: 'Failed to fetch employee details',
      ),
    );
  }

  Future<void> deleteEmployee(String employeeId) => deleteRecord(
    ApiEndpoints.employeeDelete(employeeId),
    failureMessage: 'Failed to delete employee',
  );

  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String employeeId,
  ) => getHistory(
    ApiEndpoints.employeeHistoryById(employeeId),
    failureMessage: 'Failed to fetch employee history',
  );

  /// `export-report/` — builds the report on the server and saves it to the
  /// Downloads folder. Returns what was saved.
  Future<DownloadResult> exportReport(EmployeeExportRequest request) {
    final today = DateTime.now();
    return download(
      endpoint: ApiEndpoints.employeeExportReport,
      queryParams: request.toQuery(),
      fileName: request.fileName(today),
      mimeType: request.format == EmployeeExportFormat.excel
          ? MimeType.microsoftExcel
          : MimeType.pdf,
      failureMessage: 'Failed to export the employee report',
    );
  }
}
