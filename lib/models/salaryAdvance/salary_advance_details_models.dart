import '../signatory_details_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _asMap(dynamic v) => v is Map<String, dynamic> ? v : {};

String? _nullableString(dynamic v) {
  final s = v?.toString();
  return s == null || s.isEmpty ? null : s;
}

DateTime? _asDate(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

List<String> _stringList(dynamic raw) {
  if (raw is! List) return const [];
  return raw.map((e) => e.toString()).toList(growable: false);
}

// ── Conversion to a salary payment ────────────────────────────────────────────

/// `conversion` of an advance still to be paid out (APPROVED / PARTIALLY_DISBURSED).
///
/// When the advance's own pay period has an approved payroll, the advance can
/// no longer be disbursed and recovered from that salary: what is left of it is
/// paid as part of the salary instead. [available] says so, and [amount] is what
/// the conversion pays — the advance's remainder, capped at what the salary
/// still owes.
class SalaryAdvanceConversion {
  final bool available;

  /// Why it is not available; null when it is.
  final String? reason;
  final double amount;
  final double outstanding;
  final double undisbursed;

  /// The approved payroll the conversion pays through.
  final int? runId;
  final String runName;
  final String period;

  /// The employee's net salary in that run and what of it is already paid.
  final double netSalary;
  final double amountPaid;

  const SalaryAdvanceConversion({
    required this.available,
    required this.reason,
    required this.amount,
    required this.outstanding,
    required this.undisbursed,
    required this.runId,
    required this.runName,
    required this.period,
    this.netSalary = 0,
    this.amountPaid = 0,
  });

  /// Null when the server sent none (an advance that is not payable any more).
  static SalaryAdvanceConversion? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final run = _asMap(json['run']);
    return SalaryAdvanceConversion(
      available: json['available'] as bool? ?? false,
      reason: _nullableString(json['reason']),
      amount: _asDouble(json['amount']),
      outstanding: _asDouble(json['outstanding']),
      undisbursed: _asDouble(json['undisbursed']),
      runId: run['id'] == null ? null : _asInt(run['id']),
      runName: run['name']?.toString() ?? '',
      period: run['period']?.toString() ?? '',
      netSalary: _asDouble(run['net_salary']),
      amountPaid: _asDouble(run['amount_paid']),
    );
  }

  /// The conversion pays less than what is left of the advance, because that is
  /// all the salary still owes.
  bool get isCapped => amount < undisbursed - 0.005;
}

// ── Advance details (`fetch-advance`) ─────────────────────────────────────────

class SalaryAdvanceEmployeeDetails {
  final String employeeId;
  final String fullName;
  final String companyName;
  final String designation;
  final String department;

  const SalaryAdvanceEmployeeDetails({
    required this.employeeId,
    required this.fullName,
    required this.companyName,
    required this.designation,
    required this.department,
  });

  factory SalaryAdvanceEmployeeDetails.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceEmployeeDetails(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      companyName: json['company_name']?.toString() ?? '',
      designation: json['designation']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
    );
  }
}

/// `created_by_info` / `updated_by_info` — an empty object means "nobody yet".
class SalaryAdvanceActor {
  final String employeeId;
  final String fullName;
  final String designation;
  final String department;

  const SalaryAdvanceActor({
    required this.employeeId,
    required this.fullName,
    required this.designation,
    required this.department,
  });

  static SalaryAdvanceActor? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return SalaryAdvanceActor(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      designation: json['employee_designation']?.toString() ?? '',
      department: json['employee_department']?.toString() ?? '',
    );
  }
}

/// The Emergency Advance record this advance was raised to resolve; `null` on
/// the details response when it wasn't raised for one.
class SalaryAdvanceEmergencySource {
  final int id;
  final String amount;
  final String payPeriodName;
  final DateTime? createdAt;

  const SalaryAdvanceEmergencySource({
    required this.id,
    required this.amount,
    required this.payPeriodName,
    this.createdAt,
  });

