import '../signatory_details_model.dart';
import '../utils_paginated_list_model.dart';
import 'payroll_disbursement_models.dart';

// Payroll Run (`payroll-runs/`, service_payroll): the run list and its pipeline
// strip, one run's page, the create-time employee verification, the calculate
// dialog's recovery preview, and what the page warns about (skipped employees,
// inputs changed since the calculation, emergency requests, cost centres).
//
// Money arrives as decimal strings and is held as a double: the device only
// displays and adds for display, the server owns every figure it stores.

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

int? _asIntOrNull(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

double _asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0;
}

String _asString(dynamic v) => v?.toString() ?? '';

bool _asBool(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v == null) return fallback;
  final text = v.toString().toLowerCase();
  if (text == 'true' || text == '1') return true;
  if (text == 'false' || text == '0') return false;
  return fallback;
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  final text = v.toString();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text);
}

List<Map<String, dynamic>> _maps(dynamic v) {
  if (v is! List) return const [];
  return [
    for (final e in v)
      if (e is Map) e.cast<String, dynamic>(),
  ];
}

List<String> _strings(dynamic v) {
  if (v is! List) return const [];
  return [for (final e in v) e.toString()];
}

List<Map<String, dynamic>> _resultsOf(dynamic v) {
  if (v is Map) return _maps(v['results']);
  return _maps(v);
}

// ── Status ──────────────────────────────────────────────────────────────────

/// The run's life: Draft → (Processing) → Calculated → Finalized → Approved →
/// Paid, or Cancelled.
class PayrollRunStatus {
  static const draft = 'DRAFT';
  static const processing = 'PROCESSING';
  static const calculated = 'CALCULATED';
  static const finalized = 'FINALIZED';
  static const approved = 'APPROVED';
  static const paid = 'PAID';
  static const cancelled = 'CANCELLED';

  static String labelOf(String status) => switch (status.toUpperCase()) {
    draft => 'Draft',
    processing => 'Processing',
    calculated => 'Calculated',
    finalized => 'Finalized',
    approved => 'Approved',
    paid => 'Paid',
    cancelled => 'Cancelled',
    '' => 'Unknown',
    _ => status,
  };
}

class PayrollRunStatusOption {
  final String value;
  final String label;

  const PayrollRunStatusOption(this.value, this.label);

  static const List<PayrollRunStatusOption> defaults = [
    PayrollRunStatusOption(PayrollRunStatus.draft, 'Draft'),
    PayrollRunStatusOption(PayrollRunStatus.processing, 'Processing'),
    PayrollRunStatusOption(PayrollRunStatus.calculated, 'Calculated'),
    PayrollRunStatusOption(PayrollRunStatus.finalized, 'Finalized'),
    PayrollRunStatusOption(PayrollRunStatus.approved, 'Approved'),
    PayrollRunStatusOption(PayrollRunStatus.paid, 'Paid'),
    PayrollRunStatusOption(PayrollRunStatus.cancelled, 'Cancelled'),
  ];

  /// The utils `status` choices: a `{value: label}` map, or a list of
  /// `{id, name}` rows / `[value, label]` pairs depending on the builder.
  static List<PayrollRunStatusOption> parse(dynamic raw) {
    final options = <PayrollRunStatusOption>[];
    if (raw is Map) {
      raw.forEach((key, value) {
        options.add(PayrollRunStatusOption(key.toString(), value.toString()));
      });
    } else if (raw is List) {
      for (final entry in raw) {
        if (entry is Map) {
          final value = _asString(entry['id'] ?? entry['value']);
          if (value.isEmpty) continue;
          options.add(
            PayrollRunStatusOption(
              value,
              _asString(entry['name'] ?? entry['label'] ?? value),
            ),
          );
        } else if (entry is List && entry.length >= 2) {
          options.add(
            PayrollRunStatusOption(entry[0].toString(), entry[1].toString()),
          );
        }
      }
    }
    return options;
  }
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// `utils/?static=true`.
class PayrollRunUtils {
  final List<PayrollDisbursementCompany> companies;
  final List<PayrollRunStatusOption> statuses;

  const PayrollRunUtils({required this.companies, required this.statuses});

  factory PayrollRunUtils.fromJson(Map<String, dynamic> json) {
    final statuses = PayrollRunStatusOption.parse(json['status']);
    return PayrollRunUtils(
      companies: _resultsOf(
        json['companies'],
      ).map(PayrollDisbursementCompany.fromJson).toList(growable: false),
      statuses: statuses.isEmpty ? PayrollRunStatusOption.defaults : statuses,
    );
  }
}

/// A run as the compare-export picker lists it (`utils/?payroll_run=true`).
class PayrollRunOption {
  final int id;
  final String runName;
  final String payPeriodName;

  const PayrollRunOption({
    required this.id,
    required this.runName,
    this.payPeriodName = '',
  });

  factory PayrollRunOption.fromJson(Map<String, dynamic> json) {
    return PayrollRunOption(
      id: _asInt(json['id']),
      runName: _asString(json['run_name']),
      payPeriodName: _asString(
        json['pay_period__period_name'] ?? json['pay_period_name'],
      ),
    );
  }
}

/// The company-scoped lists. A list the request did not ask for is `null`.
class PayrollRunScopedUtils {
  final UtilsPaginatedList<PayrollDisbursementLocation>? locations;
  final UtilsPaginatedList<PayrollDisbursementPayPeriod>? payPeriods;
  final UtilsPaginatedList<PayrollRunOption>? runs;

  const PayrollRunScopedUtils({this.locations, this.payPeriods, this.runs});

  factory PayrollRunScopedUtils.fromJson(Map<String, dynamic> json) {
    return PayrollRunScopedUtils(
      locations: json['locations'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['locations'],
              PayrollDisbursementLocation.fromJson,
            ),
      payPeriods: json['payperiods'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['payperiods'],
              PayrollDisbursementPayPeriod.fromJson,
            ),
      runs: json['payroll_run'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['payroll_run'],
              PayrollRunOption.fromJson,
            ),
    );
  }
}

// ── List ────────────────────────────────────────────────────────────────────

/// How far an approved or paid run's money has gone out.
class PayrollRunProgress {
  final double netTotal;
  final double paidTotal;
  final double heldAmount;
  final int partialCount;
  final int heldCount;

  const PayrollRunProgress({
    this.netTotal = 0,
    this.paidTotal = 0,
    this.heldAmount = 0,
    this.partialCount = 0,
    this.heldCount = 0,
  });

