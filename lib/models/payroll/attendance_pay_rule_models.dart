import '../utils_paginated_list_model.dart';
import 'payroll_settings_models.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

int? _asIntOrNull(dynamic v) {
  if (v == null || v.toString().isEmpty) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

DateTime? _asDate(dynamic v) {
  if (v == null || v.toString().isEmpty) return null;
  return DateTime.tryParse(v.toString());
}

Map<String, String> _choiceMap(dynamic raw) => raw is Map
    ? raw.map((k, v) => MapEntry(k.toString(), v.toString()))
    : const {};

/// "Keep `pay_percentage` of the daily wage for each such day."
const String attendancePayRuleModePerOccurrence = 'PER_OCCURRENCE';

/// "Penalise once per `occurrence_threshold` days."
const String attendancePayRuleModeThreshold = 'THRESHOLD';

/// The status the company-wide rule of which the backend mirrors onto
/// `PayrollSettings.late_*`.
const String attendancePayRuleStatusLate = 'late';

/// A working day with no attendance record of any kind, which is not the same
/// as a day somebody was recorded absent.
const String attendancePayRuleStatusUnrecorded = 'unrecorded';

// ── Utils ───────────────────────────────────────────────────────────────────

/// Response of `attendance-rules/utils/?static=true`.
class AttendancePayRuleUtils {
  final List<PayrollSettingsCompanyModel> companies;
  final Map<String, String> statusChoices;
  final Map<String, String> modeChoices;

  const AttendancePayRuleUtils({
    this.companies = const [],
    this.statusChoices = const {},
    this.modeChoices = const {},
  });

  factory AttendancePayRuleUtils.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>? ?? const [];
    return AttendancePayRuleUtils(
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(PayrollSettingsCompanyModel.fromJson)
          .toList(growable: false),
      statusChoices: _choiceMap(json['status_choices']),
      modeChoices: _choiceMap(json['mode_choices']),
    );
  }
}

/// A location or department the user can scope a rule to (or filter by).
///
/// A department's name is not an identifier — departments are per location, so
/// a company can carry the same name many times — hence the label carries the
/// location, as the web does.
class AttendancePayRuleScopeOption {
  final int id;
  final String label;

  const AttendancePayRuleScopeOption({required this.id, required this.label});

  factory AttendancePayRuleScopeOption.location(Map<String, dynamic> json) {
    return AttendancePayRuleScopeOption(
      id: _asInt(json['id']),
      label: json['name'] as String? ?? '',
    );
  }

  factory AttendancePayRuleScopeOption.department(Map<String, dynamic> json) {
    final name = json['name'] as String? ?? '';
    final location = json['location__name']?.toString() ?? '';
    return AttendancePayRuleScopeOption(
      id: _asInt(json['id']),
      label: location.isEmpty ? name : '$name — $location',
    );
  }
}

/// The scope pickers share one utils endpoint; this is one flagged response.
class AttendancePayRuleScopeUtils {
  final UtilsPaginatedList<AttendancePayRuleScopeOption>? locations;
  final UtilsPaginatedList<AttendancePayRuleScopeOption>? departments;

  const AttendancePayRuleScopeUtils({this.locations, this.departments});

  factory AttendancePayRuleScopeUtils.fromJson(Map<String, dynamic> json) {
    return AttendancePayRuleScopeUtils(
      locations: json['locations'] == null
          ? null
          : UtilsPaginatedList<AttendancePayRuleScopeOption>.fromJson(
              json['locations'],
              AttendancePayRuleScopeOption.location,
            ),
      departments: json['departments'] == null
          ? null
          : UtilsPaginatedList<AttendancePayRuleScopeOption>.fromJson(
              json['departments'],
              AttendancePayRuleScopeOption.department,
            ),
    );
  }
}

// ── Rule ────────────────────────────────────────────────────────────────────

/// One rule: what a day of [status] is worth, optionally narrowed to a
/// location and/or department, from [effectiveFrom].
class AttendancePayRuleModel {
  final int id;
  final int company;
  final String companyName;
  final int? location;
  final String? locationName;
  final int? department;
  final String? departmentName;

