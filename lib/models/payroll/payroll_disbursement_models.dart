import '../salaryAdvance/salary_advance_details_models.dart'
    show SalaryAdvanceVoucher;
import '../utils_paginated_list_model.dart';

// Payroll Disbursement (`payroll/disbursement/`): the queue of approved runs
// with somebody left to pay, one run's records / payments / holds, and the
// shapes the pay and hold writes answer with. Money arrives as decimal strings
// ("1234.50") and is held as a double here: nothing is summed to the paisa on
// the device, the server re-checks every amount it is sent.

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

bool _asBool(dynamic v) {
  if (v is bool) return v;
  final text = v?.toString().toLowerCase();
  return text == 'true' || text == '1';
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  final text = v.toString();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text);
}

List<Map<String, dynamic>> _maps(dynamic v) {
  if (v is! List) return const [];
  return v.whereType<Map<String, dynamic>>().toList(growable: false);
}

/// `{ results: [...] }` or a bare list — both appear in the utils answers.
List<Map<String, dynamic>> _resultsOf(dynamic v) {
  if (v is Map<String, dynamic>) return _maps(v['results']);
  return _maps(v);
}

// ── Filters (utils) ─────────────────────────────────────────────────────────

class PayrollDisbursementCompany {
  final int id;
  final String name;

  const PayrollDisbursementCompany({required this.id, required this.name});

  factory PayrollDisbursementCompany.fromJson(Map<String, dynamic> json) {
    return PayrollDisbursementCompany(
      id: _asInt(json['id']),
      name: _asString(json['name']),
    );
  }
}

/// A location, as a run carries it (`{id, name}`) and as the filter lists it.
class PayrollDisbursementLocation {
  final int id;
  final String name;

  const PayrollDisbursementLocation({required this.id, required this.name});

  factory PayrollDisbursementLocation.fromJson(Map<String, dynamic> json) {
    return PayrollDisbursementLocation(
      id: _asInt(json['id']),
      name: _asString(json['name']),
    );
  }
}

class PayrollDisbursementPayPeriod {
  final int id;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;

  const PayrollDisbursementPayPeriod({
    required this.id,
    required this.periodName,
    this.startDate,
    this.endDate,
  });

  factory PayrollDisbursementPayPeriod.fromJson(Map<String, dynamic> json) {
    return PayrollDisbursementPayPeriod(
      id: _asInt(json['id']),
      periodName: _asString(json['period_name']),
      startDate: _asDate(json['start_date']),
      endDate: _asDate(json['end_date']),
    );
  }
}

class PayrollDisbursementStaticUtils {
  final List<PayrollDisbursementCompany> companies;

  const PayrollDisbursementStaticUtils({required this.companies});

  factory PayrollDisbursementStaticUtils.fromJson(Map<String, dynamic> json) {
    return PayrollDisbursementStaticUtils(
      companies: _resultsOf(
        json['companies'],
      ).map(PayrollDisbursementCompany.fromJson).toList(growable: false),
    );
  }
}

/// The company-scoped lists. A list the request did not ask for is `null`.
class PayrollDisbursementScopedUtils {
  final UtilsPaginatedList<PayrollDisbursementLocation>? locations;
  final UtilsPaginatedList<PayrollDisbursementPayPeriod>? payPeriods;

  const PayrollDisbursementScopedUtils({this.locations, this.payPeriods});

  factory PayrollDisbursementScopedUtils.fromJson(Map<String, dynamic> json) {
    return PayrollDisbursementScopedUtils(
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
    );
  }
}

// ── Payroll groups ──────────────────────────────────────────────────────────

/// An active payroll group ("Operators", "Drivers") of `payroll-groups/options/`:
/// a named set of employees to filter the payroll screens by. A working aid only
/// - nothing in calculation, accounting or reports reads it.
class PayrollGroupOption {
  final int id;
  final String name;

  /// How many employees the group holds.
  final int memberCount;

