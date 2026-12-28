import '../payroll_breakdown_models.dart';
import '../utils_paginated_list_model.dart';
import 'my_early_payout_models.dart';

// Emergency Advance & Early Payouts (`emergency-advance-payouts/` endpoints, HRM
// backend). A request is recorded first (it moves no money) and resolved later
// through payroll disbursement or a salary advance; the server derives the
// record's status from those flows and says what the next step is.
//
// The company list reuses `MyEarlyPayoutCompanyModel` (same `{id, name,
// short_name}`), `employee_details` is `MyEarlyPayoutEmployeeModel` and the
// `*_by_info` objects are `MyEarlyPayoutActorModel` — the backend builds all
// three with the same helpers as the early-payout serializers.
//
// Numbers need care: serializer `DecimalField`s (`amount`, `suggested_amount`,
// the payment's `amount`) arrive as strings (`"25000.00"`), but the plain dicts
// the state / context / resolution builders return hand `Decimal`s to DRF's
// encoder, which writes them as JSON numbers (`9600.0`). `_asDouble` takes either.

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

int? _asNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

double? _asNullableDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

Map<String, dynamic> _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : const {};

String _asString(dynamic value) => value?.toString() ?? '';

String? _nullableString(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

DateTime? _asDate(dynamic value) => DateTime.tryParse(value?.toString() ?? '');

Map<String, String> _stringMap(dynamic value) => value is Map
    ? value.map((key, val) => MapEntry(key.toString(), val?.toString() ?? ''))
    : const {};

List<T> _parseList<T>(
  dynamic value,
  T Function(Map<String, dynamic> json) parse,
) => value is List
    ? value.whereType<Map<String, dynamic>>().map(parse).toList(growable: false)
    : const [];

/// `status` values: derived by the server from the flows the record is linked
/// to, never set by hand.
abstract final class EmergencyAdvanceStatus {
  static const unresolved = 'UNRESOLVED';
  static const inProgress = 'IN_PROGRESS';
  static const resolved = 'RESOLVED';
}

/// `resolution_route` values: which flow resolves (or resolved) the record.
abstract final class EmergencyAdvanceRoute {
  static const payroll = 'PAYROLL';
  static const advance = 'ADVANCE';
}

/// `next_action.key` values: the one thing to do next on a record.
abstract final class EmergencyAdvanceNextAction {
  static const payFromPayroll = 'PAY_FROM_PAYROLL';
  static const startAdvance = 'START_ADVANCE';
  static const submitAdvance = 'SUBMIT_ADVANCE';
  static const awaitApproval = 'AWAIT_APPROVAL';
  static const disburseAdvance = 'DISBURSE_ADVANCE';

  /// The advance's own pay period has an approved payroll: the advance is paid
  /// as part of that salary instead, from the advance's page.
  static const convertAdvance = 'CONVERT_ADVANCE';
  static const blocked = 'BLOCKED';
  static const none = 'NONE';

  /// The steps the list can jump straight into (web `NEXT_ACTION_SHORTCUTS`):
  /// tapping the chip opens the record with that step's sheet already open.
  static const shortcuts = {payFromPayroll, startAdvance, disburseAdvance};
}

/// `resolution_source` values: what actually met the need.
abstract final class EmergencyAdvanceSource {
  static const record = 'RECORD';
  static const payrollExternal = 'PAYROLL_EXTERNAL';
  static const earlyPayoutRequest = 'EARLY_PAYOUT_REQUEST';
  static const advance = 'ADVANCE';
}

/// `resolution.steps[].state` values.
abstract final class EmergencyAdvanceStepState {
  static const done = 'done';
  static const current = 'current';
  static const failed = 'failed';
  static const todo = 'todo';
}

const _statusLabels = {
  EmergencyAdvanceStatus.unresolved: 'Unresolved',
  EmergencyAdvanceStatus.inProgress: 'In Progress',
  EmergencyAdvanceStatus.resolved: 'Resolved',
};

const _routeLabels = {
  EmergencyAdvanceRoute.payroll: 'Payroll Disbursement',
  EmergencyAdvanceRoute.advance: 'Salary Advance',
};

const _nextActionLabels = {
  EmergencyAdvanceNextAction.payFromPayroll: 'Pay from payroll',
  EmergencyAdvanceNextAction.startAdvance: 'Raise salary advance',
  EmergencyAdvanceNextAction.submitAdvance: 'Submit advance',
  EmergencyAdvanceNextAction.awaitApproval: 'Awaiting approval',
  EmergencyAdvanceNextAction.disburseAdvance: 'Disburse advance',
  EmergencyAdvanceNextAction.blocked: 'Blocked',
  EmergencyAdvanceNextAction.none: 'Resolved',
};

const _sourceLabels = {
  EmergencyAdvanceSource.record: 'Paid from payroll on this record',
  EmergencyAdvanceSource.payrollExternal:
      'Salary paid through payroll disbursement',
  EmergencyAdvanceSource.earlyPayoutRequest:
      'Salary paid through an early payout request',
  EmergencyAdvanceSource.advance: 'Salary advance disbursed',
};

String _labelFor(
  Map<String, String> fallback,
  String key,
  Map<String, String>? labels,
) {
  final fromUtils = labels?[key];
  if (fromUtils != null && fromUtils.isNotEmpty) return fromUtils;
  final known = fallback[key];
  if (known != null) return known;
  if (key.isEmpty) return '—';
  final lower = key.replaceAll('_', ' ').toLowerCase();
  return lower[0].toUpperCase() + lower.substring(1);
}

/// Human label for a record status key; the utils [labels] win when present.
String emergencyAdvanceStatusLabel(
  String status, [
  Map<String, String>? labels,
]) => _labelFor(_statusLabels, status, labels);

/// Human label for a resolution route key; the utils [labels] win when present.
String emergencyAdvanceRouteLabel(
  String route, [
  Map<String, String>? labels,
]) => _labelFor(_routeLabels, route, labels);

/// Human label for a next-action key; the utils [labels] win when present.
String emergencyAdvanceNextActionLabel(
  String key, [
  Map<String, String>? labels,
]) => _labelFor(_nextActionLabels, key, labels);

/// What met the need, as a sentence ("Salary advance disbursed").
String emergencyAdvanceSourceLabel(String? source) =>
    source == null ? '—' : _labelFor(_sourceLabels, source, null);

/// "Payroll approved" etc. for a payroll run status; "Not calculated" for none.
String emergencyAdvancePayrollStatusLabel(String? status) => switch (status) {
  null || '' || 'NO_RUN' => 'Not calculated',
  'APPROVED' => 'Payroll approved',
  'CALCULATED' => 'Payroll calculated',
  'FINALIZED' => 'Payroll finalized',
  'DRAFT' => 'Payroll draft',
  'PAID' => 'Paid',
  _ => status,
};

// ── Utils ─────────────────────────────────────────────────────────────────────

/// `utils/?static=true`. Each choice map is `{key: label}` in the server's order.
class EmergencyAdvanceStaticUtils {
  final List<MyEarlyPayoutCompanyModel> companies;
  final Map<String, String> statuses;
  final Map<String, String> routes;
  final Map<String, String> nextActions;

  const EmergencyAdvanceStaticUtils({
    required this.companies,
    required this.statuses,
    required this.routes,
    required this.nextActions,
  });

  factory EmergencyAdvanceStaticUtils.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceStaticUtils(
      companies: _parseList(
        json['companies'],
        MyEarlyPayoutCompanyModel.fromJson,
      ),
      statuses: _stringMap(json['status']),
      routes: _stringMap(json['route']),
      nextActions: _stringMap(json['next_action']),
    );
  }
}

