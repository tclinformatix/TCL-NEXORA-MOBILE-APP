import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/widgets/general/kpi_grid.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/salaryAdvance/my_advance_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'salary_advance_utils.dart';

// Pieces shared by the My Advances list and the My Advance details page.

/// Route arguments for the employee's own advance page. [companyId] is the
/// employee's company, known from the portfolio the list already loaded; it
/// scopes the edit form's pay-period lookup, and the page falls back to its own
/// portfolio fetch when opened without one.
class MyAdvanceDetailsArgs {
  final int advanceId;
  final int? companyId;

  const MyAdvanceDetailsArgs({required this.advanceId, this.companyId});
}

// ── Confirmations ─────────────────────────────────────────────────────────────

/// Submitting hands the request to the approvers and takes it out of the
/// applicant's control, so it asks first. True if confirmed.
Future<bool> confirmSubmitMyAdvance(
  BuildContext context, {
  required String amount,
}) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.send_rounded,
      primaryColor: Colors.teal,
      title: 'Submit Advance Request',
      subtitle:
          'Send this ${formatAmount(amount)} advance request to your approvers? Once submitted you can no longer edit or withdraw it yourself.',
      isIrreversible: true,
      confirmLabel: 'Submit',
      confirmIcon: Icons.send_rounded,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

Future<bool> confirmDeleteMyAdvance(
  BuildContext context, {
  required String amount,
}) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => DeleteDialog(
      title: 'Delete Advance Request',
      subtitle: 'Delete this advance request? This cannot be undone.',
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

/// The four figures above the tabs: what is still owed, what comes out of the
/// next payslip, and the lifetime totals.
class MyAdvanceSummary extends StatelessWidget {
  final MyAdvancePortfolio portfolio;

  const MyAdvanceSummary({super.key, required this.portfolio});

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
                    ? '$openCount open advance${openCount == 1 ? '' : 's'}'
                    : 'nothing outstanding',
                color: outstanding > 0 ? AppTheme.dangerColor : Colors.green,
              ),
              AnalyticsKpiTile(
                icon: Icons.event_repeat_rounded,
                label: 'Next Recovery',
                value: formatAmount(next.totalDue),
                detail: next.payPeriodName ?? 'no pay period scheduled',
                color: Colors.blue,
              ),
              AnalyticsKpiTile(
                icon: Icons.upload_outlined,
                label: 'Total Advanced',
                value: formatAmount(summary.totalTaken),
                detail:
                    '${summary.advanceCount} '
                    'advance${summary.advanceCount == 1 ? '' : 's'} to date',
                color: AppTheme.primaryColor,
              ),
              AnalyticsKpiTile(
                icon: Icons.download_done_rounded,
                label: 'Total Recovered',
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

// ── Advance card ──────────────────────────────────────────────────────────────

/// One of the employee's advances as a list card, whichever tab it is on. The
/// whole card opens the advance's page; the actions available on it (a Draft's
/// Edit / Submit / Delete) are the items of a menu at the top right, the
/// convention for list cards. An action that is null isn't offered, so the
/// caller decides it from the permission *and* the advance's own `can_*` flag,
/// and with none the menu button is absent altogether.
class MyAdvanceCard extends StatelessWidget {
  final MyAdvanceEntry entry;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onSubmit;
  final VoidCallback? onDelete;

  const MyAdvanceCard({
    super.key,
    required this.entry,
    required this.onTap,
    this.onEdit,
    this.onSubmit,
    this.onDelete,
  });

  /// Statuses whose money has been paid out, so recovery progress means
  /// something. A Draft, a Pending request or a rejected one has none to show.
  static const _paidOutStatuses = {'DISBURSED', 'PAID', 'RECOVERED'};

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final advance = entry.summary;
    final hasMenu = onEdit != null || onSubmit != null || onDelete != null;
    final showProgress = _paidOutStatuses.contains(advance.status);
    final outstanding = double.tryParse(advance.remainingBalance) ?? 0;
    final nextDue = entry.nextDue;
    final statusColor = advance.isSettled
        ? Colors.green
        : salaryAdvanceStatusColor(advance.status);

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
                                  label: 'Advance #${advance.id}',
                                  color: AppTheme.secondaryColor,
                                  fontSize: textTheme.labelLarge?.fontSize,
                                ),
                                SolidColorChip(
                                  label: advance.isSettled
                                      ? 'Cleared'
                                      : (advance.statusDisplay.isEmpty
                                            ? salaryAdvanceStatusLabel(
                                                advance.status,
                                              )
                                            : advance.statusDisplay),
                                  color: statusColor,
                                  fontSize: textTheme.labelLarge?.fontSize,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatAmount(advance.advanceAmount),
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
                    // Repaid in full from one salary now; only advances raised
                    // before that rule still carry installments.
                    Text(
                      isSinglePeriodAdvance(advance.recoveryInstallments)
                          ? 'Taken: ${formatDate(advance.advanceDate)}  •  Repaid in full from one salary'
                          : 'Taken: ${formatDate(advance.advanceDate)}  •  Installment: ${formatAmount(advance.installmentAmount)} × ${advance.recoveryInstallments}',
                      style: textTheme.labelLarge,
                    ),
                    if (nextDue != null)
                      Text(
                        'Next recovery: ${nextDue.payPeriodName.isEmpty ? '—' : nextDue.payPeriodName}  •  ${formatAmount(nextDue.due)}',
                        style: textTheme.labelLarge,
                      ),
                    if (showProgress) ...[
                      const SizedBox(height: 2),
                      LinearProgressIndicator(
                        borderRadius: BorderRadius.circular(6),
                        value: (advance.recoveredPercentage / 100).clamp(
                          0.0,
                          1.0,
                        ),
                        minHeight: 6,
                        color: advance.isSettled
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
                              title: 'Recovered: ',
                              value:
                                  '${formatAmount(advance.recoveredAmount)} (${advance.recoveredPercentage.toStringAsFixed(0)}%)',
                              style: textTheme.labelLarge,
                            ),
                            TitleValueText(
                              title: 'Outstanding: ',
                              value: formatAmount(advance.remainingBalance),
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