  /// The members' employee primary keys (what a payroll record's `employee`
  /// carries): the run records sheet filters its loaded rows by them.
  final Set<String> employeeIds;

  const PayrollGroupOption({
    required this.id,
    required this.name,
    required this.memberCount,
    this.employeeIds = const {},
  });

  factory PayrollGroupOption.fromJson(Map<String, dynamic> json) {
    final members = json['employee_ids'];
    return PayrollGroupOption(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      name: json['name']?.toString() ?? '',
      memberCount: members is List ? members.length : 0,
      employeeIds: members is List
          ? {for (final m in members) m.toString()}
          : const {},
    );
  }
}

// ── Paging ──────────────────────────────────────────────────────────────────

/// The paging half of a paginated answer (`count`, `total_pages`, ...).
class PayrollPageInfo {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;

  const PayrollPageInfo({
    this.count = 0,
    this.totalPages = 1,
    this.currentPage = 1,
    this.pageSize = 20,
  });

  factory PayrollPageInfo.fromJson(
    Map<String, dynamic> json,
    int fallbackSize,
  ) {
    final results = json['results'];
    final count = _asInt(json['count'], results is List ? results.length : 0);
    return PayrollPageInfo(
      count: count,
      totalPages: _asInt(json['total_pages'], 1).clamp(1, 1 << 30),
      currentPage: _asInt(json['current_page'], 1).clamp(1, 1 << 30),
      pageSize: _asInt(json['page_size'], fallbackSize),
    );
  }
}

// ── Runs ────────────────────────────────────────────────────────────────────

/// A payroll run in the disbursement queue, and — with [canDisburse] and
/// [vouchers] filled in — the run's own page.
class PayrollDisbursementRun {
  final int id;
  final String runName;
  final String status;
  final String statusDisplay;
  final int company;
  final String companyName;
  final int payPeriod;
  final String payPeriodName;
  final DateTime? payPeriodStart;
  final DateTime? payPeriodEnd;
  final List<PayrollDisbursementLocation> locations;
  final DateTime? approvedAt;

  final int recordCount;
  final int paidCount;
  final int partialCount;
  final int unpaidCount;
  final int heldCount;
  final double netTotal;
  final double paidTotal;
  final double outstandingTotal;
  final double heldAmount;
  final double paidPercent;

  /// Only the run's own answer says so; the queue's rows are all approved.
  final bool canDisburse;
  final PayrollRunVouchers? vouchers;

  const PayrollDisbursementRun({
    required this.id,
    required this.runName,
    required this.status,
    required this.statusDisplay,
    required this.company,
    required this.companyName,
    required this.payPeriod,
    required this.payPeriodName,
    this.payPeriodStart,
    this.payPeriodEnd,
    this.locations = const [],
    this.approvedAt,
    this.recordCount = 0,
    this.paidCount = 0,
    this.partialCount = 0,
    this.unpaidCount = 0,
    this.heldCount = 0,
    this.netTotal = 0,
    this.paidTotal = 0,
    this.outstandingTotal = 0,
    this.heldAmount = 0,
    this.paidPercent = 0,
    this.canDisburse = false,
    this.vouchers,
  });