/// One entry of the utils `employees` list. The keys are the plain
/// `employee_*` ones here (the early-payout feature's lookup nests them under
/// `employee__`).
class EmergencyAdvanceEmployeeOption {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String department;
  final String designation;

  const EmergencyAdvanceEmployeeOption({
    required this.employeeId,
    this.firstName = '',
    this.middleName = '',
    this.lastName = '',
    this.department = '',
    this.designation = '',
  });

  factory EmergencyAdvanceEmployeeOption.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceEmployeeOption(
      employeeId: _asString(json['employee_id']),
      firstName: _asString(json['employee_first_name']),
      middleName: _asString(json['employee_middle_name']),
      lastName: _asString(json['employee_last_name']),
      department: _asString(json['employee_department__name']),
      designation: _asString(json['employee_designation__title']),
    );
  }

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.trim().isNotEmpty).join(' ');

  /// "Syed Saurav Anwar Niloy (TCL10126)"
  String get displayName =>
      fullName.isEmpty ? employeeId : '$fullName ($employeeId)';
}

/// One entry of the utils `payperiods` list. The last three fields are only
/// present for the create form (`scope=create&employee_id=…`): the employee's
/// own payroll for that period.
class EmergencyAdvancePayPeriodOption {
  final int id;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;
  final String status;
  final int? payrollRunId;
  final String? payrollRunStatus;
  final bool? payrollIsPaid;

  /// Whether the response carried the payroll fields at all. Only the create
  /// form's lookup does; there they are `null` for an employee with no run for
  /// the period, which is different from the field being absent.
  final bool hasPayrollInfo;

  const EmergencyAdvancePayPeriodOption({
    required this.id,
    required this.periodName,
    this.startDate,
    this.endDate,
    this.status = '',
    this.payrollRunId,
    this.payrollRunStatus,
    this.payrollIsPaid,
    this.hasPayrollInfo = false,
  });

  factory EmergencyAdvancePayPeriodOption.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvancePayPeriodOption(
      id: _asInt(json['id']),
      periodName: _asString(json['period_name']),
      startDate: _asDate(json['start_date']),
      endDate: _asDate(json['end_date']),
      status: _asString(json['status']),
      payrollRunId: _asNullableInt(json['payroll_run_id']),
      payrollRunStatus: _nullableString(json['payroll_run_status']),
      payrollIsPaid: json['payroll_is_paid'] as bool?,
      hasPayrollInfo: json.containsKey('payroll_run_status'),
    );
  }

  /// "November 2026 — Payroll approved" in the create form ("— Not calculated"
  /// when the employee has no run for the period), or just the name elsewhere.
  String get displayName => hasPayrollInfo
      ? '$periodName — ${emergencyAdvancePayrollStatusLabel(payrollRunStatus)}'
      : periodName;
}

/// The employee and pay-period lists of one company-scoped `utils/` call
/// (`employee=true&pay_period=true`), each null when absent.
class EmergencyAdvanceScopedOptions {
  final UtilsPaginatedList<EmergencyAdvanceEmployeeOption>? employees;
  final UtilsPaginatedList<EmergencyAdvancePayPeriodOption>? payPeriods;

  const EmergencyAdvanceScopedOptions({this.employees, this.payPeriods});

  factory EmergencyAdvanceScopedOptions.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceScopedOptions(
      employees: parseEmergencyAdvanceEmployees(json),
      payPeriods: parseEmergencyAdvancePayPeriods(json),
    );
  }
}

/// The `employees` entry of a utils response, or null when not requested.
UtilsPaginatedList<EmergencyAdvanceEmployeeOption>?
parseEmergencyAdvanceEmployees(Map<String, dynamic> json) {
  final raw = json['employees'];
  if (raw is! Map<String, dynamic>) return null;
  return UtilsPaginatedList.fromJson(
    raw,
    EmergencyAdvanceEmployeeOption.fromJson,
  );
}

/// The `payperiods` entry of a utils response, or null when not requested.
UtilsPaginatedList<EmergencyAdvancePayPeriodOption>?
parseEmergencyAdvancePayPeriods(Map<String, dynamic> json) {
  final raw = json['payperiods'];
  if (raw is! Map<String, dynamic>) return null;
  return UtilsPaginatedList.fromJson(
    raw,
    EmergencyAdvancePayPeriodOption.fromJson,
  );
}

// ── Employee context (create form side panels) ────────────────────────────────

/// `last_salary_disbursement` of `employee-context/`.
class EmergencyAdvanceLastSalary {
  final int payrollRecordId;
  final int payrollRunId;
  final String payrollRunName;
  final String payPeriodName;
  final double grossSalary;
  final double netSalary;
  final double amountPaid;
  final String paymentStatus;
  final DateTime? paymentDate;
  final String? paymentMethod;

  const EmergencyAdvanceLastSalary({
    required this.payrollRecordId,
    required this.payrollRunId,
    required this.payrollRunName,
    required this.payPeriodName,
    required this.grossSalary,
    required this.netSalary,
    required this.amountPaid,
    required this.paymentStatus,
    required this.paymentDate,
    required this.paymentMethod,
  });

  static EmergencyAdvanceLastSalary? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return EmergencyAdvanceLastSalary(
      payrollRecordId: _asInt(json['payroll_record_id']),
      payrollRunId: _asInt(json['payroll_run_id']),
      payrollRunName: _asString(json['payroll_run_name']),
      payPeriodName: _asString(json['pay_period_name']),
      grossSalary: _asDouble(json['gross_salary']),
      netSalary: _asDouble(json['net_salary']),
      amountPaid: _asDouble(json['amount_paid']),
      paymentStatus: _asString(json['payment_status']),
      paymentDate: _asDate(json['payment_date']),
      paymentMethod: _nullableString(json['payment_method']),
    );
  }
}

/// `last_salary_advance` of `employee-context/`.
class EmergencyAdvanceLastAdvance {
  final int id;
  final double advanceAmount;
  final DateTime? advanceDate;
  final String status;
  final String statusDisplay;
  final int recoveryInstallments;
  final double installmentAmount;
  final double totalRecovered;
  final double remainingBalance;
  final String? recoveryPeriodName;

  const EmergencyAdvanceLastAdvance({
    required this.id,
    required this.advanceAmount,
    required this.advanceDate,
    required this.status,
    required this.statusDisplay,
    required this.recoveryInstallments,
    required this.installmentAmount,
    required this.totalRecovered,
    required this.remainingBalance,
    required this.recoveryPeriodName,
  });

  static EmergencyAdvanceLastAdvance? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return EmergencyAdvanceLastAdvance(
      id: _asInt(json['id']),
      advanceAmount: _asDouble(json['advance_amount']),
      advanceDate: _asDate(json['advance_date']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      recoveryInstallments: _asInt(json['recovery_installments']),
      installmentAmount: _asDouble(json['installment_amount']),
      totalRecovered: _asDouble(json['total_recovered']),
      remainingBalance: _asDouble(json['remaining_balance']),
      recoveryPeriodName: _nullableString(json['recovery_period_name']),
    );
  }

  /// A single-installment advance is repaid in full from one period.
  bool get isSinglePeriod => recoveryInstallments <= 1;
}

/// One `open_records` entry: a request the employee already has open.
class EmergencyAdvanceOpenRecordEntry {
  final int id;
  final String payPeriodName;
  final double amount;
  final String status;
  final String statusDisplay;

  const EmergencyAdvanceOpenRecordEntry({
    required this.id,
    required this.payPeriodName,
    required this.amount,
    required this.status,
    required this.statusDisplay,
  });

  factory EmergencyAdvanceOpenRecordEntry.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceOpenRecordEntry(
      id: _asInt(json['id']),
      payPeriodName: _asString(json['pay_period_name']),
      amount: _asDouble(json['amount']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
    );
  }