  factory PayrollRunProgress.fromJson(Map<String, dynamic> json) {
    return PayrollRunProgress(
      netTotal: _asDouble(json['net_total']),
      paidTotal: _asDouble(json['paid_total']),
      heldAmount: _asDouble(json['held_amount']),
      partialCount: _asInt(json['partial_count']),
      heldCount: _asInt(json['held_count']),
    );
  }
}

class PayrollRunListItem {
  final int id;
  final String runName;
  final String companyName;
  final String payPeriodName;

  /// Already shortened by the server ("Head Office +3 more").
  final String locationNames;
  final int locationCount;
  final String status;
  final String statusDisplay;
  final int totalEmployees;
  final double totalNetPay;
  final bool canDelete;
  final DateTime? createdAt;

  /// `null` until the run is approved.
  final PayrollRunProgress? disbursement;

  const PayrollRunListItem({
    required this.id,
    required this.runName,
    this.companyName = '',
    this.payPeriodName = '',
    this.locationNames = '',
    this.locationCount = 0,
    this.status = PayrollRunStatus.draft,
    this.statusDisplay = '',
    this.totalEmployees = 0,
    this.totalNetPay = 0,
    this.canDelete = false,
    this.createdAt,
    this.disbursement,
  });

  factory PayrollRunListItem.fromJson(Map<String, dynamic> json) {
    final progress = json['disbursement'];
    return PayrollRunListItem(
      id: _asInt(json['id']),
      runName: _asString(json['run_name']),
      companyName: _asString(json['company_name']),
      payPeriodName: _asString(json['pay_period_name']),
      locationNames: _asString(json['location_names']),
      locationCount: _asInt(json['location_count']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      totalEmployees: _asInt(json['total_employees']),
      totalNetPay: _asDouble(json['total_net_pay']),
      canDelete: _asBool(json['can_delete']),
      createdAt: _asDate(json['created_at']),
      disbursement: progress is Map
          ? PayrollRunProgress.fromJson(progress.cast<String, dynamic>())
          : null,
    );
  }

  String get statusLabel => statusDisplay.isNotEmpty
      ? statusDisplay
      : PayrollRunStatus.labelOf(status);

  bool get isApproved => status.toUpperCase() == PayrollRunStatus.approved;
}

class PayrollRunListResponse {
  final List<PayrollRunListItem> runs;
  final PayrollPageInfo page;

  const PayrollRunListResponse({required this.runs, required this.page});

  factory PayrollRunListResponse.fromJson(
    Map<String, dynamic> json,
    int fallbackSize,
  ) {
    return PayrollRunListResponse(
      runs: _maps(
        json['results'],
      ).map(PayrollRunListItem.fromJson).toList(growable: false),
      page: PayrollPageInfo.fromJson(json, fallbackSize),
    );
  }
}

/// One stage of the pipeline strip: how many runs sit there and their net pay.
class PayrollRunStageTotal {
  final int count;
  final double net;

  const PayrollRunStageTotal({this.count = 0, this.net = 0});
}

/// `status-summary/`: counts every status under the other filters.
class PayrollRunStatusSummary {
  final Map<String, PayrollRunStageTotal> statuses;
  final int totalCount;
  final double totalNet;

  const PayrollRunStatusSummary({
    this.statuses = const {},
    this.totalCount = 0,
    this.totalNet = 0,
  });

  factory PayrollRunStatusSummary.fromJson(Map<String, dynamic> json) {
    final statuses = <String, PayrollRunStageTotal>{};
    final raw = json['statuses'];
    if (raw is Map) {
      raw.forEach((key, value) {
        if (value is Map) {
          statuses[key.toString()] = PayrollRunStageTotal(
            count: _asInt(value['count']),
            net: _asDouble(value['net']),
          );
        }
      });
    }
    return PayrollRunStatusSummary(
      statuses: statuses,
      totalCount: _asInt(json['total_count']),
      totalNet: _asDouble(json['total_net']),
    );
  }

  PayrollRunStageTotal stage(String status) =>
      statuses[status] ?? const PayrollRunStageTotal();
}

// ── Detail ──────────────────────────────────────────────────────────────────

/// An employee named on the run's rebate or skip-loan list.
class PayrollRunEmployeeRef {
  final String employeeId;
  final String name;

  const PayrollRunEmployeeRef({required this.employeeId, this.name = ''});

  factory PayrollRunEmployeeRef.fromJson(Map<String, dynamic> json) {
    return PayrollRunEmployeeRef(
      employeeId: _asString(json['employee_id'] ?? json['id']),
      name: _asString(json['name']),
    );
  }

  static List<PayrollRunEmployeeRef> listOf(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final entry in raw)
        if (entry is Map)
          PayrollRunEmployeeRef.fromJson(entry.cast<String, dynamic>())
        else if (entry != null)
          PayrollRunEmployeeRef(employeeId: entry.toString()),
    ];
  }
}

/// Who created (or last changed) the run.
class PayrollRunActor {
  final String employeeId;
  final String fullName;
  final String designation;
  final String department;

  const PayrollRunActor({
    this.employeeId = '',
    this.fullName = '',
    this.designation = '',
    this.department = '',
  });

  factory PayrollRunActor.fromJson(Map<String, dynamic> json) {
    return PayrollRunActor(
      employeeId: _asString(json['employee_id']),
      fullName: _asString(json['employee_full_name']),
      designation: _asString(json['employee_designation']),
      department: _asString(json['employee_department']),
    );
  }

  bool get isRecorded => fullName.isNotEmpty;
}

/// One site's share of the run (`insights.by_location`).
class PayrollRunLocationInsight {
  final String name;
  final int headcount;
  final double net;
  final double paid;

  const PayrollRunLocationInsight({
    required this.name,
    this.headcount = 0,
    this.net = 0,
    this.paid = 0,
  });

  factory PayrollRunLocationInsight.fromJson(Map<String, dynamic> json) {
    return PayrollRunLocationInsight(
      name: _asString(json['name']),
      headcount: _asInt(json['headcount']),
      net: _asDouble(json['net']),
      paid: _asDouble(json['paid']),
    );
  }
}

/// One take-home band (`insights.salary_bands`).
class PayrollRunSalaryBand {
  final String label;
  final int headcount;
  final double net;

  const PayrollRunSalaryBand({
    required this.label,
    this.headcount = 0,
    this.net = 0,
  });

  factory PayrollRunSalaryBand.fromJson(Map<String, dynamic> json) {
    return PayrollRunSalaryBand(
      label: _asString(json['label']),
      headcount: _asInt(json['headcount']),
      net: _asDouble(json['net']),
    );
  }
}

