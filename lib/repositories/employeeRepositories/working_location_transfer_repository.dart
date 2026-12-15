import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/working_location_transfer_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'employee_repository_base.dart';

/// What a transfer form needs to list a company's locations (paged,
/// server-searched). Both repositories answer it from their own `utils/`.
abstract interface class WorkingLocationTransferLocationSource {
  Future<UtilsPaginatedList<WorkingLocationTransferLocation>> fetchLocations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  });
}

/// What an HR form or filter needs to pick an employee of a company (paged,
/// server-searched).
abstract interface class WorkingLocationTransferEmployeeSource {
  Future<UtilsPaginatedList<WorkingLocationTransferEmployeeOption>>
  fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  });
}

/// The endpoint set of one transfer API family. My Working Location Transfer
/// Requests (`employee-working-location-transfer-requests/`) and Employee Working
/// Location Transfer Management (`employee-working-location-transfer-management/`)
/// expose the same operations under different base URLs, so one repository base
/// serves both.
class WorkingLocationTransferEndpoints {
  final String utils;
  final String fetch;
  final String create;
  final String Function(String pk) detail;
  final String Function(String pk) update;
  final String Function(String pk) cancel;
  final String Function(String pk) submit;

  const WorkingLocationTransferEndpoints({
    required this.utils,
    required this.fetch,
    required this.create,
    required this.detail,
    required this.update,
    required this.cancel,
    required this.submit,
  });

  static const self = WorkingLocationTransferEndpoints(
    utils: ApiEndpoints.myWorkingLocationTransferUtils,
    fetch: ApiEndpoints.myWorkingLocationTransferFetch,
    create: ApiEndpoints.myWorkingLocationTransferCreate,
    detail: ApiEndpoints.myWorkingLocationTransferDetail,
    update: ApiEndpoints.myWorkingLocationTransferUpdate,
    cancel: ApiEndpoints.myWorkingLocationTransferCancel,
    submit: ApiEndpoints.myWorkingLocationTransferSubmit,
  );

  static const management = WorkingLocationTransferEndpoints(
    utils: ApiEndpoints.employeeWorkingLocationTransferUtils,
    fetch: ApiEndpoints.employeeWorkingLocationTransferFetch,
    create: ApiEndpoints.employeeWorkingLocationTransferCreate,
    detail: ApiEndpoints.employeeWorkingLocationTransferDetail,
    update: ApiEndpoints.employeeWorkingLocationTransferUpdate,
    cancel: ApiEndpoints.employeeWorkingLocationTransferCancel,
    submit: ApiEndpoints.employeeWorkingLocationTransferSubmit,
  );
}

