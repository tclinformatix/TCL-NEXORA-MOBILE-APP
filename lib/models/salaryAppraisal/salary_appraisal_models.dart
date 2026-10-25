import '../utils_paginated_list_model.dart';
import '../salary/bonus_record_models.dart' show BonusEmployeeOption;
import '../salary/salary_type_common_models.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

List<Map<String, dynamic>> _maps(dynamic raw) =>
    (raw as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);

// ── Schedule ────────────────────────────────────────────────────────────────

const List<String> salaryAppraisalMonthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The month a setting runs in, or `—` for a value outside 1–12.
String salaryAppraisalMonthName(int month) =>
    month >= 1 && month <= 12 ? salaryAppraisalMonthNames[month - 1] : '—';

/// How many days the yearly run may be scheduled on in [month]. The backend
/// counts February as 28 days (29 would only fire in leap years).
int salaryAppraisalDaysInMonth(int month) {
  const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  return month >= 1 && month <= 12 ? days[month - 1] : 31;
}

// ── Settings ────────────────────────────────────────────────────────────────

/// One company's setting as `fetch/` lists it.
class SalaryAppraisalSettingModel {
  final int id;
  final int companyId;
  final String companyName;

  /// The yearly increment, in percent.
  final double policy;

  /// The day of [month] the yearly run happens on.
  final int date;
  final int month;
  final int skipEmployeesCount;

  const SalaryAppraisalSettingModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.policy,
    required this.date,
    required this.month,
    required this.skipEmployeesCount,
  });

  factory SalaryAppraisalSettingModel.fromJson(Map<String, dynamic> json) {
    return SalaryAppraisalSettingModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: json['company_name'] as String? ?? '',
      policy: _asDouble(json['policy']),
      date: _asInt(json['date'], 1),
      month: _asInt(json['month'], 1),
      skipEmployeesCount: _asInt(json['skip_employees_count']),
    );
  }

  String get monthName => salaryAppraisalMonthName(month);
}

class SalaryAppraisalSettingsListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryAppraisalSettingModel> results;

  const SalaryAppraisalSettingsListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryAppraisalSettingsListResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return SalaryAppraisalSettingsListResponse(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: _maps(
        json['results'],
      ).map(SalaryAppraisalSettingModel.fromJson).toList(growable: false),
    );
  }
}

/// An exempted employee as the details response names them.
class SalaryAppraisalExemptedEmployee {
  final String employeeId;
  final String fullName;

  const SalaryAppraisalExemptedEmployee({
    required this.employeeId,
    required this.fullName,
  });

  factory SalaryAppraisalExemptedEmployee.fromJson(Map<String, dynamic> json) {
    return SalaryAppraisalExemptedEmployee(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name'] as String? ?? '',
    );
  }

  /// The name, or the code for an employee the backend could not name.
  String get displayName => fullName.trim().isEmpty ? employeeId : fullName;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return employeeId.toLowerCase().contains(q) ||
        fullName.toLowerCase().contains(q);
  }
}

/// `{pk}/details/`: the setting with the full list of exempted employees (it
/// is not paginated).
class SalaryAppraisalSettingDetailModel {
  final int id;
  final SalaryTypeCompanyModel? company;
  final double policy;
  final int date;
  final int month;
  final List<SalaryAppraisalExemptedEmployee> skipEmployees;

  const SalaryAppraisalSettingDetailModel({
    required this.id,
    required this.company,
    required this.policy,
    required this.date,
    required this.month,
    required this.skipEmployees,
  });

  factory SalaryAppraisalSettingDetailModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final company = json['company_details'];
    return SalaryAppraisalSettingDetailModel(
      id: _asInt(json['id']),
      company: company is Map<String, dynamic>
          ? SalaryTypeCompanyModel.fromJson(company)
          : null,
      policy: _asDouble(json['policy']),
      date: _asInt(json['date'], 1),
      month: _asInt(json['month'], 1),
      skipEmployees: _maps(
        json['skip_employees_details'],
      ).map(SalaryAppraisalExemptedEmployee.fromJson).toList(growable: false),
    );
  }

  String get monthName => salaryAppraisalMonthName(month);

  /// The codes the backend wants back when the list is rewritten.
  List<String> get skipEmployeeCodes => [
    for (final e in skipEmployees) e.employeeId,
  ];
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// `utils/?static=true` (the companies) and `utils/?employee=true&company_id=…`
/// (a company's active employees, paged and searchable).
class SalaryAppraisalSettingUtilsResponse {
  final List<SalaryTypeCompanyModel> companies;
  final UtilsPaginatedList<BonusEmployeeOption>? employees;

  const SalaryAppraisalSettingUtilsResponse({
    this.companies = const [],
    this.employees,
  });

  factory SalaryAppraisalSettingUtilsResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return SalaryAppraisalSettingUtilsResponse(
      companies: _maps(
        json['companies'],
      ).map(SalaryTypeCompanyModel.fromJson).toList(growable: false),
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList<BonusEmployeeOption>.fromJson(
              json['employees'],
              BonusEmployeeOption.fromJson,
            ),
    );
  }
}
