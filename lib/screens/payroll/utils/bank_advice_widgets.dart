import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/bank_advice_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'payroll_disbursement_utils.dart';

final RoundedSuperellipseBorder _cardShape = RoundedSuperellipseBorder(
  borderRadius: BorderRadius.circular(16),
);

/// The status as a solid chip, in the colours the disbursement page already
/// gives a letter (issued blue, disbursed green, cancelled red).
class BankAdviceStatusChip extends StatelessWidget {
  final String status;
  final String label;

  const BankAdviceStatusChip({
    super.key,
    required this.status,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return SolidColorChip(
      label: label,
      color: payrollAdviceStatusColor(status),
      labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

/// One letter in the register: reference, date, status, who and how much.
class BankAdviceCard extends StatelessWidget {
  final BankAdviceSummary advice;
  final VoidCallback? onTap;

  const BankAdviceCard({super.key, required this.advice, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: _cardShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      advice.referenceNo.isEmpty ? '—' : advice.referenceNo,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  BankAdviceStatusChip(
                    status: advice.status,
                    label: advice.statusLabel,
                  ),
                ],
              ),
              Wrap(
                spacing: 24,
                runSpacing: 2,
                children: [
                  TitleValueText(
                    title: 'Date:',
                    value: payrollDate(advice.adviceDate),
                    style: labelStyle,
                  ),
                  TitleValueText(
                    title: 'People:',
                    value: '${advice.employeeCount}',
                    style: labelStyle,
                  ),
                  TitleValueText(
                    title: 'Amount:',
                    value: payrollMoney(advice.totalAmount),
                    style: labelStyle,
                    valueStyle: labelStyle?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ],
              ),
              if (advice.bankName.isNotEmpty || advice.branchName.isNotEmpty)
                Text(
                  [
                    advice.bankName,
                    advice.branchName,
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: labelStyle,
                ),
              Text(advice.coverage, style: labelStyle),
              if (advice.payPeriodName.isNotEmpty || advice.runName.isNotEmpty)
                Text(
                  [
                    advice.payPeriodName,
                    advice.runName,
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: labelStyle,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of a letter's schedule. A row with no account number is marked in
/// red: the bank cannot credit it.
class BankAdviceLineCard extends StatelessWidget {
  final BankAdviceLine line;

  const BankAdviceLineCard({super.key, required this.line});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final details = [
      line.employeeCode,
      line.designation,
      line.projectCode,
    ].where((s) => s.isNotEmpty).join(' · ');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      shape: _cardShape,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 26),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${line.serial}',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    line.employeeName.isEmpty ? '—' : line.employeeName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (details.isNotEmpty) Text(details, style: labelStyle),
                  Text(
                    line.missingAccount
                        ? 'A/C: Missing'
                        : 'A/C: ${line.accountNumber}',
                    style: labelStyle?.copyWith(
                      fontFamily: 'monospace',
                      color: line.missingAccount ? AppTheme.dangerColor : null,
                      fontWeight: line.missingAccount ? FontWeight.bold : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              payrollMoney(line.amount),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
