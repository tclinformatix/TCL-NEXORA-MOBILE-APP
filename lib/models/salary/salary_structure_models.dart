import '../utils_paginated_list_model.dart';
import 'bonus_record_models.dart' show BonusEmployeeOption;
import 'salary_allowance_type_models.dart';
import 'salary_deduction_type_models.dart';
import 'salary_type_common_models.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Money arrives as a string (`"40000.00"`) from the serializer; `null` stays
/// `null` (a base-salary structure has no hourly rate, and the reverse).
double? _asNullableDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

double _asDouble(dynamic v, [double fallback = 0]) =>
    _asNullableDouble(v) ?? fallback;

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

List<Map<String, dynamic>> _maps(dynamic raw) =>
    (raw as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);

// ── Salary type ─────────────────────────────────────────────────────────────

/// The structure pays a fixed monthly salary.
const String salaryStructureBaseSalary = 'BASE_SALARY';

/// The structure pays per hour; the month is the company's working hours times
/// the rate.
const String salaryStructureHourlyRate = 'HOURLY_RATE';

/// The salary types, used until (and unless) the utils endpoint sends the
/// real list.
const List<SalaryTypeChoice> defaultSalaryStructureTypes = [
  SalaryTypeChoice(salaryStructureBaseSalary, 'Base Salary'),
  SalaryTypeChoice(salaryStructureHourlyRate, 'Hourly Rate'),
];

/// Whether [salaryType] is the hourly one. The web compares against `HOURLY`,
/// the backend says `HOURLY_RATE`; either is read as hourly.
bool isHourlySalaryType(String salaryType) =>
    salaryType == salaryStructureHourlyRate || salaryType == 'HOURLY';

// ── Grade ───────────────────────────────────────────────────────────────────

/// The grade embedded in a structure's details.
class SalaryStructureGradeInfo {
  final int id;
  final String gradeName;
  final String gradeCode;
  final double minSalary;
  final double maxSalary;

  const SalaryStructureGradeInfo({
    required this.id,
    required this.gradeName,
    required this.gradeCode,
    required this.minSalary,
    required this.maxSalary,
  });

  factory SalaryStructureGradeInfo.fromJson(Map<String, dynamic> json) {
    return SalaryStructureGradeInfo(
      id: _asInt(json['id']),
      gradeName: json['grade_name'] as String? ?? '',
      gradeCode: json['grade_code'] as String? ?? '',
      minSalary: _asDouble(json['min_salary']),
      maxSalary: _asDouble(json['max_salary']),
    );
  }

  /// `"Senior (G-03)"`, or just the name without a code.
  String get label => gradeCode.isEmpty ? gradeName : '$gradeName ($gradeCode)';
}

/// An active grade as the utils `salary_grade` list sends it.
class SalaryStructureGradeOption {
  final int id;
  final String gradeName;
  final String gradeCode;
  final double minSalary;
  final double maxSalary;

  const SalaryStructureGradeOption({
    required this.id,
    required this.gradeName,
    required this.gradeCode,
    required this.minSalary,
    required this.maxSalary,
  });

  factory SalaryStructureGradeOption.fromJson(Map<String, dynamic> json) {
    return SalaryStructureGradeOption(
      id: _asInt(json['id']),
      gradeName: json['grade_name'] as String? ?? '',
      gradeCode: json['grade_code'] as String? ?? '',
      minSalary: _asDouble(json['min_salary']),
      maxSalary: _asDouble(json['max_salary']),
    );
  }

  factory SalaryStructureGradeOption.fromInfo(SalaryStructureGradeInfo info) {
    return SalaryStructureGradeOption(
      id: info.id,
      gradeName: info.gradeName,
      gradeCode: info.gradeCode,
      minSalary: info.minSalary,
      maxSalary: info.maxSalary,
    );
  }

  String get label => gradeCode.isEmpty ? gradeName : '$gradeName ($gradeCode)';
}

// ── Components (allowance / deduction types) ────────────────────────────────

/// An allowance or deduction type as the utils `allowance_type` /
/// `deduction_type` lists send it (id, name, code only — and every type of the
/// company, active or not).
class SalaryComponentOption {
  final int id;
  final String name;
  final String code;

  const SalaryComponentOption({
    required this.id,
    required this.name,
    required this.code,
  });

