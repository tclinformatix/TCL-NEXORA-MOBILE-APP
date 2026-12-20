import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../utils/date_formats.dart';

final NumberFormat _amountFormat = NumberFormat.currency(
  symbol: '৳',
  decimalDigits: 2,
);

/// `৳1,500.00`.
String formatMessFoodingAmount(double amount) => _amountFormat.format(amount);

String formatMessFoodingDate(DateTime? dt) {
  if (dt == null) return '—';
  return dateFormat('MMM dd, yyyy').format(dt);
}

/// The `yyyy-MM-dd` the API takes and answers.
String messFoodingApiDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// The header's status label (`"Draft"`) as a colour. Matched case-insensitively
/// because the API sends the display text, not the raw value.
Color messFoodingStatusColor(String status) {
  switch (status.toLowerCase()) {
    case 'draft':
      return Colors.blueGrey;
    case 'submitted':
      return Colors.orange;
    case 'finalized':
      return Colors.blue;
    case 'collected':
      return Colors.green;
    default:
      return Colors.grey;
  }
}

/// An accrual voucher's status (`POSTED`, …) as a colour: only a posted voucher
/// means the money is in the ledger.
Color messFoodingVoucherStatusColor(String? status) {
  return (status ?? '').toUpperCase() == 'POSTED'
      ? Colors.green
      : Colors.orange;
}

/// `"July 2026"`-style period bounds for a hint: `Jul 01, 2026 – Jul 31, 2026`.
String messFoodingPeriodRange(DateTime? start, DateTime? end) {
  if (start == null || end == null) return '—';
  return '${formatMessFoodingDate(start)} – ${formatMessFoodingDate(end)}';
}

/// [date] limited to `[first, last]` (either may be unknown), for the initial
/// value of a date picker whose range is a pay period.
DateTime messFoodingClampDate(DateTime date, DateTime? first, DateTime? last) {
  if (first != null && date.isBefore(first)) return first;
  if (last != null && date.isAfter(last)) return last;
  return date;
}
