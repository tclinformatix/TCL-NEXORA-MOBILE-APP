import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/salary/salary_allowance_type_models.dart';
import 'package:nexora/models/salary/salary_deduction_type_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';
import 'package:nexora/repositories/salaryRepositories/salary_allowance_type_repository.dart';
import 'package:nexora/repositories/salaryRepositories/salary_deduction_type_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const _companies = [
  SalaryTypeCompanyModel(id: 7, name: 'Tanvir Constructions', shortName: 'TCL'),
  SalaryTypeCompanyModel(id: 8, name: 'Tanvir Textiles', shortName: 'TTL'),
];

/// What the utils endpoint sends: choice lists are `{VALUE: "Label"}` maps.
SalaryTypeUtilsResponse allowanceUtils({
  List<SalaryTypeCompanyModel> companies = _companies,
}) => SalaryTypeUtilsResponse.fromJson({
  'companies': [
    for (final c in companies)
      {'id': c.id, 'name': c.name, 'short_name': c.shortName},
  ],
  'calculation_types': {
    'FIXED': 'Fixed Amount',
    'PERCENTAGE': 'Percentage of Base Salary',
  },
});

SalaryTypeUtilsResponse deductionUtils({
  List<SalaryTypeCompanyModel> companies = _companies,
}) => SalaryTypeUtilsResponse.fromJson({
  'companies': [
    for (final c in companies)
      {'id': c.id, 'name': c.name, 'short_name': c.shortName},
  ],
  'calculation_types': {
    'FIXED': 'Fixed Amount',
    'PERCENTAGE': 'Percentage of Gross Salary',
  },
  'categories': {
    'TAX': 'Tax',
    'STATUTORY': 'Statutory Deduction',
    'INSURANCE': 'Insurance',
    'LOAN': 'Loan Repayment',
    'ADVANCE': 'Salary Advance',
    'VOLUNTARY': 'Voluntary Deduction',
    'OTHER': 'Other',
  },
});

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

// ── Allowance types ─────────────────────────────────────────────────────────

/// One allowance type, in the shape `fetch-all/` sends it (money as strings).
Map<String, dynamic> allowanceTypeJson({
  required int id,
  String name = 'House Rent',
  String code = 'ALLOWANCE-HR',
  String calculationType = 'PERCENTAGE',
  String amount = '40.00',
  bool isTaxable = true,
  bool isMandatory = false,
  bool isActive = true,
}) => {
  'id': id,
  'allowance_name': name,
  'allowance_code': code,
  'calculation_type': calculationType,
  'calculation_type_display': calculationType == 'PERCENTAGE'
      ? 'Percentage of Base Salary'
      : 'Fixed Amount',
  'default_amount': amount,
  'is_taxable': isTaxable,
  'is_mandatory': isMandatory,
  'is_active': isActive,
};

