import 'package:material_ui/material_ui.dart';

import '../../../models/loan/loan_management_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../theme/app_theme.dart';

// formatDate / formatDateTime / formatAmount are the salary advance feature's
// (one currency, one date style across the payroll screens); importers of this
// file get them from `../../salaryAdvance/utils/salary_advance_utils.dart`.

/// Route arguments for the Loan Management details screen. [companyId] is the
/// company the loan is listed under; the details response carries its own
/// `company_id`, so it is only a head start for the ERP account pickers.
class LoanDetailsArgs {
  final int loanId;
  final int? companyId;

  const LoanDetailsArgs({required this.loanId, this.companyId});
}

/// Route arguments for the employee's own loan page. [companyId] is the
/// employee's company, known from the portfolio the list already loaded; it
/// scopes the edit form's loan-type lookup, and the page falls back to the
/// loan's own `company_id` when opened without one.
class MyLoanDetailsArgs {
  final int loanId;
  final int? companyId;

  const MyLoanDetailsArgs({required this.loanId, this.companyId});
}

/// What the Loan Calculator hands the create form when a checked request is
/// carried on to an application: the form opens already filled in, for the
/// calculator's company, and everything stays editable.
class LoanFormSeed {
  final String employeeId;

  /// Shown for [employeeId] until the employee list has loaded (and when the
  /// first page doesn't include them).
  final String employeeName;
  final int loanTypeId;
  final String amount;
  final int installments;

  const LoanFormSeed({
    required this.employeeId,
    required this.employeeName,
    required this.loanTypeId,
    required this.amount,
    required this.installments,
  });
}

/// The display label for a loan status key, matching the utils endpoint's
/// `status` map (which the details screen doesn't load).
String loanStatusLabel(String status) => switch (status.toUpperCase()) {
  'DRAFT' => 'Draft',
  'PENDING' => 'Pending Approval',
  'APPROVED' => 'Approved',
  'DISBURSED' => 'Disbursed',
  'ACTIVE' => 'Active',
  'COMPLETED' => 'Completed',
  'REJECTED' => 'Rejected',
  'CANCELLED' => 'Cancelled',
  _ => status,
};

/// The loan has been paid out, so money can be (or was) paid towards it.
bool loanTakesSettlements(String status) =>
    const {'DISBURSED', 'ACTIVE', 'COMPLETED'}.contains(status.toUpperCase());

Color loanStatusColor(String status) => switch (status.toUpperCase()) {
  'DRAFT' => Colors.blueGrey,
  'PENDING' => Colors.orange,
  'APPROVED' => Colors.green,
  'DISBURSED' => Colors.teal,
  'ACTIVE' => Colors.blue,
  'COMPLETED' => AppTheme.primaryColor,
  'REJECTED' => AppTheme.dangerColor,
  'CANCELLED' => Colors.grey,
  _ => Colors.grey,
};

String loanTypeOptionDisplay(LoanTypeOptionModel type) => type.displayName;

String employeeOptionDisplay(SalaryAdvanceEmployeeOptionModel e) =>
    '${e.fullName} (${e.employeeId})';

/// "12.5" → "12.5%", "10.00" → "10%": the backend sends rates as decimals.
String formatPercent(String rate) {
  final value = double.tryParse(rate);
  if (value == null) return '$rate%';
  final text = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();
  return '$text%';
}

/// `5000.00` → `5000`, `5000.50` → `5000.5`, so an edit field doesn't open with
/// noise the user didn't type.
String trimTrailingZeros(String amount) {
  final value = double.tryParse(amount);
  if (value == null) return amount;
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();
}

// ── The loan terms, as the form checks them ───────────────────────────────────

/// What a loan form says is wrong with the terms typed so far, before the
/// server would refuse them: the loan type's ceilings and the date order. A
/// message is `null` while its field is fine (or still empty — emptiness is the
/// submit button's concern, not a live error).
class LoanTermsProblems {
  final String? amount;
  final String? installments;
  final String? repaymentStart;

  const LoanTermsProblems({
    this.amount,
    this.installments,
    this.repaymentStart,
  });

  bool get any =>
      amount != null || installments != null || repaymentStart != null;
}

LoanTermsProblems checkLoanTerms({
  required LoanTypeOptionModel? type,
  required double? amount,
  required int? installments,
  required DateTime? loanDate,
  required DateTime? repaymentStart,
  required String Function(double) money,
}) {
  String? amountProblem;
  String? installmentsProblem;
  String? startProblem;

  if (type != null) {
    final max = type.maxLoanAmount;
    if (amount != null && max != null && amount > max) {
      amountProblem =
          'Loan amount cannot exceed the maximum allowed: ${money(max)}';
    }
    if (installments != null &&
        type.maxRepaymentPeriodMonths > 0 &&
        installments > type.maxRepaymentPeriodMonths) {
      installmentsProblem =
          'Total installments cannot exceed the maximum allowed: ${type.maxRepaymentPeriodMonths} months';
    }
  }
  if (loanDate != null &&
      repaymentStart != null &&
      repaymentStart.isBefore(DateUtils.dateOnly(loanDate))) {
    startProblem = 'Repayment start date cannot be before the loan date.';
  }
  return LoanTermsProblems(
    amount: amountProblem,
    installments: installmentsProblem,
    repaymentStart: startProblem,
  );
}

/// The monthly installment the web form previews: principal plus the flat
/// interest, over the number of installments. Zero until both are typed.
double estimatedInstallment({
  required double? amount,
  required int? installments,
  required double interestRate,
}) {
  if (amount == null || installments == null || installments <= 0) return 0;
  return amount * (1 + interestRate / 100) / installments;
}
