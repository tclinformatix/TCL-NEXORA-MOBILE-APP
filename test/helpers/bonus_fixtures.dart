import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/salary/bonus_record_models.dart';
import 'package:nexora/models/salary/bonus_type_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';
import 'package:nexora/repositories/salaryRepositories/bonus_record_repository.dart';
import 'package:nexora/repositories/salaryRepositories/bonus_type_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

AuditHistoryByIdResponse<SalaryTypeHistoryByIdData> emptyHistory(
  String modelName,
  int pk,
) => AuditHistoryByIdResponse.fromJson(
  json: {
    'model_name': modelName,
    'record_id': '$pk',
    'total_changes': 0,
    'history': <dynamic>[],
  },
  moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
);

const _companyJson = [
  {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
  {'id': 8, 'name': 'Tanvir Textiles', 'short_name': 'TTL'},
];

// ── Bonus types ─────────────────────────────────────────────────────────────

SalaryTypeUtilsResponse bonusTypeUtils() => SalaryTypeUtilsResponse.fromJson({
  'companies': _companyJson,
  'calculation_types': {
    'FIXED': 'Fixed Amount',
    'PERCENTAGE': 'Percentage of Salary',
    'PERFORMANCE': 'Performance Based',
  },
});

/// One bonus type in the shape `fetch-all/` sends it (money as strings, the
/// field a type doesn't use as `null`).
Map<String, dynamic> bonusTypeJson({
  required int id,
  String name = 'Eid Bonus',
  String code = 'BONUS-EID',
  String calculationType = 'FIXED',
  String? amount = '5000.00',
  String? percentage,
  bool isTaxable = true,
  bool isRecurring = false,
  bool isActive = true,
}) => {
  'id': id,
  'bonus_name': name,
  'bonus_code': code,
  'calculation_type': calculationType,
  'calculation_type_display': {
    'FIXED': 'Fixed Amount',
    'PERCENTAGE': 'Percentage of Salary',
    'PERFORMANCE': 'Performance Based',
  }[calculationType],
  'default_amount': amount,
  'percentage': percentage,
  'is_taxable': isTaxable,
  'is_recurring': isRecurring,
  'is_active': isActive,
};

Map<String, dynamic> bonusTypeDetailJson({
  required int id,
  String name = 'Eid Bonus',
  String code = 'BONUS-EID',
  String calculationType = 'FIXED',
  String? amount = '5000.00',
  String? percentage,
  bool isTaxable = true,
  bool isRecurring = false,
  bool isActive = true,
  String description = 'Festival bonus.',
}) => {
  ...bonusTypeJson(
    id: id,
    name: name,
    code: code,
    calculationType: calculationType,
    amount: amount,
    percentage: percentage,
    isTaxable: isTaxable,
    isRecurring: isRecurring,
    isActive: isActive,
  ),
  'company_details': _companyJson.first,
  'description': description,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

BonusTypeModel bonusType({
  required int id,
  String name = 'Eid Bonus',
  String code = 'BONUS-EID',
  String calculationType = 'FIXED',
  String? amount = '5000.00',
  String? percentage,
  bool isTaxable = true,
  bool isRecurring = false,
  bool isActive = true,
}) => BonusTypeModel.fromJson(
  bonusTypeJson(
    id: id,
    name: name,
    code: code,
    calculationType: calculationType,
    amount: amount,
    percentage: percentage,
    isTaxable: isTaxable,
    isRecurring: isRecurring,
    isActive: isActive,
  ),
);

/// Three types: a fixed one, a percentage one and an inactive performance one.
List<BonusTypeModel> defaultBonusTypes() => [
  bonusType(id: 3, name: 'Eid Bonus', code: 'BONUS-EID'),
  bonusType(
    id: 2,
    name: 'Annual Bonus',
    code: 'BONUS-ANN',
    calculationType: 'PERCENTAGE',
    amount: null,
    percentage: '50.00',
    isRecurring: true,
  ),
  bonusType(
    id: 1,
    name: 'Performance Bonus',
    code: 'BONUS-PERF',
    calculationType: 'PERFORMANCE',
    amount: null,
    isTaxable: false,
    isActive: false,
  ),
];

class FakeBonusTypeRepository extends Fake implements BonusTypeRepository {
  List<BonusTypeModel> types;
  SalaryTypeUtilsResponse utils;

  FakeBonusTypeRepository({List<BonusTypeModel>? types})
    : types = types ?? defaultBonusTypes(),
      utils = bonusTypeUtils();

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];

  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;

  BonusTypeDetailModel? detail;

  BonusTypesListResponseModel page(int page, int pageSize) {
    final totalPages = types.isEmpty ? 1 : (types.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= types.length
        ? <BonusTypeModel>[]
        : types.skip(start).take(pageSize).toList();
    return BonusTypesListResponseModel(
      count: types.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<SalaryTypeUtilsResponse> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return utils;
  }

  @override
  Future<BonusTypesListResponseModel> fetchBonusTypes({
    required int companyId,
    String? calculationType,
    bool? isTaxable,
    bool? isRecurring,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'calculation_type': calculationType,
      'is_taxable': isTaxable,
      'is_recurring': isRecurring,
      'is_active': isActive,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<BonusTypeDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detail ?? BonusTypeDetailModel.fromJson(bonusTypeDetailJson(id: pk));
  }

  @override
  Future<BonusTypeDetailModel> createBonusType(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return BonusTypeDetailModel.fromJson(
      bonusTypeDetailJson(id: 100 + created.length),
    );
  }

  @override
  Future<BonusTypeDetailModel> updateBonusType(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return BonusTypeDetailModel.fromJson(bonusTypeDetailJson(id: pk));
  }

  @override
  Future<void> deleteBonusType(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    types = types.where((t) => t.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return emptyHistory('BonusType', pk);
  }
}

// ── Bonus records ───────────────────────────────────────────────────────────

BonusRecordUtilsResponse bonusRecordStaticUtils() =>
    BonusRecordUtilsResponse.fromJson({
      'companies': _companyJson,
      'status': {
        'PENDING': 'Pending Approval',
        'APPROVED': 'Approved',
        'REJECTED': 'Rejected',
        'PAID': 'Paid',
      },
    });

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

/// One bonus record in the shape `fetch-all/` sends it.
Map<String, dynamic> bonusRecordJson({
  required int id,
  String employeeId = 'EMP-001',
  String employeeName = 'Jane Doe',
  int bonusTypeId = 3,
  String bonusTypeName = 'Eid Bonus',
  String bonusTypeCode = 'BONUS-EID',
  String calculationType = 'FIXED',
  int? payPeriodId = 11,
  String? payPeriodName = 'October 2026',
  String? amount = '5000.00',
  String? calculated = '5000',
  String date = '2026-10-10',
  String status = 'PENDING',
}) => {
  'id': id,
  'employee': employeeId,
  'employee_full_name': employeeName,
  'bonus_type': bonusTypeId,
  'bonus_type_name': bonusTypeName,
  'bonus_type_code': bonusTypeCode,
  'calculation_type': calculationType,
  'pay_period': payPeriodId,
  'pay_period_name': payPeriodName,
  'bonus_amount': amount,
  'calculated_amount': calculated,
  'bonus_date': date,
  'status': status,
  'status_display': {
    'PENDING': 'Pending Approval',
    'APPROVED': 'Approved',
    'REJECTED': 'Rejected',
    'PAID': 'Paid',
  }[status],
  'created_at': '2026-10-01T09:30:00+06:00',
};

/// The record in the shape `{pk}/details/` sends it. The `can_*` flags default
/// to what a fully permitted caller sees for [status].
Map<String, dynamic> bonusRecordDetailJson({
  required int id,
  String status = 'PENDING',
  String? amount = '5000.00',
  String? calculated = '5000',
  String remarks = '',
  bool? canEdit,
  bool? canDelete,
  bool? canApprove,
  bool? canReject,
  bool? canMarkAsPaid,
  Map<String, dynamic>? approvedBy,
}) {
  final pending = status == 'PENDING';
  return {
    'id': id,
    'employee_details': {
      'employee_id': 'EMP-001',
      'employee_full_name': 'Jane Doe',
      'company_name': 'Tanvir Constructions',
      'designation': 'Accountant',
      'department': 'Finance',
    },
    'bonus_type_details': {
      'id': 3,
      'bonus_name': 'Eid Bonus',
      'bonus_code': 'BONUS-EID',
      'calculation_type': 'FIXED',
      'default_amount': '5000.00',
      'percentage': null,
      'is_taxable': true,
    },
    'pay_period_details': {
      'id': 11,
      'period_name': 'October 2026',
      'start_date': '2026-10-01',
      'end_date': '2026-10-31',
    },
    'bonus_amount': amount,
    'calculated_amount': calculated,
    'bonus_date': '2026-10-10',
    'status': status,
    'status_display': {
      'PENDING': 'Pending Approval',
      'APPROVED': 'Approved',
      'REJECTED': 'Rejected',
      'PAID': 'Paid',
    }[status],
    'approved_by_details':
        approvedBy ??
        (pending
            ? <String, dynamic>{}
            : {
                'employee_id': 'EMP-900',
                'employee_full_name': 'Hana HR',
                'employee_designation': 'HR Manager',
                'employee_department': 'HR',
              }),
    'approved_at': pending ? null : '2026-10-12T10:00:00+06:00',
    'remarks': remarks,
    'created_at': '2026-10-01T09:30:00+06:00',
    'updated_at': '2026-10-05T14:00:00+06:00',
    'can_edit': canEdit ?? pending,
    'can_delete': canDelete ?? pending,
    'can_approve': canApprove ?? pending,
    'can_reject': canReject ?? pending,
    'can_mark_as_paid': canMarkAsPaid ?? status == 'APPROVED',
  };
}

BonusRecordModel bonusRecord({
  required int id,
  String employeeId = 'EMP-001',
  String employeeName = 'Jane Doe',
  String bonusTypeName = 'Eid Bonus',
  String? amount = '5000.00',
  String status = 'PENDING',
}) => BonusRecordModel.fromJson(
  bonusRecordJson(
    id: id,
    employeeId: employeeId,
    employeeName: employeeName,
    bonusTypeName: bonusTypeName,
    amount: amount,
    status: status,
  ),
);

/// Four records: two pending, one approved and one paid.
List<BonusRecordModel> defaultBonusRecords() => [
  bonusRecord(id: 4, employeeId: 'EMP-004', employeeName: 'Dana Pending'),
  bonusRecord(id: 3, employeeId: 'EMP-003', employeeName: 'Carl Pending'),
  bonusRecord(
    id: 2,
    employeeId: 'EMP-002',
    employeeName: 'Bob Approved',
    status: 'APPROVED',
  ),
  bonusRecord(
    id: 1,
    employeeId: 'EMP-001',
    employeeName: 'Amy Paid',
    status: 'PAID',
  ),
];

BonusBulkDecisionResult bulkResult({
  required String action,
  required List<int> succeeded,
  Map<int, String> failed = const {},
}) {
  final results = [
    for (final id in succeeded)
      {
        'bonus_record_id': id,
        'employee_id': 'EMP-00$id',
        'employee_name': 'Employee $id',
        'status': action == 'approve' ? 'Approved' : 'Rejected',
        'success': true,
        'message': 'Bonus record ${action}d.',
      },
    for (final entry in failed.entries)
      {'bonus_record_id': entry.key, 'success': false, 'message': entry.value},
  ];
  return BonusBulkDecisionResult.fromJson({
    'action': action,
    'total': results.length,
    'succeeded': succeeded.length,
    'failed': failed.length,
    'results': results,
  });
}

/// Serves [records] page by page and records what it was asked. Filters are
/// recorded, not applied: the tests are about what the app sends.
class FakeBonusRecordRepository extends Fake implements BonusRecordRepository {
  List<BonusRecordModel> records;

  FakeBonusRecordRepository({List<BonusRecordModel>? records})
    : records = records ?? defaultBonusRecords();

  /// One map per `fetchBonusRecords` call, in order.
  final List<Map<String, dynamic>> listQueries = [];

  /// One map per `fetchScopedOptions` call, in order.
  final List<Map<String, dynamic>> scopedQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];
  final List<({int id, String? remarks})> approvals = [];
  final List<({int id, String? remarks})> rejections = [];
  final List<int> paid = [];
  final List<({String action, List<int> ids, String? remarks})> bulkCalls = [];
  final List<({String employeeId, int bonusTypeId})> previewRequests = [];

  /// Thrown by the next create / update / delete / approve / reject / pay.
  ApiException? mutationError;
  ApiException? bulkError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;
  ApiException? previewError;

  /// What `fetchDetails` answers; defaults to a pending record built from the id.
  BonusRecordDetailModel? detail;

  /// What `bulkDecide` answers; defaults to every id succeeding.
  BonusBulkDecisionResult Function(String action, List<int> ids)? bulkAnswer;

  /// What `calculateAmount` answers.
  BonusAmountPreview? preview;

  BonusRecordsListResponseModel page(int page, int pageSize) {
    final totalPages = records.isEmpty ? 1 : (records.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= records.length
        ? <BonusRecordModel>[]
        : records.skip(start).take(pageSize).toList();
    return BonusRecordsListResponseModel(
      count: records.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<BonusRecordUtilsResponse> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return bonusRecordStaticUtils();
  }

  @override
  Future<BonusRecordUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool employees = false,
    bool bonusTypes = false,
    bool payPeriods = false,
    String? employeeSearch,
    String? bonusTypeSearch,
    String? payPeriodSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    scopedQueries.add({
      'company_id': companyId,
      'employees': employees,
      'bonus_types': bonusTypes,
      'pay_periods': payPeriods,
      'employee_search': employeeSearch,
      'bonus_type_search': bonusTypeSearch,
      'pay_period_search': payPeriodSearch,
      'page_params': pageParams,
    });
    return BonusRecordUtilsResponse.fromJson({
      if (employees) 'employees': _paged([..._employeeRows]),
      if (bonusTypes)
        'bonus_type': _paged([
          bonusTypeJson(id: 3),
          bonusTypeJson(
            id: 2,
            name: 'Annual Bonus',
            code: 'BONUS-ANN',
            calculationType: 'PERCENTAGE',
            amount: null,
            percentage: '50.00',
          ),
        ]),
      if (payPeriods)
        'payperiods': _paged([
          {
            'id': 11,
            'period_name': 'October 2026',
            'start_date': '2026-10-01',
            'end_date': '2026-10-31',
          },
          {
            'id': 10,
            'period_name': 'September 2026',
            'start_date': '2026-09-01',
            'end_date': '2026-09-30',
          },
        ]),
    });
  }

  @override
  Future<BonusRecordsListResponseModel> fetchBonusRecords({
    required int companyId,
    String? status,
    String? employeeId,
    int? bonusTypeId,
    int? payPeriodId,
    String? dateFrom,
    String? dateTo,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'status': status,
      'employee_id': employeeId,
      'bonus_type_id': bonusTypeId,
      'pay_period_id': payPeriodId,
      'date_from': dateFrom,
      'date_to': dateTo,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<BonusRecordDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detail ??
        BonusRecordDetailModel.fromJson(bonusRecordDetailJson(id: pk));
  }

  @override
  Future<BonusAmountPreview> calculateAmount({
    required String employeeId,
    required int bonusTypeId,
  }) async {
    previewRequests.add((employeeId: employeeId, bonusTypeId: bonusTypeId));
    final error = previewError;
    if (error != null) throw error;
    return preview ??
        BonusAmountPreview.fromJson({
          'employee_id': employeeId,
          'bonus_type_id': bonusTypeId,
          'bonus_type_name': 'Eid Bonus',
          'calculation_type': 'FIXED',
          'calculated_amount': '5000',
          'message': '',
          'breakdown': {
            'salary': {
              'salary_structure_name': 'Standard',
              'salary_basis': 'BASE_SALARY',
              'rate': '30000.00',
              'is_custom': false,
              'monthly_salary': '30000.00',
            },
            'bonus_type': {
              'bonus_name': 'Eid Bonus',
              'bonus_code': 'BONUS-EID',
              'calculation_type': 'FIXED',
              'calculation_type_display': 'Fixed Amount',
              'default_amount': '5000.00',
              'is_taxable': true,
            },
          },
        });
  }

  @override
  Future<BonusRecordDetailModel> createBonusRecord(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return BonusRecordDetailModel.fromJson(
      bonusRecordDetailJson(id: 100 + created.length),
    );
  }

  @override
  Future<BonusRecordDetailModel> updateBonusRecord(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return BonusRecordDetailModel.fromJson(bonusRecordDetailJson(id: pk));
  }

  @override
  Future<void> deleteBonusRecord(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    records = records.where((r) => r.id != pk).toList();
  }

  @override
  Future<BonusRecordDetailModel> approve(int pk, {String? remarks}) async {
    final error = mutationError;
    if (error != null) throw error;
    approvals.add((id: pk, remarks: remarks));
    return BonusRecordDetailModel.fromJson(
      bonusRecordDetailJson(id: pk, status: 'APPROVED'),
    );
  }

  @override
  Future<BonusRecordDetailModel> reject(int pk, {String? remarks}) async {
    final error = mutationError;
    if (error != null) throw error;
    rejections.add((id: pk, remarks: remarks));
    return BonusRecordDetailModel.fromJson(
      bonusRecordDetailJson(id: pk, status: 'REJECTED', remarks: remarks ?? ''),
    );
  }

  @override
  Future<BonusRecordDetailModel> markAsPaid(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    paid.add(pk);
    return BonusRecordDetailModel.fromJson(
      bonusRecordDetailJson(id: pk, status: 'PAID'),
    );
  }

  @override
  Future<BonusBulkDecisionResult> bulkDecide({
    required String action,
    required List<int> bonusRecordIds,
    String? remarks,
  }) async {
    final error = bulkError;
    if (error != null) throw error;
    bulkCalls.add((action: action, ids: bonusRecordIds, remarks: remarks));
    return bulkAnswer?.call(action, bonusRecordIds) ??
        bulkResult(action: action, succeeded: bonusRecordIds);
  }

  @override
  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return emptyHistory('BonusRecord', pk);
  }
}