/// `{pk}/detail/`. The `can*` flags are the server's reading of the status;
/// the permission to act on them is checked separately.
class PayrollRunDetail {
  final int id;
  final int? companyId;
  final String companyName;
  final int? payPeriodId;
  final String payPeriodName;
  final String runName;
  final String notes;
  final String status;
  final List<PayrollDisbursementLocation> locations;
  final int totalEmployees;
  final double totalGrossPay;
  final double totalDeductions;
  final double totalNetPay;

  final bool includeOvertime;
  final bool includeBonuses;
  final bool includeLoans;
  final bool includeAdvances;
  final bool allowanceTaxable;
  final bool overtimeTaxable;
  final bool bonusTaxable;
  final bool overrideRebateRequirement;
  final bool skipLoanForEmployee;
  final List<PayrollRunEmployeeRef> rebateEmployees;
  final List<PayrollRunEmployeeRef> skipLoanEmployees;

  final bool canEdit;
  final bool canDelete;
  final bool canCalculate;
  final bool canRecalculate;
  final bool canFinalize;
  final bool canMarkAsPaid;
  final bool canViewPayrollRecords;

  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? calculationStartedAt;
  final DateTime? calculationCompletedAt;
  final DateTime? finalizedAt;
  final DateTime? approvedAt;
  final PayrollRunActor createdBy;

  final int paidCount;
  final double paidAmount;
  final int partiallyPaidCount;
  final int unpaidCount;
  final double unpaidAmount;
  final int heldCount;
  final double heldAmount;

  final List<PayrollRunLocationInsight> locationInsights;
  final List<PayrollRunSalaryBand> salaryBands;

  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;

  const PayrollRunDetail({
    required this.id,
    this.companyId,
    this.companyName = '',
    this.payPeriodId,
    this.payPeriodName = '',
    this.runName = '',
    this.notes = '',
    this.status = PayrollRunStatus.draft,
    this.locations = const [],
    this.totalEmployees = 0,
    this.totalGrossPay = 0,
    this.totalDeductions = 0,
    this.totalNetPay = 0,
    this.includeOvertime = true,
    this.includeBonuses = true,
    this.includeLoans = true,
    this.includeAdvances = true,
    this.allowanceTaxable = false,
    this.overtimeTaxable = false,
    this.bonusTaxable = false,
    this.overrideRebateRequirement = true,
    this.skipLoanForEmployee = false,
    this.rebateEmployees = const [],
    this.skipLoanEmployees = const [],
    this.canEdit = false,
    this.canDelete = false,
    this.canCalculate = false,
    this.canRecalculate = false,
    this.canFinalize = false,
    this.canMarkAsPaid = false,
    this.canViewPayrollRecords = false,
    this.createdAt,
    this.updatedAt,
    this.calculationStartedAt,
    this.calculationCompletedAt,
    this.finalizedAt,
    this.approvedAt,
    this.createdBy = const PayrollRunActor(),
    this.paidCount = 0,
    this.paidAmount = 0,
    this.partiallyPaidCount = 0,
    this.unpaidCount = 0,
    this.unpaidAmount = 0,
    this.heldCount = 0,
    this.heldAmount = 0,
    this.locationInsights = const [],
    this.salaryBands = const [],
    this.signatoryDetails,
    this.signatoryHistory,
  });

  factory PayrollRunDetail.fromJson(Map<String, dynamic> json) {
    final paid = json['total_paid'];
    final unpaid = json['total_unpaid'];
    final insights = json['insights'];
    final creator = json['created_by_info'];
    final signatories = json['signatory_details'];
    final paidMap = paid is Map ? paid : const {};
    final unpaidMap = unpaid is Map ? unpaid : const {};
    final insightsMap = insights is Map ? insights : const {};

    return PayrollRunDetail(
      id: _asInt(json['id']),
      companyId: _asIntOrNull(json['company']),
      companyName: _asString(json['company_name']),
      payPeriodId: _asIntOrNull(json['pay_period']),
      payPeriodName: _asString(json['pay_period_name']),
      runName: _asString(json['run_name']),
      notes: _asString(json['notes']),
      status: _asString(json['status']),
      locations: _maps(
        json['locations'],
      ).map(PayrollDisbursementLocation.fromJson).toList(growable: false),
      totalEmployees: _asInt(json['total_employees']),
      totalGrossPay: _asDouble(json['total_gross_pay']),
      totalDeductions: _asDouble(json['total_deductions']),
      totalNetPay: _asDouble(json['total_net_pay']),
      includeOvertime: _asBool(json['include_overtime'], true),
      includeBonuses: _asBool(json['include_bonuses'], true),
      includeLoans: _asBool(json['include_loans'], true),
      includeAdvances: _asBool(json['include_advances'], true),
      allowanceTaxable: _asBool(json['allowance_taxable']),
      overtimeTaxable: _asBool(json['overtime_taxable']),
      bonusTaxable: _asBool(json['bonus_taxable']),
      overrideRebateRequirement: _asBool(
        json['override_rebate_requirement'],
        true,
      ),
      skipLoanForEmployee: _asBool(json['skip_loan_for_employee']),
      rebateEmployees: PayrollRunEmployeeRef.listOf(
        json['apply_rebate_for_employees'],
      ),
      skipLoanEmployees: PayrollRunEmployeeRef.listOf(
        json['skip_loan_for_employees'] ?? json['skip_loans_for_employees'],
      ),
      canEdit: _asBool(json['can_edit']),
      canDelete: _asBool(json['can_delete']),
      canCalculate: _asBool(json['can_calculate']),
      canRecalculate: _asBool(json['can_recalculate']),
      canFinalize: _asBool(json['can_finalize']),
      canMarkAsPaid: _asBool(json['can_mark_as_paid']),
      canViewPayrollRecords: _asBool(json['can_view_payroll_records']),
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
      calculationStartedAt: _asDate(json['calculation_started_at']),
      calculationCompletedAt: _asDate(json['calculation_completed_at']),
      finalizedAt: _asDate(json['finalized_at']),
      approvedAt: _asDate(json['approved_at']),
      createdBy: creator is Map
          ? PayrollRunActor.fromJson(creator.cast<String, dynamic>())
          : const PayrollRunActor(),
      paidCount: _asInt(paidMap['total_paid_count']),
      paidAmount: _asDouble(paidMap['total_paid_amount']),
      partiallyPaidCount: _asInt(paidMap['partially_paid_count']),
      unpaidCount: _asInt(unpaidMap['total_unpaid_count']),
      unpaidAmount: _asDouble(unpaidMap['total_unpaid_amount']),
      heldCount: _asInt(unpaidMap['held_count']),
      heldAmount: _asDouble(unpaidMap['held_amount']),
      locationInsights: _maps(
        insightsMap['by_location'],
      ).map(PayrollRunLocationInsight.fromJson).toList(growable: false),
      salaryBands: _maps(
        insightsMap['salary_bands'],
      ).map(PayrollRunSalaryBand.fromJson).toList(growable: false),
      signatoryDetails: signatories is Map
          ? HrmSignatoryDetails.fromJson(signatories.cast<String, dynamic>())
          : null,
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
    );
  }

