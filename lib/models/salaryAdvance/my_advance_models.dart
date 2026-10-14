import 'salary_advance_details_models.dart';

double _asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0;
}

Map<String, dynamic> _asMap(dynamic v) => v is Map<String, dynamic> ? v : {};

List<Map<String, dynamic>> _maps(dynamic raw) =>
    raw is List ? raw.whereType<Map<String, dynamic>>().toList() : const [];

/// One of the signed-in employee's advances, as the portfolio lists it: the
/// summary row every list shows, plus what only some rows carry.
///
/// An active (disbursed, not yet recovered) advance carries its recovery
/// schedule in [periodBreakdown]; a Draft or Pending one carries the `can_*`
/// flags saying what the employee may still do to it.
class MyAdvanceEntry {
  final SalaryAdvanceHistoryEntry summary;

  /// Active advances only; empty otherwise.
  final List<SalaryAdvancePeriodBreakdownRow> periodBreakdown;

  /// Draft / Pending advances only; false otherwise.
  final bool canEdit;
  final bool canSubmit;
  final bool canDelete;

  const MyAdvanceEntry({
    required this.summary,
    this.periodBreakdown = const [],
    this.canEdit = false,
    this.canSubmit = false,
    this.canDelete = false,
  });

  int get id => summary.id;

  /// The next pay period that will recover something from this advance: the
  /// first current or future row with an amount due. Null for an advance that
  /// has no schedule (not paid out yet) or is fully recovered.
  SalaryAdvancePeriodBreakdownRow? get nextDue {
    for (final row in periodBreakdown) {
      if (row.status != 'past' && row.dueValue > 0) return row;
    }
    return null;
  }

  factory MyAdvanceEntry.fromJson(Map<String, dynamic> json) {
    return MyAdvanceEntry(
      summary: SalaryAdvanceHistoryEntry.fromJson(json),
      periodBreakdown: _maps(
        json['period_breakdown'],
      ).map(SalaryAdvancePeriodBreakdownRow.fromJson).toList(growable: false),
      canEdit: json['can_edit'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
    );
  }

  /// The shape the shared recovery-schedule tab renders. The portfolio row has
  /// no `reason` and calls the recovered figure `recovered_amount`.
  SalaryAdvanceCurrentAdvanceStats toScheduleStats() {
    return SalaryAdvanceCurrentAdvanceStats(
      id: summary.id,
      advanceAmount: summary.advanceAmount,
      advanceDate: summary.advanceDate,
      recoveryInstallments: summary.recoveryInstallments,
      installmentAmount: summary.installmentAmount,
      totalRecovered: summary.recoveredAmount,
      remainingBalance: summary.remainingBalance,
      status: summary.status,
      reason: '',
      periodBreakdown: periodBreakdown,
    );
  }
}

/// What comes out of the employee's next payslip across all their advances.
class MyAdvanceNextDeduction {
  final int? payPeriodId;
  final String? payPeriodName;
  final String totalDue;

  const MyAdvanceNextDeduction({
    required this.payPeriodId,
    required this.payPeriodName,
    required this.totalDue,
  });

  double get totalDueValue => _asDouble(totalDue);

  factory MyAdvanceNextDeduction.fromJson(Map<String, dynamic> json) {
    final periodId = json['pay_period_id'];
    final name = json['pay_period_name']?.toString();
    return MyAdvanceNextDeduction(
      payPeriodId: periodId == null ? null : int.tryParse(periodId.toString()),
      payPeriodName: name == null || name.isEmpty ? null : name,
      totalDue: json['total_due']?.toString() ?? '0',
    );
  }
}

/// `GET salary-advances/employee/my-portfolio/` — everything the My Advances
/// screen shows, in one response: lifetime totals, the next deduction and the
/// employee's advances split by where they stand.
class MyAdvancePortfolio {
  final SalaryAdvanceStatsEmployee employee;
  final SalaryAdvanceLifetimeSummary summary;

  /// Disbursed and still being recovered, each with its recovery schedule.
  final List<MyAdvanceEntry> active;

  /// Draft or awaiting approval.
  final List<MyAdvanceEntry> pending;

  /// Recovered, rejected or cancelled.
  final List<MyAdvanceEntry> history;
  final MyAdvanceNextDeduction nextDeduction;

  const MyAdvancePortfolio({
    required this.employee,
    required this.summary,
    required this.active,
    required this.pending,
    required this.history,
    required this.nextDeduction,
  });

  /// The company the employee works for — what scopes their pay-period lookup.
  int? get companyId => employee.companyId;

  /// The advance with [id], from whichever section holds it.
  MyAdvanceEntry? find(int id) {
    for (final section in [active, pending, history]) {
      for (final entry in section) {
        if (entry.id == id) return entry;
      }
    }
    return null;
  }

  factory MyAdvancePortfolio.fromJson(Map<String, dynamic> json) {
    List<MyAdvanceEntry> entries(String key) =>
        _maps(json[key]).map(MyAdvanceEntry.fromJson).toList(growable: false);

    return MyAdvancePortfolio(
      employee: SalaryAdvanceStatsEmployee.fromJson(_asMap(json['employee'])),
      summary: SalaryAdvanceLifetimeSummary.fromJson(_asMap(json['summary'])),
      active: entries('active'),
      pending: entries('pending'),
      history: entries('history'),
      nextDeduction: MyAdvanceNextDeduction.fromJson(
        _asMap(json['next_deduction']),
      ),
    );
  }
}