  factory PayrollDisbursementRun.fromJson(Map<String, dynamic> json) {
    final vouchers = json['vouchers'];
    return PayrollDisbursementRun(
      id: _asInt(json['id']),
      runName: _asString(json['run_name']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      company: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      payPeriod: _asInt(json['pay_period']),
      payPeriodName: _asString(json['pay_period_name']),
      payPeriodStart: _asDate(json['pay_period_start']),
      payPeriodEnd: _asDate(json['pay_period_end']),
      locations: _maps(
        json['locations'],
      ).map(PayrollDisbursementLocation.fromJson).toList(growable: false),
      approvedAt: _asDate(json['approved_at']),
      recordCount: _asInt(json['record_count']),
      paidCount: _asInt(json['paid_count']),
      partialCount: _asInt(json['partial_count']),
      unpaidCount: _asInt(json['unpaid_count']),
      heldCount: _asInt(json['held_count']),
      netTotal: _asDouble(json['net_total']),
      paidTotal: _asDouble(json['paid_total']),
      outstandingTotal: _asDouble(json['outstanding_total']),
      heldAmount: _asDouble(json['held_amount']),
      paidPercent: _asDouble(json['paid_percent']),
      canDisburse: _asBool(json['can_disburse']),
      vouchers: vouchers is Map<String, dynamic>
          ? PayrollRunVouchers.fromJson(vouchers)
          : null,
    );
  }

  /// What can be paid today: owed, and not stopped by a hold.
  double get readyAmount {
    final ready = outstandingTotal - heldAmount;
    return ready < 0 ? 0 : ready;
  }

  String get locationSummary {
    final names = [
      for (final l in locations) l.name,
    ].where((n) => n.isNotEmpty);
    final list = names.toList();
    if (list.isEmpty) return '';
    if (list.length <= 2) return list.join(', ');
    return '${list.take(2).join(', ')} +${list.length - 2}';
  }
}

class PayrollRunListPage {
  final List<PayrollDisbursementRun> runs;
  final PayrollPageInfo page;

  const PayrollRunListPage({required this.runs, required this.page});

  factory PayrollRunListPage.fromJson(Map<String, dynamic> json, int pageSize) {
    return PayrollRunListPage(
      runs: _maps(
        json['results'],
      ).map(PayrollDisbursementRun.fromJson).toList(growable: false),
      page: PayrollPageInfo.fromJson(json, pageSize),
    );
  }
}

/// The queue's KPI totals under the current filters.
class PayrollDisbursementSummary {
  final int runCount;
  final int recordCount;
  final double netTotal;
  final double paidTotal;
  final double outstandingTotal;
  final double readyTotal;
  final int readyCount;
  final int partialCount;
  final int heldCount;
  final double heldAmount;
  final int awaitingPostingCount;
  final double awaitingPostingAmount;

  const PayrollDisbursementSummary({
    this.runCount = 0,
    this.recordCount = 0,
    this.netTotal = 0,
    this.paidTotal = 0,
    this.outstandingTotal = 0,
    this.readyTotal = 0,
    this.readyCount = 0,
    this.partialCount = 0,
    this.heldCount = 0,
    this.heldAmount = 0,
    this.awaitingPostingCount = 0,
    this.awaitingPostingAmount = 0,
  });

  factory PayrollDisbursementSummary.fromJson(Map<String, dynamic> json) {
    return PayrollDisbursementSummary(
      runCount: _asInt(json['run_count']),
      recordCount: _asInt(json['record_count']),
      netTotal: _asDouble(json['net_total']),
      paidTotal: _asDouble(json['paid_total']),
      outstandingTotal: _asDouble(json['outstanding_total']),
      readyTotal: _asDouble(json['ready_total']),
      readyCount: _asInt(json['ready_count']),
      partialCount: _asInt(json['partial_count']),
      heldCount: _asInt(json['held_count']),
      heldAmount: _asDouble(json['held_amount']),
      awaitingPostingCount: _asInt(json['awaiting_posting_count']),
      awaitingPostingAmount: _asDouble(json['awaiting_posting_amount']),
    );
  }
}

// ── Vouchers ────────────────────────────────────────────────────────────────

/// One accounting voucher raised for a run: the accrual, or a payment batch.
class PayrollVoucherLink {
  final String voucherNo;
  final String paymentMethod;
  final String status;
  final double amount;
  final DateTime? postedAt;
  final String sourceType;
  final String batchSeq;
  final String lastError;
  final int attempts;

  const PayrollVoucherLink({
    required this.voucherNo,
    required this.paymentMethod,
    required this.status,
    required this.amount,
    this.postedAt,
    required this.sourceType,
    required this.batchSeq,
    required this.lastError,
    required this.attempts,
  });