  /// How narrowly the rule is scoped, in the words the web shows
  /// ("Company-wide", "Ashulia Plant (all departments)", …).
  final String scopeLabel;
  final String status;
  final String statusDisplay;
  final String mode;
  final String modeDisplay;
  final double payPercentage;
  final int occurrenceThreshold;
  final double penaltyDays;
  final double penaltyPercentage;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isActive;

  /// The plain-English reading of the numbers, rendered by the API.
  final String summary;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AttendancePayRuleModel({
    required this.id,
    required this.company,
    this.companyName = '',
    this.location,
    this.locationName,
    this.department,
    this.departmentName,
    this.scopeLabel = 'Company-wide',
    required this.status,
    this.statusDisplay = '',
    this.mode = attendancePayRuleModePerOccurrence,
    this.modeDisplay = '',
    this.payPercentage = 100,
    this.occurrenceThreshold = 1,
    this.penaltyDays = 1,
    this.penaltyPercentage = 100,
    this.effectiveFrom,
    this.effectiveTo,
    this.isActive = true,
    this.summary = '',
    this.createdAt,
    this.updatedAt,
  });

  factory AttendancePayRuleModel.fromJson(Map<String, dynamic> json) {
    return AttendancePayRuleModel(
      id: _asInt(json['id']),
      company: _asInt(json['company']),
      companyName: json['company_name'] as String? ?? '',
      location: _asIntOrNull(json['location']),
      locationName: json['location_name']?.toString(),
      department: _asIntOrNull(json['department']),
      departmentName: json['department_name']?.toString(),
      scopeLabel: json['scope_label'] as String? ?? 'Company-wide',
      status: json['status'] as String? ?? '',
      statusDisplay: json['status_display'] as String? ?? '',
      mode: json['mode'] as String? ?? attendancePayRuleModePerOccurrence,
      modeDisplay: json['mode_display'] as String? ?? '',
      payPercentage: _asDouble(json['pay_percentage'], 100),
      occurrenceThreshold: _asInt(json['occurrence_threshold'], 1),
      penaltyDays: _asDouble(json['penalty_days'], 1),
      penaltyPercentage: _asDouble(json['penalty_percentage'], 100),
      effectiveFrom: _asDate(json['effective_from']),
      effectiveTo: _asDate(json['effective_to']),
      isActive: json['is_active'] as bool? ?? true,
      summary: json['summary'] as String? ?? '',
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }

  bool get isThreshold => mode == attendancePayRuleModeThreshold;

  bool get isCompanyWide => location == null && department == null;

  /// The company-wide late rule is kept in step with the General settings'
  /// late penalty by the backend, in both directions.
  bool get mirrorsPayrollSettings =>
      status == attendancePayRuleStatusLate && isCompanyWide;

  /// The status as the API labels it, or the raw key when it sent none.
  String get statusLabel => statusDisplay.isEmpty ? status : statusDisplay;
}

/// Module data of `attendance-rules/{id}/history/`.
class AttendancePayRuleHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const AttendancePayRuleHistoryByIdData({this.modelName, this.recordId});

  factory AttendancePayRuleHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return AttendancePayRuleHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}

// ── Filters ─────────────────────────────────────────────────────────────────

/// One entry of the Status (active / inactive) filter.
class AttendancePayRuleActiveOption {
  final bool value;
  final String label;

  const AttendancePayRuleActiveOption(this.value, this.label);
}

// ── Preview (dry run) ───────────────────────────────────────────────────────

/// An employee for the preview picker (`utils?employee=true`).
class AttendancePayPreviewEmployeeOption {
  final String employeeId;
  final String label;

  const AttendancePayPreviewEmployeeOption({
    required this.employeeId,
    required this.label,
  });

