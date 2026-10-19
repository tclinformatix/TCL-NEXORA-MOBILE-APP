import '../utils_paginated_list_model.dart';
import 'salary_type_common_models.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Money arrives as a string (`"1500.00"`) from the serializer; `null` stays
/// `null` (a bonus raised without an amount, a type with no percentage).
double? _asNullableDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

/// The statuses, used until (and unless) the utils endpoint sends the real list.
const List<SalaryTypeChoice> defaultBonusStatuses = [
  SalaryTypeChoice('PENDING', 'Pending Approval'),
  SalaryTypeChoice('APPROVED', 'Approved'),
  SalaryTypeChoice('REJECTED', 'Rejected'),
  SalaryTypeChoice('PAID', 'Paid'),
];

/// Only a pending bonus can be edited, deleted, approved or rejected.
const String bonusStatusPending = 'PENDING';

// ── Lookup options (company-scoped utils lists) ─────────────────────────────

/// An employee as the bonus-records utils `employees` list sends it.
class BonusEmployeeOption {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String? departmentName;
  final String? designationName;

  const BonusEmployeeOption({
    required this.employeeId,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    this.departmentName,
    this.designationName,
  });

  factory BonusEmployeeOption.fromJson(Map<String, dynamic> json) {
    return BonusEmployeeOption(
      employeeId: json['employee_id']?.toString() ?? '',
      firstName: json['employee_first_name'] as String? ?? '',
      middleName: json['employee_middle_name'] as String? ?? '',
      lastName: json['employee_last_name'] as String? ?? '',
      departmentName: json['employee_department__name']?.toString(),
      designationName: json['employee_designation__title']?.toString(),
    );
  }

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((p) => p.trim().isNotEmpty).join(' ');

  /// `"EMP-001 - Jane Doe"`, the web's label.
  String get label => fullName.isEmpty ? employeeId : '$employeeId - $fullName';
}

/// An active bonus type as the bonus-records utils `bonus_type` list sends it.
class BonusTypeOption {
  final int id;
  final String bonusName;
  final String bonusCode;
  final String calculationType;
  final double? defaultAmount;
  final double? percentage;

  const BonusTypeOption({
    required this.id,
    required this.bonusName,
    required this.bonusCode,
    required this.calculationType,
    this.defaultAmount,
    this.percentage,
  });

  factory BonusTypeOption.fromJson(Map<String, dynamic> json) {
    return BonusTypeOption(
      id: _asInt(json['id']),
      bonusName: json['bonus_name'] as String? ?? '',
      bonusCode: json['bonus_code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      defaultAmount: _asNullableDouble(json['default_amount']),
      percentage: _asNullableDouble(json['percentage']),
    );
  }

  /// `"Eid Bonus (BONUS-EID)"`, the web's label.
  String get label => bonusCode.isEmpty ? bonusName : '$bonusName ($bonusCode)';
}

/// A pay period as the bonus-records utils `payperiods` list sends it.
class BonusPayPeriodOption {
  final int id;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;

  const BonusPayPeriodOption({
    required this.id,
    required this.periodName,
    this.startDate,
    this.endDate,
  });

  factory BonusPayPeriodOption.fromJson(Map<String, dynamic> json) {
    return BonusPayPeriodOption(
      id: _asInt(json['id']),
      periodName: json['period_name'] as String? ?? '',
      startDate: _asDate(json['start_date']),
      endDate: _asDate(json['end_date']),
    );
  }
}

/// Response of `GET …/utils/`. `?static=true` brings [companies] and
/// [statuses]; `?company_id=X&employee=true&bonus_type=true&pay_period=true`
/// brings the matching paged lists, each only when asked for.
class BonusRecordUtilsResponse {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> statuses;
  final UtilsPaginatedList<BonusEmployeeOption>? employees;
  final UtilsPaginatedList<BonusTypeOption>? bonusTypes;
  final UtilsPaginatedList<BonusPayPeriodOption>? payPeriods;

  const BonusRecordUtilsResponse({
    this.companies = const [],
    this.statuses = const [],
    this.employees,
    this.bonusTypes,
    this.payPeriods,
  });

  factory BonusRecordUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>? ?? const [];
    return BonusRecordUtilsResponse(
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryTypeCompanyModel.fromJson)
          .toList(growable: false),
      statuses: parseSalaryTypeChoices(json['status']),
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['employees'],
              BonusEmployeeOption.fromJson,
            ),
      bonusTypes: json['bonus_type'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['bonus_type'],
              BonusTypeOption.fromJson,
            ),
      payPeriods: json['payperiods'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['payperiods'],
              BonusPayPeriodOption.fromJson,
            ),
    );
  }
}