  factory PayrollVoucherLink.fromJson(Map<String, dynamic> json) {
    return PayrollVoucherLink(
      voucherNo: _asString(json['voucher_no']),
      paymentMethod: _asString(json['payment_method']),
      status: _asString(json['status']),
      amount: _asDouble(json['amount']),
      postedAt: _asDate(json['posted_at']),
      sourceType: _asString(json['source_type']),
      batchSeq: _asString(json['batch_seq']),
      lastError: _asString(json['last_error']),
      attempts: _asInt(json['attempts']),
    );
  }

  bool get isAccrual => batchSeq.isEmpty;
}

class PayrollRunVouchers {
  final PayrollVoucherLink? accrual;
  final List<PayrollVoucherLink> disbursements;
  final double totalPosted;
  final double totalAwaitingPosting;
  final int awaitingPostingCount;
  final bool hasFailure;

  /// Whether the server would re-post something on a retry (a failed accrual;
  /// a failed disbursement is retried by paying its batch again).
  final bool canRetryAny;

  const PayrollRunVouchers({
    this.accrual,
    this.disbursements = const [],
    this.totalPosted = 0,
    this.totalAwaitingPosting = 0,
    this.awaitingPostingCount = 0,
    this.hasFailure = false,
    this.canRetryAny = false,
  });

  factory PayrollRunVouchers.fromJson(Map<String, dynamic> json) {
    final accrual = json['accrual'];
    return PayrollRunVouchers(
      accrual: accrual is Map<String, dynamic>
          ? PayrollVoucherLink.fromJson(accrual)
          : null,
      disbursements: _maps(
        json['disbursements'],
      ).map(PayrollVoucherLink.fromJson).toList(growable: false),
      totalPosted: _asDouble(json['total_posted']),
      totalAwaitingPosting: _asDouble(json['total_awaiting_posting']),
      awaitingPostingCount: _asInt(json['awaiting_posting_count']),
      hasFailure: _asBool(json['has_failure']),
      canRetryAny: _asBool(json['can_retry_any']),
    );
  }

  bool get isEmpty => accrual == null && disbursements.isEmpty;

  /// Vouchers raised for the run: the accrual plus one per payment batch.
  int get raisedCount => (accrual == null ? 0 : 1) + disbursements.length;
}

// ── Records ─────────────────────────────────────────────────────────────────

/// The states a record is listed under (the server's `state` query value).
class PayrollRecordState {
  static const payable = 'payable';
  static const unpaid = 'unpaid';
  static const partial = 'partial';
  static const held = 'held';
  static const paid = 'paid';
  static const all = 'all';

  /// The three ways the To Pay tab narrows who is still owed.
  static const toPayFilters = [payable, unpaid, partial];

  static String toPayLabel(String state) => switch (state) {
    unpaid => 'Not paid yet',
    partial => 'Part-paid',
    _ => 'All owed',
  };
}

/// One employee's salary in a run: owed, paid so far, and any hold.
class PayrollDisbursementRecord {
  final int id;
  final String employeeId;
  final String employeeFullName;
  final String designation;
  final String department;
  final int? locationId;
  final String locationName;
  final double netSalary;
  final double amountPaid;
  final double outstanding;
  final bool isPaid;
  final String paymentStatus;
  final String state;
  final String preferredMethod;
  final String lastPaymentMethod;
  final DateTime? lastPaymentDate;
  final bool onHold;
  final PayrollSalaryHold? hold;
  final String bankName;
  final String branchName;
  final String accountNumber;

  /// The vouchers this salary was paid against, oldest first: one per batch,
  /// so a salary paid in parts lists each. Reversed payments are left out.
  final List<SalaryAdvanceVoucher> vouchers;

  const PayrollDisbursementRecord({
    required this.id,
    required this.employeeId,
    required this.employeeFullName,
    this.designation = '',
    this.department = '',
    this.locationId,
    this.locationName = '',
    this.netSalary = 0,
    this.amountPaid = 0,
    this.outstanding = 0,
    this.isPaid = false,
    this.paymentStatus = 'UNPAID',
    this.state = '',
    this.preferredMethod = '',
    this.lastPaymentMethod = '',
    this.lastPaymentDate,
    this.onHold = false,
    this.hold,
    this.bankName = '',
    this.branchName = '',
    this.accountNumber = '',
    this.vouchers = const [],
  });