  factory AttendancePayPreviewEmployeeOption.fromJson(
    Map<String, dynamic> json,
  ) {
    final id = json['employee_id']?.toString() ?? '';
    final name = [
      json['employee_first_name'],
      json['employee_middle_name'],
      json['employee_last_name'],
    ].where((p) => p != null && p.toString().isNotEmpty).join(' ');
    return AttendancePayPreviewEmployeeOption(
      employeeId: id,
      label: name.isEmpty ? id : '$name ($id)',
    );
  }
}

/// A pay period for the preview picker (`utils?pay_period=true` → `payperiods`).
class AttendancePayPreviewPeriodOption {
  final int id;
  final String name;

  const AttendancePayPreviewPeriodOption({
    required this.id,
    required this.name,
  });

  factory AttendancePayPreviewPeriodOption.fromJson(Map<String, dynamic> json) {
    return AttendancePayPreviewPeriodOption(
      id: _asInt(json['id']),
      name: json['period_name'] as String? ?? '',
    );
  }
}

/// The two preview pickers' pages, from one flagged utils call.
class AttendancePayPreviewUtils {
  final UtilsPaginatedList<AttendancePayPreviewEmployeeOption>? employees;
  final UtilsPaginatedList<AttendancePayPreviewPeriodOption>? payPeriods;

  const AttendancePayPreviewUtils({this.employees, this.payPeriods});

  factory AttendancePayPreviewUtils.fromJson(Map<String, dynamic> json) {
    return AttendancePayPreviewUtils(
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList<AttendancePayPreviewEmployeeOption>.fromJson(
              json['employees'],
              AttendancePayPreviewEmployeeOption.fromJson,
            ),
      payPeriods: json['payperiods'] == null
          ? null
          : UtilsPaginatedList<AttendancePayPreviewPeriodOption>.fromJson(
              json['payperiods'],
              AttendancePayPreviewPeriodOption.fromJson,
            ),
    );
  }
}

/// One deduction the rules would produce.
class AttendancePayPreviewLine {
  final String description;
  final double amount;
  final String explanation;
  final String formula;

  const AttendancePayPreviewLine({
    required this.description,
    required this.amount,
    this.explanation = '',
    this.formula = '',
  });

  factory AttendancePayPreviewLine.fromJson(Map<String, dynamic> json) {
    return AttendancePayPreviewLine(
      description: json['description'] as String? ?? '',
      amount: _asDouble(json['amount']),
      explanation: json['explanation']?.toString() ?? '',
      formula: json['formula']?.toString() ?? '',
    );
  }
}

/// Response of `attendance-rules/preview/`: nothing is written.
class AttendancePayPreviewResult {
  final String employeeId;
  final String payPeriod;
  final double dailyWage;
  final String? scopeLocation;
  final String? scopeDepartment;

  /// The attendance counts the rules were priced against, by status key.
  final Map<String, int> dayCounts;
  final List<AttendancePayPreviewLine> lineItems;
  final double total;

  const AttendancePayPreviewResult({
    required this.employeeId,
    required this.payPeriod,
    required this.dailyWage,
    this.scopeLocation,
    this.scopeDepartment,
    this.dayCounts = const {},
    this.lineItems = const [],
    required this.total,
  });

  factory AttendancePayPreviewResult.fromJson(Map<String, dynamic> json) {
    final scope = json['scope'];
    final counts = json['day_counts'];
    final items = json['line_items'] as List<dynamic>? ?? const [];
    return AttendancePayPreviewResult(
      employeeId: json['employee_id']?.toString() ?? '',
      payPeriod: json['pay_period']?.toString() ?? '',
      dailyWage: _asDouble(json['daily_wage']),
      scopeLocation: scope is Map ? scope['location']?.toString() : null,
      scopeDepartment: scope is Map ? scope['department']?.toString() : null,
      dayCounts: counts is Map
          ? counts.map((k, v) => MapEntry(k.toString(), _asInt(v)))
          : const {},
      lineItems: items
          .whereType<Map<String, dynamic>>()
          .map(AttendancePayPreviewLine.fromJson)
          .toList(growable: false),
      total: _asDouble(json['total']),
    );
  }
}
