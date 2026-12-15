import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../utils/date_formats.dart';

final NumberFormat _amountFormat = NumberFormat.currency(
  symbol: '৳',
  decimalDigits: 2,
);

String formatSalaryAmount(double amount) => _amountFormat.format(amount);

/// `"40,000.00 – 60,000.00"` with the currency symbol on both ends.
String formatSalaryRange(double min, double max) =>
    '${formatSalaryAmount(min)} – ${formatSalaryAmount(max)}';

String formatSalaryGradeDate(DateTime? dt) {
  if (dt == null) return '—';
  return dateFormat('MMM dd, yyyy').format(dt.toLocal());
}

String formatSalaryGradeDateTime(DateTime? dt) {
  if (dt == null) return '—';
  return dateFormat('MMM dd, yyyy  hh:mm a').format(dt.toLocal());
}

Color salaryGradeStatusColor(bool isActive) =>
    isActive ? Colors.green : Colors.grey;

String salaryGradeStatusLabel(bool isActive) =>
    isActive ? 'Active' : 'Inactive';
