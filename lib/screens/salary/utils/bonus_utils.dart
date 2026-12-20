import 'package:material_ui/material_ui.dart';

import '../../../models/salary/bonus_record_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/info_card.dart';
import 'salary_type_utils.dart';
import '../../../utils/date_formats.dart';

/// Helpers shared by the Bonus Types and Bonus Records screens. Money, status
/// chips and date-time formatting reuse `salary_type_utils.dart`.

String formatBonusDate(DateTime? dt) {
  if (dt == null) return '—';
  return dateFormat('MMM dd, yyyy').format(dt);
}

String formatBonusAmount(double? amount) =>
    amount == null ? '—' : formatSalaryTypeAmount(amount);

/// What a bonus type pays, as its calculation says it is read: the amount of a
/// fixed type, the share of salary of a percentage one, and for a performance
/// type its baseline when it has one.
String bonusTypeValueLabel({
  required String calculationType,
  double? defaultAmount,
  double? percentage,
}) {
  switch (calculationType) {
    case 'PERCENTAGE':
      return percentage == null
          ? '—'
          : '${formatSalaryTypePercentage(percentage)} of salary';
    case 'PERFORMANCE':
      return defaultAmount == null || defaultAmount == 0
          ? 'Performance based'
          : '${formatSalaryTypeAmount(defaultAmount)} baseline';
    default:
      return defaultAmount == null
          ? '—'
          : formatSalaryTypeAmount(defaultAmount);
  }
}

Color bonusStatusColor(String status) => switch (status) {
  'PENDING' => Colors.orange,
  'APPROVED' => Colors.blue,
  'REJECTED' => AppTheme.dangerColor,
  'PAID' => Colors.green,
  _ => Colors.grey,
};

/// The status's label: the server's `_display` text when the row carries one,
/// otherwise the status itself, capitalised.
String bonusStatusLabel(String status, String display) {
  if (display.isNotEmpty) return display;
  if (status.isEmpty) return '—';
  return status[0] + status.substring(1).toLowerCase();
}

/// Validates the amount/percentage a bonus type form carries, which depend on
/// its calculation type. Returns the warning to show, or `null` when fine.
///
/// A fixed type needs an amount above zero; a percentage one needs a share
/// above 0 and at most 100 (note: 100 is allowed here, unlike the allowance and
/// deduction types); a performance type's baseline is optional but not
/// negative.
String? validateBonusTypeAmounts({
  required String calculationType,
  required String amountText,
  required String percentageText,
}) {
  switch (calculationType) {
    case 'FIXED':
      final amount = double.tryParse(amountText.trim());
      if (amount == null || amount <= 0) {
        return 'Please enter a default amount greater than 0';
      }
      return null;
    case 'PERCENTAGE':
      final pct = double.tryParse(percentageText.trim());
      if (pct == null || pct <= 0 || pct > 100) {
        return 'A percentage must be greater than 0 and at most 100';
      }
      return null;
    case 'PERFORMANCE':
      if (amountText.trim().isEmpty) return null;
      final amount = double.tryParse(amountText.trim());
      if (amount == null || amount < 0) {
        return 'The baseline amount cannot be negative';
      }
      return null;
  }
  return null;
}

// ── Amount preview card ───────────────────────────────────────────────────────

/// How a bonus type works out for an employee: their salary, the type's rule
/// and the resulting amount, from `calculate-amount/`. A reference only — the
/// user states the amount to pay; [onUseAmount] copies the calculated figure
/// into the amount field when it differs from what was typed.
class BonusBreakdownCard extends StatelessWidget {
  final DataUiStatus status;
  final String? error;
  final BonusAmountPreview? preview;

  /// What is currently typed in the amount field, to say when it differs.
  final double? enteredAmount;
  final void Function(double amount)? onUseAmount;

  const BonusBreakdownCard({
    super.key,
    required this.status,
    this.error,
    this.preview,
    this.enteredAmount,
    this.onUseAmount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (status == DataUiStatus.loading) {
      return Row(
        spacing: 12,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          Text(
            'Calculating bonus breakdown...',
            style: theme.textTheme.labelLarge,
          ),
        ],
      );
    }
    if (status == DataUiStatus.error) {
      return Text(
        error ?? 'Could not work out the bonus amount',
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.error,
        ),
      );
    }
    final data = preview;
    if (data == null) return const SizedBox.shrink();

    final salary = data.salary;
    final rule = data.rule;
    final calculated = data.calculatedAmount;
    final calculationType = rule?.calculationType ?? data.calculationType;
    final differs =
        calculated != null &&
        enteredAmount != null &&
        (enteredAmount! - calculated).abs() > 0.004;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        InfoCardDetailed(
          icon: Icons.calculate_outlined,
          color: AppTheme.primaryColor,
          title: 'Bonus Breakdown',
          subtitle: data.bonusTypeName,
          rows: [
            if (salary != null) ...[
              InfoRow(
                icon: Icons.account_tree_outlined,
                label: 'Salary Structure',
                value: salary.isCustom
                    ? '${salary.structureName} (custom)'
                    : salary.structureName,
              ),
              if (salary.isHourly) ...[
                InfoRow(
                  icon: Icons.schedule_rounded,
                  label: 'Hourly Rate',
                  value: formatBonusAmount(salary.rate),
                ),
                InfoRow(
                  icon: Icons.timelapse_rounded,
                  label: 'Hours / Month',
                  value: salary.workingHoursPerMonth?.toStringAsFixed(0) ?? '—',
                ),
              ] else
                InfoRow(
                  icon: Icons.payments_outlined,
                  label: 'Base Salary',
                  value: formatBonusAmount(salary.rate),
                ),
              InfoRow(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Monthly Salary',
                value: formatBonusAmount(salary.monthlySalary),
              ),
            ] else
              const InfoRow(
                icon: Icons.info_outline_rounded,
                label: 'Salary',
                value: 'No active salary structure',
              ),
            InfoRow(
              icon: Icons.rule_rounded,
              label: 'Rule',
              value: bonusTypeValueLabel(
                calculationType: calculationType,
                defaultAmount: rule?.defaultAmount,
                percentage: rule?.percentage,
              ),
            ),
            InfoRow(
              icon: Icons.calculate_outlined,
              label: 'Calculated Bonus',
              value: formatBonusAmount(calculated),
            ),
          ],
        ),
        if (calculated == null && data.message.isNotEmpty)
          Text(
            data.message,
            style: theme.textTheme.labelLarge?.copyWith(color: Colors.orange),
          ),
        if (differs)
          Row(
            children: [
              Expanded(
                child: Text(
                  'The amount entered (${formatBonusAmount(enteredAmount)}) '
                  'differs from the calculated amount.',
                  style: theme.textTheme.labelLarge,
                ),
              ),
              if (onUseAmount != null)
                TextButton(
                  onPressed: () => onUseAmount!(calculated),
                  child: const Text('Use calculated'),
                ),
            ],
          ),
      ],
    );
  }
}
