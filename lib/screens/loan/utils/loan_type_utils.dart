import '../../../models/loan/loan_type_models.dart';
import '../../salary/utils/salary_type_utils.dart';

/// The largest share of salary a percentage type can hold. The serializer's own
/// message says 1000, but the column is `DecimalField(max_digits=5,
/// decimal_places=2)`, so 1000.00 is refused as "no more than 5 digits".
const double loanTypeMaxPercentage = 999.99;

/// `LoanType.loan_name` is a `CharField(max_length=100)`.
const int loanTypeNameMaxLength = 100;

/// "Up to ৳100,000.00" for a fixed type, "200% of salary" for a percentage one,
/// "—" when the cap is missing.
String loanTypeMaxLimitLabel(LoanTypeModel type) {
  if (type.isPercentage) {
    final percentage = type.maxLoanPercentage;
    return percentage == null
        ? '—'
        : '${formatSalaryTypePercentage(percentage)} of salary';
  }
  final amount = type.maxLoanAmount;
  return amount == null ? '—' : formatSalaryTypeAmount(amount);
}

/// "5% per year": the rate is annual whatever the method.
String loanTypeInterestLabel(LoanTypeModel type) =>
    '${formatSalaryTypePercentage(type.interestRate)} per year';

/// "12 months" / "1 month".
String loanTypePeriodLabel(int months) =>
    months == 1 ? '1 month' : '$months months';

/// The label of a type's repayment type / limit type / interest method: the
/// server's `_display` text when the row carries one, otherwise the raw value.
String loanTypeChoiceLabel(String display, String raw) =>
    display.isNotEmpty ? display : raw;

/// Validates a loan type form the way the serializer will, so the API is not
/// the validator. Returns the warning to show, or `null` when it is fine. The
/// field a limit type does not use is ignored.
String? validateLoanTypeForm({
  required String name,
  required String? limitType,
  required String amountText,
  required String percentageText,
  required String interestText,
  required String monthsText,
}) {
  if (name.trim().isEmpty) return 'Loan name is required';
  if (limitType == null) return 'Please select a maximum limit type';

  if (limitType == 'PERCENTAGE') {
    final percentage = double.tryParse(percentageText.trim());
    if (percentage == null || percentage <= 0) {
      return 'Maximum loan percentage must be greater than zero';
    }
    if (percentage > loanTypeMaxPercentage) {
      return 'Maximum loan percentage cannot exceed 999.99%';
    }
  } else {
    final amount = double.tryParse(amountText.trim());
    if (amount == null || amount <= 0) {
      return 'Maximum loan amount must be greater than zero';
    }
  }

  final rate = double.tryParse(interestText.trim());
  if (rate == null || rate < 0 || rate > 100) {
    return 'Interest rate must be between 0 and 100';
  }

  final months = int.tryParse(monthsText.trim());
  if (months == null || months < 1) {
    return 'Repayment period must be at least 1 month';
  }
  return null;
}