  factory PayrollDisbursementRecord.fromJson(Map<String, dynamic> json) {
    final hold = json['hold'];
    return PayrollDisbursementRecord(
      id: _asInt(json['id']),
      employeeId: _asString(json['employee_id']),
      employeeFullName: _asString(json['employee_full_name']),
      designation: _asString(json['designation']),
      department: _asString(json['department']),
      locationId: _asIntOrNull(json['location_id']),
      locationName: _asString(json['location_name']),
      netSalary: _asDouble(json['net_salary']),
      amountPaid: _asDouble(json['amount_paid']),
      outstanding: _asDouble(json['outstanding']),
      isPaid: _asBool(json['is_paid']),
      paymentStatus: _asString(json['payment_status']).isEmpty
          ? 'UNPAID'
          : _asString(json['payment_status']),
      state: _asString(json['state']),
      preferredMethod: _asString(json['preferred_method']),
      lastPaymentMethod: _asString(json['last_payment_method']),
      lastPaymentDate: _asDate(json['last_payment_date']),
      onHold: _asBool(json['on_hold']),
      hold: hold is Map<String, dynamic>
          ? PayrollSalaryHold.fromJson(hold)
          : null,
      bankName: _asString(json['bank_name']),
      branchName: _asString(json['branch_name']),
      accountNumber: _asString(json['account_number']),
      vouchers: [
        for (final voucher in _maps(json['vouchers']))
          ?SalaryAdvanceVoucher.tryParse(voucher),
      ],
    );
  }

  bool get isPartial => !isPaid && amountPaid > 0;

  /// Payable: owed something and not stopped by a hold.
  bool get isPayable => !isPaid && !onHold;

  bool get hasBankAccount => accountNumber.isNotEmpty || bankName.isNotEmpty;

  /// The method the salary was last paid by, else the one on file.
  String get methodValue =>
      lastPaymentMethod.isNotEmpty ? lastPaymentMethod : preferredMethod;
}

/// A page of records (or the whole filtered run, when no page was asked for),
/// with the whole run's size per state.
class PayrollRecordsPage {
  final List<PayrollDisbursementRecord> records;
  final PayrollPageInfo page;
  final Map<String, int> counts;

  const PayrollRecordsPage({
    required this.records,
    required this.page,
    this.counts = const {},
  });

  factory PayrollRecordsPage.fromJson(Map<String, dynamic> json, int pageSize) {
    final rawCounts = json['counts'];
    return PayrollRecordsPage(
      records: _maps(
        json['results'],
      ).map(PayrollDisbursementRecord.fromJson).toList(growable: false),
      page: PayrollPageInfo.fromJson(json, pageSize),
      counts: rawCounts is Map
          ? {
              for (final e in rawCounts.entries)
                e.key.toString(): _asInt(e.value),
            }
          : const {},
    );
  }
}

// ── Payments ────────────────────────────────────────────────────────────────

class PayrollPaymentVoucher {
  final String voucherNo;
  final String status;

  const PayrollPaymentVoucher({required this.voucherNo, required this.status});
}

/// One payment against one record: an employee's share of one batch.
class PayrollDisbursementPayment {
  final int id;
  final String employeeId;
  final String employeeFullName;
  final double amount;
  final DateTime? paymentDate;
  final String paymentMethod;
  final String batchSeq;
  final String status;
  final bool isFinal;
  final bool isBackfilled;
  final String adviceReference;
  final String paidByName;
  final PayrollPaymentVoucher? voucher;

  const PayrollDisbursementPayment({
    required this.id,
    required this.employeeId,
    required this.employeeFullName,
    required this.amount,
    this.paymentDate,
    this.paymentMethod = '',
    this.batchSeq = '',
    this.status = '',
    this.isFinal = false,
    this.isBackfilled = false,
    this.adviceReference = '',
    this.paidByName = '',
    this.voucher,
  });