  String get statusLabel => statusDisplay.isNotEmpty
      ? statusDisplay
      : emergencyAdvanceStatusLabel(status);
}

/// `employee-context/`: the two side panels the create form shows once an
/// employee is picked, plus the requests they already have open. Either of the
/// first two is null for an employee who has never been paid / never taken an
/// advance.
class EmergencyAdvanceEmployeeContext {
  final EmergencyAdvanceLastSalary? lastSalary;
  final EmergencyAdvanceLastAdvance? lastAdvance;
  final List<EmergencyAdvanceOpenRecordEntry> openRecords;

  const EmergencyAdvanceEmployeeContext({
    this.lastSalary,
    this.lastAdvance,
    this.openRecords = const [],
  });

  factory EmergencyAdvanceEmployeeContext.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceEmployeeContext(
      lastSalary: EmergencyAdvanceLastSalary.tryParse(
        json['last_salary_disbursement'],
      ),
      lastAdvance: EmergencyAdvanceLastAdvance.tryParse(
        json['last_salary_advance'],
      ),
      openRecords: _parseList(
        json['open_records'],
        EmergencyAdvanceOpenRecordEntry.fromJson,
      ),
    );
  }
}

// ── Payroll position + advance headroom (create form and details) ─────────────

/// `early_payout_request` of a payroll snapshot: an open early payout request
/// for the same salary. Paying it there resolves the record too.
class EmergencyAdvanceOpenRequest {
  final int id;
  final String status;
  final String statusDisplay;

  const EmergencyAdvanceOpenRequest({
    required this.id,
    required this.status,
    required this.statusDisplay,
  });

  static EmergencyAdvanceOpenRequest? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return EmergencyAdvanceOpenRequest(
      id: _asInt(json['id']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
    );
  }
}

/// `payroll` of `creation-state/` and of a record's `resolution`: the
/// employee's own payroll for the pay period, as every screen describes it.
class EmergencyAdvancePayrollSnapshot {
  /// The payroll run's status, or `NO_RUN` when the employee has none.
  final String status;
  final String statusDisplay;
  final int? runId;
  final String? runName;
  final int? payrollRecordId;
  final double? netSalary;
  final double? amountPaid;
  final double? outstanding;
  final String? paymentStatus;
  final bool isPaid;
  final bool onHold;
  final EmergencyAdvanceOpenRequest? earlyPayoutRequest;

  const EmergencyAdvancePayrollSnapshot({
    this.status = 'NO_RUN',
    this.statusDisplay = '',
    this.runId,
    this.runName,
    this.payrollRecordId,
    this.netSalary,
    this.amountPaid,
    this.outstanding,
    this.paymentStatus,
    this.isPaid = false,
    this.onHold = false,
    this.earlyPayoutRequest,
  });

  factory EmergencyAdvancePayrollSnapshot.fromJson(Map<String, dynamic> json) {
    final run = _asMap(json['run']);
    return EmergencyAdvancePayrollSnapshot(
      status: _nullableString(json['status']) ?? 'NO_RUN',
      statusDisplay: _asString(json['status_display']),
      runId: _asNullableInt(run['id']),
      runName: _nullableString(run['run_name']),
      payrollRecordId: _asNullableInt(json['payroll_record_id']),
      netSalary: _asNullableDouble(json['net_salary']),
      amountPaid: _asNullableDouble(json['amount_paid']),
      outstanding: _asNullableDouble(json['outstanding']),
      paymentStatus: _nullableString(json['payment_status']),
      isPaid: json['is_paid'] as bool? ?? false,
      onHold: json['on_hold'] as bool? ?? false,
      earlyPayoutRequest: EmergencyAdvanceOpenRequest.tryParse(
        json['early_payout_request'],
      ),
    );
  }

  bool get hasRun => status.isNotEmpty && status != 'NO_RUN';

  /// "Payroll approved", or the server's own label when it sent one.
  String get statusLabel => hasRun && statusDisplay.isNotEmpty
      ? statusDisplay
      : emergencyAdvancePayrollStatusLabel(status);
}

/// An installment HR has skipped or reduced on a loan (`loans[].other_adjustment`):
/// another approved advance recovering from the same period already did.
class EmergencyAdvanceHeadroomOtherAdjustment {
  final double amount;
  final int advanceId;

  const EmergencyAdvanceHeadroomOtherAdjustment({
    required this.amount,
    required this.advanceId,
  });

  static EmergencyAdvanceHeadroomOtherAdjustment? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return EmergencyAdvanceHeadroomOtherAdjustment(
      amount: _asDouble(json['amount']),
      advanceId: _asInt(json['advance']),
    );
  }
}

/// One loan the pay period recovers (`headroom.loans[]`), with the installment
/// due and — when the request being evaluated skips or reduces it — what it was
/// changed to. Only Salary Advance Management sends adjustments; My Advances
/// still lists the loans.
class EmergencyAdvanceHeadroomLoan {
  final int id;
  final String name;
  final double scheduledAmount;
  final double remainingBalance;

  /// What this request sets the installment to; null when it leaves it alone.
  final double? adjustedAmount;
  final EmergencyAdvanceHeadroomOtherAdjustment? otherAdjustment;

  const EmergencyAdvanceHeadroomLoan({
    required this.id,
    required this.name,
    required this.scheduledAmount,
    required this.remainingBalance,
    required this.adjustedAmount,
    required this.otherAdjustment,
  });

  factory EmergencyAdvanceHeadroomLoan.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceHeadroomLoan(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      scheduledAmount: _asDouble(json['scheduled_amount']),
      remainingBalance: _asDouble(json['remaining_balance']),
      adjustedAmount: _asNullableDouble(json['adjusted_amount']),
      otherAdjustment: EmergencyAdvanceHeadroomOtherAdjustment.tryParse(
        json['other_adjustment'],
      ),
    );
  }
}

/// One carried-forward deduction in the headroom's `outstandings`: something
/// earlier periods could not collect, which HR may leave out of the advance
/// limit. [run] + [key] + [source] name it (the same triple the advance saves in
/// `outstanding_skips`); one category can hold several, e.g. the same arrear from
/// two periods. [skipped] is whether this request already leaves it out.
class EmergencyAdvanceHeadroomOutstanding {
  final int run;

  /// The category, e.g. "Outstanding Advance Recovery".
  final String key;

  /// Which advance or loan within the key (`ADVANCE:12`, `LOAN:3`); blank for an
  /// arrear with no balance behind it.
  final String source;
  final double amount;
  final String periodName;
  final bool skipped;

  const EmergencyAdvanceHeadroomOutstanding({
    required this.run,
    required this.key,
    required this.source,
    required this.amount,
    required this.periodName,
    required this.skipped,
  });

  factory EmergencyAdvanceHeadroomOutstanding.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmergencyAdvanceHeadroomOutstanding(
      run: _asInt(json['run']),
      key: _asString(json['key']),
      source: _asString(json['source']),
      amount: _asDouble(json['amount']),
      periodName: _asString(json['period_name']),
      skipped: json['skipped'] == true,
    );
  }

  /// Identifies this item across the list and the saved skips.
  String get id => '$run|$source|$key';

  /// `Advance #12` / `Loan #3`, or null for an arrear with no balance behind it.
  String? get sourceLabel {
    final parts = source.split(':');
    if (parts.length != 2 || parts[1].isEmpty) return null;
    return switch (parts[0]) {
      'ADVANCE' => 'Advance #${parts[1]}',
      'LOAN' => 'Loan #${parts[1]}',
      _ => null,
    };
  }
}

