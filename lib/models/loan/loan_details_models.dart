import '../salaryAdvance/salary_advance_details_models.dart';
import '../signatory_details_model.dart';
import 'loan_management_models.dart';

// The loan details page. The disbursement, voucher, void-result and
// application-template models are the salary advance ones (the two modules run
// one disbursement contract); what is below is what a loan alone carries.

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _asMap(dynamic v) => v is Map<String, dynamic> ? v : {};

DateTime? _asDate(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

List<Map<String, dynamic>> _maps(dynamic raw) =>
    raw is List ? raw.whereType<Map<String, dynamic>>().toList() : const [];

// ── Loan details (`detail/`, `employee/{pk}/details/`) ────────────────────────

/// `detail/` response; create, update and submit return the same shape.
class LoanDetailModel {
  final int id;

  /// The employee's string id (e.g. `TCL10126`).
  final String employeeId;
  final String employeeName;
  final int? companyId;
  final int loanTypeId;
  final String loanTypeName;
  final String loanAmount;
  final String interestRate;
  final DateTime? loanDate;
  final DateTime? repaymentStartDate;
  final int totalInstallments;
  final String installmentAmount;
  final String totalPaid;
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
  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;
  final SalaryAdvanceActor? createdBy;
  final SalaryAdvanceActor? updatedBy;

  const LoanDetailModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.companyId,
    required this.loanTypeId,
    required this.loanTypeName,
    required this.loanAmount,
    required this.interestRate,
    required this.loanDate,
    required this.repaymentStartDate,
    required this.totalInstallments,
    required this.installmentAmount,
    required this.totalPaid,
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
    required this.signatoryDetails,
    this.signatoryHistory,
    required this.createdBy,
    required this.updatedBy,
  });

  /// The borrower's name: the card's full name, falling back to the
  /// first-name-only `employee_name`.
  String get displayName =>
      employee.fullName.isNotEmpty ? employee.fullName : employeeName;

  double get repaidFraction {
    final total = _asDouble(loanAmount);
    if (total <= 0) return 0;
    return (_asDouble(totalPaid) / total).clamp(0, 1);
  }

  /// Whether the loan can be paid out (further): approved, or already part
  /// paid. What is actually left to pay comes from the disbursements response.
  bool get isDisbursableStatus => loanIsDisbursableStatus(status);

  factory LoanDetailModel.fromJson(Map<String, dynamic> json) {
    final signatories = json['signatory_details'];
    return LoanDetailModel(
      id: _asInt(json['id']),
      employeeId: json['employee']?.toString() ?? '',
      employeeName: json['employee_name']?.toString() ?? '',
      companyId: json['company_id'] == null ? null : _asInt(json['company_id']),
      loanTypeId: _asInt(json['loan_type']),
      loanTypeName: json['loan_type_name']?.toString() ?? '',
      loanAmount: json['loan_amount']?.toString() ?? '0',
      interestRate: json['interest_rate']?.toString() ?? '0',
      loanDate: _asDate(json['loan_date']),
      repaymentStartDate: _asDate(json['repayment_start_date']),
      totalInstallments: _asInt(json['total_installments']),
      installmentAmount: json['installment_amount']?.toString() ?? '0',
      totalPaid: json['total_paid']?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
      status: json['status']?.toString() ?? '',
      approvedByName: _nullable(json['approved_by_name']),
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
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      signatoryDetails: signatories is Map<String, dynamic>
          ? HrmSignatoryDetails.fromJson(signatories)
          : null,
      createdBy: SalaryAdvanceActor.tryParse(json['created_by_info']),
      updatedBy: SalaryAdvanceActor.tryParse(json['updated_by_info']),
    );
  }
}

String? _nullable(dynamic v) {
  final s = v?.toString();
  return s == null || s.isEmpty ? null : s;
}

// ── Repayment schedule + the borrower's other loans ───────────────────────────

/// `employee-statistics` → `current_loan`, and the same figures for one of the
/// borrower's own loans out of the portfolio: the loan's terms and its full
/// repayment schedule (what was collected, what is due this period, and the
/// projection for the rest). `period_breakdown` rows are the salary advance
/// ones — `past | current | future | skipped`, each possibly with a voucher.
class LoanScheduleStats {
  final int id;
  final String loanType;
  final String loanAmount;
  final String interestRate;
  final DateTime? loanDate;
  final int totalInstallments;
  final String installmentAmount;
  final String totalPaid;
  final String remainingBalance;
  final String status;
  final bool deductionSkipped;
  final List<SalaryAdvancePeriodBreakdownRow> periodBreakdown;