  static SalaryAdvanceEmergencySource? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return SalaryAdvanceEmergencySource(
      id: _asInt(json['id']),
      amount: json['amount']?.toString() ?? '0',
      payPeriodName: json['pay_period_name']?.toString() ?? '',
      createdAt: _asDate(json['created_at']),
    );
  }
}

/// A loan installment HR skipped (amount `0`) or reduced for the advance's
/// recovery period (`loan_adjustments[]` of the details response). Written back
/// on edit as `{loan, amount}`; the server replaces the saved list with it.
class SalaryAdvanceLoanAdjustment {
  final int loanId;
  final String loanName;

  /// What the installment would have been.
  final String scheduledAmount;

  /// What it was set to; `0` means skipped.
  final String amount;

  const SalaryAdvanceLoanAdjustment({
    required this.loanId,
    required this.loanName,
    required this.scheduledAmount,
    required this.amount,
  });

  bool get isSkip => _asDouble(amount) == 0;

  factory SalaryAdvanceLoanAdjustment.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceLoanAdjustment(
      loanId: _asInt(json['loan']),
      loanName: json['loan_name']?.toString() ?? '',
      scheduledAmount: json['scheduled_amount']?.toString() ?? '0',
      amount: json['amount']?.toString() ?? '0',
    );
  }
}

/// One carried-forward deduction HR left out of the advance's limit
/// (`outstanding_skips[]`): `run` is the payroll run that raised it, `key` its
/// category and `source` which advance or loan within that key (blank for an
/// arrear with no balance behind it). Sent back whole on edit; payroll still
/// collects the deduction as usual, only the limit changes.
class SalaryAdvanceOutstandingSkip {
  final int run;
  final String key;
  final String source;

  const SalaryAdvanceOutstandingSkip({
    required this.run,
    required this.key,
    this.source = '',
  });

  /// Identifies one item across the saved list and the headroom's `outstandings`.
  String get id => '$run|$source|$key';

  Map<String, dynamic> toJson() => {'run': run, 'key': key, 'source': source};

  factory SalaryAdvanceOutstandingSkip.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceOutstandingSkip(
      run: _asInt(json['run']),
      key: json['key']?.toString() ?? '',
      source: json['source']?.toString() ?? '',
    );
  }
}

/// `fetch-advance` response; create, update and submit return the same shape.
class SalaryAdvanceDetailModel {
  final int id;

  /// The employee's string id (e.g. `TCL10126`), also what update sends back.
  final String employeeId;
  final String employeeName;
  final String employeeFullName;
  final String advanceAmount;
  final DateTime? advanceDate;
  final int recoveryStartPeriodId;
  final String recoveryPeriodName;
  final int recoveryInstallments;
  final String installmentAmount;
  final String totalRecovered;
  final String remainingBalance;
  final String status;
  final String? approvedByName;
  final DateTime? approvedAt;
  final String reason;
  final String purpose;
  final String purposeDisplay;
  final String remarks;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final SalaryAdvanceEmployeeDetails employee;
  final bool canSubmit;
  final bool canEdit;
  final bool canDelete;

  /// "Can be disbursed" — true for an APPROVED advance whose period's payroll is
  /// not yet approved (otherwise [conversion] says what to do instead).
  final bool canMarkAsPaid;

  /// Present while the advance is still to be paid out; see
  /// [SalaryAdvanceConversion.available].
  final SalaryAdvanceConversion? conversion;

  /// What a conversion paid as salary (CONVERTED, or the converted part of an
  /// advance that was partly disbursed first); 0 when nothing was converted.
  final double convertedAmount;
  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;
  final SalaryAdvanceActor? createdBy;
  final SalaryAdvanceActor? updatedBy;
  final SalaryAdvanceEmergencySource? emergencySource;

  /// Loan installments HR changed for the recovery period. Empty for advances
  /// raised without any, and always empty from My Advances (employees can't set
  /// them).
  final List<SalaryAdvanceLoanAdjustment> loanAdjustments;

  /// Carried-forward deductions HR left out of this advance's limit. Empty for
  /// advances raised without any, and always empty from My Advances.
  final List<SalaryAdvanceOutstandingSkip> outstandingSkips;

