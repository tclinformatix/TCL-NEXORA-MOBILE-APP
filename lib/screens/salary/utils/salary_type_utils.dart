import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/salary/salary_type_common_models.dart';
import '../../../theme/app_theme.dart';

/// Helpers shared by the Salary Allowance Type and Salary Deduction Type
/// screens.
final NumberFormat _amountFormat = NumberFormat.currency(
  symbol: '৳',
  decimalDigits: 2,
);

String formatSalaryTypeAmount(double amount) => _amountFormat.format(amount);

/// `"40%"` / `"12.5%"`: a percentage keeps at most two decimals and drops
/// trailing zeros.
String formatSalaryTypePercentage(double value) {
  final text = value.toStringAsFixed(2);
  final trimmed = text.contains('.')
      ? text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
      : text;
  return '$trimmed%';
}

/// A default amount as the type's calculation says it is read: a rate for a
/// percentage type, taka for a fixed one.
String formatSalaryTypeDefault(double value, {required bool isPercentage}) =>
    isPercentage
    ? formatSalaryTypePercentage(value)
    : formatSalaryTypeAmount(value);

/// What goes into a request body or back into a form field: two decimals.
String salaryTypeAmountText(double value) => value.toStringAsFixed(2);

String formatSalaryTypeDateTime(DateTime? dt) {
  if (dt == null) return '—';
  return DateFormat('MMM dd, yyyy  hh:mm a').format(dt.toLocal());
}

Color salaryTypeStatusColor(bool isActive) =>
    isActive ? Colors.green : Colors.grey;

String salaryTypeStatusLabel(bool isActive) => isActive ? 'Active' : 'Inactive';

Color salaryTypeCalculationColor(bool isPercentage) =>
    isPercentage ? AppTheme.primaryColor : Colors.teal;

Color salaryTypeCategoryColor(String category) => switch (category) {
  'STATUTORY' => AppTheme.primaryColor,
  'TAX' => Colors.orange,
  'INSURANCE' => Colors.teal,
  'LOAN' => AppTheme.dangerColor,
  'ADVANCE' => Colors.blueGrey,
  'VOLUNTARY' => Colors.green,
  _ => Colors.grey,
};

/// The calculation type's label: the server's `_display` text when the row
/// carries one, otherwise looked up in [choices].
String salaryTypeCalculationLabel({
  required String calculationType,
  required String display,
  List<SalaryTypeChoice> choices = const [],
}) {
  if (display.isNotEmpty) return display;
  return salaryTypeChoiceLabel(choices, calculationType);
}

/// Validates a default amount typed into a form. A percentage must be strictly
/// between 0 and 100 (the serializer says so); a fixed amount only has to be
/// non-negative. Returns the warning to show, or `null` when it is fine.
String? validateSalaryTypeDefaultAmount(
  double? amount, {
  required bool isPercentage,
}) {
  if (amount == null) return 'Please enter a valid default amount';
  if (isPercentage) {
    if (amount <= 0 || amount >= 100) {
      return 'A percentage must be greater than 0 and less than 100';
    }
    return null;
  }
  if (amount < 0) return 'Default amount cannot be negative';
  return null;
}