/// The same record in the shape `{pk}/details/` sends it.
Map<String, dynamic> allowanceTypeDetailJson({
  required int id,
  String name = 'House Rent',
  String code = 'ALLOWANCE-HR',
  String calculationType = 'PERCENTAGE',
  String amount = '40.00',
  bool isTaxable = true,
  bool isMandatory = false,
  bool isActive = true,
  String description = 'Housing support.',
  Map<String, dynamic>? company = const {
    'id': 7,
    'name': 'Tanvir Constructions',
    'short_name': 'TCL',
  },
}) => {
  ...allowanceTypeJson(
    id: id,
    name: name,
    code: code,
    calculationType: calculationType,
    amount: amount,
    isTaxable: isTaxable,
    isMandatory: isMandatory,
    isActive: isActive,
  ),
  'company_details': company,
  'description': description,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

SalaryAllowanceTypeModel allowanceType({
  required int id,
  String name = 'House Rent',
  String code = 'ALLOWANCE-HR',
  String calculationType = 'PERCENTAGE',
  String amount = '40.00',
  bool isTaxable = true,
  bool isMandatory = false,
  bool isActive = true,
}) => SalaryAllowanceTypeModel.fromJson(
  allowanceTypeJson(
    id: id,
    name: name,
    code: code,
    calculationType: calculationType,
    amount: amount,
    isTaxable: isTaxable,
    isMandatory: isMandatory,
    isActive: isActive,
  ),
);

/// Three types: a taxable percentage one, a mandatory fixed one and an
/// inactive one.
List<SalaryAllowanceTypeModel> defaultAllowanceTypes() => [
  allowanceType(id: 3, name: 'Medical', code: 'ALLOWANCE-MED', amount: '10.00'),
  allowanceType(
    id: 2,
    name: 'Mobile',
    code: 'ALLOWANCE-MOB',
    calculationType: 'FIXED',
    amount: '1500.00',
    isTaxable: false,
    isMandatory: true,
  ),
  allowanceType(
    id: 1,
    name: 'House Rent',
    code: 'ALLOWANCE-HR',
    isActive: false,
  ),
];

/// Serves [types] page by page and records what it was asked. Filters are
/// recorded, not applied: the tests are about what the app sends.
class FakeSalaryAllowanceTypeRepository extends Fake
    implements SalaryAllowanceTypeRepository {
  List<SalaryAllowanceTypeModel> types;
  SalaryTypeUtilsResponse utils;

  FakeSalaryAllowanceTypeRepository({
    List<SalaryAllowanceTypeModel>? types,
    SalaryTypeUtilsResponse? utils,
  }) : types = types ?? defaultAllowanceTypes(),
       utils = utils ?? allowanceUtils();

  /// One map per `fetchAllowanceTypes` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];

  /// Thrown by the next create / update / delete when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;

  /// When true, a list call waits for the test to complete it (see [pending]),
  /// so answers can be delivered out of order.
  bool deferList = false;
  final List<Completer<SalaryAllowanceTypesListResponseModel>> pending = [];

  /// What `fetchDetails` answers; defaults to a record built from the id.
  SalaryAllowanceTypeDetailModel? detail;

  SalaryAllowanceTypesListResponseModel page(int page, int pageSize) {
    final totalPages = types.isEmpty ? 1 : (types.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= types.length
        ? <SalaryAllowanceTypeModel>[]
        : types.skip(start).take(pageSize).toList();
    return SalaryAllowanceTypesListResponseModel(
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
  Future<SalaryAllowanceTypesListResponseModel> fetchAllowanceTypes({
    required int companyId,
    String? calculationType,
    bool? isTaxable,
    bool? isMandatory,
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
      'is_mandatory': isMandatory,
      'is_active': isActive,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    if (deferList) {
      final completer = Completer<SalaryAllowanceTypesListResponseModel>();
      pending.add(completer);
      return completer.future;
    }
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<SalaryAllowanceTypeDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detail ??
        SalaryAllowanceTypeDetailModel.fromJson(
          allowanceTypeDetailJson(id: pk),
        );
  }

  @override
  Future<SalaryAllowanceTypeDetailModel> createAllowanceType(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return SalaryAllowanceTypeDetailModel.fromJson(
      allowanceTypeDetailJson(id: 100 + created.length),
    );
  }

  @override
  Future<SalaryAllowanceTypeDetailModel> updateAllowanceType(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return SalaryAllowanceTypeDetailModel.fromJson(
      allowanceTypeDetailJson(id: pk),
    );
  }

  @override
  Future<void> deleteAllowanceType(int pk) async {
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
    return emptyHistory('AllowanceType', pk);
  }
}

// ── Deduction types ─────────────────────────────────────────────────────────

Map<String, dynamic> deductionTypeJson({
  required int id,
  String name = 'Provident Fund',
  String code = 'DEDUCTION-PF',
  String category = 'STATUTORY',
  String calculationType = 'PERCENTAGE',
  String amount = '10.00',
  String? maxAmount,
  bool isMandatory = true,
  bool isActive = true,
}) => {
  'id': id,
  'deduction_name': name,
  'deduction_code': code,
  'category': category,
  'category_display': {
    'STATUTORY': 'Statutory Deduction',
    'TAX': 'Tax',
    'LOAN': 'Loan Repayment',
  }[category],
  'calculation_type': calculationType,
  'calculation_type_display': calculationType == 'PERCENTAGE'
      ? 'Percentage of Gross Salary'
      : 'Fixed Amount',
  'default_amount': amount,
  'max_deduction_amount': maxAmount,
  'is_mandatory': isMandatory,
  'is_active': isActive,
};

Map<String, dynamic> deductionTypeDetailJson({
  required int id,
  String name = 'Provident Fund',
  String code = 'DEDUCTION-PF',
  String category = 'STATUTORY',
  String calculationType = 'PERCENTAGE',
  String amount = '10.00',
  String? maxAmount = '8000.00',
  bool isMandatory = true,
  bool isActive = true,
  String description = 'Retirement savings.',
}) => {
  ...deductionTypeJson(
    id: id,
    name: name,
    code: code,
    category: category,
    calculationType: calculationType,
    amount: amount,
    maxAmount: maxAmount,
    isMandatory: isMandatory,
    isActive: isActive,
  ),
  'company_details': {
    'id': 7,
    'name': 'Tanvir Constructions',
    'short_name': 'TCL',
  },
  'description': description,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

SalaryDeductionTypeModel deductionType({
  required int id,
  String name = 'Provident Fund',
  String code = 'DEDUCTION-PF',
  String category = 'STATUTORY',
  String calculationType = 'PERCENTAGE',
  String amount = '10.00',
  String? maxAmount,
  bool isMandatory = true,
  bool isActive = true,
}) => SalaryDeductionTypeModel.fromJson(
  deductionTypeJson(
    id: id,
    name: name,
    code: code,
    category: category,
    calculationType: calculationType,
    amount: amount,
    maxAmount: maxAmount,
    isMandatory: isMandatory,
    isActive: isActive,
  ),
);

/// Three types: a capped percentage one, a fixed loan repayment and an
/// inactive tax.
List<SalaryDeductionTypeModel> defaultDeductionTypes() => [
  deductionType(id: 3, maxAmount: '8000.00'),
  deductionType(
    id: 2,
    name: 'Staff Loan',
    code: 'DEDUCTION-LOAN',
    category: 'LOAN',
    calculationType: 'FIXED',
    amount: '2500.00',
    isMandatory: false,
  ),
  deductionType(
    id: 1,
    name: 'Income Tax',
    code: 'DEDUCTION-TAX',
    category: 'TAX',
    isActive: false,
  ),
];

class FakeSalaryDeductionTypeRepository extends Fake
    implements SalaryDeductionTypeRepository {
  List<SalaryDeductionTypeModel> types;
  SalaryTypeUtilsResponse utils;

  FakeSalaryDeductionTypeRepository({
    List<SalaryDeductionTypeModel>? types,
    SalaryTypeUtilsResponse? utils,
  }) : types = types ?? defaultDeductionTypes(),
       utils = utils ?? deductionUtils();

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

  SalaryDeductionTypeDetailModel? detail;

  SalaryDeductionTypesListResponseModel page(int page, int pageSize) {
    final totalPages = types.isEmpty ? 1 : (types.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= types.length
        ? <SalaryDeductionTypeModel>[]
        : types.skip(start).take(pageSize).toList();
    return SalaryDeductionTypesListResponseModel(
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
  Future<SalaryDeductionTypesListResponseModel> fetchDeductionTypes({
    required int companyId,
    String? category,
    String? calculationType,
    bool? isMandatory,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'category': category,
      'calculation_type': calculationType,
      'is_mandatory': isMandatory,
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
  Future<SalaryDeductionTypeDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detail ??
        SalaryDeductionTypeDetailModel.fromJson(
          deductionTypeDetailJson(id: pk),
        );
  }

  @override
  Future<SalaryDeductionTypeDetailModel> createDeductionType(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return SalaryDeductionTypeDetailModel.fromJson(
      deductionTypeDetailJson(id: 100 + created.length),
    );
  }

  @override
  Future<SalaryDeductionTypeDetailModel> updateDeductionType(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return SalaryDeductionTypeDetailModel.fromJson(
      deductionTypeDetailJson(id: pk),
    );
  }

  @override
  Future<void> deleteDeductionType(int pk) async {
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
    return emptyHistory('DeductionType', pk);
  }
}
