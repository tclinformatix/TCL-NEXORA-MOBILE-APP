import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../theme/app_theme.dart';

final NumberFormat _amountFormat = NumberFormat.currency(
  symbol: '৳',
  decimalDigits: 2,
);

String formatDate(DateTime? dt) {
  if (dt == null) return 'N/A';
  return DateFormat('MMM dd, yyyy').format(dt.toLocal());
}

String formatAmount(String amount) {
  return _amountFormat.format(double.tryParse(amount) ?? 0);
}

Color salaryAdvanceStatusColor(String status) => switch (status) {
  'DRAFT' => Colors.blueGrey,
  'PENDING' => Colors.orange,
  'APPROVED' => Colors.teal,
  'DISBURSED' => Colors.blue,
  'PAID' => Colors.green,
  'RECOVERED' => AppTheme.primaryColor,
  'REJECTED' => AppTheme.dangerColor,
  'CANCELLED' => Colors.grey,
  _ => Colors.grey,
};

/// Color for the Advance Overview's `by_status[].variant` field
/// (`success`/`warning`/`info`/`danger`/`secondary`) — a separate mapping
/// from [salaryAdvanceStatusColor] since the overview endpoint hands back
/// its own semantic variant rather than the raw status key.
Color overviewVariantColor(String variant) => switch (variant) {
  'success' => Colors.green,
  'warning' => Colors.orange,
  'info' => Colors.blue,
  'danger' => AppTheme.dangerColor,
  'secondary' => AppTheme.secondaryColor,
  _ => Colors.grey,
};

String employeeOptionDisplay(SalaryAdvanceEmployeeOptionModel e) =>
    '${e.fullName} (${e.employeeId})';

String payPeriodOptionDisplay(SalaryAdvancePayPeriodModel p) => p.periodName;