  /// What has been paid out so far (posted disbursements) and what is still to
  /// be: the advance is paid in parts, `PARTIALLY_DISBURSED` in between.
  final String disbursedTotal;
  final String outstandingToDisburse;

  const SalaryAdvanceDetailModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.employeeFullName,
    required this.advanceAmount,
    required this.advanceDate,
    required this.recoveryStartPeriodId,
    required this.recoveryPeriodName,
    required this.recoveryInstallments,
    required this.installmentAmount,
    required this.totalRecovered,
    required this.remainingBalance,
    required this.status,
    required this.approvedByName,
    required this.approvedAt,
    required this.reason,
    required this.purpose,
    required this.purposeDisplay,
    required this.remarks,
    required this.createdAt,
    required this.updatedAt,
    required this.employee,
    required this.canSubmit,
    required this.canEdit,
    required this.canDelete,
    required this.canMarkAsPaid,
    required this.signatoryDetails,
    this.signatoryHistory,
    required this.createdBy,
    required this.updatedBy,
    required this.emergencySource,
    this.loanAdjustments = const [],
    this.outstandingSkips = const [],
    this.disbursedTotal = '0',
    this.outstandingToDisburse = '0',
    this.conversion,
    this.convertedAmount = 0,
  });

  /// Some, but not all, of the advance has been paid out.
  bool get isPartiallyDisbursed =>
      status.toUpperCase() == 'PARTIALLY_DISBURSED';

  /// Paid as part of an approved salary instead: nothing to disburse or recover.
  bool get isConverted => status.toUpperCase() == 'CONVERTED';

  /// The conversion is on offer: the period's payroll is approved and some of
  /// the salary is still owed.
  bool get canConvert => conversion?.available == true;

  /// Shown on the details card only once money has gone out or is due.
  bool get hasDisbursement =>
      _asDouble(disbursedTotal) > 0 || isPartiallyDisbursed;

  /// The name to show for the borrower: the full name where the response has
  /// it, falling back to the first-name-only `employee_name`.
  String get displayName {
    if (employee.fullName.isNotEmpty) return employee.fullName;
    if (employeeFullName.isNotEmpty) return employeeFullName;
    return employeeName;
  }

  double get recoveredFraction {
    final total = _asDouble(advanceAmount);
    if (total <= 0) return 0;
    return (_asDouble(totalRecovered) / total).clamp(0, 1);
  }

  /// Installments covered by what has been recovered so far.
  int get recoveredInstallments {
    final installment = _asDouble(installmentAmount);
    if (installment <= 0) return 0;
    return (_asDouble(totalRecovered) / installment).round();
  }

  factory SalaryAdvanceDetailModel.fromJson(Map<String, dynamic> json) {
    final signatories = json['signatory_details'];
    return SalaryAdvanceDetailModel(
      id: _asInt(json['id']),
      employeeId: json['employee']?.toString() ?? '',
      employeeName: json['employee_name']?.toString() ?? '',
      employeeFullName: json['employee_full_name']?.toString() ?? '',
      advanceAmount: json['advance_amount']?.toString() ?? '0',
      advanceDate: _asDate(json['advance_date']),
      recoveryStartPeriodId: _asInt(json['recovery_start_period']),
      recoveryPeriodName: json['recovery_period_name']?.toString() ?? '',
      recoveryInstallments: _asInt(json['recovery_installments'], 1),
      installmentAmount: json['installment_amount']?.toString() ?? '0',
      totalRecovered: json['total_recovered']?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
      status: json['status']?.toString() ?? '',
      approvedByName: _nullableString(json['approved_by_name']),
      approvedAt: _asDate(json['approved_at']),
      reason: json['reason']?.toString() ?? '',
      purpose: json['purpose']?.toString() ?? '',
      purposeDisplay: json['purpose_display']?.toString() ?? '',
      remarks: json['remarks']?.toString() ?? '',
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
      employee: SalaryAdvanceEmployeeDetails.fromJson(
        _asMap(json['employee_details']),
      ),
      canSubmit: json['can_submit'] as bool? ?? false,
      canEdit: json['can_edit'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
      canMarkAsPaid: json['can_mark_as_paid'] as bool? ?? false,
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      signatoryDetails: signatories is Map<String, dynamic>
          ? HrmSignatoryDetails.fromJson(signatories)
          : null,
      createdBy: SalaryAdvanceActor.tryParse(json['created_by_info']),
      updatedBy: SalaryAdvanceActor.tryParse(json['updated_by_info']),
      emergencySource: SalaryAdvanceEmergencySource.tryParse(
        json['emergency_source'],
      ),
      loanAdjustments: [
        if (json['loan_adjustments'] is List)
          for (final row in json['loan_adjustments'] as List)
            if (row is Map<String, dynamic>)
              SalaryAdvanceLoanAdjustment.fromJson(row),
      ],
      outstandingSkips: [
        if (json['outstanding_skips'] is List)
          for (final row in json['outstanding_skips'] as List)
            if (row is Map<String, dynamic>)
              SalaryAdvanceOutstandingSkip.fromJson(row),
      ],
      disbursedTotal: json['disbursed_total']?.toString() ?? '0',
      outstandingToDisburse: json['outstanding_to_disburse']?.toString() ?? '0',
      conversion: SalaryAdvanceConversion.tryParse(json['conversion']),
      convertedAmount: _asDouble(json['converted_amount']),
    );
  }
}

