import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/date_formats.dart';

final NumberFormat _moneyFormat = NumberFormat('#,##0.00');

/// An amount as the pages print it: grouped thousands, two decimals.
String payrollMoney(num value) => _moneyFormat.format(value);

String payrollDate(DateTime? date) =>
    date == null ? '—' : dateFormat('dd MMM yyyy').format(date.toLocal());

String payrollDateTime(DateTime? date) => date == null
    ? '—'
    : dateFormat('dd MMM yyyy, hh:mm a').format(date.toLocal());

/// The `YYYY-MM-DD` the server's date filters read.
String payrollApiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

/// A pay period's name with its dates, as the filters list it.
String payrollPeriodLabel(PayrollDisbursementPayPeriod period) {
  final start = period.startDate;
  final end = period.endDate;
  if (start == null || end == null) return period.periodName;
  final from = DateFormat('MMM d').format(start);
  final to = DateFormat('MMM d, y').format(end);
  return '${period.periodName} ($from - $to)';
}

// ── Payment methods ─────────────────────────────────────────────────────────

/// A salary whose net was zero (all of it went to deductions) is closed by
/// HRM with no cash and no voucher; it is not a way to pay, so it is not in
/// the pickers, only a label.
const String payrollSettledMethod = 'SETTLED';

String payrollMethodLabel(String value) => switch (value.toUpperCase()) {
  'BANK' => 'Bank Transfer',
  'CASH' => 'Cash',
  'CHEQUE' => 'Cheque',
  payrollSettledMethod => 'Settled by deduction',
  '' => '—',
  _ => value,
};

IconData payrollMethodIcon(String value) => switch (value.toUpperCase()) {
  'BANK' => Icons.account_balance_outlined,
  'CASH' => Icons.payments_outlined,
  'CHEQUE' => Icons.receipt_long_outlined,
  _ => Icons.sync_alt_rounded,
};

// ── Status ──────────────────────────────────────────────────────────────────

/// Where one employee's salary stands. A hold wins over unpaid / part-paid
/// while it is in force, because the hold is what stops the rest.
enum PayrollSalaryState { unpaid, partial, paid, onHold }

PayrollSalaryState payrollSalaryState(PayrollDisbursementRecord record) {
  if (record.isPaid) return PayrollSalaryState.paid;
  if (record.onHold) return PayrollSalaryState.onHold;
  if (record.isPartial) return PayrollSalaryState.partial;
  return PayrollSalaryState.unpaid;
}

String payrollSalaryStateLabel(PayrollSalaryState state) => switch (state) {
  PayrollSalaryState.unpaid => 'Unpaid',
  PayrollSalaryState.partial => 'Part paid',
  PayrollSalaryState.paid => 'Paid',
  PayrollSalaryState.onHold => 'On hold',
};

Color payrollSalaryStateColor(PayrollSalaryState state) => switch (state) {
  PayrollSalaryState.unpaid => Colors.blueGrey,
  PayrollSalaryState.partial => Colors.orange,
  PayrollSalaryState.paid => Colors.green,
  PayrollSalaryState.onHold => AppTheme.dangerColor,
};

Color payrollRunStatusColor(String status) => switch (status.toUpperCase()) {
  'APPROVED' => Colors.green,
  'PAID' => Colors.blue,
  'PENDING' || 'PENDING_APPROVAL' => Colors.orange,
  'REJECTED' || 'CANCELLED' => AppTheme.dangerColor,
  _ => Colors.grey,
};

Color payrollVoucherStatusColor(String status) =>
    switch (status.toUpperCase()) {
      'POSTED' => Colors.green,
      'SUBMITTED' => Colors.blue,
      'FAILED' => AppTheme.dangerColor,
      'REVERSED' || 'CANCELLED' || 'VOIDED' => Colors.grey,
      _ => Colors.orange,
    };

Color payrollAdviceStatusColor(String status) => switch (status.toUpperCase()) {
  'ISSUED' => Colors.blue,
  'DISBURSED' => Colors.green,
  'CANCELLED' => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

// ── The pay form's arithmetic ───────────────────────────────────────────────

double _round2(double value) => (value * 100).roundToDouble() / 100;

/// What is still owed: the server's `outstanding`, never below zero.
double payrollOwed(PayrollDisbursementRecord record) =>
    record.outstanding < 0 ? 0 : record.outstanding;

/// Total disbursed across [records] (the web's Paid-list footer): the sum of
/// what each was paid, rounded to the cent. Only the rows given, so a paged
/// list totals its current page.
double payrollPaidTotal(Iterable<PayrollDisbursementRecord> records) =>
    _round2(records.fold<double>(0, (sum, r) => sum + r.amountPaid));

/// Why an amount typed for someone cannot be paid, or `null`. Mirrors the
/// server's checks so a part-payment is refused here, not after the form.
String? payrollAmountError(String raw, double owed) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
    return 'Enter an amount with up to two decimals';
  }
  final amount = double.parse(text);
  if (amount <= 0) return 'Must be more than zero';
  if (amount > owed + 0.001) return 'Only ${payrollMoney(owed)} is owed';
  return null;
}

/// The same share of what [owed] is, as a sum with two decimals.
String payrollPercentOf(double owed, double percent) =>
    _round2(owed * percent / 100).toStringAsFixed(2);

/// The same sum for everyone, never more than they are owed.
String payrollFixedUpTo(double owed, double fixed) =>
    _round2(fixed < owed ? fixed : owed).toStringAsFixed(2);

String payrollAmountText(double value) => _round2(value).toStringAsFixed(2);
