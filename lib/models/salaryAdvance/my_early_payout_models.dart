import '../payroll_breakdown_models.dart';
import '../signatory_details_model.dart';
import '../utils_paginated_list_model.dart';

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

int? _asNullableInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : const {};

String? _nullableString(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

/// The status labels the backend lists in `utils/?static=true`, used when a
/// screen has no utils response of its own (the details page) or the response
/// lacks a status.
const _statusLabels = {
  'DRAFT': 'Draft',
  'PENDING': 'Pending Approval',
  'APPROVED': 'Approved',
  'REJECTED': 'Rejected',
  'PAID': 'Paid',
  'CANCELLED': 'Cancelled',
};

/// Human label for an early-payout [status] key; [labels] (the utils map)
/// wins when it has the key.
String earlyPayoutStatusLabel(String status, [Map<String, String>? labels]) {
  final fromUtils = labels?[status];
  if (fromUtils != null && fromUtils.isNotEmpty) return fromUtils;
  final known = _statusLabels[status];
  if (known != null) return known;
  if (status.isEmpty) return '—';
  final lower = status.replaceAll('_', ' ').toLowerCase();
  return lower[0].toUpperCase() + lower.substring(1);
}

class MyEarlyPayoutCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const MyEarlyPayoutCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory MyEarlyPayoutCompanyModel.fromJson(Map<String, dynamic> json) {
    return MyEarlyPayoutCompanyModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      shortName: _nullableString(json['short_name']),
    );
  }
}

/// A payroll run the employee can request an early payout against
/// (`utils/?company_id=…&payroll_run=true`).
class MyEarlyPayoutRunOptionModel {
  final int id;
  final String runName;
  final String periodName;

  const MyEarlyPayoutRunOptionModel({
    required this.id,
    required this.runName,
    required this.periodName,
  });

  factory MyEarlyPayoutRunOptionModel.fromJson(Map<String, dynamic> json) {
    return MyEarlyPayoutRunOptionModel(
      id: _asInt(json['id']),
      runName: json['run_name']?.toString() ?? '',
      periodName: json['pay_period__period_name']?.toString() ?? '',
    );
  }

  /// "November 2026 — payout test 4"
  String get displayName {
    if (periodName.isEmpty) return runName.isEmpty ? 'Run #$id' : runName;
    if (runName.isEmpty) return periodName;
    return '$periodName — $runName';
  }
}

/// Response of `utils/`. `static=true` fills [companies] and [statuses];
/// `company_id` + `payroll_run=true` fills [payrollRuns].
class MyEarlyPayoutUtilsResponse {
  final List<MyEarlyPayoutCompanyModel> companies;
  final Map<String, String> statuses;
  final UtilsPaginatedList<MyEarlyPayoutRunOptionModel>? payrollRuns;

  const MyEarlyPayoutUtilsResponse({
    required this.companies,
    required this.statuses,
    this.payrollRuns,
  });

  factory MyEarlyPayoutUtilsResponse.fromJson(Map<String, dynamic> json) {
    final rawCompanies = json['companies'];
    final rawStatuses = json['status'];
    return MyEarlyPayoutUtilsResponse(
      companies: rawCompanies is List
          ? rawCompanies
                .whereType<Map<String, dynamic>>()
                .map(MyEarlyPayoutCompanyModel.fromJson)
                .toList(growable: false)
          : const [],
      statuses: rawStatuses is Map
          ? rawStatuses.map(
              (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
            )
          : const {},
      payrollRuns: json['payroll_run'] is Map<String, dynamic>
          ? UtilsPaginatedList.fromJson(
              json['payroll_run'],
              MyEarlyPayoutRunOptionModel.fromJson,
            )
          : null,
    );
  }
}

/// One row of `fetch-all/`.
class MyEarlyPayoutListItemModel {
  final int id;
  final String employeeId;
  final String employeeName;
  final int payrollRunId;
  final String payrollRunName;
  final String payPeriodName;
  final double amount;
  final String status;

  /// The status the request had when payroll paid the salary elsewhere and
  /// closed it (approved -> paid, draft / pending -> cancelled). Null for a
  /// request that was not closed that way, and cleared if payroll reverses.
  final String? autoClosedFrom;
  final DateTime? autoClosedAt;