  String get statusUpper => status.toUpperCase();
  String get statusLabel => PayrollRunStatus.labelOf(status);

  /// The calculation is running in the background: figures are not final and
  /// every action waits.
  bool get isCalculating => statusUpper == PayrollRunStatus.processing;

  /// Approved or paid: money can have gone out.
  bool get inDisbursement =>
      statusUpper == PayrollRunStatus.approved ||
      statusUpper == PayrollRunStatus.paid;

  /// Calculated or finalized: the cost-centre check and the "inputs changed"
  /// tracking apply.
  bool get needsCoverage =>
      statusUpper == PayrollRunStatus.calculated ||
      statusUpper == PayrollRunStatus.finalized;

  List<String> get locationNames => [
    for (final l in locations)
      if (l.name.isNotEmpty) l.name,
  ];

  /// What changes when the server has something new to say about the run's
  /// warnings (skips, changed inputs, emergency requests).
  String get refreshKey =>
      '$status-${updatedAt?.toIso8601String()}-'
      '${calculationCompletedAt?.toIso8601String()}';
}

class PayrollRunHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const PayrollRunHistoryByIdData({this.modelName, this.recordId});

  factory PayrollRunHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return PayrollRunHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}

// ── Create: who the run would cover ─────────────────────────────────────────

/// A row of the include / exclude picker. [location] is the payroll location
/// (salary location, else working) — what the run selects people by.
class PayrollRunCandidate {
  final String employeeId;
  final String fullName;
  final String designation;
  final String department;
  final String location;

  /// Why the server left them out; empty for an eligible employee.
  final String excludedReason;

  /// Pulled across from the excluded list by hand.
  final bool manuallyIncluded;

  const PayrollRunCandidate({
    required this.employeeId,
    this.fullName = '',
    this.designation = '',
    this.department = '',
    this.location = '',
    this.excludedReason = '',
    this.manuallyIncluded = false,
  });

  factory PayrollRunCandidate.fromJson(Map<String, dynamic> json) {
    final payrollLocation = _asString(json['payroll_location']);
    return PayrollRunCandidate(
      employeeId: _asString(json['employee_id']),
      fullName: _asString(json['employee_full_name']),
      designation: _asString(json['designation']),
      department: _asString(json['department']),
      location: payrollLocation.isNotEmpty
          ? payrollLocation
          : _asString(json['working_location']),
      excludedReason: _asString(json['excluded_reason']),
    );
  }

  PayrollRunCandidate copyWith({
    String? excludedReason,
    bool? manuallyIncluded,
  }) {
    return PayrollRunCandidate(
      employeeId: employeeId,
      fullName: fullName,
      designation: designation,
      department: department,
      location: location,
      excludedReason: excludedReason ?? this.excludedReason,
      manuallyIncluded: manuallyIncluded ?? this.manuallyIncluded,
    );
  }

  /// Search over name, code, designation and department; [locations] empty
  /// means every location.
  bool matches(String search, Set<String> locations) {
    if (locations.isNotEmpty && !locations.contains(location)) return false;
    final term = search.trim().toLowerCase();
    if (term.isEmpty) return true;
    return fullName.toLowerCase().contains(term) ||
        employeeId.toLowerCase().contains(term) ||
        designation.toLowerCase().contains(term) ||
        department.toLowerCase().contains(term);
  }
}

/// One page of `verify/excluded/`.
class PayrollRunExcludedPage {
  final List<PayrollRunCandidate> employees;
  final int count;
  final bool hasMore;

  const PayrollRunExcludedPage({
    this.employees = const [],
    this.count = 0,
    this.hasMore = false,
  });

  factory PayrollRunExcludedPage.fromJson(Map<String, dynamic> json) {
    final next = json['next'];
    return PayrollRunExcludedPage(
      employees: _maps(
        json['results'],
      ).map(PayrollRunCandidate.fromJson).toList(growable: false),
      count: _asInt(json['count']),
      hasMore: next != null && next.toString().isNotEmpty,
    );
  }
}

/// An employee already on a run (`payroll-employees/`), for the rebate picker
/// and the export's employee list.
class PayrollRunRosterEmployee {
  final String employeeId;
  final String fullName;
  final String designation;
  final String department;
  final int? locationId;
  final String locationName;

  /// Fully paid. A part-paid employee is not (as in the export's Is Paid
  /// column).
  final bool isPaid;

  const PayrollRunRosterEmployee({
    required this.employeeId,
    this.fullName = '',
    this.designation = '',
    this.department = '',
    this.locationId,
    this.locationName = '',
    this.isPaid = false,
  });

  /// The endpoint answers `{employee_id: {...}}`.
  static List<PayrollRunRosterEmployee> listOf(dynamic json) {
    if (json is! Map) return const [];
    final rows = <PayrollRunRosterEmployee>[];
    json.forEach((key, value) {
      if (value is! Map) return;
      rows.add(
        PayrollRunRosterEmployee(
          employeeId: key.toString(),
          fullName: _asString(value['employee_full_name']),
          designation: _asString(value['employee_designation']),
          department: _asString(value['employee_department']),
          locationId: _asIntOrNull(value['location_id']),
          locationName: _asString(value['location_name']),
          isPaid: _asBool(value['is_paid']),
        ),
      );
    });
    return rows;
  }
}

// ── Calculate ───────────────────────────────────────────────────────────────

/// What the Calculate dialog sends. Loan skips only count while loans are
/// included, and the rebate list only while the override is on.
class PayrollRunCalculationOptions {
  bool includeOvertime;
  bool includeBonuses;
  bool includeLoans;
  bool includeAdvances;
  bool allowanceTaxable;
  bool overtimeTaxable;
  bool bonusTaxable;
  bool overrideRebateRequirement;
  Set<String> rebateEmployeeIds;
  Set<String> skipLoanEmployeeIds;

