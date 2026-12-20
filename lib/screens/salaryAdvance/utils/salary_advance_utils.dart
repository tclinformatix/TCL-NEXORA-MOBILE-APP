import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/date_formats.dart';

final NumberFormat _amountFormat = NumberFormat.currency(
  symbol: '৳',
  decimalDigits: 2,
);

/// Route arguments for the salary advance details screen. [companyId] is the
/// company the advance is listed under: the details response carries no
/// company id, and the ERP account pickers behind Disburse need one.
class SalaryAdvanceDetailsArgs {
  final int advanceId;
  final int? companyId;

  const SalaryAdvanceDetailsArgs({required this.advanceId, this.companyId});
}

String formatDate(DateTime? dt) {
  if (dt == null) return 'N/A';
  return dateFormat('MMM dd, yyyy').format(dt.toLocal());
}

String formatDateTime(DateTime? dt) {
  if (dt == null) return '—';
  return dateFormat('MMM dd, yyyy  hh:mm a').format(dt.toLocal());
}

String formatAmount(String amount) {
  return _amountFormat.format(double.tryParse(amount) ?? 0);
}

/// Why [raw] cannot be paid against [outstanding] (what is still to disburse),
/// or null if it can — the same checks the server makes, so a bad amount is
/// stopped on the form rather than by the batch.
String? disbursementAmountError(String raw, double outstanding) {
  final text = raw.trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
    return 'Enter an amount with up to 2 decimals';
  }
  final amount = double.parse(text);
  if (amount <= 0) return 'Must be more than zero';
  if (amount > outstanding + 0.001) {
    return 'Only ${formatAmount(outstanding.toString())} is left';
  }
  return null;
}

/// The display label for a salary advance status key, matching the utils
/// endpoint's `status` map (which the details screen doesn't load).
String salaryAdvanceStatusLabel(String status) => switch (status) {
  'DRAFT' => 'Draft',
  'PENDING' => 'Pending Approval',
  'APPROVED' => 'Approved',
  'PARTIALLY_DISBURSED' => 'Partially Disbursed',
  'DISBURSED' => 'Disbursed',
  'PAID' => 'Paid',
  'RECOVERED' => 'Recovered',
  'CONVERTED' => 'Converted to Salary',
  'REJECTED' => 'Rejected',
  'CANCELLED' => 'Cancelled',
  _ => status,
};

Color salaryAdvanceStatusColor(String status) => switch (status) {
  'DRAFT' => Colors.blueGrey,
  'PENDING' => Colors.orange,
  'APPROVED' => Colors.green,
  'PARTIALLY_DISBURSED' => Colors.orange,
  'DISBURSED' => Colors.teal,
  'PAID' => Colors.green,
  'RECOVERED' => Colors.teal,
  'CONVERTED' => Colors.blue,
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

/// Advances are repaid in full from one pay period's salary. Ones raised before
/// that rule still recover in installments and keep being described that way.
bool isSinglePeriodAdvance(int recoveryInstallments) =>
    recoveryInstallments <= 1;

/// "Single period" or "N installments" — the web's `recoveryPlanLabel`.
String recoveryPlanLabel(int recoveryInstallments) =>
    isSinglePeriodAdvance(recoveryInstallments)
    ? 'Single period'
    : '$recoveryInstallments installments';

String employeeOptionDisplay(SalaryAdvanceEmployeeOptionModel e) =>
    '${e.fullName} (${e.employeeId})';

String payPeriodOptionDisplay(SalaryAdvancePayPeriodModel p) => p.periodName;
