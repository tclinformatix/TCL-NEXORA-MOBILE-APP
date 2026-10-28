import '../utils_paginated_list_model.dart';
import 'employee_common_models.dart';
import 'employee_salary_structure_models.dart'
    show
        EmployeeSalaryStructureEmployeeInfo,
        EmployeeSalaryStructureEmployeeOption;

/// Models of Employee Benefits (`employee-allowances`) and Employee Deductions
/// (`employee-deductions`, service_payroll): the allowances and deductions each
/// employee carries. The two features have the same routes and the same
/// records; they differ in the names of the keys that carry the type
/// (`allowance_type` / `deduction_type`…), which [EmployeePayItemKind] holds, and
/// in a few extra figures a deduction has (its category and its cap).
///
/// A "pay item" is one such record: one type assigned to one employee from a
/// date, optionally with its own amount in place of the type's default.

enum EmployeePayItemKind {
  benefit(
    typeKey: 'allowance_type',
    nameKey: 'allowance_name',
    codeKey: 'allowance_code',
    typeDetailsKey: 'allowance_type_details',
    bulkKey: 'allowances',
    typeFilterKey: 'allowance_type_id',
    typeSearchKey: 'allowance_type_search',
  ),
  deduction(
    typeKey: 'deduction_type',
    nameKey: 'deduction_name',
    codeKey: 'deduction_code',
    typeDetailsKey: 'deduction_type_details',
    bulkKey: 'deductions',
    typeFilterKey: 'deduction_type_id',
    typeSearchKey: 'deduction_type_search',
  );

  /// The record's type id, the utils flag and the utils list's key.
  final String typeKey;
  final String nameKey;
  final String codeKey;
  final String typeDetailsKey;

  /// The key `bulk-create/` takes its list under.
  final String bulkKey;

  /// The list's `…_type_id` filter and the utils search of the type list.
  final String typeFilterKey;
  final String typeSearchKey;

  const EmployeePayItemKind({
    required this.typeKey,
    required this.nameKey,
    required this.codeKey,
    required this.typeDetailsKey,
    required this.bulkKey,
    required this.typeFilterKey,
    required this.typeSearchKey,
  });

  bool get isDeduction => this == deduction;
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// An employee of the company's picker (the utils `employees` list). The same
/// shape Employee Salary Structures use.
typedef EmployeePayItemEmployeeOption = EmployeeSalaryStructureEmployeeOption;

/// An allowance / deduction type of the company's picker, as the utils list
/// sends it: `{id, <kind>_name, <kind>_code}`.
class EmployeePayItemTypeOption {
  final int id;
  final String name;
  final String code;

  const EmployeePayItemTypeOption({
    required this.id,
    required this.name,
    required this.code,
  });

  factory EmployeePayItemTypeOption.fromJson(
    Map<String, dynamic> json,
    EmployeePayItemKind kind,
  ) {
    return EmployeePayItemTypeOption(
      id: employeeInt(json['id']),
      name: employeeString(json[kind.nameKey]),
      code: employeeString(json[kind.codeKey]),
    );
  }

  /// `"House Rent (HR-01)"`, as the web's pickers show it.
  String get label => code.isEmpty ? name : '$name ($code)';
}

/// Response of `GET …/utils/`. `?static=true` brings [companies];
/// `?company_id=X&employee=true&<kind>_type=true` brings the matching paged
/// lists, each only when asked for.
class EmployeePayItemUtilsResponse {
  final List<EmployeeCompanyOption> companies;
  final UtilsPaginatedList<EmployeePayItemEmployeeOption>? employees;
  final UtilsPaginatedList<EmployeePayItemTypeOption>? types;

  const EmployeePayItemUtilsResponse({
    this.companies = const [],
    this.employees,
    this.types,
  });

  factory EmployeePayItemUtilsResponse.fromJson(
    Map<String, dynamic> json,
    EmployeePayItemKind kind,
  ) {
    return EmployeePayItemUtilsResponse(
      companies: employeeCompanies(json['companies']),
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['employees'],
              EmployeePayItemEmployeeOption.fromJson,
            ),
      types: json[kind.typeKey] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json[kind.typeKey],
              (item) => EmployeePayItemTypeOption.fromJson(item, kind),
            ),
    );
  }
}

// ── List ────────────────────────────────────────────────────────────────────

/// One record as `fetch-all/` sends it. [amount] is the effective figure (the
/// employee's own amount, else the type's default). A benefit also says whether
/// it is taxable; a deduction its category and the effective cap.
class EmployeePayItem {
  final int id;
  final String employeeId;
  final String employeeName;
  final int typeId;
  final String typeName;
  final String typeCode;
  final String calculationType;
  final double? amount;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isActive;

  /// Benefits only.
  final bool? isTaxable;

  /// Deductions only: `GENERAL` / `STATUTORY`…, and the effective maximum.
  final String? category;
  final double? maxAmount;

  const EmployeePayItem({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.typeId,
    required this.typeName,
    required this.typeCode,
    required this.calculationType,
    this.amount,
    this.effectiveFrom,
    this.effectiveTo,
    required this.isActive,
    this.isTaxable,
    this.category,
    this.maxAmount,
  });