  factory PayrollDisbursementPayment.fromJson(Map<String, dynamic> json) {
    final advice = json['bank_advice'];
    final paidBy = json['paid_by'];
    final voucher = json['voucher'];
    return PayrollDisbursementPayment(
      id: _asInt(json['id']),
      employeeId: _asString(json['employee_id']),
      employeeFullName: _asString(json['employee_full_name']),
      amount: _asDouble(json['amount']),
      paymentDate: _asDate(json['payment_date']),
      paymentMethod: _asString(json['payment_method']),
      batchSeq: _asString(json['batch_seq']),
      status: _asString(json['status']),
      isFinal: _asBool(json['is_final']),
      isBackfilled: _asBool(json['is_backfilled']),
      adviceReference: advice is Map<String, dynamic>
          ? _asString(advice['reference_no'])
          : '',
      paidByName: paidBy is Map<String, dynamic>
          ? _asString(paidBy['name'])
          : '',
      voucher: voucher is Map<String, dynamic>
          ? PayrollPaymentVoucher(
              voucherNo: _asString(voucher['voucher_no']),
              status: _asString(voucher['status']),
            )
          : null,
    );
  }

  bool get isReversed => status == 'REVERSED';
}

class PayrollPaymentsPage {
  final List<PayrollDisbursementPayment> payments;
  final PayrollPageInfo page;

  const PayrollPaymentsPage({required this.payments, required this.page});

  factory PayrollPaymentsPage.fromJson(
    Map<String, dynamic> json,
    int pageSize,
  ) {
    return PayrollPaymentsPage(
      payments: _maps(
        json['results'],
      ).map(PayrollDisbursementPayment.fromJson).toList(growable: false),
      page: PayrollPageInfo.fromJson(json, pageSize),
    );
  }
}

// ── Holds ───────────────────────────────────────────────────────────────────

class PayrollHoldStatus {
  static const active = 'ACTIVE';
  static const released = 'RELEASED';
}

/// A salary held back, and (once released) who released it and why.
class PayrollSalaryHold {
  final int id;
  final String employeeId;
  final String employeeFullName;
  final String status;
  final String category;
  final String categoryDisplay;
  final String reason;
  final String heldByName;
  final DateTime? heldAt;
  final String releasedByName;
  final DateTime? releasedAt;
  final String releaseNote;

  /// Only the hold register carries these.
  final int? payrollRun;
  final String runName;
  final String payPeriodName;
  final double? outstanding;

  const PayrollSalaryHold({
    required this.id,
    required this.employeeId,
    this.employeeFullName = '',
    required this.status,
    this.category = '',
    this.categoryDisplay = '',
    this.reason = '',
    this.heldByName = '',
    this.heldAt,
    this.releasedByName = '',
    this.releasedAt,
    this.releaseNote = '',
    this.payrollRun,
    this.runName = '',
    this.payPeriodName = '',
    this.outstanding,
  });

  factory PayrollSalaryHold.fromJson(Map<String, dynamic> json) {
    String person(dynamic v) =>
        v is Map<String, dynamic> ? _asString(v['name']) : '';
    return PayrollSalaryHold(
      id: _asInt(json['id']),
      employeeId: _asString(json['employee_id']),
      employeeFullName: _asString(json['employee_full_name']),
      status: _asString(json['status']),
      category: _asString(json['category']),
      categoryDisplay: _asString(json['category_display']),
      reason: _asString(json['reason']),
      heldByName: person(json['held_by']),
      heldAt: _asDate(json['held_at']),
      releasedByName: person(json['released_by']),
      releasedAt: _asDate(json['released_at']),
      releaseNote: _asString(json['release_note']),
      payrollRun: _asIntOrNull(json['payroll_run']),
      runName: _asString(json['run_name']),
      payPeriodName: _asString(json['pay_period_name']),
      outstanding: json['outstanding'] == null
          ? null
          : _asDouble(json['outstanding']),
    );
  }