/// The operations the two transfer repositories share: the static utils and
/// location lookups, the list, loading a transfer, and create / update / cancel /
/// submit. A subclass only picks its [WorkingLocationTransferEndpoints] and adds
/// what is specific to it.
abstract class WorkingLocationTransferRepositoryBase
    extends EmployeeRepositoryBase
    implements WorkingLocationTransferLocationSource {
  final WorkingLocationTransferEndpoints endpoints;

  WorkingLocationTransferRepositoryBase({
    required super.apiService,
    required this.endpoints,
    super.backend,
  });

  /// `utils/?static=true` — the companies and statuses.
  Future<WorkingLocationTransferUtilsResponse> fetchStaticUtils() async {
    return WorkingLocationTransferUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch working location transfer filters',
      ),
    );
  }

  /// `utils/?company_id=…&location=true` — one page of [companyId]'s locations.
  /// [pageParams] is the previous page's `nextPageQueryParams` ("Load More"); the
  /// `next` URL names its own page parameter, so it is passed through untouched.
  @override
  Future<UtilsPaginatedList<WorkingLocationTransferLocation>> fetchLocations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final result = WorkingLocationTransferUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: {
          ...?pageParams,
          'company_id': companyId,
          'location': true,
          if (search != null && search.isNotEmpty) 'location_search': search,
        },
        failureMessage: 'Failed to fetch locations',
      ),
    );
    return result.locations ?? UtilsPaginatedList.initial();
  }

  /// [companyId], [employeeId], [currentLocationId], [transferredLocationId] and
  /// [search] only mean something to the HR list; the self-service list is always
  /// the signed-in employee's own and takes just [status].
  Future<EmployeePage<WorkingLocationTransferListItem>> fetchTransfers({
    int? companyId,
    String? employeeId,
    int? currentLocationId,
    int? transferredLocationId,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return EmployeePage.fromJson(
      await getJson(
        endpoints.fetch,
        queryParams: {
          if (companyId != null) 'company_id': companyId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (currentLocationId != null) 'current_location': currentLocationId,
          if (transferredLocationId != null)
            'transferred_location': transferredLocationId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch working location transfers',
        cancelToken: cancelToken,
      ),
      WorkingLocationTransferListItem.fromJson,
    );
  }

  Future<WorkingLocationTransferDetail> fetchDetail(int id) async {
    return WorkingLocationTransferDetail.fromJson(
      await getJson(
        endpoints.detail(id.toString()),
        failureMessage: 'Failed to fetch working location transfer details',
      ),
    );
  }

  /// Creates a Draft transfer. [WorkingLocationTransferFormData.employeeId] is
  /// sent only when set — the self-service payload has no `employee`.
  Future<WorkingLocationTransferDetail> createTransfer(
    WorkingLocationTransferFormData data,
  ) async {
    return WorkingLocationTransferDetail.fromJson(
      await postJson(
        endpoints.create,
        data: data.toJson(isUpdate: false),
        failureMessage: 'Failed to create working location transfer',
      ),
    );
  }

  Future<WorkingLocationTransferDetail> updateTransfer(
    int id,
    WorkingLocationTransferFormData data,
  ) async {
    return WorkingLocationTransferDetail.fromJson(
      await patchJson(
        endpoints.update(id.toString()),
        data: data.toJson(isUpdate: true),
        failureMessage: 'Failed to update working location transfer',
      ),
    );
  }

  /// `PATCH {id}/cancel/` — no body. The answer is only a success message, so the
  /// caller re-reads the record.
  Future<void> cancelTransfer(int id) async {
    await patchJson(
      endpoints.cancel(id.toString()),
      data: const {},
      failureMessage: 'Failed to cancel working location transfer',
    );
  }

  /// `POST {id}/submit/` — no body.
  Future<WorkingLocationTransferDetail> submitTransfer(int id) async {
    return WorkingLocationTransferDetail.fromJson(
      await postJson(
        endpoints.submit(id.toString()),
        failureMessage: 'Failed to submit working location transfer',
      ),
    );
  }
}

/// HTTP client for the self-service My Working Location Transfer Requests
/// endpoints (`/api/employee/employee/employee-working-location-transfer-requests/`,
/// HRM backend).
///
/// Everything comes from [WorkingLocationTransferRepositoryBase]: a self-service
/// transfer is always the signed-in employee's own, so it needs no employee in its
/// payload, and the router has no audit history.
class MyWorkingLocationTransferRepository
    extends WorkingLocationTransferRepositoryBase {
  MyWorkingLocationTransferRepository({
    required super.apiService,
    super.backend,
  }) : super(endpoints: WorkingLocationTransferEndpoints.self);
}

/// HTTP client for the Employee Working Location Transfer Management endpoints
/// (`/api/employee/employee/employee-working-location-transfer-management/`, HRM
/// backend) — managing transfers for every employee.
///
/// Loading, listing, create / update / cancel / submit and the location lookup
/// come from [WorkingLocationTransferRepositoryBase]; this adds the company's
/// employee lookup and the audit history.
class EmployeeWorkingLocationTransferRepository
    extends WorkingLocationTransferRepositoryBase
    implements WorkingLocationTransferEmployeeSource {
  EmployeeWorkingLocationTransferRepository({
    required super.apiService,
    super.backend,
  }) : super(endpoints: WorkingLocationTransferEndpoints.management);

  /// `utils/?company_id=…&employee=true` — one page of [companyId]'s active
  /// employees. [pageParams] is the previous page's `nextPageQueryParams`.
  @override
  Future<UtilsPaginatedList<WorkingLocationTransferEmployeeOption>>
  fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final result = WorkingLocationTransferUtilsResponse.fromJson(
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

  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String id,
  ) {
    return getHistory(
      ApiEndpoints.employeeWorkingLocationTransferHistoryById(id),
      failureMessage: 'Failed to fetch working location transfer history',
    );
  }
}