  PayrollRunCalculationOptions({
    this.includeOvertime = true,
    this.includeBonuses = true,
    this.includeLoans = true,
    this.includeAdvances = true,
    this.allowanceTaxable = false,
    this.overtimeTaxable = false,
    this.bonusTaxable = false,
    this.overrideRebateRequirement = true,
    Set<String>? rebateEmployeeIds,
    Set<String>? skipLoanEmployeeIds,
  }) : rebateEmployeeIds = rebateEmployeeIds ?? <String>{},
       skipLoanEmployeeIds = skipLoanEmployeeIds ?? <String>{};

  /// Opens the dialog on what the run was last calculated with.
  factory PayrollRunCalculationOptions.fromRun(PayrollRunDetail run) {
    return PayrollRunCalculationOptions(
      includeOvertime: run.includeOvertime,
      includeBonuses: run.includeBonuses,
      includeLoans: run.includeLoans,
      includeAdvances: run.includeAdvances,
      allowanceTaxable: run.allowanceTaxable,
      overtimeTaxable: run.overtimeTaxable,
      bonusTaxable: run.bonusTaxable,
      overrideRebateRequirement: run.overrideRebateRequirement,
      rebateEmployeeIds: {for (final e in run.rebateEmployees) e.employeeId},
      skipLoanEmployeeIds: {
        for (final e in run.skipLoanEmployees) e.employeeId,
      },
    );
  }

  Map<String, dynamic> toJson() {
    final skips = includeLoans
        ? skipLoanEmployeeIds.toList(growable: false)
        : const <String>[];
    return {
      'include_overtime': includeOvertime,
      'include_bonuses': includeBonuses,
      'include_loans': includeLoans,
      'include_advances': includeAdvances,
      'allowance_taxable': allowanceTaxable,
      'overtime_taxable': overtimeTaxable,
      'bonus_taxable': bonusTaxable,
      'override_rebate_requirement': overrideRebateRequirement,
      'apply_rebate_for_employees': overrideRebateRequirement
          ? rebateEmployeeIds.toList(growable: false)
          : const <String>[],
      'skip_loan_for_employee': skips.isNotEmpty,
      'skip_loans_for_employees': skips,
    };
  }
}

/// The answer to `calculate/`: who was skipped and what needs a look.
class PayrollRunCalculationResult {
  final String message;

  /// Employees the calculation could not pay.
  final List<String> skipped;

  /// Run-level conditions that cost money without skipping anyone.
  final List<String> warnings;

  const PayrollRunCalculationResult({
    this.message = '',
    this.skipped = const [],
    this.warnings = const [],
  });

  factory PayrollRunCalculationResult.fromJson(Map<String, dynamic> json) {
    return PayrollRunCalculationResult(
      message: _asString(json['message']),
      skipped: _strings(json['calculation_errors']),
      warnings: _strings(json['calculation_warnings']),
    );
  }

  bool get isClean => skipped.isEmpty && warnings.isEmpty;
}

/// One agreement the run will deduct (a loan or a salary advance).
class PayrollRecoveryItem {
  final String employeeId;
  final String employeeName;
  final String department;
  final String sourceId;

  /// "Car Loan #12" / "Advance #7".
  final String label;
  final double installment;
  final double arrears;

  const PayrollRecoveryItem({
    required this.employeeId,
    this.employeeName = '',
    this.department = '',
    this.sourceId = '',
    this.label = '',
    this.installment = 0,
    this.arrears = 0,
  });

  factory PayrollRecoveryItem.loan(Map<String, dynamic> json) {
    final id = _asString(json['loan_id']);
    return PayrollRecoveryItem(
      employeeId: _asString(json['employee_id']),
      employeeName: _asString(json['employee_name']),
      department: _asString(json['department']),
      sourceId: id,
      label: '${_asString(json['loan_type'])} #$id'.trim(),
      installment: _asDouble(json['installment']),
      arrears: _asDouble(json['arrears']),
    );
  }

  factory PayrollRecoveryItem.advance(Map<String, dynamic> json) {
    final id = _asString(json['advance_id']);
    return PayrollRecoveryItem(
      employeeId: _asString(json['employee_id']),
      employeeName: _asString(json['employee_name']),
      department: _asString(json['department']),
      sourceId: id,
      label: 'Advance #$id',
      installment: _asDouble(json['installment']),
      arrears: _asDouble(json['arrears']),
    );
  }
}

/// One employee's agreements, summed.
class PayrollRecoveryGroup {
  final String employeeId;
  final String employeeName;
  final String department;
  final List<PayrollRecoveryItem> items;

  const PayrollRecoveryGroup({
    required this.employeeId,
    required this.employeeName,
    required this.department,
    required this.items,
  });

  double get installment => items.fold(0, (sum, i) => sum + i.installment);
  double get arrears => items.fold(0, (sum, i) => sum + i.arrears);
  double get total => installment + arrears;

  bool matches(String search) {
    final term = search.trim().toLowerCase();
    return term.isEmpty ||
        '$employeeName $employeeId $department'.toLowerCase().contains(term);
  }

  static List<PayrollRecoveryGroup> groupByEmployee(
    List<PayrollRecoveryItem> rows,
  ) {
    final order = <String>[];
    final byEmployee = <String, List<PayrollRecoveryItem>>{};
    for (final row in rows) {
      final list = byEmployee.putIfAbsent(row.employeeId, () {
        order.add(row.employeeId);
        return <PayrollRecoveryItem>[];
      });
      list.add(row);
    }
    return [
      for (final id in order)
        PayrollRecoveryGroup(
          employeeId: id,
          employeeName: byEmployee[id]!.first.employeeName,
          department: byEmployee[id]!.first.department,
          items: byEmployee[id]!,
        ),
    ];
  }
}

/// A loan or advance the run will *not* deduct, and why.
class PayrollRecoveryExcluded {
  final bool isLoan;
  final String recordId;
  final String employeeId;
  final String employeeName;
  final String label;
  final double amount;
  final String reason;

  const PayrollRecoveryExcluded({
    required this.isLoan,
    this.recordId = '',
    this.employeeId = '',
    this.employeeName = '',
    this.label = '',
    this.amount = 0,
    this.reason = '',
  });

  factory PayrollRecoveryExcluded.fromJson(Map<String, dynamic> json) {
    return PayrollRecoveryExcluded(
      isLoan: _asString(json['kind']) == 'loan',
      recordId: _asString(json['record_id']),
      employeeId: _asString(json['employee_id']),
      employeeName: _asString(json['employee_name']),
      label: _asString(json['label']),
      amount: _asDouble(json['amount']),
      reason: _asString(json['reason']),
    );
  }
}