  factory SalaryComponentOption.allowance(Map<String, dynamic> json) {
    return SalaryComponentOption(
      id: _asInt(json['id']),
      name: json['allowance_name'] as String? ?? '',
      code: json['allowance_code'] as String? ?? '',
    );
  }

  factory SalaryComponentOption.deduction(Map<String, dynamic> json) {
    return SalaryComponentOption(
      id: _asInt(json['id']),
      name: json['deduction_name'] as String? ?? '',
      code: json['deduction_code'] as String? ?? '',
    );
  }

  factory SalaryComponentOption.fromAllowance(SalaryAllowanceTypeModel type) {
    return SalaryComponentOption(
      id: type.id,
      name: type.allowanceName,
      code: type.allowanceCode,
    );
  }

  factory SalaryComponentOption.fromDeduction(SalaryDeductionTypeModel type) {
    return SalaryComponentOption(
      id: type.id,
      name: type.deductionName,
      code: type.deductionCode,
    );
  }

  String get label => code.isEmpty ? name : '$name ($code)';
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// Response of `GET …/utils/`. `?static=true` brings [companies] and
/// [salaryTypes]; `?company_id=X&salary_grade=true&allowance_type=true&
/// deduction_type=true&employee=true` brings the matching paged lists, each
/// only when asked for.
class SalaryStructureUtilsResponse {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> salaryTypes;
  final UtilsPaginatedList<SalaryStructureGradeOption>? grades;
  final UtilsPaginatedList<SalaryComponentOption>? allowanceTypes;
  final UtilsPaginatedList<SalaryComponentOption>? deductionTypes;
  final UtilsPaginatedList<BonusEmployeeOption>? employees;

  const SalaryStructureUtilsResponse({
    this.companies = const [],
    this.salaryTypes = const [],
    this.grades,
    this.allowanceTypes,
    this.deductionTypes,
    this.employees,
  });

  factory SalaryStructureUtilsResponse.fromJson(Map<String, dynamic> json) {
    return SalaryStructureUtilsResponse(
      companies: _maps(
        json['companies'],
      ).map(SalaryTypeCompanyModel.fromJson).toList(growable: false),
      salaryTypes: parseSalaryTypeChoices(json['salary_type']),
      grades: json['salary_grade'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['salary_grade'],
              SalaryStructureGradeOption.fromJson,
            ),
      allowanceTypes: json['allowance_type'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['allowance_type'],
              SalaryComponentOption.allowance,
            ),
      deductionTypes: json['deduction_type'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['deduction_type'],
              SalaryComponentOption.deduction,
            ),
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['employees'],
              BonusEmployeeOption.fromJson,
            ),
    );
  }
}

// ── Structure ───────────────────────────────────────────────────────────────

/// A salary structure as `fetch-all/` sends it. The details page has its own,
/// richer [SalaryStructureDetailModel].
class SalaryStructureModel {
  final int id;
  final String structureName;
  final int? salaryGradeId;
  final String? salaryGradeName;

  /// `BASE_SALARY` or `HOURLY_RATE` (`NOT_SET` for a record with neither).
  final String salaryType;
  final double? baseSalary;
  final double? hourlyRate;
  final int allowancesCount;
  final int deductionsCount;
  final int employeesCount;
  final bool isActive;

  const SalaryStructureModel({
    required this.id,
    required this.structureName,
    this.salaryGradeId,
    this.salaryGradeName,
    required this.salaryType,
    this.baseSalary,
    this.hourlyRate,
    required this.allowancesCount,
    required this.deductionsCount,
    required this.employeesCount,
    required this.isActive,
  });

  factory SalaryStructureModel.fromJson(Map<String, dynamic> json) {
    return SalaryStructureModel(
      id: _asInt(json['id']),
      structureName: json['structure_name'] as String? ?? '',
      salaryGradeId: json['salary_grade'] == null
          ? null
          : _asInt(json['salary_grade']),
      salaryGradeName: json['salary_grade_name']?.toString(),
      salaryType: json['salary_type'] as String? ?? salaryStructureBaseSalary,
      baseSalary: _asNullableDouble(json['base_salary']),
      hourlyRate: _asNullableDouble(json['hourly_rate']),
      allowancesCount: _asInt(json['allowances_count']),
      deductionsCount: _asInt(json['deductions_count']),
      employeesCount: _asInt(json['employees_count']),
      isActive: json['is_active'] as bool? ?? false,
    );
  }

  bool get isHourly => isHourlySalaryType(salaryType);