  factory EmployeePayItem.fromJson(
    Map<String, dynamic> json,
    EmployeePayItemKind kind,
  ) {
    return EmployeePayItem(
      id: employeeInt(json['id']),
      employeeId: employeeString(json['employee_code'] ?? json['employee']),
      employeeName: employeeString(json['employee_full_name']),
      typeId: employeeInt(json[kind.typeKey]),
      typeName: employeeString(json[kind.nameKey]),
      typeCode: employeeString(json[kind.codeKey]),
      calculationType: employeeString(json['calculation_type']),
      amount: employeeNumber(json['amount']),
      effectiveFrom: employeeDate(json['effective_from']),
      effectiveTo: employeeDate(json['effective_to']),
      isActive: employeeBool(json['is_active']),
      isTaxable: json.containsKey('is_taxable')
          ? employeeBool(json['is_taxable'])
          : null,
      category: employeeNullableString(json['deduction_category']),
      maxAmount: employeeNumber(json['max_deduction_amount']),
    );
  }

  /// The name, or the code when the response has none.
  String get displayName => employeeName.isEmpty ? employeeId : employeeName;

  /// `"House Rent (HR-01)"`.
  String get typeLabel => typeCode.isEmpty ? typeName : '$typeName ($typeCode)';
}

typedef EmployeePayItemsPage = EmployeePage<EmployeePayItem>;

// ── Details ─────────────────────────────────────────────────────────────────

/// The type card of a details response (`allowance_type_details` /
/// `deduction_type_details`): the type's own figures, not the employee's
/// override of them.
class EmployeePayItemTypeInfo {
  final int id;
  final String name;
  final String code;
  final String calculationType;
  final double? defaultAmount;
  final bool isMandatory;

  /// Benefits only.
  final bool? isTaxable;

  /// Deductions only.
  final String? category;
  final double? maxAmount;

  const EmployeePayItemTypeInfo({
    required this.id,
    required this.name,
    required this.code,
    required this.calculationType,
    this.defaultAmount,
    required this.isMandatory,
    this.isTaxable,
    this.category,
    this.maxAmount,
  });

  factory EmployeePayItemTypeInfo.fromJson(
    Map<String, dynamic> json,
    EmployeePayItemKind kind,
  ) {
    return EmployeePayItemTypeInfo(
      id: employeeInt(json['id']),
      name: employeeString(json[kind.nameKey]),
      code: employeeString(json[kind.codeKey]),
      calculationType: employeeString(json['calculation_type']),
      defaultAmount: employeeNumber(json['default_amount']),
      isMandatory: employeeBool(json['is_mandatory']),
      isTaxable: json.containsKey('is_taxable')
          ? employeeBool(json['is_taxable'])
          : null,
      category: employeeNullableString(json['category']),
      maxAmount: employeeNumber(json['max_deduction_amount']),
    );
  }
}

/// One record as `{pk}/details/` sends it. [amount] / [maxAmount] are the
/// effective figures; [overrideAmount] / [overrideMaxAmount] what is stored on
/// the record itself (null or zero is "use the type's").
class EmployeePayItemDetail {
  final int id;
  final String employeeId;
  final EmployeeSalaryStructureEmployeeInfo? employee;
  final int typeId;
  final EmployeePayItemTypeInfo? type;
  final double? amount;
  final double? overrideAmount;
  final double? maxAmount;
  final double? overrideMaxAmount;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isActive;
  final String remarks;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const EmployeePayItemDetail({
    required this.id,
    required this.employeeId,
    this.employee,
    required this.typeId,
    this.type,
    this.amount,
    this.overrideAmount,
    this.maxAmount,
    this.overrideMaxAmount,
    this.effectiveFrom,
    this.effectiveTo,
    required this.isActive,
    this.remarks = '',
    this.createdAt,
    this.updatedAt,
  });

  factory EmployeePayItemDetail.fromJson(
    Map<String, dynamic> json,
    EmployeePayItemKind kind,
  ) {
    final employee = json['employee_details'];
    final type = json[kind.typeDetailsKey];
    return EmployeePayItemDetail(
      id: employeeInt(json['id']),
      employeeId: employeeString(json['employee']),
      employee: employee is Map<String, dynamic>
          ? EmployeeSalaryStructureEmployeeInfo.fromJson(employee)
          : null,
      typeId: employeeInt(json[kind.typeKey]),
      type: type is Map<String, dynamic>
          ? EmployeePayItemTypeInfo.fromJson(type, kind)
          : null,
      amount: employeeNumber(json['amount']),
      overrideAmount: employeeNumber(json['override_amount']),
      maxAmount: employeeNumber(json['max_deduction_amount']),
      overrideMaxAmount: employeeNumber(json['override_max_deduction_amount']),
      effectiveFrom: employeeDate(json['effective_from']),
      effectiveTo: employeeDate(json['effective_to']),
      isActive: employeeBool(json['is_active']),
      remarks: employeeString(json['remarks']),
      createdAt: employeeDate(json['created_at']),
      updatedAt: employeeDate(json['updated_at']),
    );
  }

  /// The employee's name, or their code when the response has none.
  String get employeeName {
    final name = employee?.fullName ?? '';
    return name.isEmpty ? employeeId : name;
  }

  String get typeName => type?.name ?? '';

  /// `"Jane Doe - House Rent"`: what the page and the history are headed with.
  String get title =>
      typeName.isEmpty ? employeeName : '$employeeName - $typeName';

  /// Whether the record carries its own amount rather than the type's.
  bool get hasOverrideAmount => (overrideAmount ?? 0) > 0;

  bool get hasOverrideMax => (overrideMaxAmount ?? 0) > 0;
}
