import '../salary/salary_structure_models.dart' show isHourlySalaryType;
import '../utils_paginated_list_model.dart';
import 'add_employee_models.dart' show EmployeeSalaryStructureOption;
import 'employee_common_models.dart';

/// Models of Employee Salary Structures (`employee-salary-structures`,
/// service_payroll): which salary structure each employee is paid on, from when
/// to when, with an optional override of the structure's own pay.

// ── Utils ───────────────────────────────────────────────────────────────────

/// An active employee of the company, as the utils `employees` list sends it.
class EmployeeSalaryStructureEmployeeOption {
  /// The employee's code (`EMP-001`), which every employee endpoint keys on.
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String? departmentName;
  final String? designationName;

  const EmployeeSalaryStructureEmployeeOption({
    required this.employeeId,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    this.departmentName,
    this.designationName,
  });

  factory EmployeeSalaryStructureEmployeeOption.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeSalaryStructureEmployeeOption(
      employeeId: employeeString(json['employee_id']),
      firstName: employeeString(json['employee_first_name']),
      middleName: employeeString(json['employee_middle_name']),
      lastName: employeeString(json['employee_last_name']),
      departmentName: employeeNullableString(json['employee_department__name']),
      designationName: employeeNullableString(
        json['employee_designation__title'],
      ),
    );
  }

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.isNotEmpty).join(' ');

  /// `"EMP-001 - Jane Doe"`, the label every employee picker in the app uses.
  String get label => fullName.isEmpty ? employeeId : '$employeeId - $fullName';
}

/// Response of `GET …/utils/`. `?static=true` brings [companies];
/// `?company_id=X&employee=true&salary_structure=true` brings the matching paged
/// lists, each only when asked for.
class EmployeeSalaryStructureUtilsResponse {
  final List<EmployeeCompanyOption> companies;
  final UtilsPaginatedList<EmployeeSalaryStructureEmployeeOption>? employees;
  final UtilsPaginatedList<EmployeeSalaryStructureOption>? structures;

  const EmployeeSalaryStructureUtilsResponse({
    this.companies = const [],
    this.employees,
    this.structures,
  });

  factory EmployeeSalaryStructureUtilsResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeSalaryStructureUtilsResponse(
      companies: employeeCompanies(json['companies']),
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['employees'],
              EmployeeSalaryStructureEmployeeOption.fromJson,
            ),
      structures: json['salary_structure'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['salary_structure'],
              EmployeeSalaryStructureOption.fromJson,
            ),
    );
  }
}

// ── List ────────────────────────────────────────────────────────────────────

/// One assignment as `fetch-all/` sends it. [salaryType], [baseSalary] and
/// [hourlyRate] are what the employee is actually paid: a custom override when
/// the assignment has one, otherwise the structure's own.
class EmployeeSalaryStructureModel {
  final int id;
  final String employeeId;
  final String employeeFullName;
  final int structureId;
  final String structureName;
  final String? companyName;
  final String salaryType;
  final double? baseSalary;
  final double? hourlyRate;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isActive;

  const EmployeeSalaryStructureModel({
    required this.id,
    required this.employeeId,
    required this.employeeFullName,
    required this.structureId,
    required this.structureName,
    this.companyName,
    required this.salaryType,
    this.baseSalary,
    this.hourlyRate,
    this.effectiveFrom,
    this.effectiveTo,
    required this.isActive,
  });

  factory EmployeeSalaryStructureModel.fromJson(Map<String, dynamic> json) {
    return EmployeeSalaryStructureModel(
      id: employeeInt(json['id']),
      employeeId: employeeString(json['employee_code'] ?? json['employee']),
      employeeFullName: employeeString(json['employee_full_name']),
      structureId: employeeInt(json['salary_structure']),
      structureName: employeeString(json['structure_name']),
      companyName: employeeNullableString(json['company_name']),
      salaryType: employeeString(json['salary_type']),
      baseSalary: employeeNumber(json['base_salary']),
      hourlyRate: employeeNumber(json['hourly_rate']),
      effectiveFrom: employeeDate(json['effective_from']),
      effectiveTo: employeeDate(json['effective_to']),
      isActive: employeeBool(json['is_active']),
    );
  }

  bool get isHourly => isHourlySalaryType(salaryType);

  /// The pay: the hourly rate for an hourly assignment, else the base salary.
  double? get amount => isHourly ? hourlyRate : baseSalary;

  /// The name, or the code when the response has none.
  String get displayName =>
      employeeFullName.isEmpty ? employeeId : employeeFullName;
}

typedef EmployeeSalaryStructuresPage =
    EmployeePage<EmployeeSalaryStructureModel>;