/// The figures of an advance headroom evaluation (`headroom`): the two limits an
/// advance must satisfy — the basic salary, and the salary it is repaid from.
class EmergencyAdvanceHeadroomFigures {
  final double basicCap;

  /// Other advances repaid from this same period; they are what the basic
  /// salary has to cover besides the request. (Advances repaid from other
  /// periods are settled there and no longer count.)
  final double samePeriodAdvances;
  final double basicHeadroom;
  final double projectedNet;
  final double pendingSamePeriodAdvances;
  final double carriedForward;
  final double netCap;
  final double maxRequestable;

  /// `BASIC` or `NET`: which limit is the tighter one.
  final String bindingConstraint;

  /// The loans the period recovers, for the installment choices. Empty when the
  /// employee has none.
  final List<EmergencyAdvanceHeadroomLoan> loans;

  /// Every carried-forward deduction the period starts with, each flagged if
  /// this request leaves it out of the limit. Empty when there are none.
  final List<EmergencyAdvanceHeadroomOutstanding> outstandings;

  const EmergencyAdvanceHeadroomFigures({
    required this.basicCap,
    required this.samePeriodAdvances,
    required this.basicHeadroom,
    required this.projectedNet,
    required this.pendingSamePeriodAdvances,
    required this.carriedForward,
    required this.netCap,
    required this.maxRequestable,
    required this.bindingConstraint,
    this.loans = const [],
    this.outstandings = const [],
  });

  factory EmergencyAdvanceHeadroomFigures.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceHeadroomFigures(
      basicCap: _asDouble(json['basic_cap']),
      // `outstanding_advances` is what older servers called it, before the
      // basic cap stopped counting advances repaid from other periods.
      samePeriodAdvances: _asDouble(
        json['same_period_advances'] ?? json['outstanding_advances'],
      ),
      basicHeadroom: _asDouble(json['basic_headroom']),
      projectedNet: _asDouble(json['projected_net']),
      pendingSamePeriodAdvances: _asDouble(
        json['pending_same_period_advances'],
      ),
      carriedForward: _asDouble(json['carried_forward']),
      netCap: _asDouble(json['net_cap']),
      maxRequestable: _asDouble(json['max_requestable']),
      bindingConstraint: _asString(json['binding_constraint']),
      loans: _parseList(json['loans'], EmergencyAdvanceHeadroomLoan.fromJson),
      outstandings: _parseList(
        json['outstandings'],
        EmergencyAdvanceHeadroomOutstanding.fromJson,
      ),
    );
  }

  /// What this request leaves out of the limit. Payroll still collects it.
  double get skippedOutstanding => outstandings
      .where((item) => item.skipped)
      .fold<double>(0, (sum, item) => sum + item.amount);

  bool get isNetBinding => bindingConstraint == 'NET';

  /// Loans whose installment this request changes, for the ledger.
  List<EmergencyAdvanceHeadroomLoan> get adjustedLoans => [
    for (final loan in loans)
      if (loan.adjustedAmount != null) loan,
  ];
}

/// One entry of the projection's `assumptions` or `warnings`: what the payroll
/// engine had to guess ("Mess fooding estimated…") or flags ("Tax unavailable…").
/// The [code] (`MESS_ESTIMATED_LAST_PERIOD`, `TAX_UNAVAILABLE`, …) names the
/// case; [message] is the sentence to show.
class EmergencyAdvanceProjectionNote {
  final String code;
  final String message;

  const EmergencyAdvanceProjectionNote({
    required this.code,
    required this.message,
  });

  /// Null for anything without a message, since there is nothing to show.
  static EmergencyAdvanceProjectionNote? tryParse(dynamic json) {
    if (json is! Map<String, dynamic>) return null;
    final message = _nullableString(json['message']);
    if (message == null) return null;
    return EmergencyAdvanceProjectionNote(
      code: _asString(json['code']),
      message: message,
    );
  }
}

/// `headroom_evaluation` of `creation-state/` and of a resolution: how much
/// salary advance the employee may still take against the pay period, with the
/// payroll engine's projection behind it: the [assumptions] it made, the
/// [warnings] it raised, and the projected payslip ([breakdown]).
class EmergencyAdvanceHeadroomEvaluation {
  final String scenario;

  /// Why there is no [figures] (blocked, invalid period, …); null otherwise.
  final String? reason;
  final EmergencyAdvanceHeadroomFigures? figures;

  /// What the projection assumed to price the salary (an estimated mess bill, a
  /// pending leave counted as paid, …). Kept apart from [warnings]: one is
  /// context, the other asks for attention.
  final List<EmergencyAdvanceProjectionNote> assumptions;

  /// What the projection flagged (tax could not be worked out, the salary is
  /// already in a calculated run, …).
  final List<EmergencyAdvanceProjectionNote> warnings;

  /// The projected payslip (`projection.breakdown`), in the shape of an approved
  /// payroll's snapshot. Null when the projection carries none (a period that
  /// cannot be projected).
  final PayrollBreakdownModel? breakdown;

  /// The approved payroll run behind an `EARLY_PAYOUT` answer
  /// (`projection.payroll_run.id`): what an early payout request is raised
  /// against. Null for any other scenario.
  final int? payrollRunId;

  const EmergencyAdvanceHeadroomEvaluation({
    required this.scenario,
    required this.reason,
    required this.figures,
    this.assumptions = const [],
    this.warnings = const [],
    this.breakdown,
    this.payrollRunId,
  });

  /// The employee's payroll for the period is already approved, so the route
  /// is an early payout rather than an advance.
  bool get isEarlyPayout => scenario == 'EARLY_PAYOUT';

  /// The period cannot take an advance at all (see [reason]).
  bool get isBlocked => scenario == 'BLOCKED';

  static EmergencyAdvanceHeadroomEvaluation? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    final projection = _asMap(json['projection']);
    List<EmergencyAdvanceProjectionNote> notesOf(String key) => [
      if (projection[key] is List)
        for (final item in projection[key] as List)
          if (EmergencyAdvanceProjectionNote.tryParse(item) != null)
            EmergencyAdvanceProjectionNote.tryParse(item)!,
    ];
    final headroom = json['headroom'];
    return EmergencyAdvanceHeadroomEvaluation(
      scenario: _asString(json['scenario']),
      reason: _nullableString(json['reason']),
      figures: headroom is Map<String, dynamic>
          ? EmergencyAdvanceHeadroomFigures.fromJson(headroom)
          : null,
      assumptions: notesOf('assumptions'),
      warnings: notesOf('warnings'),
      breakdown: PayrollBreakdownModel.tryParse(projection['breakdown']),
      payrollRunId: _asNullableInt(_asMap(projection['payroll_run'])['id']),
    );
  }
}

// ── Creation state (create form) ──────────────────────────────────────────────

/// `creation-state/`: what the create form may record for one employee and pay
/// period, and how much. The route is the server's decision, never the client's:
/// an approved payroll is paid through payroll, anything earlier through a
/// salary advance.
class EmergencyAdvanceCreationState {
  final int payPeriodId;
  final String payPeriodName;
  final EmergencyAdvancePayrollSnapshot payroll;

  /// One of [EmergencyAdvanceRoute]; null when [blockedReason] is set.
  final String? route;

  /// What the route is predicted to pay: the outstanding net salary for payroll,
  /// the advance headroom for an advance. [maxAmount] (also `cap`) is no longer
  /// a ceiling: an emergency may go above it once the user confirms, payroll
  /// recovers the excess and carries forward what does not fit.
  final double? suggestedAmount;
  final double? maxAmount;

