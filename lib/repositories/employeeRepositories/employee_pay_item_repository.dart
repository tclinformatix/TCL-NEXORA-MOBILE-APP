import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_pay_item_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'employee_repository_base.dart';

/// The routes of one pay-item feature: Employee Benefits and Employee
/// Deductions mount the same set under their own prefix.
class EmployeePayItemEndpoints {
  final String baseUrl;

  const EmployeePayItemEndpoints(this.baseUrl);

  static const benefits = EmployeePayItemEndpoints(
    ApiEndpoints.employeeBenefitBaseUrl,
  );
  static const deductions = EmployeePayItemEndpoints(
    ApiEndpoints.employeeDeductionBaseUrl,
  );

  String get utils => '$baseUrl/utils/';
  String get fetch => '$baseUrl/fetch-all/';
  String details(String pk) => '$baseUrl/$pk/details/';
  String get create => '$baseUrl/create/';
  String get bulkCreate => '$baseUrl/bulk-create/';
  String update(String pk) => '$baseUrl/$pk/update/';
  String delete(String pk) => '$baseUrl/$pk/delete/';
  String get modelHistory => '$baseUrl/model-history/';
  String historyById(String pk) => '$baseUrl/$pk/history/';
}

/// HTTP client for Employee Benefits / Employee Deductions (`/api/
/// service_payroll/employee-allowances/…` and `…/employee-deductions/…`, HRM
/// backend). One class for both: [kind] names the keys that differ and
/// [endpoints] the prefix.
class EmployeePayItemRepository extends EmployeeRepositoryBase {
  final EmployeePayItemKind kind;
  final EmployeePayItemEndpoints endpoints;

  EmployeePayItemRepository({
    required super.apiService,
    required this.kind,
    required this.endpoints,
    super.backend,
  });

  String get _noun => kind.isDeduction ? 'deduction' : 'benefit';

  /// `utils/?static=true` — the companies the user may use.
  Future<EmployeePayItemUtilsResponse> fetchUtils() async {
    return EmployeePayItemUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch employee ${_noun}s filters',
      ),
      kind,
    );
  }

  /// `utils/?company_id=…` with either paged list (`employee`, the type) switched
  /// on, so a first load can batch them into one call. [pageParams] is the
  /// previous page's `nextPageQueryParams`, passed through unchanged for "Load
  /// More".
  Future<EmployeePayItemUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool employees = false,
    bool types = false,
    String? employeeSearch,
    String? typeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    return EmployeePayItemUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: {
          'company_id': companyId,
          if (employees) 'employee': true,
          if (types) kind.typeKey: true,
          if (employeeSearch != null && employeeSearch.isNotEmpty)
            'employee_search': employeeSearch,
          if (typeSearch != null && typeSearch.isNotEmpty)
            kind.typeSearchKey: typeSearch,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch employee $_noun options',
      ),
      kind,
    );
  }

  /// `fetch-all/`. `company_id` is mandatory server-side; [search] matches the
  /// employee's name and code and the type's name and code.
  Future<EmployeePayItemsPage> fetchItems({
    required int companyId,
    int? typeId,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return EmployeePage.fromJson(
      await getJson(
        endpoints.fetch,
        queryParams: {
          'company_id': companyId,
          if (typeId != null) kind.typeFilterKey: typeId,
          if (isActive != null) 'is_active': isActive,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch employee ${_noun}s',
        cancelToken: cancelToken,
      ),
      (json) => EmployeePayItem.fromJson(json, kind),
    );
  }

  /// `{pk}/details/`.
  Future<EmployeePayItemDetail> fetchDetails(int pk) async {
    return EmployeePayItemDetail.fromJson(
      await getJson(
        endpoints.details(pk.toString()),
        failureMessage: 'Failed to fetch the employee $_noun',
      ),
      kind,
    );
  }

  /// `create/` — `employee` (code), the type, `amount`, `effective_from`,
  /// `effective_to`, `is_active`, `remarks`.
  Future<EmployeePayItemDetail> create(Map<String, dynamic> data) async {
    return EmployeePayItemDetail.fromJson(
      await postJson(
        endpoints.create,
        data: data,
        failureMessage: 'Failed to create the employee $_noun',
      ),
      kind,
    );
  }

  /// `bulk-create/` — [items] (each shaped like a create body) under the kind's
  /// list key. All or nothing: one invalid row refuses the lot, with the row
  /// named. Answers how many were created.
  Future<int> bulkCreate(List<Map<String, dynamic>> items) async {
    final json = await postJson(
      endpoints.bulkCreate,
      data: {kind.bulkKey: items},
      failureMessage: 'Failed to assign the ${_noun}s',
    );
    final created = json[kind.bulkKey];
    return created is List ? created.length : items.length;
  }

  /// `PATCH {pk}/update/`. Partial: the employee and the type never change (a
  /// different one is a new record).
  Future<EmployeePayItemDetail> update(
    int pk,
    Map<String, dynamic> data,
  ) async {
    return EmployeePayItemDetail.fromJson(
      await patchJson(
        endpoints.update(pk.toString()),
        data: data,
        failureMessage: 'Failed to update the employee $_noun',
      ),
      kind,
    );
  }

  /// `DELETE {pk}/delete/`.
  Future<void> delete(int pk) => deleteRecord(
    endpoints.delete(pk.toString()),
    failureMessage: 'Failed to delete the employee $_noun',
  );

  /// `{pk}/history/` — the record's audit trail.
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String id,
  ) => getHistory(
    endpoints.historyById(id),
    failureMessage: 'Failed to fetch the employee $_noun history',
  );
}

/// Employee Benefits' repository. Its own type so it can be registered next to
/// the deductions one.
class EmployeeBenefitRepository extends EmployeePayItemRepository {
  EmployeeBenefitRepository({required super.apiService, super.backend})
    : super(
        kind: EmployeePayItemKind.benefit,
        endpoints: EmployeePayItemEndpoints.benefits,
      );
}

/// Employee Deductions' repository.
class EmployeeDeductionRepository extends EmployeePayItemRepository {
  EmployeeDeductionRepository({required super.apiService, super.backend})
    : super(
        kind: EmployeePayItemKind.deduction,
        endpoints: EmployeePayItemEndpoints.deductions,
      );
}