// ── Details ─────────────────────────────────────────────────────────────────

/// The employee card of a details response (`employee_details`).
class EmployeeSalaryStructureEmployeeInfo {
  final String employeeId;
  final String fullName;
  final String? companyName;
  final String? designation;
  final String? department;

  const EmployeeSalaryStructureEmployeeInfo({
    required this.employeeId,
    required this.fullName,
    this.companyName,
    this.designation,
    this.department,
  });

  factory EmployeeSalaryStructureEmployeeInfo.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeSalaryStructureEmployeeInfo(
      employeeId: employeeString(json['employee_id']),
      fullName: employeeString(json['employee_full_name']),
      companyName: employeeNullableString(json['company_name']),
      designation: employeeNullableString(json['designation']),
      department: employeeNullableString(json['department']),
    );
  }
}

/// The structure card of a details response (`salary_structure_details`): the
/// structure's own figures, not the assignment's override of them.
class EmployeeSalaryStructureInfo {
  final int id;
  final String structureName;
  final String? companyName;
  final String? salaryGradeName;
  final String salaryType;
  final double? baseSalary;
  final double? hourlyRate;
  final bool isActive;

  const EmployeeSalaryStructureInfo({
    required this.id,
    required this.structureName,
    this.companyName,
    this.salaryGradeName,
    required this.salaryType,
    this.baseSalary,
    this.hourlyRate,
    required this.isActive,
  });

  factory EmployeeSalaryStructureInfo.fromJson(Map<String, dynamic> json) {
    return EmployeeSalaryStructureInfo(
      id: employeeInt(json['id']),
      structureName: employeeString(json['structure_name']),
      companyName: employeeNullableString(json['company_name']),
      salaryGradeName: employeeNullableString(json['salary_grade_name']),
      salaryType: employeeString(json['salary_type']),
      baseSalary: employeeNumber(json['base_salary']),
      hourlyRate: employeeNumber(json['hourly_rate']),
      isActive: employeeBool(json['is_active']),
    );
  }

  bool get isHourly => isHourlySalaryType(salaryType);
  double? get amount => isHourly ? hourlyRate : baseSalary;
}

/// One priced allowance or deduction of the breakdown. [isEmployeeSpecific] is
/// a line the employee carries themselves (it replaces the structure's line of
/// the same type); [isOverridden] says that line has its own amount rather than
/// the type's default.
class EmployeeSalaryBreakdownLine {
  final String source;
  final String name;
  final String code;
  final String calculationType;
  final double rate;
  final bool isOverridden;
  final double amount;

  const EmployeeSalaryBreakdownLine({
    required this.source,
    required this.name,
    required this.code,
    required this.calculationType,
    required this.rate,
    required this.isOverridden,
    required this.amount,
  });

  factory EmployeeSalaryBreakdownLine.fromJson(Map<String, dynamic> json) {
    return EmployeeSalaryBreakdownLine(
      source: employeeString(json['source']),
      name: employeeString(json['name']),
      code: employeeString(json['code']),
      calculationType: employeeString(json['calculation_type']),
      rate: employeeNumber(json['rate']) ?? 0,
      isOverridden: employeeBool(json['is_overridden']),
      amount: employeeNumber(json['amount']) ?? 0,
    );
  }

  bool get isEmployeeSpecific => source == 'EMPLOYEE';
  bool get isPercentage => calculationType == 'PERCENTAGE';

  /// `"House Rent (HR)"`, or just the name without a code.
  String get label => code.isEmpty ? name : '$name ($code)';
}

class EmployeeSalaryBreakdownTotals {
  final double totalAllowances;
  final double totalDeductions;
  final double grossSalary;
  final double netSalary;

  const EmployeeSalaryBreakdownTotals({
    required this.totalAllowances,
    required this.totalDeductions,
    required this.grossSalary,
    required this.netSalary,
  });

  factory EmployeeSalaryBreakdownTotals.fromJson(Map<String, dynamic> json) {
    return EmployeeSalaryBreakdownTotals(
      totalAllowances: employeeNumber(json['total_allowances']) ?? 0,
      totalDeductions: employeeNumber(json['total_deductions']) ?? 0,
      grossSalary: employeeNumber(json['gross_salary']) ?? 0,
      netSalary: employeeNumber(json['net_salary']) ?? 0,
    );
  }
}

/// The monthly salary of the assignment on [calculationDate] with the allowances
/// and deductions in effect that day, priced the way a payroll run prices them.
class EmployeeSalaryBreakdown {
  final DateTime? calculationDate;
  final double monthlySalary;
  final List<EmployeeSalaryBreakdownLine> allowances;
  final List<EmployeeSalaryBreakdownLine> deductions;
  final EmployeeSalaryBreakdownTotals totals;