// ── ERP voucher link ──────────────────────────────────────────────────────────

/// A link from an HRM record to the ERP voucher it produced
/// (`disbursements[].voucher`, `period_breakdown[].voucher`).
///
/// ERP addresses a voucher by its journal entry id, not by the number a human
/// reads, so a voucher with a number but no id is plain text, not a link.
class SalaryAdvanceVoucher {
  final String voucherNo;
  final String? journalEntryId;
  final String status;
  final String amount;
  final DateTime? postedAt;
  final String? lastError;
  final bool canRetry;

  const SalaryAdvanceVoucher({
    required this.voucherNo,
    required this.journalEntryId,
    required this.status,
    required this.amount,
    required this.postedAt,
    required this.lastError,
    required this.canRetry,
  });

  static SalaryAdvanceVoucher? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return SalaryAdvanceVoucher(
      voucherNo: json['voucher_no']?.toString() ?? '',
      journalEntryId: _nullableString(json['journal_entry_id']),
      status: json['status']?.toString() ?? '',
      amount: json['amount']?.toString() ?? '0',
      postedAt: _asDate(json['posted_at']),
      lastError: _nullableString(json['last_error']),
      canRetry: json['can_retry'] as bool? ?? false,
    );
  }
}

// ── Employee statistics (recovery schedule + history) ─────────────────────────

class SalaryAdvanceStatsEmployee {
  final String employeeId;
  final String fullName;
  final int? companyId;
  final String department;
  final String designation;
  final String location;

  const SalaryAdvanceStatsEmployee({
    required this.employeeId,
    required this.fullName,
    required this.companyId,
    required this.department,
    required this.designation,
    required this.location,
  });

  factory SalaryAdvanceStatsEmployee.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceStatsEmployee(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      companyId: json['company_id'] == null ? null : _asInt(json['company_id']),
      department: json['department']?.toString() ?? '',
      designation: json['designation']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
    );
  }
}

/// One pay period of the recovery schedule: what was collected, what's due, and
/// whether it is past, current or a projection.
class SalaryAdvancePeriodBreakdownRow {
  final int? payPeriodId;
  final String payPeriodName;

  /// `past` | `current` | `future`.
  final String status;
  final String collected;
  final String due;

  /// Only future rows: true when the amount is a projection.
  final bool isEstimated;

  /// The payroll accrual voucher that recognised the recovery. Only rows that
  /// collected something carry one, and it is null until payroll is posted.
  final SalaryAdvanceVoucher? voucher;

  const SalaryAdvancePeriodBreakdownRow({
    required this.payPeriodId,
    required this.payPeriodName,
    required this.status,
    required this.collected,
    required this.due,
    required this.isEstimated,
    required this.voucher,
  });

