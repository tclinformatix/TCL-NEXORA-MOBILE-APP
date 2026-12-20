import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/pay_period_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/date_formats.dart';

final NumberFormat _moneyFormat = NumberFormat('#,##0.00');
final DateFormat _apiDate = DateFormat('yyyy-MM-dd');

/// An amount as the pages print it: grouped thousands, two decimals.
String payPeriodMoney(num value) => _moneyFormat.format(value);

/// `12.5%` — the rate arrives already as a percentage; `—` when there is none
/// (nothing to disburse yet).
String payPeriodPercent(double? value) =>
    value == null ? '—' : '${value.toStringAsFixed(1)}%';

/// `01 Jan 2026`. A timestamp (the processed / finalized dates) is shown on the
/// viewer's calendar day; a plain date is already local, so this changes nothing
/// for it.
String payPeriodDate(DateTime? date) =>
    date == null ? '—' : dateFormat('dd MMM yyyy').format(date.toLocal());

/// A timestamp in the viewer's zone: `01 Jan 2026, 09:30 AM`.
String payPeriodDateTime(DateTime? date) => date == null
    ? '—'
    : dateFormat('dd MMM yyyy, hh:mm a').format(date.toLocal());

/// `01 Jan 2026 – 31 Jan 2026`.
String payPeriodRange(DateTime? start, DateTime? end) {
  if (start == null || end == null) return '—';
  return '${payPeriodDate(start)} – ${payPeriodDate(end)}';
}

/// The `yyyy-MM-dd` the API reads.
String payPeriodApiDate(DateTime date) => _apiDate.format(date);

/// "1 day" / "31 days".
String payPeriodDays(int? days) =>
    days == null ? '—' : '$days day${days == 1 ? '' : 's'}';

/// The colour of a pay period's own status.
Color payPeriodStatusColor(String status) => switch (status) {
  PayPeriodStatus.open => Colors.green,
  PayPeriodStatus.processing => Colors.orange,
  PayPeriodStatus.closed => AppTheme.dangerColor,
  PayPeriodStatus.finalized => Colors.blue,
  _ => Colors.grey,
};

/// The colour of a `*_variant` the dashboard sends (a run's or period's status,
/// an alert level) — the same palette the report engine uses.
Color payPeriodVariantColor(String variant) => switch (variant) {
  'primary' => AppTheme.primaryColor,
  'success' => Colors.green,
  'warning' => Colors.orange,
  'danger' => AppTheme.dangerColor,
  'info' => Colors.blue,
  _ => Colors.blueGrey,
};

/// A payroll run's status, spelled out (`CALCULATED` → "Calculated").
String payPeriodRunStatusLabel(String status) =>
    PayPeriodStatus.labelOf(status);
