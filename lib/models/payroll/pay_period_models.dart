/// Models of the Pay Period feature (`pay-period`, service_payroll): the list
/// and detail rows, the utils response, and the dashboard the details page is
/// built from.
library;

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Money arrives as a string (`"40000.00"` — DRF writes a `Decimal` that way,
/// and the dashboard's `_money` helper too); a plain number is accepted too.
double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

double? _asDoubleOrNull(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

String _asString(dynamic v, [String fallback = '']) =>
    v == null ? fallback : v.toString();

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

List<Map<String, dynamic>> _asMaps(dynamic v) {
  if (v is! List) return const [];
  return v.whereType<Map<String, dynamic>>().toList(growable: false);
}

Map<String, dynamic> _asMap(dynamic v) =>
    v is Map<String, dynamic> ? v : const <String, dynamic>{};

// ── Status ────────────────────────────────────────────────────────────────────

/// A pay period's `status`. The four values are the model's `STATUS_CHOICES`;
/// the labels the utils endpoint sends win, these are the fallback.
abstract final class PayPeriodStatus {
  static const String open = 'OPEN';
  static const String processing = 'PROCESSING';
  static const String closed = 'CLOSED';
  static const String finalized = 'FINALIZED';

  static const Map<String, String> _labels = {
    open: 'Open',
    processing: 'Processing',
    closed: 'Closed',
    finalized: 'Finalized',
  };

  static String labelOf(String status) {
    final known = _labels[status];
    if (known != null) return known;
    if (status.isEmpty) return '—';
    // `SOMETHING_NEW` → "Something New".
    return status
        .split('_')
        .where((word) => word.isNotEmpty)
        .map(
          (word) =>
              '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ');
  }
}

class PayPeriodStatusOption {
  final String value;
  final String label;

  const PayPeriodStatusOption(this.value, this.label);

  /// The fallback list, used until (or if) the utils endpoint answers.
  static const List<PayPeriodStatusOption> defaults = [
    PayPeriodStatusOption(PayPeriodStatus.open, 'Open'),
    PayPeriodStatusOption(PayPeriodStatus.processing, 'Processing'),
    PayPeriodStatusOption(PayPeriodStatus.closed, 'Closed'),
    PayPeriodStatusOption(PayPeriodStatus.finalized, 'Finalized'),
  ];
}

// ── Utils ─────────────────────────────────────────────────────────────────────

/// A company as it appears in the pay period utils `companies` list.
class PayPeriodCompany {
  final int id;
  final String name;
  final String? shortName;

  const PayPeriodCompany({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory PayPeriodCompany.fromJson(Map<String, dynamic> json) {
    return PayPeriodCompany(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: json['short_name']?.toString(),
    );
  }
}

/// `GET pay-periods/utils/?static=true`: the companies the user may use and the
/// status choices (`{"OPEN": "Open", …}`).
class PayPeriodUtils {
  final List<PayPeriodCompany> companies;
  final List<PayPeriodStatusOption> statuses;

  const PayPeriodUtils({required this.companies, required this.statuses});

  factory PayPeriodUtils.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['status'];
    final statuses = rawStatus is Map
        ? [
            for (final entry in rawStatus.entries)
              PayPeriodStatusOption(
                entry.key.toString(),
                _asString(entry.value),
              ),
          ]
        : <PayPeriodStatusOption>[];
    return PayPeriodUtils(
      companies: _asMaps(
        json['companies'],
      ).map(PayPeriodCompany.fromJson).toList(growable: false),
      statuses: statuses.isEmpty ? PayPeriodStatusOption.defaults : statuses,
    );
  }
}

// ── List / detail ─────────────────────────────────────────────────────────────

/// A pay period as `pay-periods/fetch/` sends it. The edit form is seeded from
/// it (it carries every editable field), so the list needs no detail call.
class PayPeriodModel {
  final int id;
  final int companyId;
  final String companyName;
  final String companyShortName;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? paymentDate;
  final String status;
  final int daysCount;

  /// The server's verdict: a period that is processing, closed or finalized can
  /// no longer be deleted.
  final bool canDelete;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PayPeriodModel({
    required this.id,
    required this.companyId,
    required this.periodName,
    required this.status,
    this.companyName = '',
    this.companyShortName = '',
    this.startDate,
    this.endDate,
    this.paymentDate,
    this.daysCount = 0,
    this.canDelete = true,
    this.createdAt,
    this.updatedAt,
  });

  String get statusLabel => PayPeriodStatus.labelOf(status);

  factory PayPeriodModel.fromJson(Map<String, dynamic> json) {
    return PayPeriodModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      companyShortName: _asString(json['company_short_name']),
      periodName: _asString(json['period_name']),
      startDate: _asDate(json['start_date']),
      endDate: _asDate(json['end_date']),
      paymentDate: _asDate(json['payment_date']),
      status: _asString(json['status']),
      daysCount: _asInt(json['days_count']),
      canDelete: json['can_delete'] as bool? ?? true,
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }
}

class PayPeriodListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<PayPeriodModel> results;

  const PayPeriodListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory PayPeriodListResponse.fromJson(Map<String, dynamic> json) {
    return PayPeriodListResponse(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: _asMaps(
        json['results'],
      ).map(PayPeriodModel.fromJson).toList(growable: false),
    );
  }
}

/// `pay-periods/{pk}/fetch-pay-period/` — the full serializer, which adds the
/// two payroll dates the list leaves out (and lacks the list's `days_count`, so
/// [daysCount] is worked out from the dates).
class PayPeriodDetail {
  final int id;
  final int companyId;
  final String companyName;
  final String companyShortName;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? paymentDate;
  final String status;
  final DateTime? payrollProcessedDate;
  final DateTime? payrollFinalizedDate;
  final bool canDelete;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PayPeriodDetail({
    required this.id,
    required this.companyId,
    required this.periodName,
    required this.status,
    this.companyName = '',
    this.companyShortName = '',
    this.startDate,
    this.endDate,
    this.paymentDate,
    this.payrollProcessedDate,
    this.payrollFinalizedDate,
    this.canDelete = true,
    this.createdAt,
    this.updatedAt,
  });

  String get statusLabel => PayPeriodStatus.labelOf(status);

  /// Days from start to end, both included — the list serializer's own rule.
  int? get daysCount {
    final start = startDate;
    final end = endDate;
    if (start == null || end == null) return null;
    return DateTime.utc(
          end.year,
          end.month,
          end.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
        1;
  }

  factory PayPeriodDetail.fromJson(Map<String, dynamic> json) {
    return PayPeriodDetail(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      companyShortName: _asString(json['company_short_name']),
      periodName: _asString(json['period_name']),
      startDate: _asDate(json['start_date']),
      endDate: _asDate(json['end_date']),
      paymentDate: _asDate(json['payment_date']),
      status: _asString(json['status']),
      payrollProcessedDate: _asDate(json['payroll_processed_date']),
      payrollFinalizedDate: _asDate(json['payroll_finalized_date']),
      canDelete: json['can_delete'] as bool? ?? true,
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }
}

// ── Write results ─────────────────────────────────────────────────────────────

/// `POST generate-periods/` → `{message, periods: […]}`. Periods that would
/// overlap an existing one are skipped by the server without a word, so
/// [createdCount] can be fewer than asked for (or none).
class PayPeriodGenerateResult {
  final String message;
  final int createdCount;

  const PayPeriodGenerateResult({
    required this.message,
    required this.createdCount,
  });

  factory PayPeriodGenerateResult.fromJson(Map<String, dynamic> json) {
    final periods = json['periods'];
    return PayPeriodGenerateResult(
      message: _asString(json['message']),
      createdCount: periods is List ? periods.length : 0,
    );
  }
}

/// `PATCH bulk-status-update/` → `{message, updated_periods: […]}`.
class PayPeriodBulkStatusResult {
  final String message;
  final int updatedCount;

  const PayPeriodBulkStatusResult({
    required this.message,
    required this.updatedCount,
  });

  factory PayPeriodBulkStatusResult.fromJson(Map<String, dynamic> json) {
    final updated = json['updated_periods'];
    return PayPeriodBulkStatusResult(
      message: _asString(json['message']),
      updatedCount: updated is List ? updated.length : 0,
    );
  }
}

/// What `{pk}/history/` says about the record itself: just the model name and
/// id (the caller already has the period's name).
class PayPeriodHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const PayPeriodHistoryByIdData({this.modelName, this.recordId});

  factory PayPeriodHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return PayPeriodHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}

// ── Dashboard (the details page) ─────────────────────────────────────────────

/// The period's own facts, as the dashboard repeats them.
class PayPeriodDashboardPeriod {
  final int id;
  final String name;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? paymentDate;
  final String status;
  final String statusVariant;
  final DateTime? payrollProcessedDate;
  final DateTime? payrollFinalizedDate;
  final int companyId;
  final String companyName;

  const PayPeriodDashboardPeriod({
    required this.id,
    required this.name,
    required this.status,
    this.statusVariant = 'secondary',
    this.startDate,
    this.endDate,
    this.paymentDate,
    this.payrollProcessedDate,
    this.payrollFinalizedDate,
    this.companyId = 0,
    this.companyName = '',
  });

  String get statusLabel => PayPeriodStatus.labelOf(status);

  factory PayPeriodDashboardPeriod.fromJson(Map<String, dynamic> json) {
    final company = _asMap(json['company']);
    return PayPeriodDashboardPeriod(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      startDate: _asDate(json['start_date']),
      endDate: _asDate(json['end_date']),
      paymentDate: _asDate(json['payment_date']),
      status: _asString(json['status']),
      statusVariant: _asString(json['status_variant'], 'secondary'),
      payrollProcessedDate: _asDate(json['payroll_processed_date']),
      payrollFinalizedDate: _asDate(json['payroll_finalized_date']),
      companyId: _asInt(company['id']),
      companyName: _asString(company['name']),
    );
  }
}

/// The six figures of the KPI band, plus the ones the alert chips use. A
/// cancelled run's records are left out of every total, server-side.
class PayPeriodKpis {
  final int employeeCount;
  final int runCount;
  final double grossPay;
  final double totalDeductions;
  final double netPay;
  final int paidCount;
  final double paidAmount;
  final int unpaidCount;
  final double unpaidAmount;

  /// Percent of the net salary that has left; `null` when there is none yet.
  final double? disbursementRate;

  /// Arrears raised by this period vs. collected against earlier ones.
  final double outstandingRaised;
  final double outstandingRecovered;

  const PayPeriodKpis({
    this.employeeCount = 0,
    this.runCount = 0,
    this.grossPay = 0,
    this.totalDeductions = 0,
    this.netPay = 0,
    this.paidCount = 0,
    this.paidAmount = 0,
    this.unpaidCount = 0,
    this.unpaidAmount = 0,
    this.disbursementRate,
    this.outstandingRaised = 0,
    this.outstandingRecovered = 0,
  });

  factory PayPeriodKpis.fromJson(Map<String, dynamic> json) {
    return PayPeriodKpis(
      employeeCount: _asInt(json['employee_count']),
      runCount: _asInt(json['run_count']),
      grossPay: _asDouble(json['gross_pay']),
      totalDeductions: _asDouble(json['total_deductions']),
      netPay: _asDouble(json['net_pay']),
      paidCount: _asInt(json['paid_count']),
      paidAmount: _asDouble(json['paid_amount']),
      unpaidCount: _asInt(json['unpaid_count']),
      unpaidAmount: _asDouble(json['unpaid_amount']),
      disbursementRate: _asDoubleOrNull(json['disbursement_rate']),
      outstandingRaised: _asDouble(json['outstanding_raised']),
      outstandingRecovered: _asDouble(json['outstanding_recovered']),
    );
  }
}

class PayPeriodRunLocation {
  final int id;
  final String name;
  final String? shortName;

  const PayPeriodRunLocation({
    required this.id,
    required this.name,
    this.shortName,
  });

  /// The short name when there is one, as the web's Runs table prints it.
  String get label =>
      (shortName == null || shortName!.isEmpty) ? name : shortName!;

  factory PayPeriodRunLocation.fromJson(Map<String, dynamic> json) {
    return PayPeriodRunLocation(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: json['short_name']?.toString(),
    );
  }
}

/// One payroll run of the period. `can_*` flags the server also sends are for
/// the run's own page (not in the app yet), so they are not read here.
class PayPeriodRun {
  final int id;
  final String runName;
  final String status;
  final String statusVariant;
  final List<PayPeriodRunLocation> locations;
  final int totalEmployees;
  final double totalGrossPay;
  final double totalDeductions;
  final double totalNetPay;

  const PayPeriodRun({
    required this.id,
    required this.runName,
    required this.status,
    this.statusVariant = 'secondary',
    this.locations = const [],
    this.totalEmployees = 0,
    this.totalGrossPay = 0,
    this.totalDeductions = 0,
    this.totalNetPay = 0,
  });

  /// "HO, Plant 2" — or "—" for a run that covers no location.
  String get locationsLabel =>
      locations.isEmpty ? '—' : locations.map((l) => l.label).join(', ');

  factory PayPeriodRun.fromJson(Map<String, dynamic> json) {
    return PayPeriodRun(
      id: _asInt(json['id']),
      runName: _asString(json['run_name']),
      status: _asString(json['status']),
      statusVariant: _asString(json['status_variant'], 'secondary'),
      locations: _asMaps(
        json['locations'],
      ).map(PayPeriodRunLocation.fromJson).toList(growable: false),
      totalEmployees: _asInt(json['total_employees']),
      totalGrossPay: _asDouble(json['total_gross_pay']),
      totalDeductions: _asDouble(json['total_deductions']),
      totalNetPay: _asDouble(json['total_net_pay']),
    );
  }
}

/// A `{label, value}` pair (an earnings component, a deduction line).
class PayPeriodAmountRow {
  final String label;
  final double value;

  const PayPeriodAmountRow({required this.label, required this.value});

  factory PayPeriodAmountRow.fromJson(Map<String, dynamic> json) {
    return PayPeriodAmountRow(
      label: _asString(json['label']),
      value: _asDouble(json['value']),
    );
  }
}

/// One family of deductions (attendance, tax, loan recovery …), in the order
/// payroll applies them — which decides who goes short when pay cannot cover
/// everything.
class PayPeriodDeductionFamily {
  final String family;
  final String label;
  final double total;

  /// The family's biggest lines (at most ten, largest first).
  final List<PayPeriodAmountRow> items;

  const PayPeriodDeductionFamily({
    required this.family,
    required this.label,
    required this.total,
    this.items = const [],
  });

  factory PayPeriodDeductionFamily.fromJson(Map<String, dynamic> json) {
    return PayPeriodDeductionFamily(
      family: _asString(json['family']),
      label: _asString(json['label']),
      total: _asDouble(json['total']),
      items: _asMaps(
        json['items'],
      ).map(PayPeriodAmountRow.fromJson).toList(growable: false),
    );
  }
}

/// Net pay of one location or department (`by_location` / `by_department`).
class PayPeriodBreakdownRow {
  final String label;
  final int count;
  final double value;
  final double gross;

  const PayPeriodBreakdownRow({
    required this.label,
    this.count = 0,
    this.value = 0,
    this.gross = 0,
  });

  factory PayPeriodBreakdownRow.fromJson(Map<String, dynamic> json) {
    return PayPeriodBreakdownRow(
      label: _asString(json['label']),
      count: _asInt(json['count']),
      value: _asDouble(json['value']),
      gross: _asDouble(json['gross']),
    );
  }
}

/// Paid vs unpaid, per location: which batch still has to be sent.
class PayPeriodDisbursementRow {
  final String label;
  final int paid;
  final int unpaid;
  final double paidAmount;
  final double unpaidAmount;

  const PayPeriodDisbursementRow({
    required this.label,
    this.paid = 0,
    this.unpaid = 0,
    this.paidAmount = 0,
    this.unpaidAmount = 0,
  });

  factory PayPeriodDisbursementRow.fromJson(Map<String, dynamic> json) {
    return PayPeriodDisbursementRow(
      label: _asString(json['label']),
      paid: _asInt(json['paid']),
      unpaid: _asInt(json['unpaid']),
      paidAmount: _asDouble(json['paid_amount']),
      unpaidAmount: _asDouble(json['unpaid_amount']),
    );
  }
}

/// What the period is scheduled to recover, from the forecast reports' maths.
class PayPeriodRecovery {
  final double loanDue;
  final int loanCount;
  final double advanceDue;
  final int advanceCount;

  const PayPeriodRecovery({
    this.loanDue = 0,
    this.loanCount = 0,
    this.advanceDue = 0,
    this.advanceCount = 0,
  });

  factory PayPeriodRecovery.fromJson(Map<String, dynamic> json) {
    return PayPeriodRecovery(
      loanDue: _asDouble(json['loan_due']),
      loanCount: _asInt(json['loan_count']),
      advanceDue: _asDouble(json['advance_due']),
      advanceCount: _asInt(json['advance_count']),
    );
  }
}

/// Something that needs attention, phrased as something to do. `level` is
/// `danger`, `warning` or `info`.
class PayPeriodAlert {
  final String level;
  final String message;
  final String action;

  const PayPeriodAlert({
    required this.level,
    required this.message,
    this.action = '',
  });

  bool get isUrgent => level == 'danger';

  factory PayPeriodAlert.fromJson(Map<String, dynamic> json) {
    return PayPeriodAlert(
      level: _asString(json['level'], 'info'),
      message: _asString(json['message']),
      action: _asString(json['action']),
    );
  }
}

/// `GET pay-periods/{pk}/dashboard/` — everything the details page shows, in
/// one call, built from the same maths as the payroll summary and recovery
/// reports.
class PayPeriodDashboard {
  final PayPeriodDashboardPeriod period;
  final DateTime? asOf;
  final PayPeriodKpis kpis;
  final List<PayPeriodRun> runs;
  final List<PayPeriodDeductionFamily> deductions;
  final List<PayPeriodAmountRow> earnings;
  final List<PayPeriodBreakdownRow> byLocation;
  final List<PayPeriodBreakdownRow> byDepartment;
  final List<PayPeriodDisbursementRow> disbursement;
  final PayPeriodRecovery recovery;
  final List<PayPeriodAlert> alerts;

  const PayPeriodDashboard({
    required this.period,
    this.asOf,
    this.kpis = const PayPeriodKpis(),
    this.runs = const [],
    this.deductions = const [],
    this.earnings = const [],
    this.byLocation = const [],
    this.byDepartment = const [],
    this.disbursement = const [],
    this.recovery = const PayPeriodRecovery(),
    this.alerts = const [],
  });

  /// Net pay by run status — the donut. A period holding several runs is
  /// normal; a cancelled run still shows (as its own slice), though the server
  /// leaves its records out of the totals.
  Map<String, ({double value, String variant})> get netPayByRunStatus {
    final buckets = <String, ({double value, String variant})>{};
    for (final run in runs) {
      final current = buckets[run.status];
      buckets[run.status] = (
        value: (current?.value ?? 0) + run.totalNetPay,
        variant: current?.variant ?? run.statusVariant,
      );
    }
    return buckets;
  }

  factory PayPeriodDashboard.fromJson(Map<String, dynamic> json) {
    return PayPeriodDashboard(
      period: PayPeriodDashboardPeriod.fromJson(_asMap(json['pay_period'])),
      asOf: _asDate(json['as_of']),
      kpis: PayPeriodKpis.fromJson(_asMap(json['kpis'])),
      runs: _asMaps(
        json['runs'],
      ).map(PayPeriodRun.fromJson).toList(growable: false),
      deductions: _asMaps(
        json['deductions'],
      ).map(PayPeriodDeductionFamily.fromJson).toList(growable: false),
      earnings: _asMaps(
        json['earnings'],
      ).map(PayPeriodAmountRow.fromJson).toList(growable: false),
      byLocation: _asMaps(
        json['by_location'],
      ).map(PayPeriodBreakdownRow.fromJson).toList(growable: false),
      byDepartment: _asMaps(
        json['by_department'],
      ).map(PayPeriodBreakdownRow.fromJson).toList(growable: false),
      disbursement: _asMaps(
        json['disbursement'],
      ).map(PayPeriodDisbursementRow.fromJson).toList(growable: false),
      recovery: PayPeriodRecovery.fromJson(_asMap(json['recovery'])),
      alerts: _asMaps(
        json['alerts'],
      ).map(PayPeriodAlert.fromJson).toList(growable: false),
    );
  }
}