  /// The emergency record whose payment closed it, when the salary was paid
  /// from one (the same salary and the one voucher). Cleared with
  /// [autoClosedFrom] when the payment is reversed.
  final int? closedByEmergencyRecord;
  final String reason;
  final bool canEdit;
  final bool canDelete;
  final bool canSubmit;
  final bool canExport;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const MyEarlyPayoutListItemModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.payrollRunId,
    required this.payrollRunName,
    required this.payPeriodName,
    required this.amount,
    required this.status,
    this.autoClosedFrom,
    this.autoClosedAt,
    this.closedByEmergencyRecord,
    required this.reason,
    required this.canEdit,
    required this.canDelete,
    required this.canSubmit,
    required this.canExport,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MyEarlyPayoutListItemModel.fromJson(Map<String, dynamic> json) {
    return MyEarlyPayoutListItemModel(
      id: _asInt(json['id']),
      employeeId: json['employee_id']?.toString() ?? '',
      employeeName: json['employee_name']?.toString() ?? '',
      payrollRunId: _asInt(json['payroll_run']),
      payrollRunName: json['payroll_run_name']?.toString() ?? '',
      payPeriodName: json['pay_period_name']?.toString() ?? '',
      amount: _asDouble(json['amount']),
      status: json['status']?.toString() ?? '',
      autoClosedFrom: _nullableString(json['auto_closed_from']),
      autoClosedAt: DateTime.tryParse(json['auto_closed_at']?.toString() ?? ''),
      closedByEmergencyRecord: _asNullableInt(
        json['closed_by_emergency_record'],
      ),
      reason: json['reason']?.toString() ?? '',
      canEdit: json['can_edit'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? false,
      canExport: json['can_export'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

class MyEarlyPayoutListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final String? next;
  final String? previous;
  final List<MyEarlyPayoutListItemModel> results;

  const MyEarlyPayoutListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory MyEarlyPayoutListResponse.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    return MyEarlyPayoutListResponse(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 10),
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: rawResults is List
          ? rawResults
                .whereType<Map<String, dynamic>>()
                .map(MyEarlyPayoutListItemModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

/// `employee_details` of the details response.
class MyEarlyPayoutEmployeeModel {
  final String employeeId;
  final String fullName;
  final String companyName;
  final String designation;
  final String department;

  const MyEarlyPayoutEmployeeModel({
    required this.employeeId,
    required this.fullName,
    required this.companyName,
    required this.designation,
    required this.department,
  });

  factory MyEarlyPayoutEmployeeModel.fromJson(Map<String, dynamic> json) {
    return MyEarlyPayoutEmployeeModel(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      companyName: json['company_name']?.toString() ?? '',
      designation: json['designation']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
    );
  }
}

/// `created_by_info` / `updated_by_info` of the details response.
class MyEarlyPayoutActorModel {
  final String employeeId;
  final String fullName;
  final String designation;
  final String department;

  const MyEarlyPayoutActorModel({
    required this.employeeId,
    required this.fullName,
    required this.designation,
    required this.department,
  });

  static MyEarlyPayoutActorModel? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return MyEarlyPayoutActorModel(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      designation: json['employee_designation']?.toString() ?? '',
      department: json['employee_department']?.toString() ?? '',
    );
  }
}

/// `fetch/` response; create, update and submit return the same shape.
class MyEarlyPayoutDetailModel {
  final int id;
  final MyEarlyPayoutEmployeeModel employee;
  final int payrollRunId;
  final String payrollRunName;
  final String payPeriodName;
  final String payrollRunStatus;
  final double amount;
  final String reason;
  final String? remarks;
  final String status;

  /// See [MyEarlyPayoutListItemModel.autoClosedFrom].
  final String? autoClosedFrom;
  final DateTime? autoClosedAt;

  /// See [MyEarlyPayoutListItemModel.closedByEmergencyRecord].
  final int? closedByEmergencyRecord;
  final PayrollBreakdownModel? breakdown;
  final DateTime? approvedAt;
  final String? approvedByName;
  final bool canEdit;
  final bool canDelete;
  final bool canSubmit;
  final bool canExport;

  /// Only the employee-facing (HR) feature acts on this one.
  final bool canMarkAsPaid;
  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;
  final MyEarlyPayoutActorModel? createdBy;
  final MyEarlyPayoutActorModel? updatedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const MyEarlyPayoutDetailModel({
    required this.id,
    required this.employee,
    required this.payrollRunId,
    required this.payrollRunName,
    required this.payPeriodName,
    required this.payrollRunStatus,
    required this.amount,
    required this.reason,
    required this.remarks,
    required this.status,
    this.autoClosedFrom,
    this.autoClosedAt,
    this.closedByEmergencyRecord,
    required this.breakdown,
    required this.approvedAt,
    required this.approvedByName,
    required this.canEdit,
    required this.canDelete,
    required this.canSubmit,
    required this.canExport,
    required this.canMarkAsPaid,
    required this.signatoryDetails,
    this.signatoryHistory,
    required this.createdBy,
    required this.updatedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MyEarlyPayoutDetailModel.fromJson(Map<String, dynamic> json) {
    final employeeDetails = _asMap(json['employee_details']);
    final signatories = json['signatory_details'];
    return MyEarlyPayoutDetailModel(
      id: _asInt(json['id']),
      employee: MyEarlyPayoutEmployeeModel.fromJson({
        // The flat fields back-fill an employee_details that is missing.
        'employee_id': json['employee_id'],
        'employee_full_name': json['employee_name'],
        ...employeeDetails,
      }),
      payrollRunId: _asInt(json['payroll_run']),
      payrollRunName: json['payroll_run_name']?.toString() ?? '',
      payPeriodName: json['pay_period_name']?.toString() ?? '',
      payrollRunStatus: json['payroll_run_status']?.toString() ?? '',
      amount: _asDouble(json['amount']),
      reason: json['reason']?.toString() ?? '',
      remarks: _nullableString(json['remarks']),
      status: json['status']?.toString() ?? '',
      autoClosedFrom: _nullableString(json['auto_closed_from']),
      autoClosedAt: DateTime.tryParse(json['auto_closed_at']?.toString() ?? ''),
      closedByEmergencyRecord: _asNullableInt(
        json['closed_by_emergency_record'],
      ),
      breakdown: PayrollBreakdownModel.tryParse(json['payroll_breakdown']),
      approvedAt: DateTime.tryParse(json['approved_at']?.toString() ?? ''),
      approvedByName: _nullableString(json['approved_by_name']),
      canEdit: json['can_edit'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? false,
      canExport: json['can_export'] as bool? ?? false,
      canMarkAsPaid: json['can_mark_as_paid'] as bool? ?? false,
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      signatoryDetails: signatories is Map<String, dynamic>
          ? HrmSignatoryDetails.fromJson(signatories)
          : null,
      createdBy: MyEarlyPayoutActorModel.tryParse(json['created_by_info']),
      updatedBy: MyEarlyPayoutActorModel.tryParse(json['updated_by_info']),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}