  double get collectedValue => _asDouble(collected);
  double get dueValue => _asDouble(due);

  factory SalaryAdvancePeriodBreakdownRow.fromJson(Map<String, dynamic> json) {
    return SalaryAdvancePeriodBreakdownRow(
      payPeriodId: json['pay_period_id'] == null
          ? null
          : _asInt(json['pay_period_id']),
      payPeriodName: json['pay_period_name']?.toString() ?? '',
      status: json['status']?.toString() ?? 'future',
      collected: json['collected']?.toString() ?? '0',
      due: json['due']?.toString() ?? '0',
      isEstimated: json['is_estimated'] as bool? ?? false,
      voucher: SalaryAdvanceVoucher.tryParse(json['voucher']),
    );
  }
}

class SalaryAdvanceCurrentAdvanceStats {
  final int id;
  final String advanceAmount;
  final DateTime? advanceDate;
  final int recoveryInstallments;
  final String installmentAmount;
  final String totalRecovered;
  final String remainingBalance;
  final String status;
  final String reason;
  final List<SalaryAdvancePeriodBreakdownRow> periodBreakdown;

  const SalaryAdvanceCurrentAdvanceStats({
    required this.id,
    required this.advanceAmount,
    required this.advanceDate,
    required this.recoveryInstallments,
    required this.installmentAmount,
    required this.totalRecovered,
    required this.remainingBalance,
    required this.status,
    required this.reason,
    required this.periodBreakdown,
  });

  double get collectedTotal =>
      periodBreakdown.fold(0, (sum, r) => sum + r.collectedValue);
  double get dueTotal => periodBreakdown.fold(0, (sum, r) => sum + r.dueValue);
  int get settledPeriods =>
      periodBreakdown.where((r) => r.status == 'past').length;

  factory SalaryAdvanceCurrentAdvanceStats.fromJson(Map<String, dynamic> json) {
    final rows = json['period_breakdown'] as List<dynamic>? ?? const [];
    return SalaryAdvanceCurrentAdvanceStats(
      id: _asInt(json['id']),
      advanceAmount: json['advance_amount']?.toString() ?? '0',
      advanceDate: _asDate(json['advance_date']),
      recoveryInstallments: _asInt(json['recovery_installments'], 1),
      installmentAmount: json['installment_amount']?.toString() ?? '0',
      totalRecovered: json['total_recovered']?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
      status: json['status']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      periodBreakdown: rows
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvancePeriodBreakdownRow.fromJson)
          .toList(growable: false),
    );
  }
}

/// One of the employee's *other* advances (the viewed one is excluded).
class SalaryAdvanceHistoryEntry {
  final int id;
  final DateTime? advanceDate;
  final String advanceAmount;
  final int recoveryInstallments;
  final String installmentAmount;
  final String recoveredAmount;
  final String remainingBalance;
  final double recoveredPercentage;
  final bool isSettled;
  final String status;
  final String statusDisplay;

  const SalaryAdvanceHistoryEntry({
    required this.id,
    required this.advanceDate,
    required this.advanceAmount,
    required this.recoveryInstallments,
    required this.installmentAmount,
    required this.recoveredAmount,
    required this.remainingBalance,
    required this.recoveredPercentage,
    required this.isSettled,
    required this.status,
    required this.statusDisplay,
  });

  factory SalaryAdvanceHistoryEntry.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceHistoryEntry(
      id: _asInt(json['id']),
      advanceDate: _asDate(json['advance_date']),
      advanceAmount: json['advance_amount']?.toString() ?? '0',
      recoveryInstallments: _asInt(json['recovery_installments'], 1),
      installmentAmount: json['installment_amount']?.toString() ?? '0',
      recoveredAmount: json['recovered_amount']?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
      recoveredPercentage: _asDouble(json['recovered_percentage']),
      isSettled: json['is_settled'] as bool? ?? false,
      status: json['status']?.toString() ?? '',
      statusDisplay: json['status_display']?.toString() ?? '',
    );
  }
}