  /// The structure's pay: the hourly rate for an hourly one, else the salary.
  double? get amount => isHourly ? hourlyRate : baseSalary;
}

/// A salary structure as `{pk}/details/` (and create / update / clone) sends
/// it, with its grade and the full allowance and deduction types.
class SalaryStructureDetailModel {
  final int id;
  final SalaryTypeCompanyModel? company;
  final String structureName;
  final SalaryStructureGradeInfo? salaryGrade;
  final String salaryType;
  final double? baseSalary;
  final double? hourlyRate;
  final List<SalaryAllowanceTypeModel> allowances;
  final List<SalaryDeductionTypeModel> deductions;
  final int employeesCount;
  final bool isActive;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SalaryStructureDetailModel({
    required this.id,
    this.company,
    required this.structureName,
    this.salaryGrade,
    required this.salaryType,
    this.baseSalary,
    this.hourlyRate,
    required this.allowances,
    required this.deductions,
    required this.employeesCount,
    required this.isActive,
    required this.description,
    this.createdAt,
    this.updatedAt,
  });

  factory SalaryStructureDetailModel.fromJson(Map<String, dynamic> json) {
    final companyRaw = json['company_details'];
    final gradeRaw = json['salary_grade_details'];
    return SalaryStructureDetailModel(
      id: _asInt(json['id']),
      company: companyRaw is Map<String, dynamic> && companyRaw.isNotEmpty
          ? SalaryTypeCompanyModel.fromJson(companyRaw)
          : null,
      structureName: json['structure_name'] as String? ?? '',
      salaryGrade: gradeRaw is Map<String, dynamic> && gradeRaw.isNotEmpty
          ? SalaryStructureGradeInfo.fromJson(gradeRaw)
          : null,
      salaryType: json['salary_type'] as String? ?? salaryStructureBaseSalary,
      baseSalary: _asNullableDouble(json['base_salary']),
      hourlyRate: _asNullableDouble(json['hourly_rate']),
      allowances: _maps(
        json['allowances'],
      ).map(SalaryAllowanceTypeModel.fromJson).toList(growable: false),
      deductions: _maps(
        json['deductions'],
      ).map(SalaryDeductionTypeModel.fromJson).toList(growable: false),
      employeesCount: _asInt(json['employees_count']),
      isActive: json['is_active'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }

  bool get isHourly => isHourlySalaryType(salaryType);
  double? get amount => isHourly ? hourlyRate : baseSalary;
}

class SalaryStructuresListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryStructureModel> results;

  const SalaryStructuresListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryStructuresListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return SalaryStructuresListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: _maps(
        json['results'],
      ).map(SalaryStructureModel.fromJson).toList(growable: false),
    );
  }
}

// ── Assigned employees ──────────────────────────────────────────────────────

/// One employee assignment as `{pk}/employees/` sends it. [baseSalary] /
/// [hourlyRate] are what the employee is actually paid: a custom override when
/// the assignment has one, else the structure's own.
class SalaryStructureEmployeeModel {
  /// The assignment's id (not the employee's).
  final int id;
  final String employeeCode;
  final String employeeFullName;
  final String salaryType;
  final double? baseSalary;
  final double? hourlyRate;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isActive;

  const SalaryStructureEmployeeModel({
    required this.id,
    required this.employeeCode,
    required this.employeeFullName,
    required this.salaryType,
    this.baseSalary,
    this.hourlyRate,
    this.effectiveFrom,
    this.effectiveTo,
    required this.isActive,
  });

  factory SalaryStructureEmployeeModel.fromJson(Map<String, dynamic> json) {
    return SalaryStructureEmployeeModel(
      id: _asInt(json['id']),
      employeeCode:
          (json['employee_code'] ?? json['employee'])?.toString() ?? '',
      employeeFullName: json['employee_full_name'] as String? ?? '',
      salaryType: json['salary_type'] as String? ?? salaryStructureBaseSalary,
      baseSalary: _asNullableDouble(json['base_salary']),
      hourlyRate: _asNullableDouble(json['hourly_rate']),
      effectiveFrom: _asDate(json['effective_from']),
      effectiveTo: _asDate(json['effective_to']),
      isActive: json['is_active'] as bool? ?? false,
    );
  }

  bool get isHourly => isHourlySalaryType(salaryType);
  double? get amount => isHourly ? hourlyRate : baseSalary;

  /// The name, or the code when the response has none.
  String get displayName =>
      employeeFullName.isEmpty ? employeeCode : employeeFullName;
}

class SalaryStructureEmployeesResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryStructureEmployeeModel> results;

  const SalaryStructureEmployeesResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryStructureEmployeesResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return SalaryStructureEmployeesResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: _maps(
        json['results'],
      ).map(SalaryStructureEmployeeModel.fromJson).toList(growable: false),
    );
  }
}

/// What `assign-employees/` answers. An employee holds one assignment, so one
/// who already had one is *moved* here ([updatedCount]) instead of created.
class SalaryStructureAssignResult {
  final String? message;
  final int createdCount;
  final int updatedCount;

  const SalaryStructureAssignResult({
    this.message,
    required this.createdCount,
    required this.updatedCount,
  });

  factory SalaryStructureAssignResult.fromJson(Map<String, dynamic> json) {
    return SalaryStructureAssignResult(
      message: json['message']?.toString(),
      createdCount: _asInt(json['created_count']),
      updatedCount: _asInt(json['updated_count']),
    );
  }

  int get total => createdCount + updatedCount;
}

/// What `remove-employees/` answers: each removed employee with `deleted` or
/// `deactivated` (an end date keeps the assignment as inactive history).
class SalaryStructureRemoveResult {
  final String? message;
  final int removedCount;

  const SalaryStructureRemoveResult({this.message, required this.removedCount});

  factory SalaryStructureRemoveResult.fromJson(Map<String, dynamic> json) {
    return SalaryStructureRemoveResult(
      message: json['message']?.toString(),
      removedCount: (json['removed'] as List<dynamic>? ?? const []).length,
    );
  }
}

// ── Breakdown ───────────────────────────────────────────────────────────────

/// One priced allowance or deduction of a breakdown. [rate] is the type's
/// default (a percentage for a `PERCENTAGE` line), [amount] what it comes to.
class SalaryBreakdownLine {
  final int typeId;
  final String name;
  final String code;
  final String calculationType;
  final double rate;
  final double amount;

  /// Deductions only (`TAX`, `LOAN`, …).
  final String? category;

  const SalaryBreakdownLine({
    required this.typeId,
    required this.name,
    required this.code,
    required this.calculationType,
    required this.rate,
    required this.amount,
    this.category,
  });

  factory SalaryBreakdownLine.fromJson(Map<String, dynamic> json) {
    return SalaryBreakdownLine(
      typeId: _asInt(json['type_id']),
      name: json['name'] as String? ?? '',
      code: json['code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      rate: _asDouble(json['rate']),
      amount: _asDouble(json['amount']),
      category: json['category']?.toString(),
    );
  }

  bool get isPercentage => calculationType == 'PERCENTAGE';

  /// The key a compare matrix lines the same type up by across structures.
  String get matchKey => code.isEmpty ? name : code;
}

class SalaryBreakdownTotals {
  final double totalAllowances;
  final double totalDeductions;
  final double grossSalary;
  final double netSalary;

  const SalaryBreakdownTotals({
    required this.totalAllowances,
    required this.totalDeductions,
    required this.grossSalary,
    required this.netSalary,
  });

  factory SalaryBreakdownTotals.fromJson(Map<String, dynamic> json) {
    return SalaryBreakdownTotals(
      totalAllowances: _asDouble(json['total_allowances']),
      totalDeductions: _asDouble(json['total_deductions']),
      grossSalary: _asDouble(json['gross_salary']),
      netSalary: _asDouble(json['net_salary']),
    );
  }
}

/// The monthly salary of a structure with its active allowances and
/// deductions priced the way payroll prices them.
class SalaryBreakdown {
  final String salaryType;
  final double? baseSalary;
  final double? hourlyRate;
  final double monthlySalary;
  final List<SalaryBreakdownLine> allowances;
  final List<SalaryBreakdownLine> deductions;
  final SalaryBreakdownTotals totals;

  const SalaryBreakdown({
    required this.salaryType,
    this.baseSalary,
    this.hourlyRate,
    required this.monthlySalary,
    required this.allowances,
    required this.deductions,
    required this.totals,
  });