  /// Where [suggestedAmount] came from: `ADVANCE` when it starts from an
  /// advance the employee already applied for, null when it is the predicted
  /// maximum.
  final String? suggestedFrom;
  final String? amountBasis;
  final EmergencyAdvanceHeadroomEvaluation? headroom;
  final List<String> warnings;
  final String? blockedReason;

  /// A salary advance already open for this employee and period. Recording the
  /// emergency takes it over: it is linked, approved on the spot and set to the
  /// recorded amount.
  final EmergencyAdvanceAdoptableAdvance? adoptAdvance;

  /// The pay period an advance for this request recovers from, which can be a
  /// later one than the request's own; null on the payroll route.
  final String? recoveryPeriodName;

  /// The open record that already covers this employee and period, when that is
  /// why nothing can be recorded.
  final int? existingRecordId;

  const EmergencyAdvanceCreationState({
    required this.payPeriodId,
    required this.payPeriodName,
    required this.payroll,
    required this.route,
    required this.suggestedAmount,
    required this.maxAmount,
    this.suggestedFrom,
    required this.amountBasis,
    required this.headroom,
    required this.warnings,
    required this.blockedReason,
    this.adoptAdvance,
    this.recoveryPeriodName,
    required this.existingRecordId,
  });

  factory EmergencyAdvanceCreationState.fromJson(Map<String, dynamic> json) {
    final period = _asMap(json['pay_period']);
    return EmergencyAdvanceCreationState(
      payPeriodId: _asInt(period['id']),
      payPeriodName: _asString(period['period_name']),
      payroll: EmergencyAdvancePayrollSnapshot.fromJson(
        _asMap(json['payroll']),
      ),
      route: _nullableString(json['route']),
      suggestedAmount: _asNullableDouble(json['suggested_amount']),
      // `cap` is the newer name for `max_amount`; either may be absent.
      maxAmount: _asNullableDouble(json['cap'] ?? json['max_amount']),
      suggestedFrom: _nullableString(json['suggested_from']),
      amountBasis: _nullableString(json['amount_basis']),
      headroom: EmergencyAdvanceHeadroomEvaluation.tryParse(
        json['headroom_evaluation'],
      ),
      warnings: [
        if (json['warnings'] is List)
          for (final item in json['warnings'] as List)
            if (_nullableString(item) != null) _nullableString(item)!,
      ],
      blockedReason: _nullableString(json['blocked_reason']),
      adoptAdvance: EmergencyAdvanceAdoptableAdvance.tryParse(
        json['adopt_advance'],
      ),
      recoveryPeriodName: _nullableString(
        _asMap(json['recovery_period'])['period_name'],
      ),
      existingRecordId: _asNullableInt(json['existing_record_id']),
    );
  }

  bool get isBlocked => blockedReason != null || route == null;
  bool get isPayroll => !isBlocked && route == EmergencyAdvanceRoute.payroll;
  bool get isAdvance => !isBlocked && route == EmergencyAdvanceRoute.advance;

  /// How far [amount] is above the predicted maximum (0 when it is not, or
  /// when no maximum is known).
  double overCapBy(double amount) {
    final cap = maxAmount;
    if (cap == null) return 0;
    final excess = amount - cap;
    return excess > 0.005 ? excess : 0;
  }
}

/// A salary advance already open for the period (`adopt_advance` of
/// `creation-state/`), taken over by the record that is being created.
class EmergencyAdvanceAdoptableAdvance {
  final int id;
  final String status;
  final String statusDisplay;
  final double advanceAmount;

  /// What the advance has already paid out; a record taking it over cannot be
  /// for less.
  final double disbursedAmount;

  const EmergencyAdvanceAdoptableAdvance({
    required this.id,
    required this.status,
    required this.statusDisplay,
    required this.advanceAmount,
    this.disbursedAmount = 0,
  });

  static EmergencyAdvanceAdoptableAdvance? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = _asNullableInt(json['id']);
    if (id == null) return null;
    return EmergencyAdvanceAdoptableAdvance(
      id: id,
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      advanceAmount: _asDouble(json['advance_amount']),
      disbursedAmount: _asDouble(json['disbursed_amount']),
    );
  }
}

// ── Bulk create ───────────────────────────────────────────────────────────────

/// One line of a bulk create: an employee and the pay period the request is
/// against. An empty [amount] takes the suggested one.
class EmergencyAdvanceBulkRow {
  final String employeeId;
  final int payPeriodId;
  final String amount;
  final String remarks;

  /// The user confirmed an amount above the row's predicted maximum.
  final bool acknowledgeOverCap;

  const EmergencyAdvanceBulkRow({
    required this.employeeId,
    required this.payPeriodId,
    this.amount = '',
    this.remarks = '',
    this.acknowledgeOverCap = false,
  });

  Map<String, dynamic> toJson() => {
    'employee': employeeId,
    'pay_period': payPeriodId,
    if (amount.trim().isNotEmpty) 'amount': amount.trim(),
    if (remarks.trim().isNotEmpty) 'remarks': remarks.trim(),
    'acknowledge_over_cap': acknowledgeOverCap,
  };
}

/// What one row of a bulk create would become (`preview=true`): its route, the
/// suggested amount and the predicted maximum, warnings - or why it cannot be
/// recorded ([blockedReason]).
class EmergencyAdvanceBulkPreviewRow {
  final int index;
  final String employeeName;
  final String payPeriodName;

  /// One of [EmergencyAdvanceRoute]; null when blocked.
  final String? route;
  final double? suggestedAmount;
  final double? cap;
  final double? amount;

  /// How far the row's amount is above [cap] (0 when it is not).
  final double overCap;
  final EmergencyAdvanceAdoptableAdvance? adoptAdvance;
  final String? suggestedFrom;
  final String? recoveryPeriodName;
  final List<String> warnings;
  final String? blockedReason;

  const EmergencyAdvanceBulkPreviewRow({
    required this.index,
    this.employeeName = '',
    this.payPeriodName = '',
    this.route,
    this.suggestedAmount,
    this.cap,
    this.amount,
    this.overCap = 0,
    this.adoptAdvance,
    this.suggestedFrom,
    this.recoveryPeriodName,
    this.warnings = const [],
    this.blockedReason,
  });

  factory EmergencyAdvanceBulkPreviewRow.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceBulkPreviewRow(
      index: _asInt(json['index']),
      employeeName: _asString(json['employee_name']),
      payPeriodName: _asString(json['pay_period_name']),
      route: _nullableString(json['route']),
      suggestedAmount: _asNullableDouble(json['suggested_amount']),
      cap: _asNullableDouble(json['cap']),
      amount: _asNullableDouble(json['amount']),
      overCap: _asDouble(json['over_cap']),
      adoptAdvance: EmergencyAdvanceAdoptableAdvance.tryParse(
        json['adopt_advance'],
      ),
      suggestedFrom: _nullableString(json['suggested_from']),
      recoveryPeriodName: _nullableString(
        _asMap(json['recovery_period'])['period_name'],
      ),
      warnings: [
        if (json['warnings'] is List)
          for (final item in json['warnings'] as List)
            if (_nullableString(item) != null) _nullableString(item)!,
      ],
      blockedReason: _nullableString(json['blocked_reason']),
    );
  }

  bool get isBlocked => blockedReason != null;
  bool get isOverCap => overCap > 0.005;
}

/// The answer to a bulk preview: one entry per row, and whether all of them can
/// be recorded as they stand.
class EmergencyAdvanceBulkPreview {
  final List<EmergencyAdvanceBulkPreviewRow> rows;
  final bool ok;

  const EmergencyAdvanceBulkPreview({required this.rows, required this.ok});