class SalaryAdvanceLifetimeSummary {
  final int advanceCount;
  final String totalTaken;
  final String totalRecovered;
  final String totalOutstanding;

  const SalaryAdvanceLifetimeSummary({
    required this.advanceCount,
    required this.totalTaken,
    required this.totalRecovered,
    required this.totalOutstanding,
  });

  factory SalaryAdvanceLifetimeSummary.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceLifetimeSummary(
      advanceCount: _asInt(json['advance_count']),
      totalTaken: json['total_taken']?.toString() ?? '0',
      totalRecovered: json['total_recovered']?.toString() ?? '0',
      totalOutstanding: json['total_outstanding']?.toString() ?? '0',
    );
  }
}

/// `GET /salary-advances/employee-statistics/?advance_id=` — the recovery
/// schedule of the viewed advance plus the employee's other advances.
class SalaryAdvanceEmployeeStatistics {
  final SalaryAdvanceStatsEmployee employee;
  final SalaryAdvanceCurrentAdvanceStats currentAdvance;
  final List<SalaryAdvanceHistoryEntry> otherAdvances;
  final SalaryAdvanceLifetimeSummary summary;

  const SalaryAdvanceEmployeeStatistics({
    required this.employee,
    required this.currentAdvance,
    required this.otherAdvances,
    required this.summary,
  });

  factory SalaryAdvanceEmployeeStatistics.fromJson(Map<String, dynamic> json) {
    final others = json['other_advances'] as List<dynamic>? ?? const [];
    return SalaryAdvanceEmployeeStatistics(
      employee: SalaryAdvanceStatsEmployee.fromJson(_asMap(json['employee'])),
      currentAdvance: SalaryAdvanceCurrentAdvanceStats.fromJson(
        _asMap(json['current_advance']),
      ),
      otherAdvances: others
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceHistoryEntry.fromJson)
          .toList(growable: false),
      summary: SalaryAdvanceLifetimeSummary.fromJson(_asMap(json['summary'])),
    );
  }
}

// ── Disbursements ─────────────────────────────────────────────────────────────

/// One payout against the advance, with the ERP voucher and instrument it left.
class SalaryAdvanceDisbursementModel {
  final int id;
  final String disbursedAmount;
  final DateTime? disbursementDate;

  /// `BANK` | `CASH` | `CHEQUE`.
  final String paymentMethod;
  final String referenceNo;
  final String remarks;

  /// `POSTED` | `VOIDED`.
  final String status;

  /// Money handed over before the ledger integration existed: it carries no
  /// voucher by design, and can't be voided.
  final bool isLegacyBackfill;
  final SalaryAdvanceVoucher? voucher;
  final String? chequeNumber;
  final DateTime? chequeDate;
  final bool isPostDated;
  final String? payeeName;
  final String? erpChequeId;
  final String? erpBankTransactionId;

  const SalaryAdvanceDisbursementModel({
    required this.id,
    required this.disbursedAmount,
    required this.disbursementDate,
    required this.paymentMethod,
    required this.referenceNo,
    required this.remarks,
    required this.status,
    required this.isLegacyBackfill,
    required this.voucher,
    required this.chequeNumber,
    required this.chequeDate,
    required this.isPostDated,
    required this.payeeName,
    required this.erpChequeId,
    required this.erpBankTransactionId,
  });

  bool get isVoided => status == 'VOIDED';

  /// Only a live, ledger-backed disbursement can be voided.
  bool get canVoid => !isVoided && !isLegacyBackfill;

  factory SalaryAdvanceDisbursementModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceDisbursementModel(
      id: _asInt(json['id']),
      disbursedAmount: json['disbursed_amount']?.toString() ?? '0',
      disbursementDate: _asDate(json['disbursement_date']),
      paymentMethod: json['payment_method']?.toString() ?? '',
      referenceNo: json['reference_no']?.toString() ?? '',
      remarks: json['remarks']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      isLegacyBackfill: json['is_legacy_backfill'] as bool? ?? false,
      voucher: SalaryAdvanceVoucher.tryParse(json['voucher']),
      chequeNumber: _nullableString(json['cheque_number']),
      chequeDate: _asDate(json['cheque_date']),
      isPostDated: json['is_post_dated'] as bool? ?? false,
      payeeName: _nullableString(json['payee_name']),
      erpChequeId: _nullableString(json['erp_cheque_id']),
      erpBankTransactionId: _nullableString(json['erp_bank_transaction_id']),
    );
  }
}