// ── Bonus record ────────────────────────────────────────────────────────────

/// A bonus record as `fetch-all/` sends it. The details page has its own,
/// richer [BonusRecordDetailModel].
class BonusRecordModel {
  final int id;

  /// The employee's code (`employee_id`), not a database id.
  final String employeeId;
  final String employeeFullName;
  final int bonusTypeId;
  final String bonusTypeName;
  final String bonusTypeCode;
  final String calculationType;
  final int? payPeriodId;
  final String? payPeriodName;

  /// What the user entered, which is what is paid.
  final double? bonusAmount;

  /// What the bonus type works out to, for reference; `null` when the employee
  /// has no salary to take a percentage of.
  final double? calculatedAmount;
  final DateTime? bonusDate;
  final String status;
  final String statusDisplay;
  final DateTime? createdAt;

  const BonusRecordModel({
    required this.id,
    required this.employeeId,
    required this.employeeFullName,
    required this.bonusTypeId,
    required this.bonusTypeName,
    required this.bonusTypeCode,
    required this.calculationType,
    this.payPeriodId,
    this.payPeriodName,
    this.bonusAmount,
    this.calculatedAmount,
    this.bonusDate,
    required this.status,
    required this.statusDisplay,
    this.createdAt,
  });

  factory BonusRecordModel.fromJson(Map<String, dynamic> json) {
    return BonusRecordModel(
      id: _asInt(json['id']),
      employeeId: json['employee']?.toString() ?? '',
      employeeFullName: json['employee_full_name'] as String? ?? '',
      bonusTypeId: _asInt(json['bonus_type']),
      bonusTypeName: json['bonus_type_name'] as String? ?? '',
      bonusTypeCode: json['bonus_type_code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      payPeriodId: json['pay_period'] == null
          ? null
          : _asInt(json['pay_period']),
      payPeriodName: json['pay_period_name']?.toString(),
      bonusAmount: _asNullableDouble(json['bonus_amount']),
      calculatedAmount: _asNullableDouble(json['calculated_amount']),
      bonusDate: _asDate(json['bonus_date']),
      status: json['status'] as String? ?? '',
      statusDisplay: json['status_display'] as String? ?? '',
      createdAt: _asDate(json['created_at']),
    );
  }

  bool get isPending => status == bonusStatusPending;
}

/// The employee card on a bonus record's details.
class BonusRecordEmployeeInfo {
  final String employeeId;
  final String fullName;
  final String? companyName;
  final String? designation;
  final String? department;

  const BonusRecordEmployeeInfo({
    required this.employeeId,
    required this.fullName,
    this.companyName,
    this.designation,
    this.department,
  });

  factory BonusRecordEmployeeInfo.fromJson(Map<String, dynamic> json) {
    return BonusRecordEmployeeInfo(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name'] as String? ?? '',
      companyName: json['company_name']?.toString(),
      // The employee card says `designation` / `department`; the approver
      // (`actor_info`) says `employee_designation` / `employee_department`.
      designation: (json['designation'] ?? json['employee_designation'])
          ?.toString(),
      department: (json['department'] ?? json['employee_department'])
          ?.toString(),
    );
  }
}

/// The bonus type on a bonus record's details.
class BonusRecordTypeInfo {
  final int id;
  final String bonusName;
  final String bonusCode;
  final String calculationType;
  final double? defaultAmount;
  final double? percentage;
  final bool isTaxable;

  const BonusRecordTypeInfo({
    required this.id,
    required this.bonusName,
    required this.bonusCode,
    required this.calculationType,
    this.defaultAmount,
    this.percentage,
    required this.isTaxable,
  });

  factory BonusRecordTypeInfo.fromJson(Map<String, dynamic> json) {
    return BonusRecordTypeInfo(
      id: _asInt(json['id']),
      bonusName: json['bonus_name'] as String? ?? '',
      bonusCode: json['bonus_code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      defaultAmount: _asNullableDouble(json['default_amount']),
      percentage: _asNullableDouble(json['percentage']),
      isTaxable: json['is_taxable'] as bool? ?? false,
    );
  }
}

/// The pay period on a bonus record's details.
class BonusRecordPeriodInfo {
  final int id;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;

  const BonusRecordPeriodInfo({
    required this.id,
    required this.periodName,
    this.startDate,
    this.endDate,
  });