  bool get isActive => status == PayrollHoldStatus.active;
}

class PayrollHoldsPage {
  final List<PayrollSalaryHold> holds;
  final PayrollPageInfo page;

  const PayrollHoldsPage({required this.holds, required this.page});

  factory PayrollHoldsPage.fromJson(dynamic json, int pageSize) {
    if (json is List) {
      final holds = _maps(json).map(PayrollSalaryHold.fromJson).toList();
      return PayrollHoldsPage(
        holds: holds,
        page: PayrollPageInfo(count: holds.length, pageSize: pageSize),
      );
    }
    final map = json is Map<String, dynamic> ? json : <String, dynamic>{};
    return PayrollHoldsPage(
      holds: _maps(
        map['results'],
      ).map(PayrollSalaryHold.fromJson).toList(growable: false),
      page: PayrollPageInfo.fromJson(map, pageSize),
    );
  }
}

class PayrollHoldCategory {
  final String value;
  final String label;

  const PayrollHoldCategory({required this.value, required this.label});

  factory PayrollHoldCategory.fromJson(Map<String, dynamic> json) {
    return PayrollHoldCategory(
      value: _asString(json['value']),
      label: _asString(json['label']),
    );
  }
}

// ── Bank advice (read only) ─────────────────────────────────────────────────

class PayrollBankAdvice {
  final int id;
  final String referenceNo;
  final String status;
  final String statusDisplay;
  final DateTime? adviceDate;
  final String bankName;
  final String branchName;
  final double totalAmount;
  final int employeeCount;
  final String locationNames;

  /// The payment batch this letter was paid against, once it has been.
  final String disbursementBatchSeq;

  /// When it was raised — only used to list the latest letter first.
  final DateTime? createdAt;

  const PayrollBankAdvice({
    required this.id,
    required this.referenceNo,
    required this.status,
    required this.statusDisplay,
    this.adviceDate,
    this.bankName = '',
    this.branchName = '',
    this.totalAmount = 0,
    this.employeeCount = 0,
    this.locationNames = '',
    this.disbursementBatchSeq = '',
    this.createdAt,
  });

  factory PayrollBankAdvice.fromJson(Map<String, dynamic> json) {
    final locations = json['location_names'];
    return PayrollBankAdvice(
      id: _asInt(json['id']),
      referenceNo: _asString(json['reference_no']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      adviceDate: _asDate(json['advice_date']),
      bankName: _asString(json['bank_name']),
      branchName: _asString(json['branch_name']),
      totalAmount: _asDouble(json['total_amount']),
      employeeCount: _asInt(json['employee_count']),
      locationNames: locations is List
          ? locations.map((e) => e.toString()).join(', ')
          : _asString(locations),
      disbursementBatchSeq: _asString(json['disbursement_batch_seq']),
      createdAt: _asDate(json['created_at']),
    );
  }

  bool get isIssued => status == 'ISSUED';

  bool get isDraft => status == 'DRAFT';

  /// A batch may be paid against an issued letter, or a draft: the batch that
  /// pays a draft issues it in the same transaction (`issue_bank_advice`), so a
  /// refused batch leaves it a draft. A disbursed letter is settled and a
  /// cancelled one was never sent.
  bool get isAttachable => isIssued || isDraft;

  /// `ADV/2026/0001 (Draft) — 3 employee(s) · 30,000.00`, for the picker.
  String optionLabel(String Function(double) money) =>
      '$referenceNo${isDraft ? ' (Draft)' : ''} — $employeeCount '
      'employee(s) · ${money(totalAmount)}';
}

/// One line of an advice: who the bank was told to pay, and how much.
///
/// A letter paid across several batches pays each line once in total, so the
/// server also reports how much of the line has gone out under this letter
/// ([amountPaid]), what is left ([remaining]) and whether anything is
/// ([settled]). A server that does not report progress leaves the three
/// `null`, and the line is then its whole [amount].
class PayrollBankAdviceLine {
  final String employeeId;
  final String employeeName;
  final double amount;
  final String projectCode;
  final double? amountPaid;
  final double? remaining;
  final bool? settled;