class SalaryAdvanceDisbursementsModel {
  final int id;
  final String status;
  final String approvedAmount;
  final String disbursedTotal;
  final String outstandingToDisburse;
  final List<SalaryAdvanceDisbursementModel> disbursements;

  const SalaryAdvanceDisbursementsModel({
    required this.id,
    required this.status,
    required this.approvedAmount,
    required this.disbursedTotal,
    required this.outstandingToDisburse,
    required this.disbursements,
  });

  double get outstandingValue => _asDouble(outstandingToDisburse);

  factory SalaryAdvanceDisbursementsModel.fromJson(Map<String, dynamic> json) {
    final rows = json['disbursements'] as List<dynamic>? ?? const [];
    return SalaryAdvanceDisbursementsModel(
      id: _asInt(json['id']),
      status: json['status']?.toString() ?? '',
      approvedAmount: json['approved_amount']?.toString() ?? '0',
      disbursedTotal: json['disbursed_total']?.toString() ?? '0',
      outstandingToDisburse: json['outstanding_to_disburse']?.toString() ?? '0',
      disbursements: rows
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceDisbursementModel.fromJson)
          .toList(growable: false),
    );
  }
}

/// `POST .../{pk}/disburse/` response.
class SalaryAdvanceDisburseResult {
  final String message;
  final int disbursementId;
  final String disbursedAmount;
  final String? voucherNo;

  const SalaryAdvanceDisburseResult({
    required this.message,
    required this.disbursementId,
    required this.disbursedAmount,
    required this.voucherNo,
  });

  factory SalaryAdvanceDisburseResult.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceDisburseResult(
      message: json['message']?.toString() ?? '',
      disbursementId: _asInt(json['disbursement_id']),
      disbursedAmount: json['disbursed_amount']?.toString() ?? '0',
      voucherNo: _nullableString(json['voucher_no']),
    );
  }
}

/// `POST .../{pk}/convert-to-salary-payment/` response.
class SalaryAdvanceConvertResult {
  final String status;
  final double convertedAmount;
  final double leftOnAdvance;

  /// Set when part of the advance was more than the salary still owed and stayed
  /// on the advance; worth showing as a warning.
  final String? note;

  const SalaryAdvanceConvertResult({
    required this.status,
    required this.convertedAmount,
    required this.leftOnAdvance,
    required this.note,
  });

  factory SalaryAdvanceConvertResult.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceConvertResult(
      status: json['status']?.toString() ?? '',
      convertedAmount: _asDouble(json['converted_amount']),
      leftOnAdvance: _asDouble(json['left_on_advance']),
      note: _nullableString(json['note']),
    );
  }
}

/// `POST .../{disbursement-pk}/void-disbursement/` response.
///
/// The four lists are plain strings: cheque numbers, bank transaction numbers,
/// ready-to-display sentences, and the ids of other disbursements that shared
/// the voided one's batch voucher and went down with it.
/// Another disbursement paid on the same batch voucher as the one being voided
/// (`siblings[]` of a `SHARED_VOUCHER` refusal). A voucher is reversed whole, so
/// voiding one voids all of these too.
class SharedVoucherSibling {
  final int disbursementId;
  final String employeeId;
  final String employeeName;
  final String amount;
  final DateTime? disbursementDate;

  const SharedVoucherSibling({
    required this.disbursementId,
    required this.employeeId,
    required this.employeeName,
    required this.amount,
    required this.disbursementDate,
  });