  const EmployeeSalaryBreakdown({
    this.calculationDate,
    required this.monthlySalary,
    required this.allowances,
    required this.deductions,
    required this.totals,
  });

  factory EmployeeSalaryBreakdown.fromJson(Map<String, dynamic> json) {
    List<EmployeeSalaryBreakdownLine> lines(dynamic raw) => raw is List
        ? raw
              .whereType<Map<String, dynamic>>()
              .map(EmployeeSalaryBreakdownLine.fromJson)
              .toList(growable: false)
        : const [];

    return EmployeeSalaryBreakdown(
      calculationDate: employeeDate(json['calculation_date']),
      monthlySalary: employeeNumber(json['monthly_salary']) ?? 0,
      allowances: lines(json['allowances']),
      deductions: lines(json['deductions']),
      totals: EmployeeSalaryBreakdownTotals.fromJson(
        employeeMap(json['totals']),
      ),
    );
  }

  bool get isEmpty => allowances.isEmpty && deductions.isEmpty;
}

/// One assignment as `{pk}/details/` (and create / update) sends it.
class EmployeeSalaryStructureDetailModel {
  final int id;
  final String employeeId;
  final EmployeeSalaryStructureEmployeeInfo? employee;
  final int structureId;
  final EmployeeSalaryStructureInfo? structure;

  /// What the employee is actually paid: the override when there is one, else
  /// the structure's own.
  final String salaryType;
  final double? baseSalary;
  final double? hourlyRate;

  final double? customBaseSalary;
  final double? customHourlyRate;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isActive;
  final String remarks;
  final EmployeeSalaryBreakdown? breakdown;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const EmployeeSalaryStructureDetailModel({
    required this.id,
    required this.employeeId,
    this.employee,
    required this.structureId,
    this.structure,
    required this.salaryType,
    this.baseSalary,
    this.hourlyRate,
    this.customBaseSalary,
    this.customHourlyRate,
    this.effectiveFrom,
    this.effectiveTo,
    required this.isActive,
    required this.remarks,
    this.breakdown,
    this.createdAt,
    this.updatedAt,
  });

  factory EmployeeSalaryStructureDetailModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final employeeRaw = json['employee_details'];
    final structureRaw = json['salary_structure_details'];
    final breakdownRaw = json['salary_breakdown'];
    return EmployeeSalaryStructureDetailModel(
      id: employeeInt(json['id']),
      employeeId: employeeString(json['employee']),
      employee: employeeRaw is Map<String, dynamic> && employeeRaw.isNotEmpty
          ? EmployeeSalaryStructureEmployeeInfo.fromJson(employeeRaw)
          : null,
      structureId: employeeInt(json['salary_structure']),
      structure: structureRaw is Map<String, dynamic> && structureRaw.isNotEmpty
          ? EmployeeSalaryStructureInfo.fromJson(structureRaw)
          : null,
      salaryType: employeeString(json['salary_type']),
      baseSalary: employeeNumber(json['base_salary']),
      hourlyRate: employeeNumber(json['hourly_rate']),
      customBaseSalary: employeeNumber(json['custom_base_salary']),
      customHourlyRate: employeeNumber(json['custom_hourly_rate']),
      effectiveFrom: employeeDate(json['effective_from']),
      effectiveTo: employeeDate(json['effective_to']),
      isActive: employeeBool(json['is_active']),
      remarks: employeeString(json['remarks']),
      breakdown: breakdownRaw is Map<String, dynamic>
          ? EmployeeSalaryBreakdown.fromJson(breakdownRaw)
          : null,
      createdAt: employeeDate(json['created_at']),
      updatedAt: employeeDate(json['updated_at']),
    );
  }

  bool get isHourly => isHourlySalaryType(salaryType);
  double? get amount => isHourly ? hourlyRate : baseSalary;

  /// A custom base salary or hourly rate is only in force when above zero (the
  /// backend ignores a zero), and a custom base salary wins over a custom rate.
  bool get hasCustomBaseSalary => (customBaseSalary ?? 0) > 0;
  bool get hasCustomHourlyRate => (customHourlyRate ?? 0) > 0;
  bool get hasCustomPay => hasCustomBaseSalary || hasCustomHourlyRate;

  String get employeeName {
    final name = employee?.fullName ?? '';
    return name.isEmpty ? employeeId : name;
  }

  String get structureName {
    final name = structure?.structureName ?? '';
    return name.isEmpty ? 'Structure #$structureId' : name;
  }

  /// `"Jane Doe - Standard Staff"`.
  String get title => '$employeeName - $structureName';
}