/// Totals of one recovery stream under the dialog's current switches.
typedef PayrollRecoveryTotals = ({
  double installment,
  double arrears,
  int skippedCount,
  double skippedAmount,
});

/// `{pk}/recovery-preview/`: the loans and advances the run will try to take,
/// from the calculation's own selection.
class PayrollRecoveryPreview {
  final String payPeriodName;
  final int employeeCount;
  final List<PayrollRecoveryItem> loans;
  final List<PayrollRecoveryItem> advances;
  final List<PayrollRecoveryExcluded> excluded;

  const PayrollRecoveryPreview({
    this.payPeriodName = '',
    this.employeeCount = 0,
    this.loans = const [],
    this.advances = const [],
    this.excluded = const [],
  });

  factory PayrollRecoveryPreview.fromJson(Map<String, dynamic> json) {
    final period = json['pay_period'];
    return PayrollRecoveryPreview(
      payPeriodName: period is Map ? _asString(period['name']) : '',
      employeeCount: _asInt(json['employee_count']),
      loans: _maps(
        json['loans'],
      ).map(PayrollRecoveryItem.loan).toList(growable: false),
      advances: _maps(
        json['advances'],
      ).map(PayrollRecoveryItem.advance).toList(growable: false),
      excluded: _maps(
        json['excluded'],
      ).map(PayrollRecoveryExcluded.fromJson).toList(growable: false),
    );
  }

  List<PayrollRecoveryGroup> get loanGroups =>
      PayrollRecoveryGroup.groupByEmployee(loans);
  List<PayrollRecoveryGroup> get advanceGroups =>
      PayrollRecoveryGroup.groupByEmployee(advances);

  /// Loans less the employees skipped by hand; a skip is per employee.
  PayrollRecoveryTotals loanTotals(Set<String> skippedEmployeeIds) {
    double installment = 0, arrears = 0, skippedAmount = 0;
    var skippedCount = 0;
    for (final group in loanGroups) {
      if (skippedEmployeeIds.contains(group.employeeId)) {
        skippedCount++;
        skippedAmount += group.total;
      } else {
        installment += group.installment;
        arrears += group.arrears;
      }
    }
    return (
      installment: installment,
      arrears: arrears,
      skippedCount: skippedCount,
      skippedAmount: skippedAmount,
    );
  }

  PayrollRecoveryTotals get advanceTotals {
    double installment = 0, arrears = 0;
    for (final item in advances) {
      installment += item.installment;
      arrears += item.arrears;
    }
    return (
      installment: installment,
      arrears: arrears,
      skippedCount: 0,
      skippedAmount: 0,
    );
  }

  /// What is left out, by reason, for the streams that are switched on.
  Map<String, List<PayrollRecoveryExcluded>> excludedByReason({
    required bool includeLoans,
    required bool includeAdvances,
  }) {
    final byReason = <String, List<PayrollRecoveryExcluded>>{};
    for (final row in excluded) {
      if (row.isLoan ? !includeLoans : !includeAdvances) continue;
      byReason.putIfAbsent(row.reason, () => []).add(row);
    }
    return byReason;
  }
}

// ── Warnings on a run's page ────────────────────────────────────────────────

/// An employee of the run ERP cannot charge to a cost centre.
class PayrollCoverageEmployee {
  final String employeeId;
  final String employeeName;
  final String department;
  final String locationName;
  final String reason;
  final String reasonLabel;
  final String reasonDisplay;

  const PayrollCoverageEmployee({
    required this.employeeId,
    this.employeeName = '',
    this.department = '',
    this.locationName = '',
    this.reason = '',
    this.reasonLabel = '',
    this.reasonDisplay = '',
  });

  factory PayrollCoverageEmployee.fromJson(Map<String, dynamic> json) {
    return PayrollCoverageEmployee(
      employeeId: _asString(json['employee_id']),
      employeeName: _asString(json['employee_name']),
      department: _asString(json['department']),
      locationName: _asString(json['working_location_name']),
      reason: _asString(json['reason']),
      reasonLabel: _asString(json['reason_label']),
      reasonDisplay: _asString(json['reason_display']),
    );
  }

  /// ERP cannot hold an assignment for someone it has never received.
  bool get isAssignable => reason != 'EMPLOYEE_NOT_SYNCED';

  /// The short wording, with a local fallback for an older backend.
  String get why {
    if (reasonLabel.isNotEmpty) return reasonLabel;
    return switch (reason) {
      'NO_COST_CENTER' => 'Location has no cost centre',
      'LOCATION_NOT_SYNCED' => 'Location not synced to ERP',
      'NO_LOCATION' => 'No payroll location set',
      'MANUAL_OVERRIDE' => 'Manually overridden',
      'EMPLOYEE_NOT_SYNCED' => 'Employee not synced to ERP',
      _ => reason,
    };
  }
}

/// `{pk}/cost-center-coverage/`. Finalizing is refused while anyone is listed.
class PayrollRunCoverage {
  final List<PayrollCoverageEmployee> unassigned;

  const PayrollRunCoverage({this.unassigned = const []});

  factory PayrollRunCoverage.fromJson(Map<String, dynamic> json) {
    return PayrollRunCoverage(
      unassigned: _maps(
        json['unassigned_employees'],
      ).map(PayrollCoverageEmployee.fromJson).toList(growable: false),
    );
  }

  bool get canAssignAny => unassigned.any((e) => e.isAssignable);
}

/// An employee the last calculation of the run skipped.
class PayrollCalculationSkip {
  final int id;
  final String employeeId;
  final String employeeName;
  final String reason;

  const PayrollCalculationSkip({
    required this.id,
    this.employeeId = '',
    this.employeeName = '',
    this.reason = '',
  });

  factory PayrollCalculationSkip.fromJson(Map<String, dynamic> json) {
    return PayrollCalculationSkip(
      id: _asInt(json['id']),
      employeeId: _asString(json['employee_id']),
      employeeName: _asString(json['employee_name']),
      reason: _asString(json['reason']),
    );
  }
}

/// `payroll-calculation-skips/for-run/`.
class PayrollCalculationSkips {
  final int skipCount;
  final int dismissedCount;
  final List<PayrollCalculationSkip> skips;

  const PayrollCalculationSkips({
    this.skipCount = 0,
    this.dismissedCount = 0,
    this.skips = const [],
  });