  factory EmergencyAdvanceBulkPreview.fromJson(Map<String, dynamic> json) {
    final rows = [
      if (json['rows'] is List)
        for (final row in json['rows'] as List)
          if (row is Map<String, dynamic>)
            EmergencyAdvanceBulkPreviewRow.fromJson(row),
    ];
    return EmergencyAdvanceBulkPreview(
      rows: rows,
      ok: json['ok'] as bool? ?? rows.every((r) => !r.isBlocked),
    );
  }
}

/// A bulk create that recorded every row.
class EmergencyAdvanceBulkResult {
  final List<int> createdIds;
  final int count;
  final double total;

  const EmergencyAdvanceBulkResult({
    required this.createdIds,
    required this.count,
    required this.total,
  });

  factory EmergencyAdvanceBulkResult.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceBulkResult(
      createdIds: [
        if (json['created'] is List)
          for (final id in json['created'] as List)
            if (_asNullableInt(id) != null) _asNullableInt(id)!,
      ],
      count: _asInt(json['count']),
      total: _asDouble(json['total']),
    );
  }
}

/// The rows a refused bulk create names (`rows[]` of the 400: nothing was
/// saved), by row index.
abstract final class EmergencyAdvanceBulkRowError {
  static Map<int, String> byIndexFrom(Object? body) {
    if (body is! Map<String, dynamic>) return const {};
    final rows = body['rows'];
    if (rows is! List) return const {};
    return {
      for (final row in rows)
        if (row is Map<String, dynamic>)
          _asInt(row['index']): _asString(row['error']),
    };
  }
}

// ── Bulk resolve (several requests from the list) ─────────────────────────────

/// One record of `bulk-resolution/`: where it stands right now, which is what a
/// bulk action works from rather than the list's row.
class EmergencyAdvanceBulkRecord {
  final int id;
  final String employeeId;
  final String employeeName;
  final String payPeriodName;

  /// Where the salary is paid; the pay window groups its review by it.
  final String locationName;
  final double amount;

  /// The amount was confirmed above the predicted maximum.
  final bool overCapAcknowledged;
  final EmergencyAdvanceResolution resolution;

  EmergencyAdvanceBulkRecord.fromJson(Map<String, dynamic> json)
    : id = _asInt(json['id']),
      employeeId = _asString(json['employee_id']),
      employeeName = _asString(json['employee_name']),
      payPeriodName = _asString(json['pay_period_name']),
      locationName = _nullableString(json['location_name']) ?? 'Unassigned',
      amount = _asDouble(json['amount']),
      overCapAcknowledged = json['over_cap_acknowledged'] as bool? ?? false,
      resolution = EmergencyAdvanceResolution.fromJson(
        _asMap(json['resolution']),
      );

  /// The most the record's advance may be, or null for no limit: an amount
  /// already confirmed above the limit is raised as recorded.
  double? get maxAdvance =>
      overCapAcknowledged ? null : resolution.headroom?.figures?.maxRequestable;
}

/// `bulk-resolution/`: the records asked about, and the ids that are gone.
class EmergencyAdvanceBulkResolution {
  final List<EmergencyAdvanceBulkRecord> results;
  final List<int> missing;

  const EmergencyAdvanceBulkResolution({
    this.results = const [],
    this.missing = const [],
  });

  factory EmergencyAdvanceBulkResolution.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceBulkResolution(
      results: _parseList(json['results'], EmergencyAdvanceBulkRecord.fromJson),
      missing: [
        if (json['missing'] is List)
          for (final id in json['missing'] as List)
            if (_asNullableInt(id) != null) _asNullableInt(id)!,
      ],
    );
  }
}

/// The answer to `bulk-resolve/payroll/`: everyone was paid, on one voucher.
class EmergencyAdvanceBulkPayment {
  final int count;
  final double total;
  final String payrollRun;

  const EmergencyAdvanceBulkPayment({
    required this.count,
    required this.total,
    required this.payrollRun,
  });

  factory EmergencyAdvanceBulkPayment.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceBulkPayment(
      count: _asInt(json['count']),
      total: _asDouble(json['total']),
      payrollRun: _asString(json['payroll_run']),
    );
  }
}

/// How one record of `bulk-resolve/advance/` came out.
class EmergencyAdvanceRaiseOutcome {
  final int id;
  final bool ok;
  final int? advanceId;

  /// Why it was refused; the record is left as it was.
  final String? error;

  const EmergencyAdvanceRaiseOutcome({
    required this.id,
    required this.ok,
    this.advanceId,
    this.error,
  });

  factory EmergencyAdvanceRaiseOutcome.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceRaiseOutcome(
      id: _asInt(json['id']),
      ok: json['ok'] == true,
      advanceId: _asNullableInt(json['advance_id']),
      error: _nullableString(json['error']),
    );
  }
}

/// The answer to `bulk-resolve/advance/`: each record stands alone.
class EmergencyAdvanceBulkRaiseResult {
  final List<EmergencyAdvanceRaiseOutcome> results;

  const EmergencyAdvanceBulkRaiseResult(this.results);

  factory EmergencyAdvanceBulkRaiseResult.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceBulkRaiseResult(
      _parseList(json['results'], EmergencyAdvanceRaiseOutcome.fromJson),
    );
  }
}

// ── Summary (KPI tiles) ───────────────────────────────────────────────────────

/// `summary/`: the KPI counts across the list's filters, ignoring the status
/// and next-step filters (so a tile's count doesn't change when it is applied).
class EmergencyAdvanceSummary {
  final int total;
  final int unresolved;
  final int inProgress;
  final int resolved;

  /// Unresolved, and the employee's payroll is approved and unpaid.
  final int payableNow;

  /// Unresolved, and payroll is not approved: only an advance can meet it.
  final int needsAdvance;

  /// In progress with an approved advance that still has money to disburse.
  final int toDisburse;

  const EmergencyAdvanceSummary({
    required this.total,
    required this.unresolved,
    required this.inProgress,
    required this.resolved,
    required this.payableNow,
    required this.needsAdvance,
    this.toDisburse = 0,
  });

  factory EmergencyAdvanceSummary.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceSummary(
      total: _asInt(json['total']),
      unresolved: _asInt(json['unresolved']),
      inProgress: _asInt(json['in_progress']),
      resolved: _asInt(json['resolved']),
      payableNow: _asInt(json['payable_now']),
      needsAdvance: _asInt(json['needs_advance']),
      toDisburse: _asInt(json['to_disburse']),
    );
  }
}

// ── List / detail ─────────────────────────────────────────────────────────────

/// `next_action` of a record: a key plus a label (and, on the details page, a
/// hint saying what to do and why).
class EmergencyAdvanceNextActionInfo {
  final String key;
  final String label;
  final String? hint;

  const EmergencyAdvanceNextActionInfo({
    required this.key,
    required this.label,
    this.hint,
  });

  factory EmergencyAdvanceNextActionInfo.fromJson(Map<String, dynamic> json) {
    final key = _asString(json['key']);
    return EmergencyAdvanceNextActionInfo(
      key: key.isEmpty ? EmergencyAdvanceNextAction.none : key,
      label: _asString(json['label']),
      hint: _nullableString(json['hint']),
    );
  }

  bool get isResolved => key == EmergencyAdvanceNextAction.none;

  /// The server's label, else the built-in one.
  String get displayLabel =>
      label.isNotEmpty ? label : emergencyAdvanceNextActionLabel(key);
}

/// One row of `fetch-all/`.
class EmergencyAdvancePayoutListItem {
  final int id;
  final String employeeId;
  final String employeeName;
  final int companyId;
  final int payPeriodId;
  final String payPeriodName;
  final DateTime? payPeriodStart;
  final String status;
  final String statusDisplay;

  /// Which flow resolves / resolved it; null while nothing has been started.
  final String? resolutionRoute;
  final String? resolutionRouteDisplay;

