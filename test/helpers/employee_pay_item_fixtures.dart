import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/employee/employee_common_models.dart';
import 'package:nexora/models/employee/employee_pay_item_models.dart';
import 'package:nexora/repositories/employeeRepositories/employee_pay_item_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException payItemError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const _companyJson = [
  {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
  {'id': 8, 'name': 'Tanvir Textiles', 'short_name': 'TTL'},
];

Map<String, dynamic> _paged(
  List<Map<String, dynamic>> results, {
  String? next,
}) => {'count': results.length, 'next': next, 'results': results};

const _employeeRows = [
  {
    'employee_id': 'EMP-001',
    'employee_first_name': 'Jane',
    'employee_middle_name': '',
    'employee_last_name': 'Doe',
    'employee_department__name': 'Finance',
    'employee_designation__title': 'Accountant',
  },
  {
    'employee_id': 'EMP-002',
    'employee_first_name': 'John',
    'employee_middle_name': 'Q',
    'employee_last_name': 'Public',
    'employee_department__name': 'Civil',
    'employee_designation__title': 'Engineer',
  },
];

/// The type rows of the utils list, in the kind's own key names.
List<Map<String, dynamic>> typeRows(EmployeePayItemKind kind) => [
  {'id': 3, kind.nameKey: 'House Rent', kind.codeKey: 'HR'},
  {'id': 4, kind.nameKey: 'Medical', kind.codeKey: 'MED'},
];

/// One record in the shape `fetch-all/` sends it. A benefit says whether it is
/// taxable; a deduction its category and cap.
Map<String, dynamic> payItemJson(
  EmployeePayItemKind kind, {
  required int id,
  String employeeId = 'EMP-001',
  String employeeName = 'Jane Doe',
  int typeId = 3,
  String typeName = 'House Rent',
  String typeCode = 'HR',
  String calculationType = 'FIXED',
  String? amount = '5000.00',
  String effectiveFrom = '2026-01-01',
  String? effectiveTo,
  bool isActive = true,
  bool isTaxable = true,
  String category = 'STATUTORY',
  String? maxAmount,
}) => {
  'id': id,
  'employee': employeeId,
  'employee_code': employeeId,
  'employee_full_name': employeeName,
  kind.typeKey: typeId,
  kind.nameKey: typeName,
  kind.codeKey: typeCode,
  'calculation_type': calculationType,
  'amount': amount,
  'effective_from': effectiveFrom,
  'effective_to': effectiveTo,
  'is_active': isActive,
  if (kind.isDeduction) ...{
    'deduction_category': category,
    'max_deduction_amount': maxAmount,
  } else
    'is_taxable': isTaxable,
};

/// One record as `{pk}/details/` sends it: the effective `amount` next to the
/// stored `override_amount` (zero when the record has none of its own).
Map<String, dynamic> payItemDetailJson(
  EmployeePayItemKind kind, {
  required int id,
  String amount = '5000.00',
  String overrideAmount = '5000.00',
  String? maxAmount,
  String? overrideMaxAmount,
  String calculationType = 'FIXED',
  String remarks = '',
  bool isActive = true,
  String? effectiveTo,
}) => {
  'id': id,
  'employee': 'EMP-001',
  'employee_details': {
    'employee_id': 'EMP-001',
    'employee_full_name': 'Jane Doe',
    'company_name': 'Tanvir Constructions',
    'designation': 'Accountant',
    'department': 'Finance',
  },
  kind.typeKey: 3,
  kind.typeDetailsKey: {
    'id': 3,
    kind.nameKey: 'House Rent',
    kind.codeKey: 'HR',
    'calculation_type': calculationType,
    'default_amount': '4000.00',
    'is_mandatory': true,
    if (kind.isDeduction) ...{
      'category': 'STATUTORY',
      'max_deduction_amount': '9000.00',
    } else
      'is_taxable': true,
  },
  'amount': amount,
  'override_amount': overrideAmount,
  if (kind.isDeduction) ...{
    'max_deduction_amount': maxAmount ?? '9000.00',
    'override_max_deduction_amount': overrideMaxAmount,
  },
  'effective_from': '2026-01-01',
  'effective_to': effectiveTo,
  'is_active': isActive,
  'remarks': remarks,
  'created_at': '2026-01-02T09:30:00+06:00',
  'updated_at': '2026-02-03T14:00:00+06:00',
};

EmployeePayItem payItem(
  EmployeePayItemKind kind, {
  required int id,
  String employeeId = 'EMP-001',
  String employeeName = 'Jane Doe',
  String typeName = 'House Rent',
  String typeCode = 'HR',
  String? amount = '5000.00',
  String? effectiveTo,
  bool isActive = true,
  String? maxAmount,
}) => EmployeePayItem.fromJson(
  payItemJson(
    kind,
    id: id,
    employeeId: employeeId,
    employeeName: employeeName,
    typeName: typeName,
    typeCode: typeCode,
    amount: amount,
    effectiveTo: effectiveTo,
    isActive: isActive,
    maxAmount: maxAmount,
  ),
  kind,
);