  factory PayrollCalculationSkips.fromJson(Map<String, dynamic> json) {
    final skips = _maps(
      json['skips'],
    ).map(PayrollCalculationSkip.fromJson).toList(growable: false);
    return PayrollCalculationSkips(
      skipCount: _asInt(json['skip_count'], skips.length),
      dismissedCount: _asInt(json['dismissed_count']),
      skips: skips,
    );
  }

  bool get isEmpty => skipCount == 0;
}

/// One payroll input that changed after the run was calculated.
class PayrollSyncIssue {
  final int id;
  final String sourceLabel;
  final String changeTypeDisplay;
  final String summary;
  final String changedByName;
  final DateTime? lastDetectedAt;

  /// `false` for a change that waits on something other than the calculation.
  final bool clearsOnRecalculate;

  const PayrollSyncIssue({
    required this.id,
    this.sourceLabel = '',
    this.changeTypeDisplay = '',
    this.summary = '',
    this.changedByName = '',
    this.lastDetectedAt,
    this.clearsOnRecalculate = true,
  });

  factory PayrollSyncIssue.fromJson(Map<String, dynamic> json) {
    return PayrollSyncIssue(
      id: _asInt(json['id']),
      sourceLabel: _asString(json['source_label']),
      changeTypeDisplay: _asString(json['change_type_display']),
      summary: _asString(json['summary']),
      changedByName: _asString(json['changed_by_name']),
      lastDetectedAt: _asDate(json['last_detected_at']),
      clearsOnRecalculate: _asBool(json['clears_on_recalculate'], true),
    );
  }

  /// "Salary advance (updated)".
  String get title => changeTypeDisplay.isEmpty
      ? sourceLabel
      : '$sourceLabel (${changeTypeDisplay.toLowerCase()})';
}

class PayrollSyncEmployee {
  final String employeeId;
  final String employeeName;
  final int? payrollRecordId;
  final bool recalculable;
  final List<PayrollSyncIssue> issues;

  const PayrollSyncEmployee({
    required this.employeeId,
    this.employeeName = '',
    this.payrollRecordId,
    this.recalculable = false,
    this.issues = const [],
  });

  factory PayrollSyncEmployee.fromJson(Map<String, dynamic> json) {
    return PayrollSyncEmployee(
      employeeId: _asString(json['employee_id']),
      employeeName: _asString(json['employee_name']),
      payrollRecordId: _asIntOrNull(json['payroll_record_id']),
      recalculable: _asBool(json['recalculable']),
      issues: _maps(
        json['issues'],
      ).map(PayrollSyncIssue.fromJson).toList(growable: false),
    );
  }
}

/// `payroll-sync-issues/for-run/`: employees whose records no longer match
/// their inputs. Only calculated and finalized runs report any.
class PayrollSyncIssues {
  final int issueCount;
  final int employeeCount;
  final int pendingCount;
  final int dismissedCount;
  final List<({String label, int count})> bySource;
  final List<PayrollSyncEmployee> employees;

  const PayrollSyncIssues({
    this.issueCount = 0,
    this.employeeCount = 0,
    this.pendingCount = 0,
    this.dismissedCount = 0,
    this.bySource = const [],
    this.employees = const [],
  });

  factory PayrollSyncIssues.fromJson(Map<String, dynamic> json) {
    return PayrollSyncIssues(
      issueCount: _asInt(json['issue_count']),
      employeeCount: _asInt(json['employee_count']),
      pendingCount: _asInt(json['pending_count']),
      dismissedCount: _asInt(json['dismissed_count']),
      bySource: [
        for (final row in _maps(json['by_source']))
          (label: _asString(row['label']), count: _asInt(row['count'])),
      ],
      employees: _maps(
        json['employees'],
      ).map(PayrollSyncEmployee.fromJson).toList(growable: false),
    );
  }

  bool get isEmpty => issueCount == 0;

  /// The records a recalculation actually picks something up for.
  List<int> get recalculableRecordIds => [
    for (final e in employees)
      if (e.recalculable && e.payrollRecordId != null) e.payrollRecordId!,
  ];
}

class PayrollEmergencyRow {
  final int recordId;
  final String employeeId;
  final String employeeName;
  final double amount;
  final int? advanceId;
  final String advanceStatusDisplay;

  const PayrollEmergencyRow({
    required this.recordId,
    this.employeeId = '',
    this.employeeName = '',
    this.amount = 0,
    this.advanceId,
    this.advanceStatusDisplay = '',
  });

  factory PayrollEmergencyRow.fromJson(Map<String, dynamic> json) {
    return PayrollEmergencyRow(
      recordId: _asInt(json['record_id']),
      employeeId: _asString(json['employee_id']),
      employeeName: _asString(json['employee_name']),
      amount: _asDouble(json['amount']),
      advanceId: _asIntOrNull(json['advance_id']),
      advanceStatusDisplay: _asString(
        json['advance_status_display'] ?? json['advance_status'],
      ),
    );
  }
}

/// Emergency requests grouped by what they need from this run.
class PayrollEmergencyGroup {
  final String key;

  /// `danger`, `warning` or `info`.
  final String severity;
  final String title;
  final String hint;
  final int count;
  final List<PayrollEmergencyRow> employees;

  const PayrollEmergencyGroup({
    required this.key,
    this.severity = 'info',
    this.title = '',
    this.hint = '',
    this.count = 0,
    this.employees = const [],
  });

  factory PayrollEmergencyGroup.fromJson(Map<String, dynamic> json) {
    final rows = _maps(
      json['employees'],
    ).map(PayrollEmergencyRow.fromJson).toList(growable: false);
    return PayrollEmergencyGroup(
      key: _asString(json['key']),
      severity: _asString(json['severity']),
      title: _asString(json['title']),
      hint: _asString(json['hint']),
      count: _asInt(json['count'], rows.length),
      employees: rows,
    );
  }
}

/// `emergency-advance-payouts/for-run/`.
class PayrollEmergencyRecords {
  final int recordCount;
  final String payPeriodName;
  final List<PayrollEmergencyGroup> groups;

  const PayrollEmergencyRecords({
    this.recordCount = 0,
    this.payPeriodName = '',
    this.groups = const [],
  });

  factory PayrollEmergencyRecords.fromJson(Map<String, dynamic> json) {
    return PayrollEmergencyRecords(
      recordCount: _asInt(json['record_count']),
      payPeriodName: _asString(json['pay_period_name']),
      groups: _maps(
        json['groups'],
      ).map(PayrollEmergencyGroup.fromJson).toList(growable: false),
    );
  }

  bool get isEmpty => recordCount == 0;