  const LoanScheduleStats({
    required this.id,
    required this.loanType,
    required this.loanAmount,
    required this.interestRate,
    required this.loanDate,
    required this.totalInstallments,
    required this.installmentAmount,
    required this.totalPaid,
    required this.remainingBalance,
    required this.status,
    required this.deductionSkipped,
    required this.periodBreakdown,
  });

  double get collectedTotal =>
      periodBreakdown.fold(0, (sum, r) => sum + r.collectedValue);
  double get dueTotal => periodBreakdown.fold(0, (sum, r) => sum + r.dueValue);
  int get settledPeriods =>
      periodBreakdown.where((r) => r.status == 'past').length;

  factory LoanScheduleStats.fromJson(Map<String, dynamic> json) {
    return LoanScheduleStats(
      id: _asInt(json['id']),
      loanType: json['loan_type']?.toString() ?? '',
      loanAmount: json['loan_amount']?.toString() ?? '0',
      interestRate: json['interest_rate']?.toString() ?? '0',
      loanDate: _asDate(json['loan_date']),
      totalInstallments: _asInt(json['total_installments']),
      installmentAmount: json['installment_amount']?.toString() ?? '0',
      // The statistics call it `total_paid`; a portfolio row `recovered_amount`.
      totalPaid:
          (json['total_paid'] ?? json['recovered_amount'])?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
      status: json['status']?.toString() ?? '',
      deductionSkipped: json['loan_deduction_skipped'] as bool? ?? false,
      periodBreakdown: _maps(
        json['period_breakdown'],
      ).map(SalaryAdvancePeriodBreakdownRow.fromJson).toList(growable: false),
    );
  }
}

/// One of the borrower's loans in a list of them: the other loans of
/// `employee-statistics`, and every row of the self-service portfolio.
class LoanHistoryEntry {
  final int id;
  final String loanType;
  final DateTime? loanDate;
  final String loanAmount;
  final String interestRate;
  final int totalInstallments;
  final String installmentAmount;
  final String recoveredAmount;
  final String remainingBalance;
  final double repaidPercentage;
  final bool isSettled;
  final String status;
  final String statusDisplay;

  const LoanHistoryEntry({
    required this.id,
    required this.loanType,
    required this.loanDate,
    required this.loanAmount,
    required this.interestRate,
    required this.totalInstallments,
    required this.installmentAmount,
    required this.recoveredAmount,
    required this.remainingBalance,
    required this.repaidPercentage,
    required this.isSettled,
    required this.status,
    required this.statusDisplay,
  });

  factory LoanHistoryEntry.fromJson(Map<String, dynamic> json) {
    return LoanHistoryEntry(
      id: _asInt(json['id']),
      loanType: json['loan_type']?.toString() ?? '',
      loanDate: _asDate(json['loan_date']),
      loanAmount: json['loan_amount']?.toString() ?? '0',
      interestRate: json['interest_rate']?.toString() ?? '0',
      totalInstallments: _asInt(json['total_installments']),
      installmentAmount: json['installment_amount']?.toString() ?? '0',
      recoveredAmount: json['recovered_amount']?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
      repaidPercentage: _asDouble(json['repaid_percentage']),
      isSettled: json['is_settled'] as bool? ?? false,
      status: json['status']?.toString() ?? '',
      statusDisplay: json['status_display']?.toString() ?? '',
    );
  }
}

/// Everything one borrower has ever taken.
class LoanLifetimeSummary {
  final int loanCount;
  final String totalTaken;
  final String totalRecovered;
  final String totalOutstanding;

  const LoanLifetimeSummary({
    required this.loanCount,
    required this.totalTaken,
    required this.totalRecovered,
    required this.totalOutstanding,
  });

  factory LoanLifetimeSummary.fromJson(Map<String, dynamic> json) {
    return LoanLifetimeSummary(
      loanCount: _asInt(json['loan_count']),
      totalTaken: json['total_taken']?.toString() ?? '0',
      totalRecovered: json['total_recovered']?.toString() ?? '0',
      totalOutstanding: json['total_outstanding']?.toString() ?? '0',
    );
  }
}

