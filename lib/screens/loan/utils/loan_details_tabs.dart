import 'package:material_ui/material_ui.dart';

import '../../../models/loan/loan_details_models.dart';
import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/chips.dart';
import '../../salaryAdvance/utils/salary_advance_details_tabs.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart';
import 'loan_utils.dart';

// The tab bodies of the loan details screens. Each is purely presentational —
// the screen passes the slice's status / error / data and the callbacks — and
// is built on the salary advance tabs' chrome (loading, error + retry,
// pull-to-refresh), which the two details screens share.

// ── Repayment schedule ────────────────────────────────────────────────────────

({String label, Color color}) _periodStatusMeta(String status) =>
    switch (status) {
      'past' => (label: 'Paid', color: Colors.green),
      'current' => (label: 'Current', color: Colors.blue),
      // A period payroll deliberately suspended the deduction for. It is
      // neither a payment nor a missed one, and must not read as either.
      'skipped' => (label: 'Skipped', color: Colors.blueGrey),
      _ => (label: 'To Be Paid', color: Colors.orange),
    };

/// The full repayment schedule of one loan, every pay period from the first
/// repayment through to the final installment: what was collected, what is due
/// this period, and the projection for the rest. Fed by
/// `employee-statistics → current_loan` on the management page and by the
/// portfolio row on My Loan.
class LoanRepaymentScheduleTab extends StatelessWidget {
  final DataUiStatus status;
  final String? error;
  final LoanScheduleStats? loan;
  final Future<void> Function() onRefresh;

  /// Null hides the voucher links' tap (see [SalaryAdvanceVoucherLink]) — an
  /// employee has no business in Accounting.
  final ValueChanged<String>? onOpenVoucher;

  /// Overrides the explanation shown when there are no schedule rows yet.
  final String? emptyScheduleMessage;

  const LoanRepaymentScheduleTab({
    super.key,
    required this.status,
    required this.error,
    required this.loan,
    required this.onRefresh,
    this.onOpenVoucher,
    this.emptyScheduleMessage,
  });