  /// The most serious severity any group carries.
  String get worstSeverity {
    for (final level in const ['danger', 'warning', 'info']) {
      if (groups.any((g) => g.severity == level)) return level;
    }
    return 'info';
  }
}

/// The answer to `retry-vouchers/`. Posting runs in the background, so a
/// success means "queued", not "posted".
class PayrollRetryVouchersResult {
  final String message;
  final int queuedCount;

  const PayrollRetryVouchersResult({this.message = '', this.queuedCount = 0});

  factory PayrollRetryVouchersResult.fromJson(Map<String, dynamic> json) {
    final queued = json['queued'];
    return PayrollRetryVouchersResult(
      message: _asString(json['message']),
      queuedCount: queued is List ? queued.length : 0,
    );
  }
}

// ── Raising a bank advice ───────────────────────────────────────────────────

/// Somebody the run could be advised for (`bank-advice/eligible-employees/`).
class BankAdviceCandidate {
  final String employeeId;
  final String name;
  final int? locationId;
  final String locationName;
  final double netSalary;

  /// False when the generator would refuse them. The server's verdict, so the
  /// rules behind it (no account, on hold, approved as cash…) live there only.
  final bool eligible;

  /// Eligible and carrying no flag: ticked for you.
  final bool selectable;
  final List<String> flags;
  final List<String> flagLabels;

  const BankAdviceCandidate({
    required this.employeeId,
    this.name = '',
    this.locationId,
    this.locationName = '',
    this.netSalary = 0,
    this.eligible = true,
    this.selectable = false,
    this.flags = const [],
    this.flagLabels = const [],
  });

  factory BankAdviceCandidate.fromJson(Map<String, dynamic> json) {
    return BankAdviceCandidate(
      employeeId: _asString(json['employee_id']),
      name: _asString(json['name']),
      locationId: _asIntOrNull(json['location_id']),
      locationName: _asString(json['location_name']),
      netSalary: _asDouble(json['net_salary']),
      eligible: _asBool(json['eligible'], true),
      selectable: _asBool(json['selectable']),
      flags: _strings(json['flags']),
      flagLabels: _strings(json['flag_labels']),
    );
  }

  /// The generator refuses this person, so they cannot be ticked at all.
  bool get isBlocked => !eligible;

  bool matches(String search) {
    final term = search.trim().toLowerCase();
    return term.isEmpty || '$name $employeeId'.toLowerCase().contains(term);
  }
}

class BankAdviceEligibility {
  final bool canGenerate;
  final String reason;
  final int selectableCount;
  final List<BankAdviceCandidate> employees;

  /// What the clean rows of each location add up to, by location id (`null`
  /// for people with no location).
  final Map<int?, double> selectableTotalByLocation;

  const BankAdviceEligibility({
    this.canGenerate = true,
    this.reason = '',
    this.selectableCount = 0,
    this.employees = const [],
    this.selectableTotalByLocation = const {},
  });

  factory BankAdviceEligibility.fromJson(Map<String, dynamic> json) {
    final run = json['payroll_run'];
    final totals = json['totals'];
    return BankAdviceEligibility(
      canGenerate: run is Map ? _asBool(run['can_generate'], true) : true,
      reason: run is Map ? _asString(run['reason']) : '',
      selectableCount: totals is Map ? _asInt(totals['selectable_count']) : 0,
      employees: _maps(
        json['employees'],
      ).map(BankAdviceCandidate.fromJson).toList(growable: false),
      selectableTotalByLocation: {
        for (final row in _maps(json['locations']))
          _asIntOrNull(row['id']): _asDouble(row['selectable_total']),
      },
    );
  }
}

/// A bank account the letter may be drawn on (`bank-advice/erp-bank-accounts/`).
class BankAdviceAccount {
  final String id;
  final String label;
  final String bankName;
  final String bankShort;
  final String branchName;
  final String branchCity;
  final String accountNumber;
  final bool isDefault;

  const BankAdviceAccount({
    required this.id,
    this.label = '',
    this.bankName = '',
    this.bankShort = '',
    this.branchName = '',
    this.branchCity = '',
    this.accountNumber = '',
    this.isDefault = false,
  });

  factory BankAdviceAccount.fromJson(Map<String, dynamic> json) {
    final label = _asString(json['label']);
    final bank = _asString(json['bank_name']);
    final number = _asString(json['account_number']);
    return BankAdviceAccount(
      id: _asString(json['id']),
      label: label.isNotEmpty
          ? label
          : [bank, number].where((s) => s.isNotEmpty).join(' — '),
      bankName: bank,
      bankShort: _asString(json['bank_short']),
      branchName: _asString(json['branch_name']),
      branchCity: _asString(json['branch_city']),
      accountNumber: number,
      isDefault: _asBool(json['is_default']),
    );
  }

  static List<BankAdviceAccount> listOf(dynamic json) {
    final raw = json is Map ? (json['results'] ?? json['bank_accounts']) : json;
    return _maps(raw).map(BankAdviceAccount.fromJson).toList(growable: false);
  }
}

/// A layout the letter may be rendered from (`bank-advice/templates/`).
class BankAdviceLayoutOption {
  final int id;
  final String name;
  final bool isDefault;

  const BankAdviceLayoutOption({
    required this.id,
    this.name = '',
    this.isDefault = false,
  });

  String get label => isDefault ? '$name (default)' : name;
}

class BankAdviceLayoutOptions {
  final int? selectedId;
  final List<BankAdviceLayoutOption> layouts;

  const BankAdviceLayoutOptions({this.selectedId, this.layouts = const []});

  factory BankAdviceLayoutOptions.fromJson(Map<String, dynamic> json) {
    return BankAdviceLayoutOptions(
      selectedId: _asIntOrNull(json['selected_id']),
      layouts: [
        for (final row in _maps(json['templates']))
          BankAdviceLayoutOption(
            id: _asInt(row['id']),
            name: _asString(row['name']),
            isDefault: _asBool(row['is_default']),
          ),
      ],
    );
  }
}

/// The answer to `bank-advice/generate/`.
class BankAdviceGenerated {
  final int id;
  final String referenceNo;
  final List<String> warnings;

  const BankAdviceGenerated({
    required this.id,
    this.referenceNo = '',
    this.warnings = const [],
  });

  factory BankAdviceGenerated.fromJson(Map<String, dynamic> json) {
    return BankAdviceGenerated(
      id: _asInt(json['id']),
      referenceNo: _asString(json['reference_no']),
      warnings: _strings(json['warnings']),
    );
  }
}
