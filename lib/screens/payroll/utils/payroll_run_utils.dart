import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_run_models.dart';
import '../../../theme/app_theme.dart';

/// One stage of a run's life, as the pipeline strip and the lifecycle stepper
/// draw it.
typedef PayrollRunStage = ({
  String status,
  String label,
  IconData icon,
  Color color,
});

/// The run's life as stages. APPROVED reads "Awaiting Pay" on the pipeline
/// because that is what an approved run is waiting for.
const List<PayrollRunStage> payrollRunPipeline = [
  (
    status: PayrollRunStatus.draft,
    label: 'Draft',
    icon: Icons.note_add_outlined,
    color: Colors.blueGrey,
  ),
  (
    status: PayrollRunStatus.calculated,
    label: 'Calculated',
    icon: Icons.calculate_outlined,
    color: Colors.cyan,
  ),
  (
    status: PayrollRunStatus.finalized,
    label: 'Finalized',
    icon: Icons.done_all_rounded,
    color: Colors.indigo,
  ),
  (
    status: PayrollRunStatus.approved,
    label: 'Awaiting Pay',
    icon: Icons.send_to_mobile_outlined,
    color: Colors.orange,
  ),
  (
    status: PayrollRunStatus.paid,
    label: 'Paid',
    icon: Icons.account_balance_wallet_outlined,
    color: Colors.green,
  ),
];

Color payrollRunStageColor(String status) => switch (status.toUpperCase()) {
  PayrollRunStatus.draft => Colors.blueGrey,
  PayrollRunStatus.processing => Colors.amber.shade800,
  PayrollRunStatus.calculated => Colors.cyan.shade700,
  PayrollRunStatus.finalized => Colors.indigo,
  PayrollRunStatus.approved => Colors.orange.shade800,
  PayrollRunStatus.paid => Colors.green,
  PayrollRunStatus.cancelled => AppTheme.dangerColor,
  _ => Colors.grey,
};

/// `danger` / `warning` / `success` / `info` / `muted` as a colour.
Color payrollToneColor(String tone) => switch (tone) {
  'danger' => AppTheme.dangerColor,
  'warning' => Colors.orange.shade800,
  'success' => Colors.green,
  'info' => Colors.blue,
  'primary' => AppTheme.primaryColor,
  _ => Colors.blueGrey,
};

/// A large amount in crore / lakh / thousand, as the charts label it.
String payrollCompactMoney(num value) {
  final amount = value.toDouble();
  if (amount >= 10000000) {
    return '৳${(amount / 10000000).toStringAsFixed(2)} Cr';
  }
  if (amount >= 100000) return '৳${(amount / 100000).toStringAsFixed(2)} L';
  if (amount >= 1000) return '৳${(amount / 1000).toStringAsFixed(1)} K';
  return '৳${amount.toStringAsFixed(0)}';
}

/// [part] of [whole] as a 0–100 share; 0 when there is no whole.
double payrollShare(num part, num whole) =>
    whole > 0 ? (part / whole * 100).clamp(0, 100).toDouble() : 0;

/// "MK" for "Md. Karim".
String payrollInitials(String name) {
  final parts = name
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => p[0].toUpperCase());
  return parts.isEmpty ? '?' : parts.join();
}