  @override
  Widget build(BuildContext context) {
    final state = detailsTabStateSlivers(
      context,
      status: status,
      error: error,
      fallbackError: 'Failed to load the repayment schedule',
      onRetry: onRefresh,
    );
    if (state != null) {
      return DetailsTabScroll(onRefresh: onRefresh, slivers: state);
    }

    final loan = this.loan;
    if (loan == null) {
      return DetailsTabScroll(
        onRefresh: onRefresh,
        slivers: const [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text('No repayment schedule available')),
          ),
        ],
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final taken = double.tryParse(loan.loanAmount) ?? 0;
    final paid = double.tryParse(loan.totalPaid) ?? 0;
    final remaining = double.tryParse(loan.remainingBalance) ?? 0;
    final progress = taken > 0 ? (paid / taken).clamp(0.0, 1.0) : 0.0;
    final rows = loan.periodBreakdown;

    return DetailsTabScroll(
      onRefresh: onRefresh,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          sliver: SliverList.list(
            children: [
              DetailsSummaryTile(
                icon: Icons.request_quote_outlined,
                label: 'Loan Amount',
                value: formatAmount(loan.loanAmount),
                detail: '${loan.totalInstallments} installments',
                color: AppTheme.primaryColor,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.download_done_rounded,
                label: 'Total Repaid',
                value: formatAmount(loan.totalPaid),
                detail:
                    '${loan.settledPeriods} of ${rows.length} periods settled',
                color: Colors.green,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Remaining Balance',
                value: formatAmount(loan.remainingBalance),
                detail: remaining <= 0
                    ? 'Fully repaid'
                    : '${formatAmount(loan.installmentAmount)} per period',
                color: remaining > 0 ? AppTheme.dangerColor : Colors.green,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Repayment progress', style: textTheme.labelLarge),
                  Text(
                    '${(progress * 100).toStringAsFixed(1)}%',
                    style: textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                borderRadius: BorderRadius.circular(6),
                value: progress,
                minHeight: 8,
                color: remaining <= 0 ? Colors.green : AppTheme.primaryColor,
              ),
              const SizedBox(height: 16),
              Text(
                'Repayment Breakdown',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Collected ${formatAmount(loan.collectedTotal.toString())}  •  Scheduled ${formatAmount(loan.dueTotal.toString())}',
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    emptyScheduleMessage ??
                        'No repayment schedule yet — it appears once the loan is approved and a repayment start date is set.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall,
                  ),
                )
              else
                for (var i = 0; i < rows.length; i++)
                  _ScheduleRow(
                    index: i + 1,
                    row: rows[i],
                    onOpenVoucher: onOpenVoucher,
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  final int index;
  final SalaryAdvancePeriodBreakdownRow row;
  final ValueChanged<String>? onOpenVoucher;

  const _ScheduleRow({
    required this.index,
    required this.row,
    required this.onOpenVoucher,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final meta = _periodStatusMeta(row.status);
    final collected = row.collectedValue;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$index.  ${row.payPeriodName.isEmpty ? '—' : row.payPeriodName}',
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (row.isEstimated)
                        OutlinedChip(
                          label: 'projected',
                          color: Colors.blueGrey,
                          fontSize: textTheme.labelMedium?.fontSize,
                        ),
                    ],
                  ),
                ),
                SolidColorChip(
                  label: meta.label,
                  color: meta.color,
                  fontSize: textTheme.labelLarge?.fontSize,
                ),
              ],
            ),
            Wrap(
              spacing: 24,
              runSpacing: 4,
              children: [
                DetailsFigure(
                  label: 'Amount Due',
                  value: formatAmount(row.due),
                ),
                DetailsFigure(
                  label: 'Amount Collected',
                  value: formatAmount(row.collected),
                  color: collected > 0 ? Colors.green : null,
                ),
              ],
            ),
            // A repayment has no voucher of its own — it is a credit inside
            // that month's payroll accrual, which is what this links to.
            if (collected > 0)
              Row(
                spacing: 6,
                children: [
                  Text('Recognised in:', style: textTheme.labelMedium),
                  Flexible(
                    child: SalaryAdvanceVoucherLink(
                      voucher: row.voucher,
                      showStatus: false,
                      emptyLabel: 'not posted yet',
                      onOpen: onOpenVoucher,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ── Amortization ──────────────────────────────────────────────────────────────

/// What each installment of the loan is made of — principal and interest, split
/// once at disbursement. Distinct from the repayment schedule, which answers
/// "what comes out of which pay period".
///
/// Only offered when the loan has a schedule (see [LoanAmortization.hasSchedule]);
/// a loan disbursed while interest was off never got one, and that is the
/// normal case rather than an error.
class LoanAmortizationTab extends StatelessWidget {
  final DataUiStatus status;
  final LoanAmortization? amortization;
  final Future<void> Function() onRefresh;

  const LoanAmortizationTab({
    super.key,
    required this.status,
    required this.amortization,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final state = detailsTabStateSlivers(
      context,
      status: status,
      error: null,
      fallbackError: 'Failed to load the amortization schedule',
      onRetry: onRefresh,
    );
    if (state != null) {
      return DetailsTabScroll(onRefresh: onRefresh, slivers: state);
    }

    final data = amortization;
    final textTheme = Theme.of(context).textTheme;
    if (data == null || !data.hasSchedule) {
      return DetailsTabScroll(
        onRefresh: onRefresh,
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'This loan has no amortization schedule. One is generated at disbursement only when the company has interest enabled — without it the loan is repaid as pure principal, which the repayment schedule already shows.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return DetailsTabScroll(
      onRefresh: onRefresh,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          sliver: SliverList.list(
            children: [
              // Says plainly whether these rows are driving payroll. A schedule
              // can outlive the flag that created it, and a table shown without
              // this would imply an interest split no longer being applied.
              if (!data.interestEnabled) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: ShapeDecoration(
                    color: Colors.amber.withAlpha(40),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 18),
                      Expanded(
                        child: Text(
                          'Interest is currently switched off for this company, so payroll is not recovering against this schedule — deductions are treated as pure principal. The schedule is kept as it was generated.',
                          style: textTheme.labelLarge,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              DetailsSummaryTile(
                icon: Icons.account_balance_outlined,
                label: 'Principal',
                value: formatAmount(data.principal),
                detail: 'the amount borrowed',
                color: AppTheme.primaryColor,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.percent_rounded,
                label: 'Interest',
                value: formatAmount(data.interest),
                detail: 'at ${formatPercent(data.interestRate)}',
                color: Colors.orange,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.summarize_outlined,
                label: 'Total Payable',
                value: formatAmount(data.totalPayable),
                detail: 'principal plus interest',
                color: AppTheme.secondaryColor,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.playlist_add_check_rounded,
                label: 'Installments Paid',
                value: '${data.paidCount} / ${data.schedule.length}',
                detail: data.isReducingBalance
                    ? 'reducing balance'
                    : 'flat rate',
                color: data.paidCount == data.schedule.length
                    ? Colors.green
                    : Colors.blue,
              ),
              const SizedBox(height: 16),
              for (final row in data.schedule) _InstallmentCard(row: row),
            ],
          ),
        ),
      ],
    );
  }
}

class _InstallmentCard extends StatelessWidget {
  final LoanInstallmentRow row;

  const _InstallmentCard({required this.row});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (label, color) = row.isPaid
        ? ('Paid', Colors.green)
        : row.isPartPaid
        // A bi-weekly payroll settles an installment in two halves, so "part
        // paid" is a normal state, not a shortfall.
        ? ('Part paid', Colors.blue)
        : ('Due', Colors.orange);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '#${row.installmentNo}  •  ${formatDate(row.dueDate)}',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                SolidColorChip(
                  label: label,
                  color: color,
                  fontSize: textTheme.labelLarge?.fontSize,
                ),
              ],
            ),
            Wrap(
              spacing: 24,
              runSpacing: 4,
              children: [
                DetailsFigure(
                  label: 'Principal',
                  value: formatAmount(row.principal),
                ),
                DetailsFigure(
                  label: 'Interest',
                  value: formatAmount(row.interest),
                  color: Colors.orange,
                ),
                DetailsFigure(
                  label: 'Installment',
                  value: formatAmount(row.total),
                ),
              ],
            ),
            Text(
              row.payPeriodName.isNotEmpty
                  ? 'Recovered in ${row.payPeriodName}'
                  : (row.isPartPaid
                        ? '${formatAmount(row.paidAmount)} so far'
                        : 'Not recovered yet'),
              style: textTheme.labelLarge,
            ),
          ],
        ),
      ),
    );
  }
}

// ── The borrower's other loans ────────────────────────────────────────────────

/// `employee-statistics → other_loans` + `summary`: every *other* loan the
/// borrower holds (before or after this one), each a way into that loan's own
/// details.
class LoanHistoryTab extends StatelessWidget {
  final DataUiStatus status;
  final String? error;
  final LoanEmployeeStatistics? stats;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onOpenLoan;

  const LoanHistoryTab({
    super.key,
    required this.status,
    required this.error,
    required this.stats,
    required this.onRefresh,
    required this.onOpenLoan,
  });

  @override
  Widget build(BuildContext context) {
    final state = detailsTabStateSlivers(
      context,
      status: status,
      error: error,
      fallbackError: 'Failed to load loan history',
      onRetry: onRefresh,
    );
    if (state != null) {
      return DetailsTabScroll(onRefresh: onRefresh, slivers: state);
    }

    final stats = this.stats;
    if (stats == null) {
      return DetailsTabScroll(
        onRefresh: onRefresh,
        slivers: const [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text('No loan history available')),
          ),
        ],
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final summary = stats.summary;
    final outstanding = double.tryParse(summary.totalOutstanding) ?? 0;

    return DetailsTabScroll(
      onRefresh: onRefresh,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          sliver: SliverList.list(
            children: [
              DetailsSummaryTile(
                icon: Icons.description_outlined,
                label: 'Loans Taken',
                value: summary.loanCount.toString(),
                color: AppTheme.secondaryColor,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.upload_outlined,
                label: 'Lifetime Borrowed',
                value: formatAmount(summary.totalTaken),
                color: AppTheme.primaryColor,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.download_outlined,
                label: 'Lifetime Repaid',
                value: formatAmount(summary.totalRecovered),
                color: Colors.green,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Still Outstanding',
                value: formatAmount(summary.totalOutstanding),
                color: outstanding > 0 ? AppTheme.dangerColor : Colors.green,
              ),
              const SizedBox(height: 16),
              Text(
                'Employee Loan History',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Excludes the loan shown above',
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              if (stats.otherLoans.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'This is the employee’s only loan on record.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall,
                  ),
                )
              else
                for (final loan in stats.otherLoans)
                  LoanHistoryCard(loan: loan, onTap: () => onOpenLoan(loan.id)),
            ],
          ),
        ),
      ],
    );
  }
}