  factory BonusRecordPeriodInfo.fromJson(Map<String, dynamic> json) {
    return BonusRecordPeriodInfo(
      id: _asInt(json['id']),
      periodName: json['period_name'] as String? ?? '',
      startDate: _asDate(json['start_date']),
      endDate: _asDate(json['end_date']),
    );
  }
}

/// A bonus record as `{pk}/details/` (and create / update / approve / reject /
/// mark-as-paid) sends it.
///
/// The `can_*` flags are the server's: each already folds in the record's status
/// and the caller's permission, so the details page shows an action only when
/// its flag is set.
class BonusRecordDetailModel {
  final int id;
  final BonusRecordEmployeeInfo? employee;
  final BonusRecordTypeInfo? bonusType;

  /// `null` when the bonus was raised before its pay period existed.
  final BonusRecordPeriodInfo? payPeriod;
  final double? bonusAmount;
  final double? calculatedAmount;
  final DateTime? bonusDate;
  final String status;
  final String statusDisplay;

  /// Who decided it, as `{employee_id, employee_full_name, …}`; `null` while
  /// pending.
  final BonusRecordEmployeeInfo? approvedBy;
  final DateTime? approvedAt;
  final String remarks;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool canEdit;
  final bool canDelete;
  final bool canApprove;
  final bool canReject;
  final bool canMarkAsPaid;

  const BonusRecordDetailModel({
    required this.id,
    this.employee,
    this.bonusType,
    this.payPeriod,
    this.bonusAmount,
    this.calculatedAmount,
    this.bonusDate,
    required this.status,
    required this.statusDisplay,
    this.approvedBy,
    this.approvedAt,
    required this.remarks,
    this.createdAt,
    this.updatedAt,
    required this.canEdit,
    required this.canDelete,
    required this.canApprove,
    required this.canReject,
    required this.canMarkAsPaid,
  });

  static Map<String, dynamic>? _map(dynamic raw) =>
      raw is Map<String, dynamic> && raw.isNotEmpty ? raw : null;

  factory BonusRecordDetailModel.fromJson(Map<String, dynamic> json) {
    final employee = _map(json['employee_details']);
    final bonusType = _map(json['bonus_type_details']);
    final payPeriod = _map(json['pay_period_details']);
    final approvedBy = _map(json['approved_by_details']);
    return BonusRecordDetailModel(
      id: _asInt(json['id']),
      employee: employee == null
          ? null
          : BonusRecordEmployeeInfo.fromJson(employee),
      bonusType: bonusType == null
          ? null
          : BonusRecordTypeInfo.fromJson(bonusType),
      payPeriod: payPeriod == null
          ? null
          : BonusRecordPeriodInfo.fromJson(payPeriod),
      bonusAmount: _asNullableDouble(json['bonus_amount']),
      calculatedAmount: _asNullableDouble(json['calculated_amount']),
      bonusDate: _asDate(json['bonus_date']),
      status: json['status'] as String? ?? '',
      statusDisplay: json['status_display'] as String? ?? '',
      approvedBy: approvedBy == null
          ? null
          : BonusRecordEmployeeInfo.fromJson(approvedBy),
      approvedAt: _asDate(json['approved_at']),
      remarks: json['remarks'] as String? ?? '',
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
      canEdit: json['can_edit'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
      canApprove: json['can_approve'] as bool? ?? false,
      canReject: json['can_reject'] as bool? ?? false,
      canMarkAsPaid: json['can_mark_as_paid'] as bool? ?? false,
    );
  }

  /// `"Jane Doe - Eid Bonus"`, the web's page title.
  String get title {
    final name = employee?.fullName ?? '';
    final bonus = bonusType?.bonusName ?? '';
    if (name.isEmpty) return bonus.isEmpty ? 'Bonus Record' : bonus;
    return bonus.isEmpty ? name : '$name - $bonus';
  }
}

class BonusRecordsListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<BonusRecordModel> results;