/// Three records: an open one, one with its own period and one switched off.
List<EmployeePayItem> defaultPayItems(EmployeePayItemKind kind) => [
  payItem(kind, id: 3, employeeId: 'EMP-003', employeeName: 'Carl Base'),
  payItem(
    kind,
    id: 2,
    employeeId: 'EMP-002',
    employeeName: 'Bob Hourly',
    typeName: 'Medical',
    typeCode: 'MED',
    amount: '1500.00',
    maxAmount: '2000.00',
  ),
  payItem(
    kind,
    id: 1,
    employeeId: 'EMP-001',
    employeeName: 'Amy Base',
    effectiveTo: '2026-06-30',
    isActive: false,
  ),
];

AuditHistoryByIdResponse<EmployeeHistoryByIdData> emptyPayItemHistory(int pk) =>
    AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'EmployeeAllowance',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: EmployeeHistoryByIdData.fromJson,
    );

/// Serves [items] page by page and records what it was asked. Filters are
/// recorded, not applied: the tests are about what the app sends. A mixin over
/// `Fake` so one body backs the benefit and the deduction fake.
mixin FakePayItemApi on Fake {
  EmployeePayItemKind get kind;

  late List<EmployeePayItem> items = defaultPayItems(kind);

  /// One map per `fetchItems` call, in order.
  final List<Map<String, dynamic>> listQueries = [];

  /// One map per `fetchScopedOptions` call, in order.
  final List<Map<String, dynamic>> scopedQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<List<Map<String, dynamic>>> bulkCreated = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<String> historyRequests = [];

  /// Thrown by the next create / bulk create / update / delete.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;

  /// What `fetchDetails` answers; defaults to a record built from the id.
  EmployeePayItemDetail? detail;

  EmployeePayItemsPage page(int page, int pageSize) {
    final totalPages = items.isEmpty ? 1 : (items.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= items.length
        ? <EmployeePayItem>[]
        : items.skip(start).take(pageSize).toList();
    return EmployeePage(
      results: results,
      page: EmployeePageInfo(
        count: items.length,
        totalPages: totalPages,
        currentPage: page,
        pageSize: pageSize,
      ),
    );
  }

  Future<EmployeePayItemUtilsResponse> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return EmployeePayItemUtilsResponse.fromJson({
      'companies': _companyJson,
    }, kind);
  }

  Future<EmployeePayItemUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool employees = false,
    bool types = false,
    String? employeeSearch,
    String? typeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    scopedQueries.add({
      'company_id': companyId,
      'employees': employees,
      'types': types,
      'employee_search': employeeSearch,
      'type_search': typeSearch,
      'page_params': pageParams,
    });
    return EmployeePayItemUtilsResponse.fromJson({
      if (employees) 'employees': _paged([..._employeeRows]),
      if (types) kind.typeKey: _paged(typeRows(kind)),
    }, kind);
  }

  Future<EmployeePayItemsPage> fetchItems({
    required int companyId,
    int? typeId,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'type_id': typeId,
      'is_active': isActive,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    return Future.value(this.page(page ?? 1, pageSize));
  }

  Future<EmployeePayItemDetail> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detail ??
        EmployeePayItemDetail.fromJson(payItemDetailJson(kind, id: pk), kind);
  }

  Future<EmployeePayItemDetail> create(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return EmployeePayItemDetail.fromJson(
      payItemDetailJson(kind, id: 100 + created.length),
      kind,
    );
  }

  Future<int> bulkCreate(List<Map<String, dynamic>> payload) async {
    final error = mutationError;
    if (error != null) throw error;
    bulkCreated.add(payload);
    return payload.length;
  }

  Future<EmployeePayItemDetail> update(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return EmployeePayItemDetail.fromJson(
      payItemDetailJson(kind, id: pk),
      kind,
    );
  }

  Future<void> delete(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    items = items.where((item) => item.id != pk).toList();
  }

  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String id,
  ) async {
    historyRequests.add(id);
    return emptyPayItemHistory(int.tryParse(id) ?? 0);
  }
}

class FakeEmployeeBenefitRepository extends Fake
    with FakePayItemApi
    implements EmployeeBenefitRepository {
  @override
  EmployeePayItemKind get kind => EmployeePayItemKind.benefit;
}

class FakeEmployeeDeductionRepository extends Fake
    with FakePayItemApi
    implements EmployeeDeductionRepository {
  @override
  EmployeePayItemKind get kind => EmployeePayItemKind.deduction;
}
