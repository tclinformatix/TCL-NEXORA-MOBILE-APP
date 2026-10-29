// Loan Calculator (`service_payroll/calculator/…`). Four read-only
// calculations; nothing here is saved. The lookups behind the forms (companies,
// employees, loan types, the loans that can be settled) come from the
// calculator's own flag-based `utils/`; the employee and loan-type rows are the
// same shapes Loan Management's utils sends, so they are that feature's models.
//
// The calculator returns raw `Decimal`s, which the JSON encoder writes as
// *strings* ("8333.33"), unlike the serializer-backed loan routes that agree on
// numbers — every figure is therefore read through [_asDouble].

import '../salaryAdvance/salary_advance_management_models.dart';
import '../utils_paginated_list_model.dart';
import 'loan_management_models.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

double? _asNullableDouble(dynamic v) => v == null ? null : _asDouble(v);

DateTime? _asDate(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

List<Map<String, dynamic>> _maps(dynamic raw) =>
    raw is List ? raw.whereType<Map<String, dynamic>>().toList() : const [];

Map<String, dynamic> _map(dynamic raw) =>
    raw is Map<String, dynamic> ? raw : const <String, dynamic>{};

// ── Method ─────────────────────────────────────────────────────────────────

/// How the annual rate accrues. Both read `interest_rate` as an **annual**
/// percentage; they differ only in what it is charged on.
enum LoanCalculationMethod {
  /// Interest on the original principal for the whole tenure
  /// (`principal × rate × years`), split evenly. Repaying early does not
  /// reduce it.
  simple(
    'simple',
    'Flat Rate (Simple Interest)',
    'Interest is charged on the original amount for the full tenure and split evenly across installments.',
  ),

  /// A standard EMI: each installment's interest is charged only on the balance
  /// still outstanding.
  compound(
    'compound',
    'Reducing Balance (EMI)',
    'Each installment charges interest only on the balance still outstanding.',
  );

  /// The value the API takes and echoes back.
  final String apiValue;
  final String label;
  final String help;

  const LoanCalculationMethod(this.apiValue, this.label, this.help);

  static LoanCalculationMethod fromApi(String? value) =>
      LoanCalculationMethod.values.firstWhere(
        (m) => m.apiValue == value,
        orElse: () => LoanCalculationMethod.simple,
      );
}

// ── Installment ────────────────────────────────────────────────────────────

/// `POST calculator/calculate-installment/`.
class LoanInstallmentResult {
  final double loanAmount;
  final double interestRate;
  final int totalInstallments;
  final LoanCalculationMethod method;
  final double installmentAmount;
  final double totalInterest;
  final double totalPayable;

  /// Total interest as a share of the loan amount, in percent (over the whole
  /// tenure — not an annual figure).
  final double effectiveRate;

  const LoanInstallmentResult({
    required this.loanAmount,
    required this.interestRate,
    required this.totalInstallments,
    required this.method,
    required this.installmentAmount,
    required this.totalInterest,
    required this.totalPayable,
    required this.effectiveRate,
  });

  factory LoanInstallmentResult.fromJson(Map<String, dynamic> json) {
    return LoanInstallmentResult(
      loanAmount: _asDouble(json['loan_amount']),
      interestRate: _asDouble(json['interest_rate']),
      totalInstallments: _asInt(json['total_installments']),
      method: LoanCalculationMethod.fromApi(
        json['calculation_method']?.toString(),
      ),
      installmentAmount: _asDouble(json['installment_amount']),
      totalInterest: _asDouble(json['total_interest']),
      totalPayable: _asDouble(json['total_payable']),
      effectiveRate: _asDouble(json['effective_rate']),
    );
  }
}

// ── Schedule ───────────────────────────────────────────────────────────────

/// One row of `generate-schedule/`'s `schedule`.
class LoanScheduleRow {
  final int installmentNumber;
  final DateTime? dueDate;
  final double installmentAmount;
  final double principal;
  final double interest;
  final double balanceAfter;

  const LoanScheduleRow({
    required this.installmentNumber,
    required this.dueDate,
    required this.installmentAmount,
    required this.principal,
    required this.interest,
    required this.balanceAfter,
  });

  factory LoanScheduleRow.fromJson(Map<String, dynamic> json) {
    return LoanScheduleRow(
      installmentNumber: _asInt(json['installment_number']),
      dueDate: _asDate(json['due_date']),
      installmentAmount: _asDouble(json['installment_amount']),
      principal: _asDouble(json['principal_amount']),
      interest: _asDouble(json['interest_amount']),
      balanceAfter: _asDouble(json['balance_after']),
    );
  }
}

/// `POST calculator/generate-schedule/`.
class LoanScheduleResult {
  final double totalInterest;
  final double totalPayable;

  /// The first row's installment. The last row absorbs the rounding residue, so
  /// it can differ by a few cents.
  final double monthlyInstallment;
  final List<LoanScheduleRow> rows;

  const LoanScheduleResult({
    required this.totalInterest,
    required this.totalPayable,
    required this.monthlyInstallment,
    required this.rows,
  });

  factory LoanScheduleResult.fromJson(Map<String, dynamic> json) {
    final summary = _map(json['summary']);
    return LoanScheduleResult(
      totalInterest: _asDouble(summary['total_interest']),
      totalPayable: _asDouble(summary['total_payable']),
      monthlyInstallment: _asDouble(summary['monthly_installment']),
      rows: _maps(json['schedule']).map(LoanScheduleRow.fromJson).toList(),
    );
  }
}

// ── Eligibility ────────────────────────────────────────────────────────────

/// One line of the eligibility checklist.
class LoanEligibilityCheck {
  final String name;
  final bool passed;
  final String message;

  const LoanEligibilityCheck({
    required this.name,
    required this.passed,
    required this.message,
  });

  factory LoanEligibilityCheck.fromJson(Map<String, dynamic> json) {
    return LoanEligibilityCheck(
      name: json['check']?.toString() ?? '',
      passed: json['passed'] as bool? ?? false,
      message: json['message']?.toString() ?? '',
    );
  }
}

/// `POST calculator/check-eligibility/`.
///
/// An unknown employee or loan type is a 200 with `eligible: false`, a
/// `reason` and nothing else — no checks, no figures — so every figure is
/// nullable and [hasAssessment] says whether there is anything to show.
class LoanEligibilityResult {
  final bool eligible;

  /// Set only when the request could not be assessed at all.
  final String? reason;
  final List<LoanEligibilityCheck> checks;
  final double? recommendedAmount;
  final double? estimatedInstallment;
  final double? totalMonthlyObligations;

  /// The tenure the estimate was priced at: the one asked for, else the loan
  /// type's maximum.
  final int? totalInstallments;

  /// `null` when the type has no fixed ceiling and none could be derived from
  /// the employee's salary.
  final double? maxLoanAmount;
  final int? maxInstallments;
  final double? monthlyGross;

  /// Percent of gross; `null` when the employee has no salary structure.
  final double? debtToIncomeRatio;
  final int? activeLoansCount;
  final int? employmentDays;

  const LoanEligibilityResult({
    required this.eligible,
    required this.reason,
    required this.checks,
    required this.recommendedAmount,
    required this.estimatedInstallment,
    required this.totalMonthlyObligations,
    required this.totalInstallments,
    required this.maxLoanAmount,
    required this.maxInstallments,
    required this.monthlyGross,
    required this.debtToIncomeRatio,
    required this.activeLoansCount,
    required this.employmentDays,
  });

  bool get hasAssessment => checks.isNotEmpty;

  factory LoanEligibilityResult.fromJson(Map<String, dynamic> json) {
    final details = _map(json['details']);
    int? optInt(dynamic v) => v == null ? null : _asInt(v);
    return LoanEligibilityResult(
      eligible: json['eligible'] as bool? ?? false,
      reason: json['reason']?.toString(),
      checks: _maps(json['checks']).map(LoanEligibilityCheck.fromJson).toList(),
      recommendedAmount: _asNullableDouble(json['recommended_amount']),
      estimatedInstallment: _asNullableDouble(json['estimated_installment']),
      totalMonthlyObligations: _asNullableDouble(
        json['total_monthly_obligations'],
      ),
      totalInstallments: optInt(details['total_installments']),
      maxLoanAmount: _asNullableDouble(details['max_loan_amount']),
      maxInstallments: optInt(details['max_installments']),
      monthlyGross: _asNullableDouble(details['monthly_gross']),
      debtToIncomeRatio: _asNullableDouble(details['debt_to_income_ratio']),
      activeLoansCount: optInt(details['active_loans_count']),
      employmentDays: optInt(details['employment_days']),
    );
  }
}

// ── Early settlement ───────────────────────────────────────────────────────

/// `POST calculator/{loan_id}/early-settlement/`.
class LoanSettlementResult {
  final double remainingPrincipal;
  final double accruedInterest;
  final double penaltyAmount;
  final double totalSettlementAmount;
  final DateTime? settlementDate;

  /// Days from the last repayment (or the loan date, if none) to the
  /// settlement date; never negative.
  final int daysSinceLastPayment;

  const LoanSettlementResult({
    required this.remainingPrincipal,
    required this.accruedInterest,
    required this.penaltyAmount,
    required this.totalSettlementAmount,
    required this.settlementDate,
    required this.daysSinceLastPayment,
  });

  factory LoanSettlementResult.fromJson(Map<String, dynamic> json) {
    return LoanSettlementResult(
      remainingPrincipal: _asDouble(json['remaining_principal']),
      accruedInterest: _asDouble(json['accrued_interest']),
      penaltyAmount: _asDouble(json['penalty_amount']),
      totalSettlementAmount: _asDouble(json['total_settlement_amount']),
      settlementDate: _asDate(json['settlement_date']),
      daysSinceLastPayment: _asInt(json['days_since_last_payment']),
    );
  }
}

// ── Lookups (`calculator/utils/`) ──────────────────────────────────────────

/// A loan the Early Settlement tab can quote, as `utils/?loan=true` sends it:
/// only a disbursed or active loan still has a balance to settle. A trimmed row
/// (no dates, no amounts but the balance) because the picker only names it.
class LoanSettlementOption {
  final int id;
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String loanTypeName;
  final double remainingBalance;

  /// `DISBURSED` or `ACTIVE`.
  final String status;

  const LoanSettlementOption({
    required this.id,
    required this.employeeId,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    required this.loanTypeName,
    required this.remainingBalance,
    required this.status,
  });

  factory LoanSettlementOption.fromJson(Map<String, dynamic> json) {
    return LoanSettlementOption(
      id: _asInt(json['id']),
      employeeId: json['employee__employee_id']?.toString() ?? '',
      firstName: json['employee__employee_first_name']?.toString() ?? '',
      middleName: json['employee__employee_middle_name']?.toString() ?? '',
      lastName: json['employee__employee_last_name']?.toString() ?? '',
      loanTypeName: json['loan_type__loan_name']?.toString() ?? '',
      remainingBalance: _asDouble(json['remaining_balance']),
      status: json['status']?.toString() ?? '',
    );
  }

  String get employeeName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.trim().isNotEmpty).join(' ');
}

/// Response of `GET calculator/utils/`. Each part is only present when its flag
/// was asked for: `static` gives the companies, `employee` / `loan_type` / `loan`
/// (with a `company_id`) their paged lists.
class LoanCalculatorUtilsResponse {
  final List<SalaryAdvanceCompanyModel> companies;
  final UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>? employees;
  final UtilsPaginatedList<LoanTypeOptionModel>? loanTypes;
  final UtilsPaginatedList<LoanSettlementOption>? loans;

  const LoanCalculatorUtilsResponse({
    this.companies = const [],
    this.employees,
    this.loanTypes,
    this.loans,
  });

  factory LoanCalculatorUtilsResponse.fromJson(Map<String, dynamic> json) {
    return LoanCalculatorUtilsResponse(
      companies: _maps(
        json['companies'],
      ).map(SalaryAdvanceCompanyModel.fromJson).toList(growable: false),
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['employees'],
              SalaryAdvanceEmployeeOptionModel.fromJson,
            ),
      loanTypes: json['loan_types'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['loan_types'],
              LoanTypeOptionModel.fromJson,
            ),
      loans: json['loans'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['loans'],
              LoanSettlementOption.fromJson,
            ),
    );
  }
}