  factory SalaryBreakdown.fromJson(Map<String, dynamic> json) {
    final totalsRaw = json['totals'];
    return SalaryBreakdown(
      salaryType: json['salary_type'] as String? ?? salaryStructureBaseSalary,
      baseSalary: _asNullableDouble(json['base_salary']),
      hourlyRate: _asNullableDouble(json['hourly_rate']),
      monthlySalary: _asDouble(json['monthly_salary']),
      allowances: _maps(
        json['allowances'],
      ).map(SalaryBreakdownLine.fromJson).toList(growable: false),
      deductions: _maps(
        json['deductions'],
      ).map(SalaryBreakdownLine.fromJson).toList(growable: false),
      totals: SalaryBreakdownTotals.fromJson(
        totalsRaw is Map<String, dynamic> ? totalsRaw : const {},
      ),
    );
  }

  bool get isHourly => isHourlySalaryType(salaryType);
}

/// Response of `{pk}/breakdown/`.
class SalaryStructureBreakdownResponse {
  final int structureId;
  final String structureName;
  final String companyName;

  /// `structure` (its own pay) or `custom` (a simulated salary).
  final String calculationBase;
  final SalaryBreakdown breakdown;

  const SalaryStructureBreakdownResponse({
    required this.structureId,
    required this.structureName,
    required this.companyName,
    required this.calculationBase,
    required this.breakdown,
  });

  factory SalaryStructureBreakdownResponse.fromJson(Map<String, dynamic> json) {
    final breakdownRaw = json['breakdown'];
    return SalaryStructureBreakdownResponse(
      structureId: _asInt(json['structure_id']),
      structureName: json['structure_name'] as String? ?? '',
      companyName: json['company_name'] as String? ?? '',
      calculationBase: json['calculation_base'] as String? ?? 'structure',
      breakdown: SalaryBreakdown.fromJson(
        breakdownRaw is Map<String, dynamic> ? breakdownRaw : const {},
      ),
    );
  }

  bool get isCustom => calculationBase == 'custom';
}

// ── Validation ──────────────────────────────────────────────────────────────

/// Response of `{pk}/validate/`: errors block using the structure, warnings
/// are worth a look.
class SalaryStructureValidation {
  final int structureId;
  final String structureName;
  final bool isValid;
  final List<String> errors;
  final List<String> warnings;

  const SalaryStructureValidation({
    required this.structureId,
    required this.structureName,
    required this.isValid,
    required this.errors,
    required this.warnings,
  });

  factory SalaryStructureValidation.fromJson(Map<String, dynamic> json) {
    List<String> strings(dynamic raw) => (raw as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(growable: false);

    return SalaryStructureValidation(
      structureId: _asInt(json['structure_id']),
      structureName: json['structure_name'] as String? ?? '',
      isValid: json['is_valid'] as bool? ?? false,
      errors: strings(json['errors']),
      warnings: strings(json['warnings']),
    );
  }
}

// ── Compare ─────────────────────────────────────────────────────────────────

/// One structure of a comparison, priced on the comparison's base salary.
class ComparedSalaryStructure {
  final int structureId;
  final String structureName;
  final String companyName;
  final bool isActive;
  final SalaryBreakdown breakdown;

  const ComparedSalaryStructure({
    required this.structureId,
    required this.structureName,
    required this.companyName,
    required this.isActive,
    required this.breakdown,
  });

  factory ComparedSalaryStructure.fromJson(Map<String, dynamic> json) {
    final breakdownRaw = json['breakdown'];
    return ComparedSalaryStructure(
      structureId: _asInt(json['structure_id']),
      structureName: json['structure_name'] as String? ?? '',
      companyName: json['company_name'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? false,
      breakdown: SalaryBreakdown.fromJson(
        breakdownRaw is Map<String, dynamic> ? breakdownRaw : const {},
      ),
    );
  }
}

/// Response of `compare/`.
class SalaryStructureComparison {
  /// A money string when one salary priced them all, or `structure` for each
  /// structure's own pay.
  final String baseSalaryUsed;
  final List<ComparedSalaryStructure> structures;
  final int? highestStructureId;
  final double highestNetSalary;
  final int? lowestStructureId;
  final double lowestNetSalary;
  final double averageNetSalary;
  final double difference;

  const SalaryStructureComparison({
    required this.baseSalaryUsed,
    required this.structures,
    this.highestStructureId,
    required this.highestNetSalary,
    this.lowestStructureId,
    required this.lowestNetSalary,
    required this.averageNetSalary,
    required this.difference,
  });

