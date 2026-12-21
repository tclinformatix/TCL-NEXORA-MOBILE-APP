import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/widgets/general/kpi_grid.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/loan/my_loan_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart'
    show formatAmount, formatDate;
import 'loan_utils.dart';

// Pieces shared by the My Loans list and the My Loan details page.

// ── Confirmations ─────────────────────────────────────────────────────────────

/// Submitting hands the request to the approvers and takes it out of the
/// applicant's control, so it asks first. True if confirmed.
Future<bool> confirmSubmitMyLoan(
  BuildContext context, {
  required String amount,
}) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.send_rounded,
      primaryColor: Colors.teal,
      title: 'Submit Loan Request',
      subtitle:
          'Send this ${formatAmount(amount)} loan request to your approvers? Once submitted you can no longer edit or withdraw it yourself.',
      isIrreversible: true,
      confirmLabel: 'Submit',
      confirmIcon: Icons.send_rounded,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

Future<bool> confirmDeleteMyLoan(
  BuildContext context, {
  required String amount,
}) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => DeleteDialog(
      title: 'Delete Loan Request',
      subtitle: 'Delete this loan request? This cannot be undone.',
      content: Text(
        formatAmount(amount),
        style: Theme.of(
          dialogContext,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      isIrreversible: true,
      onDelete: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

// ── Summary ───────────────────────────────────────────────────────────────────

/// The four figures a borrower opens this page to read: what is still owed, what
/// comes out of the next payslip, and the lifetime totals. Next deduction comes
/// early because it is the only one that is about to happen.
class MyLoanSummary extends StatelessWidget {
  final MyLoanPortfolio portfolio;

  const MyLoanSummary({super.key, required this.portfolio});

  @override
  Widget build(BuildContext context) {
    final summary = portfolio.summary;
    final outstanding = double.tryParse(summary.totalOutstanding) ?? 0;
    final openCount = portfolio.active.length;
    final next = portfolio.nextDeduction;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        spacing: 8,
        mainAxisSize: MainAxisSize.min,
        children: [
          KpiGrid(
            baseRatio: 1.5,
            tiles: [
              AnalyticsKpiTile(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Total Outstanding',
                value: formatAmount(summary.totalOutstanding),
                detail: openCount > 0
                    ? '$openCount open loan${openCount == 1 ? '' : 's'}'
                    : 'nothing outstanding',
                color: outstanding > 0 ? AppTheme.dangerColor : Colors.green,
              ),
              AnalyticsKpiTile(
                icon: Icons.event_repeat_rounded,
                label: 'Next Deduction',
                value: formatAmount(next.totalDue),
                detail: next.payPeriodName ?? 'no pay period scheduled',
                color: Colors.blue,
              ),
              AnalyticsKpiTile(
                icon: Icons.upload_outlined,
                label: 'Total Borrowed',
                value: formatAmount(summary.totalTaken),
                detail:
                    '${summary.loanCount} loan${summary.loanCount == 1 ? '' : 's'} to date',
                color: AppTheme.primaryColor,
              ),
              AnalyticsKpiTile(
                icon: Icons.download_done_rounded,
                label: 'Total Repaid',
                value: formatAmount(summary.totalRecovered),
                detail: portfolio.pending.isEmpty
                    ? 'nothing pending'
                    : '${portfolio.pending.length} awaiting approval',
                color: Colors.green,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Loan card ─────────────────────────────────────────────────────────────────

/// One of the employee's loans as a list card, whichever tab it is on. The
/// whole card opens the loan's page; the actions available on it (a Draft's
/// Edit / Submit / Delete) are the items of a menu at the top right, the
/// convention for list cards. An action that is null isn't offered, so the
/// caller decides it from the permission *and* the loan's own `can_*` flag, and
/// with none the menu button is absent altogether.
class MyLoanCard extends StatelessWidget {
  final MyLoanEntry entry;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onSubmit;
  final VoidCallback? onDelete;

  const MyLoanCard({
    super.key,
    required this.entry,
    required this.onTap,
    this.onEdit,
    this.onSubmit,
    this.onDelete,
  });

  /// Statuses whose money has been paid out, so repayment progress means
  /// something. A Draft, a Pending request or a rejected one has none to show.
  static const _paidOutStatuses = {'DISBURSED', 'ACTIVE', 'COMPLETED'};

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final loan = entry.summary;
    final hasMenu = onEdit != null || onSubmit != null || onDelete != null;
    final showProgress = _paidOutStatuses.contains(loan.status.toUpperCase());
    final outstanding = double.tryParse(loan.remainingBalance) ?? 0;
    final nextDue = entry.nextDue;
    final statusColor = loan.isSettled
        ? Colors.green
        : loanStatusColor(loan.status);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 0, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, right: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 16,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                GenericChip(
                                  label: loan.loanType.isEmpty
                                      ? 'Loan #${loan.id}'
                                      : loan.loanType,
                                  color: AppTheme.secondaryColor,
                                  fontSize: textTheme.labelLarge?.fontSize,
                                ),
                                SolidColorChip(
                                  label: loan.isSettled
                                      ? 'Cleared'
                                      : (loan.statusDisplay.isEmpty
                                            ? loanStatusLabel(loan.status)
                                            : loan.statusDisplay),
                                  color: statusColor,
                                  fontSize: textTheme.labelLarge?.fontSize,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatAmount(loan.loanAmount),
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (hasMenu)
                    PopupMenuButton<void>(
                      itemBuilder: (context) => [
                        if (onEdit != null)
                          PopupMenuItem(
                            onTap: onEdit,
                            child: const Text('Edit'),
                          ),
                        if (onSubmit != null)
                          PopupMenuItem(
                            onTap: onSubmit,
                            child: const Text('Submit for Approval'),
                          ),
                        if (onDelete != null)
                          PopupMenuItem(
                            onTap: onDelete,
                            child: const Text('Delete'),
                          ),
                      ],
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      'Taken: ${formatDate(loan.loanDate)}  •  ${loan.totalInstallments} × ${formatAmount(loan.installmentAmount)}',
                      style: textTheme.labelLarge,
                    ),
                    if (entry.deductionSkipped)
                      Text(
                        'This period\'s deduction is skipped',
                        style: textTheme.labelLarge?.copyWith(
                          color: Colors.orange,
                        ),
                      )
                    else if (nextDue != null)
                      Text(
                        'Next deduction: ${nextDue.payPeriodName.isEmpty ? '—' : nextDue.payPeriodName}  •  ${formatAmount(nextDue.due)}',
                        style: textTheme.labelLarge,
                      ),
                    if (showProgress) ...[
                      const SizedBox(height: 2),
                      LinearProgressIndicator(
                        borderRadius: BorderRadius.circular(6),
                        value: (loan.repaidPercentage / 100).clamp(0.0, 1.0),
                        minHeight: 6,
                        color: loan.isSettled
                            ? Colors.green
                            : AppTheme.primaryColor,
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 4,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            TitleValueText(
                              title: 'Repaid: ',
                              value:
                                  '${formatAmount(loan.recoveredAmount)} (${loan.repaidPercentage.toStringAsFixed(0)}%)',
                              style: textTheme.labelLarge,
                            ),
                            TitleValueText(
                              title: 'Outstanding: ',
                              value: formatAmount(loan.remainingBalance),
                              style: textTheme.labelLarge?.copyWith(
                                color: outstanding > 0
                                    ? AppTheme.dangerColor
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