  /// What actually met the need; null until resolved.
  final String? resolutionSource;
  final String? resolutionSourceDisplay;
  final double amount;

  /// What the route could pay when the request was recorded; null on records
  /// made before amounts were held to that figure.
  final double? suggestedAmount;
  final String? amountBasis;
  final String? amountBasisDisplay;
  final String reason;
  final String remarks;
  final int? salaryAdvanceId;
  final String? salaryAdvanceStatus;

  /// The amount was confirmed above the predicted maximum when it was recorded.
  final bool overCapAcknowledged;

  /// The advance raised for the part above the salary owed when the record was
  /// paid from payroll; null otherwise.
  final int? excessAdvanceId;
  final String? excessAdvanceStatus;

  /// The employee's payroll for the period, as the list query saw it.
  final String payrollStatus;
  final String? payrollRunName;
  final bool payrollIsPaid;

  /// The run that salary is in; null when the employee has none for the period.
  final int? payrollRunId;
  final EmergencyAdvanceNextActionInfo nextAction;
  final DateTime? resolvedAt;

  /// When the money went out: the posted payroll payment's date, else the
  /// latest posted disbursement of the record's salary advance. Null until
  /// something has been paid (and from servers before web `5e33aac81`).
  final DateTime? disbursementDate;
  final bool canEdit;
  final bool canDelete;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  EmergencyAdvancePayoutListItem.fromJson(Map<String, dynamic> json)
    : id = _asInt(json['id']),
      employeeId = _asString(json['employee_id']),
      employeeName = _asString(json['employee_name']),
      companyId = _asInt(json['company_id']),
      payPeriodId = _asInt(json['pay_period']),
      payPeriodName = _asString(json['pay_period_name']),
      payPeriodStart = _asDate(json['pay_period_start']),
      status = _asString(json['status']),
      statusDisplay = _asString(json['status_display']),
      resolutionRoute = _nullableString(json['resolution_route']),
      resolutionRouteDisplay = _nullableString(
        json['resolution_route_display'],
      ),
      resolutionSource = _nullableString(json['resolution_source']),
      resolutionSourceDisplay = _nullableString(
        json['resolution_source_display'],
      ),
      amount = _asDouble(json['amount']),
      suggestedAmount = _asNullableDouble(json['suggested_amount']),
      amountBasis = _nullableString(json['amount_basis']),
      amountBasisDisplay = _nullableString(json['amount_basis_display']),
      reason = _asString(json['reason']),
      remarks = _asString(json['remarks']),
      salaryAdvanceId = _asNullableInt(json['salary_advance_id']),
      salaryAdvanceStatus = _nullableString(json['salary_advance_status']),
      overCapAcknowledged = json['over_cap_acknowledged'] as bool? ?? false,
      excessAdvanceId = _asNullableInt(json['excess_advance_id']),
      excessAdvanceStatus = _nullableString(json['excess_advance_status']),
      // The list's `payroll` is `{run_id, run_name, status, is_paid}`; the
      // details' is the fuller snapshot (`run: {id, run_name}`, …). Both carry
      // the three things read here.
      payrollStatus =
          _nullableString(_asMap(json['payroll'])['status']) ?? 'NO_RUN',
      payrollRunName = _nullableString(
        _asMap(json['payroll'])['run_name'] ??
            _asMap(_asMap(json['payroll'])['run'])['run_name'],
      ),
      payrollIsPaid = _asMap(json['payroll'])['is_paid'] as bool? ?? false,
      payrollRunId = _asNullableInt(
        _asMap(json['payroll'])['run_id'] ??
            _asMap(_asMap(json['payroll'])['run'])['id'],
      ),
      nextAction = EmergencyAdvanceNextActionInfo.fromJson(
        _asMap(json['next_action']),
      ),
      resolvedAt = _asDate(json['resolved_at']),
      disbursementDate = _asDate(json['disbursement_date']),
      canEdit = json['can_edit'] as bool? ?? false,
      canDelete = json['can_delete'] as bool? ?? false,
      createdAt = _asDate(json['created_at']),
      updatedAt = _asDate(json['updated_at']);

  bool get isResolved => status == EmergencyAdvanceStatus.resolved;

  /// The status's label: the utils [labels] win, then the server's own.
  String statusLabel([Map<String, String>? labels]) {
    final fromUtils = labels?[status];
    if (fromUtils != null && fromUtils.isNotEmpty) return fromUtils;
    return statusDisplay.isNotEmpty
        ? statusDisplay
        : emergencyAdvanceStatusLabel(status);
  }

  /// "Payroll Disbursement" / "Salary Advance", or null while unrouted.
  String? get routeLabel {
    final route = resolutionRoute;
    if (route == null) return null;
    return resolutionRouteDisplay ?? emergencyAdvanceRouteLabel(route);
  }

  /// The payroll run's status as a label ("Payroll approved").
  String get payrollLabel => emergencyAdvancePayrollStatusLabel(payrollStatus);
}

/// The paginated `fetch-all/` response.
class EmergencyAdvancePayoutListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final String? next;
  final String? previous;
  final List<EmergencyAdvancePayoutListItem> results;

  const EmergencyAdvancePayoutListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory EmergencyAdvancePayoutListResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmergencyAdvancePayoutListResponse(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 10),
      next: _nullableString(json['next']),
      previous: _nullableString(json['previous']),
      results: _parseList(
        json['results'],
        EmergencyAdvancePayoutListItem.fromJson,
      ),
    );
  }
}

/// One `resolution.steps` entry: a stop on the path the record is on (Recorded →
/// Payroll approved → Paid, or Recorded → Advance raised → Submitted → Approved →
/// Disbursed).
class EmergencyAdvanceStep {
  final String key;
  final String label;

  /// One of [EmergencyAdvanceStepState].
  final String state;
  final DateTime? at;
  final String? by;

  /// Extra words for the step (the advance's status when it was turned down).
  final String? note;

  const EmergencyAdvanceStep({
    required this.key,
    required this.label,
    required this.state,
    required this.at,
    required this.by,
    required this.note,
  });

  factory EmergencyAdvanceStep.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceStep(
      key: _asString(json['key']),
      label: _asString(json['label']),
      state: _asString(json['state']),
      at: _asDate(json['at']),
      by: _nullableString(json['by']),
      note: _nullableString(json['note']),
    );
  }
}

/// `resolution.advance`: the salary advance raised from the record.
class EmergencyAdvanceLinkedAdvance {
  final int id;
  final String status;
  final String statusDisplay;
  final double advanceAmount;
  final DateTime? advanceDate;
  final DateTime? approvedAt;
  final String? recoveryPeriodName;
  final double remainingBalance;

  /// What is still to be paid out of the advance; null from a server that
  /// predates part-payment (the whole [advanceAmount] is then owed).
  final double? outstandingToDisburse;

  const EmergencyAdvanceLinkedAdvance({
    required this.id,
    required this.status,
    required this.statusDisplay,
    required this.advanceAmount,
    required this.advanceDate,
    required this.approvedAt,
    required this.recoveryPeriodName,
    required this.remainingBalance,
    this.outstandingToDisburse,
  });

  static EmergencyAdvanceLinkedAdvance? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return EmergencyAdvanceLinkedAdvance(
      id: _asInt(json['id']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      advanceAmount: _asDouble(json['advance_amount']),
      advanceDate: _asDate(json['advance_date']),
      approvedAt: _asDate(json['approved_at']),
      recoveryPeriodName: _nullableString(json['recovery_period_name']),
      remainingBalance: _asDouble(json['remaining_balance']),
      outstandingToDisburse: _asNullableDouble(json['outstanding_to_disburse']),
    );
  }