  const PayrollBankAdviceLine({
    required this.employeeId,
    required this.employeeName,
    required this.amount,
    this.projectCode = '',
    this.amountPaid,
    this.remaining,
    this.settled,
  });

  factory PayrollBankAdviceLine.fromJson(Map<String, dynamic> json) {
    return PayrollBankAdviceLine(
      employeeId: _asString(json['employee']),
      employeeName: _asString(json['employee_name']),
      amount: _asDouble(json['amount']),
      projectCode: _asString(json['project_code']),
      amountPaid: json['amount_paid'] == null
          ? null
          : _asDouble(json['amount_paid']),
      remaining: json['remaining'] == null
          ? null
          : _asDouble(json['remaining']),
      settled: json['settled'] is bool ? json['settled'] as bool : null,
    );
  }

  /// What a batch against this letter pays the line's employee now: what is
  /// left once earlier batches under the same letter are counted.
  double get payableAmount {
    final value = remaining ?? amount;
    return value < 0 ? 0 : value;
  }

  /// Nothing left to pay under this letter.
  bool get isSettled =>
      settled == true || (remaining != null && payableAmount <= 0);
}

/// One free page (leaf) of a cheque book, as `erp-cheque-leaves/` lists them.
class PayrollChequeLeaf {
  final String id;

  /// The page number as printed on it — what a person recognises.
  final String label;
  final int? numericNumber;

  const PayrollChequeLeaf({
    required this.id,
    required this.label,
    this.numericNumber,
  });

  factory PayrollChequeLeaf.fromJson(Map<String, dynamic> json) {
    return PayrollChequeLeaf(
      id: _asString(json['id']),
      label: _asString(json['cheque_page_number']),
      numericNumber: _asIntOrNull(json['numeric_number']),
    );
  }
}

// ── ERP readiness ───────────────────────────────────────────────────────────

/// Whether ERP can take a posting for the company (`erp-accounting-status/`).
/// An unreadable answer leaves [ready] unknown rather than blocking payment:
/// the server refuses an unpayable batch itself, with the reason.
class PayrollErpReadiness {
  final bool? disbursementReady;
  final List<String> blockers;

  const PayrollErpReadiness({this.disbursementReady, this.blockers = const []});

  factory PayrollErpReadiness.fromJson(Map<String, dynamic> json) {
    final ready = json['disbursement_ready'];
    final blockers = json['disbursement_blockers'];
    return PayrollErpReadiness(
      disbursementReady: ready is bool ? ready : null,
      blockers: blockers is List
          ? blockers.map((e) => e.toString()).toList(growable: false)
          : const [],
    );
  }

  bool get blocksPayment => disbursementReady == false;
}

// ── Writes ──────────────────────────────────────────────────────────────────

/// The answer to a disbursement: who was paid in full, who in part, and who
/// was left out because their salary is held.
class PayrollDisburseResult {
  final String message;
  final String runStatus;
  final List<String> paid;
  final List<String> partPaid;
  final List<String> skippedOnHold;

  const PayrollDisburseResult({
    required this.message,
    required this.runStatus,
    this.paid = const [],
    this.partPaid = const [],
    this.skippedOnHold = const [],
  });

  factory PayrollDisburseResult.fromJson(Map<String, dynamic> json) {
    List<String> ids(dynamic v) => v is List
        ? v.map((e) => e.toString()).toList(growable: false)
        : const [];
    return PayrollDisburseResult(
      message: _asString(json['message']),
      runStatus: _asString(json['run_status']),
      paid: ids(json['paid']),
      partPaid: ids(json['part_paid']),
      skippedOnHold: ids(json['skipped_on_hold']),
    );
  }

  /// The run has nothing left to pay.
  bool get runIsPaid => runStatus == 'PAID';
}