  const BonusRecordsListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory BonusRecordsListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return BonusRecordsListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(BonusRecordModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Amount preview (`calculate-amount/`) ────────────────────────────────────

/// The employee's active salary and where it comes from.
class BonusSalaryBreakdown {
  final String structureName;

  /// `BASE_SALARY` or `HOURLY_RATE`; `null` when the structure has neither.
  final String? salaryBasis;
  final double? rate;
  final bool isCustom;
  final double? workingHoursPerMonth;
  final double? monthlySalary;

  const BonusSalaryBreakdown({
    required this.structureName,
    this.salaryBasis,
    this.rate,
    required this.isCustom,
    this.workingHoursPerMonth,
    this.monthlySalary,
  });

  factory BonusSalaryBreakdown.fromJson(Map<String, dynamic> json) {
    return BonusSalaryBreakdown(
      structureName: json['salary_structure_name'] as String? ?? '',
      salaryBasis: json['salary_basis']?.toString(),
      rate: _asNullableDouble(json['rate']),
      isCustom: json['is_custom'] as bool? ?? false,
      workingHoursPerMonth: _asNullableDouble(json['working_hours_per_month']),
      monthlySalary: _asNullableDouble(json['monthly_salary']),
    );
  }

  bool get isHourly => salaryBasis == 'HOURLY_RATE';
}

/// The bonus type's rule as the preview restates it.
class BonusRuleBreakdown {
  final String bonusName;
  final String bonusCode;
  final String calculationType;
  final String calculationTypeDisplay;
  final double? percentage;
  final double? defaultAmount;
  final bool? isTaxable;

  const BonusRuleBreakdown({
    required this.bonusName,
    required this.bonusCode,
    required this.calculationType,
    required this.calculationTypeDisplay,
    this.percentage,
    this.defaultAmount,
    this.isTaxable,
  });

  factory BonusRuleBreakdown.fromJson(Map<String, dynamic> json) {
    return BonusRuleBreakdown(
      bonusName: json['bonus_name'] as String? ?? '',
      bonusCode: json['bonus_code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      calculationTypeDisplay: json['calculation_type_display'] as String? ?? '',
      percentage: _asNullableDouble(json['percentage']),
      defaultAmount: _asNullableDouble(json['default_amount']),
      isTaxable: json['is_taxable'] as bool?,
    );
  }
}

/// Response of `GET …/calculate-amount/`: what a bonus type works out to for an
/// employee, with the salary and rule it came from. A reference only: the user
/// always states the amount to pay.
class BonusAmountPreview {
  final String employeeId;
  final int bonusTypeId;
  final String bonusTypeName;
  final String calculationType;

  /// `null` when it can't be worked out (a percentage type and no salary);
  /// [message] says why.
  final double? calculatedAmount;
  final String message;
  final BonusSalaryBreakdown? salary;
  final BonusRuleBreakdown? rule;

  const BonusAmountPreview({
    required this.employeeId,
    required this.bonusTypeId,
    required this.bonusTypeName,
    required this.calculationType,
    this.calculatedAmount,
    required this.message,
    this.salary,
    this.rule,
  });

  factory BonusAmountPreview.fromJson(Map<String, dynamic> json) {
    final breakdown = json['breakdown'];
    final salary = breakdown is Map<String, dynamic>
        ? breakdown['salary']
        : null;
    final rule = breakdown is Map<String, dynamic>
        ? breakdown['bonus_type']
        : null;
    return BonusAmountPreview(
      employeeId: json['employee_id']?.toString() ?? '',
      bonusTypeId: _asInt(json['bonus_type_id']),
      bonusTypeName: json['bonus_type_name'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      calculatedAmount: _asNullableDouble(json['calculated_amount']),
      message: json['message'] as String? ?? '',
      salary: salary is Map<String, dynamic>
          ? BonusSalaryBreakdown.fromJson(salary)
          : null,
      rule: rule is Map<String, dynamic>
          ? BonusRuleBreakdown.fromJson(rule)
          : null,
    );
  }
}

// ── Bulk approve / reject (`bulk-action/`) ──────────────────────────────────

/// One record's outcome in a bulk decision.
class BonusBulkDecisionItem {
  final int bonusRecordId;
  final bool success;
  final String message;
  final String? employeeId;
  final String? employeeName;
  final String? status;

  const BonusBulkDecisionItem({
    required this.bonusRecordId,
    required this.success,
    required this.message,
    this.employeeId,
    this.employeeName,
    this.status,
  });

  factory BonusBulkDecisionItem.fromJson(Map<String, dynamic> json) {
    return BonusBulkDecisionItem(
      bonusRecordId: _asInt(json['bonus_record_id']),
      success: json['success'] as bool? ?? false,
      message: json['message'] as String? ?? '',
      employeeId: json['employee_id']?.toString(),
      employeeName: json['employee_name']?.toString(),
      status: json['status']?.toString(),
    );
  }
}

/// Response of `POST …/bulk-action/`. A record that is no longer pending, or is
/// out of the caller's scope, is reported in [results] and skipped; the rest are
/// still decided.
class BonusBulkDecisionResult {
  final String action;
  final int total;
  final int succeeded;
  final int failed;
  final List<BonusBulkDecisionItem> results;

  const BonusBulkDecisionResult({
    required this.action,
    required this.total,
    required this.succeeded,
    required this.failed,
    required this.results,
  });

  factory BonusBulkDecisionResult.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return BonusBulkDecisionResult(
      action: json['action'] as String? ?? '',
      total: _asInt(json['total']),
      succeeded: _asInt(json['succeeded']),
      failed: _asInt(json['failed']),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(BonusBulkDecisionItem.fromJson)
          .toList(growable: false),
    );
  }

  bool get hasFailures => failed > 0;
}