/// `GET loan/employee-statistics/?loan_id=` — the viewed loan's repayment
/// schedule plus the borrower's other loans and lifetime totals.
class LoanEmployeeStatistics {
  final SalaryAdvanceStatsEmployee employee;
  final LoanScheduleStats currentLoan;
  final List<LoanHistoryEntry> otherLoans;
  final LoanLifetimeSummary summary;

  const LoanEmployeeStatistics({
    required this.employee,
    required this.currentLoan,
    required this.otherLoans,
    required this.summary,
  });

  factory LoanEmployeeStatistics.fromJson(Map<String, dynamic> json) {
    return LoanEmployeeStatistics(
      employee: SalaryAdvanceStatsEmployee.fromJson(_asMap(json['employee'])),
      currentLoan: LoanScheduleStats.fromJson(_asMap(json['current_loan'])),
      otherLoans: _maps(
        json['other_loans'],
      ).map(LoanHistoryEntry.fromJson).toList(growable: false),
      summary: LoanLifetimeSummary.fromJson(_asMap(json['summary'])),
    );
  }
}

// ── Amortization (principal / interest split) ─────────────────────────────────

class LoanInstallmentRow {
  final int id;
  final int installmentNo;
  final DateTime? dueDate;
  final String principal;
  final String interest;
  final String total;
  final bool isPaid;
  final String paidAmount;
  final String payPeriodName;

  const LoanInstallmentRow({
    required this.id,
    required this.installmentNo,
    required this.dueDate,
    required this.principal,
    required this.interest,
    required this.total,
    required this.isPaid,
    required this.paidAmount,
    required this.payPeriodName,
  });

  /// A bi-weekly payroll settles an installment in two halves, so "part paid"
  /// is a normal state rather than a shortfall.
  bool get isPartPaid => !isPaid && _asDouble(paidAmount) > 0;

  factory LoanInstallmentRow.fromJson(Map<String, dynamic> json) {
    return LoanInstallmentRow(
      id: _asInt(json['id']),
      installmentNo: _asInt(json['installment_no']),
      dueDate: _asDate(json['due_date']),
      principal: json['principal_component']?.toString() ?? '0',
      interest: json['interest_component']?.toString() ?? '0',
      total: json['total_amount']?.toString() ?? '0',
      isPaid: json['is_paid'] as bool? ?? false,
      paidAmount: json['paid_amount']?.toString() ?? '0',
      payPeriodName: json['pay_period_name']?.toString() ?? '',
    );
  }
}

/// `installment-schedule/`: the amortization table, plus whether the company
/// actually has interest switched on. Empty for any loan disbursed with
/// interest off — which is the default — so the tab is only offered when
/// [hasSchedule].
class LoanAmortization {
  final bool interestEnabled;

  /// `REDUCING_BALANCE` or a flat rate.
  final String? interestMethod;
  final String interestRate;
  final String principal;
  final String interest;
  final String totalPayable;
  final List<LoanInstallmentRow> schedule;

  const LoanAmortization({
    required this.interestEnabled,
    required this.interestMethod,
    required this.interestRate,
    required this.principal,
    required this.interest,
    required this.totalPayable,
    required this.schedule,
  });

  bool get hasSchedule => schedule.isNotEmpty;
  int get paidCount => schedule.where((r) => r.isPaid).length;
  bool get isReducingBalance => interestMethod == 'REDUCING_BALANCE';

  factory LoanAmortization.fromJson(Map<String, dynamic> json) {
    final totals = _asMap(json['totals']);
    return LoanAmortization(
      interestEnabled: json['interest_enabled'] as bool? ?? false,
      interestMethod: _nullable(json['interest_method']),
      interestRate: json['interest_rate']?.toString() ?? '0',
      principal: totals['principal']?.toString() ?? '0',
      interest: totals['interest']?.toString() ?? '0',
      totalPayable: totals['total_payable']?.toString() ?? '0',
      schedule: _maps(
        json['schedule'],
      ).map(LoanInstallmentRow.fromJson).toList(growable: false),
    );
  }
}
