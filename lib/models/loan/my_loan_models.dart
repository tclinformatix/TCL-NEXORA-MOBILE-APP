import '../salaryAdvance/salary_advance_details_models.dart';
import 'loan_details_models.dart';

double _asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0;
}

Map<String, dynamic> _asMap(dynamic v) => v is Map<String, dynamic> ? v : {};

List<Map<String, dynamic>> _maps(dynamic raw) =>
    raw is List ? raw.whereType<Map<String, dynamic>>().toList() : const [];

/// One of the signed-in employee's loans, as the portfolio lists it: the
/// summary row every list shows, plus what only some rows carry.
///
/// An active (disbursed, not yet repaid) loan carries its repayment schedule in
/// [periodBreakdown]; a Draft or Pending one carries the `can_*` flags saying
/// what the employee may still do to it.
class MyLoanEntry {
  final LoanHistoryEntry summary;

  /// Active loans only; empty otherwise.
  final List<SalaryAdvancePeriodBreakdownRow> periodBreakdown;

  /// Active loans only: payroll suspended this period's deduction.
  final bool deductionSkipped;

  /// Draft / Pending loans only; false otherwise.
  final bool canEdit;
  final bool canSubmit;
  final bool canDelete;

  const MyLoanEntry({
    required this.summary,
    this.periodBreakdown = const [],
    this.deductionSkipped = false,
    this.canEdit = false,
    this.canSubmit = false,
    this.canDelete = false,
  });

  int get id => summary.id;

  /// The next pay period that will take an installment: the first current or
  /// future row with an amount due. Null for a loan with no schedule (not paid
  /// out yet) or one that is fully repaid.
  SalaryAdvancePeriodBreakdownRow? get nextDue {
    for (final row in periodBreakdown) {
      if (row.status != 'past' && row.status != 'skipped' && row.dueValue > 0) {
        return row;
      }
    }
    return null;
  }

  factory MyLoanEntry.fromJson(Map<String, dynamic> json) {
    return MyLoanEntry(
      summary: LoanHistoryEntry.fromJson(json),
      periodBreakdown: _maps(
        json['period_breakdown'],
      ).map(SalaryAdvancePeriodBreakdownRow.fromJson).toList(growable: false),
      deductionSkipped: json['loan_deduction_skipped'] as bool? ?? false,
      canEdit: json['can_edit'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
    );
  }

  /// The shape the shared repayment-schedule tab renders. The portfolio row
  /// calls the repaid figure `recovered_amount`.
  LoanScheduleStats toScheduleStats() {
    return LoanScheduleStats(
      id: summary.id,
      loanType: summary.loanType,
      loanAmount: summary.loanAmount,
      interestRate: summary.interestRate,
      loanDate: summary.loanDate,
      totalInstallments: summary.totalInstallments,
      installmentAmount: summary.installmentAmount,
      totalPaid: summary.recoveredAmount,
      remainingBalance: summary.remainingBalance,
      status: summary.status,
      deductionSkipped: deductionSkipped,
      periodBreakdown: periodBreakdown,
    );
  }
}

/// What comes out of the employee's next payslip across all their loans.
class MyLoanNextDeduction {
  final int? payPeriodId;
  final String? payPeriodName;
  final String totalDue;

  const MyLoanNextDeduction({
    required this.payPeriodId,
    required this.payPeriodName,
    required this.totalDue,
  });

  double get totalDueValue => _asDouble(totalDue);

  factory MyLoanNextDeduction.fromJson(Map<String, dynamic> json) {
    final periodId = json['pay_period_id'];
    final name = json['pay_period_name']?.toString();
    return MyLoanNextDeduction(
      payPeriodId: periodId == null ? null : int.tryParse(periodId.toString()),
      payPeriodName: name == null || name.isEmpty ? null : name,
      totalDue: json['total_due']?.toString() ?? '0',
    );
  }
}

/// `GET loan/employee/my-portfolio/` — everything the My Loans screen shows, in
/// one response: lifetime totals, the next deduction and the employee's loans
/// split by where they stand.
class MyLoanPortfolio {
  final SalaryAdvanceStatsEmployee employee;
  final LoanLifetimeSummary summary;

  /// Disbursed and still being repaid, each with its repayment schedule.
  final List<MyLoanEntry> active;

  /// Draft or awaiting approval.
  final List<MyLoanEntry> pending;

  /// Completed, rejected, cancelled — and approved ones awaiting payout.
  final List<MyLoanEntry> history;
  final MyLoanNextDeduction nextDeduction;

  const MyLoanPortfolio({
    required this.employee,
    required this.summary,
    required this.active,
    required this.pending,
    required this.history,
    required this.nextDeduction,
  });

  /// The company the employee works for — what scopes their loan-type lookup.
  int? get companyId => employee.companyId;

  /// The loan with [id], from whichever section holds it.
  MyLoanEntry? find(int id) {
    for (final section in [active, pending, history]) {
      for (final entry in section) {
        if (entry.id == id) return entry;
      }
    }
    return null;
  }

  factory MyLoanPortfolio.fromJson(Map<String, dynamic> json) {
    List<MyLoanEntry> entries(String key) =>
        _maps(json[key]).map(MyLoanEntry.fromJson).toList(growable: false);

    return MyLoanPortfolio(
      employee: SalaryAdvanceStatsEmployee.fromJson(_asMap(json['employee'])),
      summary: LoanLifetimeSummary.fromJson(_asMap(json['summary'])),
      active: entries('active'),
      pending: entries('pending'),
      history: entries('history'),
      nextDeduction: MyLoanNextDeduction.fromJson(
        _asMap(json['next_deduction']),
      ),
    );
  }
}
