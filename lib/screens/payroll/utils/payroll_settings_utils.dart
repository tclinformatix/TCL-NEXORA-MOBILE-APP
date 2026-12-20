import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/attendance_pay_rule_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../utils/date_formats.dart';
import '../../../utils/number_text.dart';

// ── Formatting ──────────────────────────────────────────────────────────────

/// `Day 5` — the pay period and pay date settings are days of the month.
String formatPayrollDay(int day) => 'Day $day';

/// `80`, `51.5`, `3.25`: two decimals at most, no trailing zeros.
String formatPayrollNumber(double value) => trimTrailingZeros(value);

/// `80%`, `51.5%`, `3.25%`.
String formatPayrollPercent(double value) => '${formatPayrollNumber(value)}%';

/// `450,000.00` — grouped, two decimals.
String formatPayrollAmount(num value) => NumberFormat('#,##0.00').format(value);

/// `450,000` — a whole amount (the exemption is a big integer column).
String formatPayrollWholeAmount(num value) =>
    NumberFormat('#,##0').format(value);

/// `1 day`, `1.5 days`, `2 days`.
String formatPayrollDays(double value) {
  final text = formatPayrollNumber(value);
  return value == 1 ? '$text day' : '$text days';
}

String formatPayrollDate(DateTime? date) =>
    date == null ? '-' : dateFormat('MMM dd, yyyy').format(date);

String formatPayrollDateTime(DateTime? date) => date == null
    ? '-'
    : dateFormat('MMM dd, yyyy  hh:mm a').format(date.toLocal());

/// The fiscal year [now] falls in, July to June as the web's defaults assume.
({DateTime start, DateTime end}) defaultFiscalYear([DateTime? now]) {
  final today = now ?? DateTime.now();
  final startYear = today.month >= 7 ? today.year : today.year - 1;
  return (
    start: DateTime(startYear, 7, 1),
    end: DateTime(startYear + 1, 6, 30),
  );
}

// ── Attendance pay rules ────────────────────────────────────────────────────

/// A colour per attendance status, so a list of rules can be scanned. Keys
/// the app has not seen get the primary colour.
Color attendancePayRuleStatusColor(String status) {
  switch (status) {
    case 'present':
      return Colors.green;
    case 'absent':
      return AppTheme.dangerColor;
    case 'late':
      return Colors.orange;
    case 'half_day':
      return Colors.amber.shade800;
    case 'on_leave':
      return Colors.blue;
    case 'on_leave_unpaid':
      return Colors.deepPurple;
    case attendancePayRuleStatusUnrecorded:
      return Colors.blueGrey;
    default:
      return AppTheme.primaryColor;
  }
}

Color attendancePayRuleActiveColor(bool isActive) =>
    isActive ? Colors.green : Colors.grey;

String attendancePayRuleActiveLabel(bool isActive) =>
    isActive ? 'Active' : 'Inactive';

/// `Jul 01, 2026 – Open-ended`, `Jul 01, 2026 – Dec 31, 2026`.
String attendancePayRuleEffectiveLabel(AttendancePayRuleModel rule) {
  final to = rule.effectiveTo;
  return '${formatPayrollDate(rule.effectiveFrom)} – '
      '${to == null ? 'Open-ended' : formatPayrollDate(to)}';
}

/// The plain-English reading of a rule's numbers, as the form shows it while
/// the numbers are typed. `null` while there is nothing sensible to say yet
/// (no status picked, or a threshold rule with a zero field).
String? attendancePayRuleReading({
  required String? statusLabel,
  required bool isThreshold,
  required double payPercentage,
  required int threshold,
  required double penaltyDays,
  required double penaltyPercentage,
}) {
  if (statusLabel == null || statusLabel.isEmpty) return null;
  final status = statusLabel.toLowerCase();

  if (isThreshold) {
    if (threshold <= 0 || penaltyDays <= 0 || penaltyPercentage <= 0) {
      return null;
    }
    return 'Every $threshold day(s) of $status deducts '
        '${formatPayrollPercent(penaltyPercentage)} of '
        '${formatPayrollNumber(penaltyDays)} day(s) of wage.';
  }

  if (payPercentage >= 100) {
    return '$statusLabel is paid in full — this rule costs the employee nothing.';
  }
  return 'Each day of $status is paid at ${formatPayrollPercent(payPercentage)} '
      'of the daily wage '
      '(${formatPayrollPercent(100 - payPercentage)} deducted).';
}

// ── Widgets ─────────────────────────────────────────────────────────────────

/// A card-sized tile that opens another screen or sheet from the Payroll
/// Settings page (Attendance Pay Rules at the top, Disbursement Defaults at the
/// bottom).
class PayrollSettingsNavTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const PayrollSettingsNavTile({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: ShapeDecoration(
                  color: color.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(subtitle, style: theme.textTheme.labelLarge),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

/// Enabled / Disabled pill used throughout the settings cards.
class PayrollEnabledBadge extends StatelessWidget {
  final bool enabled;

  const PayrollEnabledBadge({super.key, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return GenericChip(
      label: enabled ? 'Enabled' : 'Disabled',
      color: enabled ? Colors.green : Colors.grey,
    );
  }
}

/// `fixed` → `Fixed`: the exemption choices come back lower-case.
String capitalizePayrollLabel(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
