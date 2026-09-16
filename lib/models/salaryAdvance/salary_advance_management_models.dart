import '../utils_paginated_list_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

Map<String, String> _stringMapFromJson(dynamic raw) {
  if (raw is! Map) return const {};
  return raw.map(
    (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
  );
}

/// A key/label pair for the fixed `status` label map the utils endpoint
/// returns.
class SalaryAdvanceStatusOption {
  final String key;
  final String label;

  SalaryAdvanceStatusOption({required this.key, required this.label});
}

List<SalaryAdvanceStatusOption> salaryAdvanceStatusOptionsFromMap(
  Map<String, String> map,
) {
  return map.entries
      .map((e) => SalaryAdvanceStatusOption(key: e.key, label: e.value))
      .toList(growable: false);
}

// ── Utils Models ──────────────────────────────────────────────────────────────

class SalaryAdvanceCompanyModel {
  final int id;
  final String name;
  final String? shortName;
  final String? status;

  SalaryAdvanceCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
    this.status,
  });

  factory SalaryAdvanceCompanyModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
      status: json['status']?.toString(),
    );
  }
}

List<SalaryAdvanceCompanyModel> _companiesFromJson(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(SalaryAdvanceCompanyModel.fromJson)
      .toList(growable: false);
}

/// Employee option from the utils `employee=true` flag.
///
/// These entries carry no numeric `id` — only the string `employee_id`
/// (e.g. "TCL10126"), which is also what the create payload's `employee`
/// field and the list/detail responses' `employee_id` field hold.
class SalaryAdvanceEmployeeOptionModel {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String? departmentName;
  final String? designationName;

  SalaryAdvanceEmployeeOptionModel({
    required this.employeeId,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    this.departmentName,
    this.designationName,
  });

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((p) => p.trim().isNotEmpty).join(' ');

  factory SalaryAdvanceEmployeeOptionModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceEmployeeOptionModel(
      employeeId: json['employee_id'] as String? ?? '',
      firstName: json['employee_first_name'] as String? ?? '',
      middleName: json['employee_middle_name'] as String? ?? '',
      lastName: json['employee_last_name'] as String? ?? '',
      departmentName: json['employee_department__name']?.toString(),
      designationName: json['employee_designation__title']?.toString(),
    );
  }
}

class SalaryAdvancePayPeriodModel {
  final int id;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;

  SalaryAdvancePayPeriodModel({
    required this.id,
    required this.periodName,
    this.startDate,
    this.endDate,
  });

  factory SalaryAdvancePayPeriodModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvancePayPeriodModel(
      id: _asInt(json['id']),
      periodName: json['period_name'] as String? ?? '',
      startDate: json['start_date'] == null
          ? null
          : DateTime.tryParse(json['start_date'].toString()),
      endDate: json['end_date'] == null
          ? null
          : DateTime.tryParse(json['end_date'].toString()),
    );
  }
}

/// Response of `GET /salary-advances/utils/`. Each field is only populated
/// when its corresponding query-param flag was requested.
class SalaryAdvanceUtilsResponse {
  final List<SalaryAdvanceCompanyModel> companies;
  final Map<String, String> status;
  final UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>? employees;
  final UtilsPaginatedList<SalaryAdvancePayPeriodModel>? payPeriods;

  SalaryAdvanceUtilsResponse({
    required this.companies,
    required this.status,
    this.employees,
    this.payPeriods,
  });

  factory SalaryAdvanceUtilsResponse.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceUtilsResponse(
      companies: _companiesFromJson(json['companies']),
      status: _stringMapFromJson(json['status']),
      employees: json['employees'] != null
          ? UtilsPaginatedList.fromJson(
              json['employees'],
              SalaryAdvanceEmployeeOptionModel.fromJson,
            )
          : null,
      payPeriods: json['payperiods'] != null
          ? UtilsPaginatedList.fromJson(
              json['payperiods'],
              SalaryAdvancePayPeriodModel.fromJson,
            )
          : null,
    );
  }
}

// ── List Model ────────────────────────────────────────────────────────────────

class SalaryAdvanceListItemModel {
  final int id;
  final String employeeId;
  final String employeeName;
  final String advanceAmount;
  final String installmentAmount;
  final DateTime? advanceDate;
  final String recoveryPeriodName;
  final int recoveryInstallments;
  final String totalRecovered;
  final String remainingBalance;
  final String status;
  final bool canDelete;
  final DateTime? createdAt;

  SalaryAdvanceListItemModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.advanceAmount,
    required this.installmentAmount,
    this.advanceDate,
    required this.recoveryPeriodName,
    required this.recoveryInstallments,
    required this.totalRecovered,
    required this.remainingBalance,
    required this.status,
    required this.canDelete,
    this.createdAt,
  });

  /// Recovered fraction of the advance, clamped to `0..1`, for the list
  /// card's `LinearProgressIndicator`. `0` when the advance amount is `0`.
  double get recoveredFraction {
    final total = _asDouble(advanceAmount);
    if (total <= 0) return 0;
    final recovered = _asDouble(totalRecovered);
    return (recovered / total).clamp(0, 1);
  }

  factory SalaryAdvanceListItemModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceListItemModel(
      id: _asInt(json['id']),
      employeeId: json['employee_id'] as String? ?? '',
      employeeName: json['employee_name'] as String? ?? '',
      advanceAmount: json['advance_amount']?.toString() ?? '0',
      installmentAmount: json['installment_amount']?.toString() ?? '0',
      advanceDate: json['advance_date'] == null
          ? null
          : DateTime.tryParse(json['advance_date'].toString()),
      recoveryPeriodName: json['recovery_period_name'] as String? ?? '',
      recoveryInstallments: _asInt(json['recovery_installments']),
      totalRecovered: json['total_recovered']?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
      status: json['status'] as String? ?? '',
      canDelete: json['can_delete'] as bool? ?? false,
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'].toString()),
    );
  }
}

class SalaryAdvanceListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryAdvanceListItemModel> results;

  SalaryAdvanceListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryAdvanceListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return SalaryAdvanceListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceListItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Audit History Module Data ─────────────────────────────────────────────────

class SalaryAdvanceHistoryByIdData {
  final String? modelName;
  final String? name;

  SalaryAdvanceHistoryByIdData({this.modelName, this.name});

  factory SalaryAdvanceHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceHistoryByIdData(
      modelName: json['model_name']?.toString(),
      name: (json['employee_name'] ?? json['employee_full_name'])?.toString(),
    );
  }
}