  /// What the disburse sheet offers by default and caps the payment at.
  double get toDisburse => outstandingToDisburse ?? advanceAmount;

  String get statusLabel => statusDisplay.isNotEmpty ? statusDisplay : status;
}

/// `resolution` of the detail response: where the record stands and the one
/// thing to do next. The details page renders this.
class EmergencyAdvanceResolution {
  final String status;

  /// The route the record is on (or was resolved through); null when unrouted.
  final String? route;

  /// The route that can be taken now; null when none can.
  final String? availableRoute;
  final EmergencyAdvanceNextActionInfo nextAction;

  /// Why the next step cannot be taken (an unmet condition), when it can't.
  final String? blockedReason;
  final EmergencyAdvancePayrollSnapshot payroll;
  final EmergencyAdvanceLinkedAdvance? advance;

  /// What paying from payroll would pay now: the record's amount, capped at the
  /// salary still outstanding. Null unless the payroll route is available.
  final double? payAmount;
  final List<EmergencyAdvanceStep> steps;

  /// The advance caps, when the next step is to raise an advance.
  final EmergencyAdvanceHeadroomEvaluation? headroom;

  const EmergencyAdvanceResolution({
    required this.status,
    required this.route,
    required this.availableRoute,
    required this.nextAction,
    required this.blockedReason,
    required this.payroll,
    required this.advance,
    required this.payAmount,
    required this.steps,
    required this.headroom,
  });

  factory EmergencyAdvanceResolution.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceResolution(
      status: _asString(json['status']),
      route: _nullableString(json['route']),
      availableRoute: _nullableString(json['available_route']),
      nextAction: EmergencyAdvanceNextActionInfo.fromJson(
        _asMap(json['next_action']),
      ),
      blockedReason: _nullableString(json['blocked_reason']),
      payroll: EmergencyAdvancePayrollSnapshot.fromJson(
        _asMap(json['payroll']),
      ),
      advance: EmergencyAdvanceLinkedAdvance.tryParse(json['advance']),
      payAmount: _asNullableDouble(json['pay_amount']),
      steps: _parseList(json['steps'], EmergencyAdvanceStep.fromJson),
      headroom: EmergencyAdvanceHeadroomEvaluation.tryParse(
        json['headroom_evaluation'],
      ),
    );
  }
}

/// `payroll_payment` of the detail response: the payroll payment that resolved
/// the record. Null unless it was resolved through payroll.
class EmergencyAdvancePayrollPayment {
  final int id;
  final double amount;
  final DateTime? paymentDate;
  final String? paymentMethod;
  final String status;
  final bool isFinal;
  final int payrollRunId;
  final String payrollRunName;

  const EmergencyAdvancePayrollPayment({
    required this.id,
    required this.amount,
    required this.paymentDate,
    required this.paymentMethod,
    required this.status,
    required this.isFinal,
    required this.payrollRunId,
    required this.payrollRunName,
  });

  static EmergencyAdvancePayrollPayment? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return EmergencyAdvancePayrollPayment(
      id: _asInt(json['id']),
      amount: _asDouble(json['amount']),
      paymentDate: _asDate(json['payment_date']),
      paymentMethod: _nullableString(json['payment_method']),
      status: _asString(json['status']),
      isFinal: json['is_final'] as bool? ?? false,
      payrollRunId: _asInt(json['payroll_run_id']),
      payrollRunName: _asString(json['payroll_run_name']),
    );
  }
}

/// One `early_payout_requests` entry of the detail response: an early payout
/// request for the same salary that this record's payment closed, or whose own
/// payment resolved this record — the one payment both sides point at.
class EmergencyAdvanceLinkedEarlyPayout {
  final int id;
  final String status;
  final String statusDisplay;
  final double amount;

  /// True when the payment made from this record closed the request; false
  /// when the request's own payment resolved this record.
  final bool closedByThisRecord;

  const EmergencyAdvanceLinkedEarlyPayout({
    required this.id,
    required this.status,
    required this.statusDisplay,
    required this.amount,
    required this.closedByThisRecord,
  });

  factory EmergencyAdvanceLinkedEarlyPayout.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmergencyAdvanceLinkedEarlyPayout(
      id: _asInt(json['id']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      amount: _asDouble(json['amount']),
      closedByThisRecord: json['closed_by_this_record'] as bool? ?? false,
    );
  }

  String get statusLabel => statusDisplay.isNotEmpty ? statusDisplay : status;
}

/// One `events` entry of the detail response: a line of the record's trail,
/// newest first, written by whichever flow took the step.
class EmergencyAdvanceEvent {
  final int id;

  /// An event key (`CREATED`, `PAYROLL_PAID`, `ADVANCE_APPROVED`, …).
  final String event;
  final String eventDisplay;
  final String message;
  final String? actor;
  final DateTime? createdAt;

  const EmergencyAdvanceEvent({
    required this.id,
    required this.event,
    required this.eventDisplay,
    required this.message,
    required this.actor,
    required this.createdAt,
  });

  factory EmergencyAdvanceEvent.fromJson(Map<String, dynamic> json) {
    return EmergencyAdvanceEvent(
      id: _asInt(json['id']),
      event: _asString(json['event']),
      eventDisplay: _asString(json['event_display']),
      message: _asString(json['message']),
      actor: _nullableString(json['actor']),
      createdAt: _asDate(json['created_at']),
    );
  }
}

/// The `fetch/` response. Create, update and both resolve actions answer with
/// this same shape (the backend re-reads the saved row through the detail
/// serializer); the answer to raising an advance also carries [submitError].
/// Unlike the list's, its [nextAction] has a hint.
class EmergencyAdvancePayoutDetail extends EmergencyAdvancePayoutListItem {
  final MyEarlyPayoutEmployeeModel employee;
  final EmergencyAdvanceResolution resolution;
  final EmergencyAdvancePayrollPayment? payrollPayment;

  /// Early payout requests settled by the same payment as this record.
  final List<EmergencyAdvanceLinkedEarlyPayout> earlyPayoutRequests;
  final List<EmergencyAdvanceEvent> events;
  final DateTime? routeStartedAt;
  final MyEarlyPayoutActorModel? createdBy;
  final MyEarlyPayoutActorModel? updatedBy;
  final MyEarlyPayoutActorModel? resolvedBy;
  final MyEarlyPayoutActorModel? routeStartedBy;

  /// Set on the answer to raising an advance: why submitting it for approval
  /// failed (the advance then stays a linked draft). Null otherwise.
  final String? submitError;

  EmergencyAdvancePayoutDetail.fromJson(super.json)
    : employee = MyEarlyPayoutEmployeeModel.fromJson(
        _asMap(json['employee_details']),
      ),
      resolution = EmergencyAdvanceResolution.fromJson(
        _asMap(json['resolution']),
      ),
      payrollPayment = EmergencyAdvancePayrollPayment.tryParse(
        json['payroll_payment'],
      ),
      earlyPayoutRequests = _parseList(
        json['early_payout_requests'],
        EmergencyAdvanceLinkedEarlyPayout.fromJson,
      ),
      events = _parseList(json['events'], EmergencyAdvanceEvent.fromJson),
      routeStartedAt = _asDate(json['route_started_at']),
      createdBy = MyEarlyPayoutActorModel.tryParse(json['created_by_info']),
      updatedBy = MyEarlyPayoutActorModel.tryParse(json['updated_by_info']),
      resolvedBy = MyEarlyPayoutActorModel.tryParse(json['resolved_by_info']),
      routeStartedBy = MyEarlyPayoutActorModel.tryParse(
        json['route_started_by_info'],
      ),
      submitError = _nullableString(json['submit_error']),
      super.fromJson();
}