  factory SharedVoucherSibling.fromJson(Map<String, dynamic> json) {
    return SharedVoucherSibling(
      disbursementId: _asInt(json['disbursement_id']),
      employeeId: json['employee_id']?.toString() ?? '',
      employeeName: json['employee_name']?.toString() ?? '',
      amount: json['amount']?.toString() ?? '0',
      disbursementDate: _asDate(json['disbursement_date']),
    );
  }
}

class SalaryAdvanceVoidResult {
  final String outcome;
  final String? reversedByVoucherNo;
  final List<String> chequesUnwound;
  final List<String> bankTransactionsUnwound;
  final List<String> needsAttention;
  final List<String> voidedWith;

  const SalaryAdvanceVoidResult({
    required this.outcome,
    required this.reversedByVoucherNo,
    required this.chequesUnwound,
    required this.bankTransactionsUnwound,
    required this.needsAttention,
    required this.voidedWith,
  });

  factory SalaryAdvanceVoidResult.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceVoidResult(
      outcome: json['outcome']?.toString() ?? '',
      reversedByVoucherNo: _nullableString(json['reversed_by_voucher_no']),
      chequesUnwound: _stringList(json['cheques_unwound']),
      bankTransactionsUnwound: _stringList(json['bank_transactions_unwound']),
      needsAttention: _stringList(json['needs_attention']),
      voidedWith: _stringList(json['voided_with_it']),
    );
  }

  /// A sentence for the toast: what ERP did to the voucher, then the cheque /
  /// bank-transaction unwinds. [needsAttention] is deliberately left out — it's
  /// the half somebody has to act on, so the UI shows it separately.
  String get summary {
    final lead = switch (outcome) {
      'REVERSED' =>
        reversedByVoucherNo == null
            ? 'Disbursement voided and the ledger voucher reversed.'
            : 'Disbursement voided. Reversing voucher $reversedByVoucherNo posted.',
      'CANCELLED' =>
        'Disbursement voided. The voucher was never posted, so it was cancelled rather than reversed.',
      'DELETED' =>
        'Disbursement voided. The voucher was never posted, so it was removed rather than reversed.',
      'ALREADY_REVERSED' =>
        'This disbursement was already reversed in the ledger. Nothing further was posted.',
      _ => 'Disbursement voided.',
    };

    String count(List<String> items, String singular, String plural) =>
        '${items.length} ${items.length == 1 ? singular : plural}';

    final parts = [
      if (chequesUnwound.isNotEmpty)
        '${count(chequesUnwound, 'cheque', 'cheques')} stopped',
      if (bankTransactionsUnwound.isNotEmpty)
        '${count(bankTransactionsUnwound, 'bank transaction', 'bank transactions')} reversed',
      if (voidedWith.isNotEmpty)
        '${count(voidedWith, 'other disbursement', 'other disbursements')} on the same voucher voided',
    ];
    return parts.isEmpty ? lead : '$lead ${parts.join(', ')}.';
  }
}

// ── Application templates ─────────────────────────────────────────────────────

class SalaryAdvanceApplicationTemplate {
  final int id;
  final String name;
  final bool isDefault;

  const SalaryAdvanceApplicationTemplate({
    required this.id,
    required this.name,
    required this.isDefault,
  });

  factory SalaryAdvanceApplicationTemplate.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceApplicationTemplate(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      isDefault: json['is_default'] as bool? ?? false,
    );
  }
}

/// Decides whether the application download needs a template picker: only when
/// the company doesn't enforce its default and more than one is active.
class SalaryAdvanceApplicationTemplates {
  final bool enforceDefault;
  final List<SalaryAdvanceApplicationTemplate> templates;

  const SalaryAdvanceApplicationTemplates({
    required this.enforceDefault,
    required this.templates,
  });

  bool get canChoose => !enforceDefault && templates.length > 1;

  factory SalaryAdvanceApplicationTemplates.fromJson(
    Map<String, dynamic> json,
  ) {
    final rows = json['templates'] as List<dynamic>? ?? const [];
    return SalaryAdvanceApplicationTemplates(
      enforceDefault: json['enforce_default'] as bool? ?? false,
      templates: rows
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceApplicationTemplate.fromJson)
          .toList(growable: false),
    );
  }
}