/// One loan of a borrower's, as a tappable card.
class LoanHistoryCard extends StatelessWidget {
  final LoanHistoryEntry loan;
  final VoidCallback onTap;

  const LoanHistoryCard({super.key, required this.loan, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final outstanding = double.tryParse(loan.remainingBalance) ?? 0;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      loan.loanType.isEmpty
                          ? 'Loan #${loan.id}'
                          : loan.loanType,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                  if (loan.isSettled)
                    SolidColorChip(
                      label: 'Cleared',
                      color: Colors.green,
                      fontSize: textTheme.labelLarge?.fontSize,
                    )
                  else
                    SolidColorChip(
                      label: loan.statusDisplay.isEmpty
                          ? loanStatusLabel(loan.status)
                          : loan.statusDisplay,
                      color: loanStatusColor(loan.status),
                      fontSize: textTheme.labelLarge?.fontSize,
                    ),
                ],
              ),
              Text(
                '${formatDate(loan.loanDate)}  •  ${loan.totalInstallments} × ${formatAmount(loan.installmentAmount)}',
                style: textTheme.labelLarge,
              ),
              Wrap(
                spacing: 24,
                runSpacing: 4,
                children: [
                  DetailsFigure(
                    label: 'Amount',
                    value: formatAmount(loan.loanAmount),
                  ),
                  DetailsFigure(
                    label: 'Repaid',
                    value: formatAmount(loan.recoveredAmount),
                    color: Colors.green,
                  ),
                  DetailsFigure(
                    label: 'Outstanding',
                    value: formatAmount(loan.remainingBalance),
                    color: outstanding > 0 ? AppTheme.dangerColor : null,
                  ),
                ],
              ),
              LinearProgressIndicator(
                borderRadius: BorderRadius.circular(6),
                value: (loan.repaidPercentage / 100).clamp(0.0, 1.0),
                minHeight: 6,
                color: loan.isSettled ? Colors.green : AppTheme.primaryColor,
              ),
              Text(
                '${loan.repaidPercentage.toStringAsFixed(0)}% repaid',
                style: textTheme.labelMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