  factory SalaryStructureComparison.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] as Map<String, dynamic>? ?? const {};
    final highest = summary['highest_net_salary'] as Map<String, dynamic>?;
    final lowest = summary['lowest_net_salary'] as Map<String, dynamic>?;
    return SalaryStructureComparison(
      baseSalaryUsed: json['base_salary_used']?.toString() ?? 'structure',
      structures: _maps(
        json['comparison'],
      ).map(ComparedSalaryStructure.fromJson).toList(growable: false),
      highestStructureId: highest == null
          ? null
          : _asInt(highest['structure_id']),
      highestNetSalary: _asDouble(highest?['net_salary']),
      lowestStructureId: lowest == null ? null : _asInt(lowest['structure_id']),
      lowestNetSalary: _asDouble(lowest?['net_salary']),
      averageNetSalary: _asDouble(summary['average_net_salary']),
      difference: _asDouble(summary['difference_highest_lowest']),
    );
  }

  bool get usesStructureSalary => baseSalaryUsed == 'structure';

  /// Every allowance across the compared structures, one entry per type.
  List<SalaryBreakdownLine> get allowanceRows =>
      _union([for (final s in structures) ...s.breakdown.allowances]);

  List<SalaryBreakdownLine> get deductionRows =>
      _union([for (final s in structures) ...s.breakdown.deductions]);

  static List<SalaryBreakdownLine> _union(List<SalaryBreakdownLine> lines) {
    final seen = <String>{};
    return [
      for (final line in lines)
        if (seen.add(line.matchKey)) line,
    ];
  }
}

// ── Summary ─────────────────────────────────────────────────────────────────

/// One structure of the company summary, priced.
class SalaryStructureSummaryRow {
  final int id;
  final String structureName;
  final String? salaryGradeName;
  final String salaryType;
  final double monthlySalary;
  final double grossSalary;
  final double netSalary;
  final int allowancesCount;
  final int deductionsCount;
  final int employeesCount;
  final bool isActive;

  const SalaryStructureSummaryRow({
    required this.id,
    required this.structureName,
    this.salaryGradeName,
    required this.salaryType,
    required this.monthlySalary,
    required this.grossSalary,
    required this.netSalary,
    required this.allowancesCount,
    required this.deductionsCount,
    required this.employeesCount,
    required this.isActive,
  });

  factory SalaryStructureSummaryRow.fromJson(Map<String, dynamic> json) {
    return SalaryStructureSummaryRow(
      id: _asInt(json['id']),
      structureName: json['structure_name'] as String? ?? '',
      salaryGradeName: json['salary_grade_name']?.toString(),
      salaryType: json['salary_type'] as String? ?? salaryStructureBaseSalary,
      monthlySalary: _asDouble(json['monthly_salary']),
      grossSalary: _asDouble(json['gross_salary']),
      netSalary: _asDouble(json['net_salary']),
      allowancesCount: _asInt(json['allowances_count']),
      deductionsCount: _asInt(json['deductions_count']),
      employeesCount: _asInt(json['employees_count']),
      isActive: json['is_active'] as bool? ?? false,
    );
  }

  bool get isHourly => isHourlySalaryType(salaryType);
}

/// Response of `summary/`: every structure of a company with its gross and net
/// pay, and company-wide averages over the active ones.
class SalaryStructureSummary {
  final int companyId;
  final List<SalaryStructureSummaryRow> structures;
  final int totalStructures;
  final int activeStructures;
  final int inactiveStructures;
  final double averageGrossSalary;
  final double averageNetSalary;

  const SalaryStructureSummary({
    required this.companyId,
    required this.structures,
    required this.totalStructures,
    required this.activeStructures,
    required this.inactiveStructures,
    required this.averageGrossSalary,
    required this.averageNetSalary,
  });

  factory SalaryStructureSummary.fromJson(Map<String, dynamic> json) {
    final stats = json['statistics'] as Map<String, dynamic>? ?? const {};
    final rows = _maps(
      json['structures'],
    ).map(SalaryStructureSummaryRow.fromJson).toList(growable: false);
    return SalaryStructureSummary(
      companyId: _asInt(json['company_id']),
      structures: rows,
      totalStructures: _asInt(stats['total_structures'], rows.length),
      activeStructures: _asInt(stats['active_structures']),
      inactiveStructures: _asInt(stats['inactive_structures']),
      averageGrossSalary: _asDouble(stats['average_gross_salary']),
      averageNetSalary: _asDouble(stats['average_net_salary']),
    );
  }

  /// Employees on any structure of the company.
  int get totalEmployees =>
      structures.fold(0, (sum, row) => sum + row.employeesCount);
}
