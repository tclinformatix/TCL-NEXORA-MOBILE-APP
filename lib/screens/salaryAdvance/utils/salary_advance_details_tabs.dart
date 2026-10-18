import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';

import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'salary_advance_utils.dart';

// The tab bodies of the salary advance details screen. Each one is purely
// presentational — the screen passes the slice's status/error/data and the
// callbacks — so the screen file stays about wiring.

// ── Shared pieces ─────────────────────────────────────────────────────────────
//
// Public because the Loan details page builds its tabs from them too (it lives
// in lib/screens/loan/): the two details screens share one tab chrome.

/// Loading / error / empty chrome every tab shares, as slivers for a
/// `CustomScrollView` wrapped in a `RefreshIndicator`.
List<Widget>? detailsTabStateSlivers(
  BuildContext context, {
  required DataUiStatus status,
  required String? error,
  required String fallbackError,
  required VoidCallback onRetry,
}) {
  if (status == DataUiStatus.initial || status == DataUiStatus.loading) {
    return const [
      SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 3, itemHeight: 150),
      ),
    ];
  }
  if (status == DataUiStatus.error) {
    return [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                Text(
                  error ?? fallbackError,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      ),
    ];
  }
  return null;
}

class DetailsTabScroll extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final List<Widget> slivers;

  const DetailsTabScroll({
    super.key,
    required this.onRefresh,
    required this.slivers,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(slivers: slivers),
    );
  }
}

/// A small label-over-value figure.
class DetailsFigure extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const DetailsFigure({
    super.key,
    required this.label,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LabelValueText(
      label: label,
      value: value,
      valueStyle: textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.bold,
        color: color,
      ),
    );
  }
}

class DetailsSummaryTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final Color color;

  const DetailsSummaryTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: textTheme.labelLarge),
                  Text(
                    value,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  if (detail != null)
                    Text(detail!, style: textTheme.labelLarge),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ERP voucher status, as the web's `VoucherLink` words it. `SUBMITTED` is
/// where a disbursement voucher rests until Accounting posts it, so it must
/// not read as "in the ledger".
({String label, Color color}) voucherStatusMeta(String status) =>
    switch (status) {
      'SUBMITTED' => (label: 'Awaiting posting', color: Colors.orange),
      'POSTED' => (label: 'Posted', color: Colors.green),
      'REVERSED' => (label: 'Reversed', color: Colors.blueGrey),
      'CANCELLED' => (label: 'Cancelled', color: Colors.blueGrey),
      'FAILED' => (label: 'Not posted', color: AppTheme.dangerColor),
      _ => (label: status, color: Colors.green),
    };

/// A voucher as a tappable chip: its number plus its status, opening the
/// voucher in Accounting when it has a journal entry to open. A failed posting
/// has nothing to open — it shows ERP's own reason instead. With no [onOpen]
/// (the viewer has no business in Accounting) it is the same chip, not tappable.
class SalaryAdvanceVoucherLink extends StatelessWidget {
  final SalaryAdvanceVoucher? voucher;
  final bool showStatus;
  final String emptyLabel;
  final ValueChanged<String>? onOpen;

  const SalaryAdvanceVoucherLink({
    super.key,
    required this.voucher,
    this.onOpen,
    this.showStatus = true,
    this.emptyLabel = '—',
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final voucher = this.voucher;
    if (voucher == null) {
      return Text(emptyLabel, style: textTheme.labelLarge);
    }
    final meta = voucherStatusMeta(voucher.status);

    if (voucher.status == 'FAILED') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          SolidColorChip(
            label: meta.label,
            color: meta.color,
            fontSize: textTheme.labelMedium?.fontSize,
          ),
          if (voucher.lastError != null)
            Text(
              voucher.lastError!,
              style: textTheme.labelMedium?.copyWith(color: meta.color),
            ),
        ],
      );
    }

    final journalEntryId = onOpen == null ? null : voucher.journalEntryId;
    final content = Wrap(
      spacing: 6,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(
          Icons.description_outlined,
          size: 16,
          color: journalEntryId == null ? null : AppTheme.primaryColor,
        ),
        Text(
          voucher.voucherNo.isEmpty ? 'Voucher' : voucher.voucherNo,
          style: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: journalEntryId == null ? null : AppTheme.primaryColor,
          ),
        ),
        if (showStatus)
          GenericChip(
            label: meta.label,
            color: meta.color,
            fontSize: textTheme.labelMedium?.fontSize,
          ),
        if (journalEntryId != null)
          const Icon(Icons.open_in_new_rounded, size: 14),
      ],
    );
    if (journalEntryId == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => onOpen?.call(journalEntryId),
      child: content,
    );
  }
}

// ── Recovery schedule ─────────────────────────────────────────────────────────

({String label, Color color}) _periodStatusMeta(String status) =>
    switch (status) {
      'past' => (label: 'Recovered', color: Colors.green),
      'current' => (label: 'Current', color: Colors.blue),
      _ => (label: 'To Be Recovered', color: Colors.orange),
    };

/// `employee-statistics` → `current_advance`: the full recovery schedule from
/// the first recovery through to the final installment (what was actually
/// recovered, what's due this period, and the projection for the rest).
class SalaryAdvanceScheduleTab extends StatelessWidget {
  final DataUiStatus status;
  final String? error;
  final SalaryAdvanceCurrentAdvanceStats? advance;
  final Future<void> Function() onRefresh;

  /// Null hides the voucher links' tap (see [SalaryAdvanceVoucherLink]).
  final ValueChanged<String>? onOpenVoucher;

  /// Overrides the explanation shown when there are no schedule rows yet.
  final String? emptyScheduleMessage;

  const SalaryAdvanceScheduleTab({
    super.key,
    required this.status,
    required this.error,
    required this.advance,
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
      fallbackError: 'Failed to load the recovery schedule',
      onRetry: onRefresh,
    );
    if (state != null) {
      return DetailsTabScroll(onRefresh: onRefresh, slivers: state);
    }

    final advance = this.advance;
    if (advance == null) {
      return DetailsTabScroll(
        onRefresh: onRefresh,
        slivers: const [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text('No recovery schedule available')),
          ),
        ],
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final taken = double.tryParse(advance.advanceAmount) ?? 0;
    final recovered = double.tryParse(advance.totalRecovered) ?? 0;
    final remaining = double.tryParse(advance.remainingBalance) ?? 0;
    final progress = taken > 0 ? (recovered / taken).clamp(0.0, 1.0) : 0.0;
    final rows = advance.periodBreakdown;

    return DetailsTabScroll(
      onRefresh: onRefresh,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          sliver: SliverList.list(
            children: [
              DetailsSummaryTile(
                icon: Icons.request_quote_outlined,
                label: 'Advance Amount',
                value: formatAmount(advance.advanceAmount),
                detail: isSinglePeriodAdvance(advance.recoveryInstallments)
                    ? 'repaid from one salary'
                    : recoveryPlanLabel(advance.recoveryInstallments),
                color: AppTheme.primaryColor,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.download_done_rounded,
                label: 'Total Recovered',
                value: formatAmount(advance.totalRecovered),
                detail:
                    '${advance.settledPeriods} of ${rows.length} periods settled',
                color: Colors.green,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Remaining Balance',
                value: formatAmount(advance.remainingBalance),
                detail: remaining <= 0
                    ? 'Fully recovered'
                    : isSinglePeriodAdvance(advance.recoveryInstallments)
                    ? 'in full from its period'
                    : '${formatAmount(advance.installmentAmount)} per period',
                color: remaining > 0 ? AppTheme.dangerColor : Colors.green,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Recovery progress', style: textTheme.labelLarge),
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
                'Recovery Breakdown',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Collected ${formatAmount(advance.collectedTotal.toString())}  •  Scheduled ${formatAmount(advance.dueTotal.toString())}',
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    emptyScheduleMessage ??
                        'No recovery schedule yet — it appears once the advance is approved and a recovery start period is set.',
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
                  label: 'Amount Recovered',
                  value: formatAmount(row.collected),
                  color: collected > 0 ? Colors.green : null,
                ),
              ],
            ),
            // A recovery has no voucher of its own — it is a credit inside that
            // month's payroll accrual, which is what this links to.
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

// ── Disbursements ─────────────────────────────────────────────────────────────

({String label, IconData icon}) _methodMeta(String method) => switch (method) {
  'BANK' => (label: 'Bank transfer', icon: Icons.account_balance_outlined),
  'CASH' => (label: 'Cash', icon: Icons.payments_outlined),
  'CHEQUE' => (label: 'Cheque', icon: Icons.receipt_long_outlined),
  _ => (
    label: method.isEmpty ? 'Not recorded' : method,
    icon: Icons.attach_money_rounded,
  ),
};

/// `disbursements/`: how the money went and the ledger record it left — the
/// method, the cheque or bank transaction behind it, and the ERP voucher.
///
/// Renders when nothing has been paid yet too, and says so: approval
/// authorises the payout, it doesn't make it, and an approved advance or loan with no
/// disbursement would otherwise look like a section that failed to load.
class SalaryAdvanceDisbursementsTab extends StatelessWidget {
  final DataUiStatus status;
  final String? error;
  final SalaryAdvanceDisbursementsModel? data;
  final String approvedAmountFallback;

  /// Show a Void button on each live disbursement.
  final bool canVoid;

  /// Show a Disburse button in the empty state.
  final VoidCallback? onDisburse;
  final Future<void> Function() onRefresh;
  final ValueChanged<SalaryAdvanceDisbursementModel> onVoid;
  final ValueChanged<String> onOpenVoucher;

  /// What was paid out, for the messages ([advance] or [loan]): the tab is
  /// shared by both details pages.
  final String noun;

  const SalaryAdvanceDisbursementsTab({
    super.key,
    required this.status,
    required this.error,
    required this.data,
    required this.approvedAmountFallback,
    required this.canVoid,
    required this.onDisburse,
    required this.onRefresh,
    required this.onVoid,
    required this.onOpenVoucher,
    this.noun = 'advance',
  });

  @override
  Widget build(BuildContext context) {
    final state = detailsTabStateSlivers(
      context,
      status: status,
      error: error,
      fallbackError: "Could not read this $noun's disbursements",
      onRetry: onRefresh,
    );
    if (state != null) {
      return DetailsTabScroll(onRefresh: onRefresh, slivers: state);
    }

    final textTheme = Theme.of(context).textTheme;
    final rows = data?.disbursements ?? const [];

    if (rows.isEmpty) {
      return DetailsTabScroll(
        onRefresh: onRefresh,
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    const Icon(Icons.payments_outlined, size: 48),
                    Text(
                      'Nothing has been disbursed yet',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Approval authorises paying ${formatAmount(data?.approvedAmount ?? approvedAmountFallback)} — it does not pay it. Until a disbursement is recorded there is no ledger entry, and payroll will not recover anything.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall,
                    ),
                    if (onDisburse != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ElevatedButton.icon(
                          onPressed: onDisburse,
                          icon: const Icon(Icons.payments_outlined),
                          label: const Text('Disburse'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    final outstanding = data?.outstandingValue ?? 0;
    return DetailsTabScroll(
      onRefresh: onRefresh,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          sliver: SliverList.list(
            children: [
              Text(
                'Paid out ${formatAmount(data!.disbursedTotal)} of ${formatAmount(data!.approvedAmount)}',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (outstanding > 0)
                Text(
                  '${formatAmount(data!.outstandingToDisburse)} still to disburse',
                  style: textTheme.labelLarge,
                ),
              const SizedBox(height: 8),
              for (final row in rows)
                _DisbursementCard(
                  row: row,
                  canVoid: canVoid,
                  onVoid: () => onVoid(row),
                  onOpenVoucher: onOpenVoucher,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DisbursementCard extends StatelessWidget {
  final SalaryAdvanceDisbursementModel row;
  final bool canVoid;
  final VoidCallback onVoid;
  final ValueChanged<String> onOpenVoucher;

  const _DisbursementCard({
    required this.row,
    required this.canVoid,
    required this.onVoid,
    required this.onOpenVoucher,
  });

  /// The mechanism under the method name: which cheque, to whom, and whether
  /// ERP created a bank transaction (so it reaches bank reconciliation).
  List<String> _mechanism() {
    return [
      if (row.chequeNumber != null) 'Cheque #${row.chequeNumber}',
      if (row.chequeDate != null)
        'dated ${formatDate(row.chequeDate)}${row.isPostDated ? ' (post-dated)' : ''}',
      if (row.payeeName != null) 'to ${row.payeeName}',
      if (row.erpBankTransactionId != null) 'bank transaction recorded',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final method = _methodMeta(row.paymentMethod);
    final mechanism = _mechanism();

    return Opacity(
      opacity: row.isVoided ? 0.7 : 1,
      child: Card(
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
                      formatAmount(row.disbursedAmount),
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (row.isVoided)
                    SolidColorChip(
                      label: 'Voided',
                      color: Colors.blueGrey,
                      fontSize: textTheme.labelLarge?.fontSize,
                    ),
                ],
              ),
              Text(
                formatDate(row.disbursementDate),
                style: textTheme.labelLarge,
              ),
              Row(
                spacing: 6,
                children: [
                  Icon(method.icon, size: 16, color: AppTheme.primaryColor),
                  Text(
                    method.label,
                    style: textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (mechanism.isNotEmpty)
                Text(mechanism.join('  •  '), style: textTheme.labelLarge),
              if (row.referenceNo.isNotEmpty)
                Text(
                  'Reference: ${row.referenceNo}',
                  style: textTheme.labelLarge,
                ),
              if (row.isLegacyBackfill)
                Row(
                  spacing: 6,
                  children: [
                    const Icon(Icons.history_rounded, size: 16),
                    Expanded(
                      child: Text(
                        'Predates the ledger — paid out before ledger integration existed, so no voucher was posted for it.',
                        style: textTheme.labelLarge,
                      ),
                    ),
                  ],
                )
              else
                Row(
                  spacing: 6,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Voucher:', style: textTheme.labelLarge),
                    Flexible(
                      child: SalaryAdvanceVoucherLink(
                        voucher: row.voucher,
                        onOpen: onOpenVoucher,
                      ),
                    ),
                  ],
                ),
              if (canVoid && row.canVoid)
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: onVoid,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: WidgetStateColor.resolveWith((states) {
                        if (states.contains(WidgetState.selected) ||
                            states.contains(WidgetState.pressed)) {
                          return Colors.white;
                        } else {
                          return AppTheme.dangerColor;
                        }
                      }),
                      backgroundColor: WidgetStateColor.resolveWith((states) {
                        if (states.contains(WidgetState.selected) ||
                            states.contains(WidgetState.pressed)) {
                          return AppTheme.dangerColor;
                        } else {
                          return Colors.transparent;
                        }
                      }),
                      side: const BorderSide(color: AppTheme.dangerColor),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: const Text('Void'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Employee advance history ──────────────────────────────────────────────────

/// `employee-statistics` → `other_advances` + `summary`: every *other* advance
/// the employee holds (before or after this one), each a way into that
/// advance's own details.
class SalaryAdvanceHistoryTab extends StatelessWidget {
  final DataUiStatus status;
  final String? error;
  final SalaryAdvanceEmployeeStatistics? stats;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onOpenAdvance;

  const SalaryAdvanceHistoryTab({
    super.key,
    required this.status,
    required this.error,
    required this.stats,
    required this.onRefresh,
    required this.onOpenAdvance,
  });

  @override
  Widget build(BuildContext context) {
    final state = detailsTabStateSlivers(
      context,
      status: status,
      error: error,
      fallbackError: 'Failed to load advance history',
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
            child: Center(child: Text('No advance history available')),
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
                label: 'Advances Taken',
                value: summary.advanceCount.toString(),
                color: AppTheme.secondaryColor,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.upload_outlined,
                label: 'Lifetime Drawn',
                value: formatAmount(summary.totalTaken),
                color: AppTheme.primaryColor,
              ),
              const SizedBox(height: 8),
              DetailsSummaryTile(
                icon: Icons.download_outlined,
                label: 'Lifetime Recovered',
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
                'Employee Advance History',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Excludes the advance shown above',
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              if (stats.otherAdvances.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'This is the employee’s only salary advance on record.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall,
                  ),
                )
              else
                for (final advance in stats.otherAdvances)
                  _HistoryCard(
                    advance: advance,
                    onTap: () => onOpenAdvance(advance.id),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final SalaryAdvanceHistoryEntry advance;
  final VoidCallback onTap;

  const _HistoryCard({required this.advance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final outstanding = double.tryParse(advance.remainingBalance) ?? 0;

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
                      'Salary Advance #${advance.id}',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                  if (advance.isSettled)
                    SolidColorChip(
                      label: 'Cleared',
                      color: Colors.green,
                      fontSize: textTheme.labelLarge?.fontSize,
                    )
                  else
                    SolidColorChip(
                      label: advance.statusDisplay.isEmpty
                          ? advance.status
                          : advance.statusDisplay,
                      color: salaryAdvanceStatusColor(advance.status),
                      fontSize: textTheme.labelLarge?.fontSize,
                    ),
                ],
              ),
              Text(
                '${formatDate(advance.advanceDate)}  •  ${isSinglePeriodAdvance(advance.recoveryInstallments) ? 'Single period' : '${advance.recoveryInstallments} × ${formatAmount(advance.installmentAmount)}'}',
                style: textTheme.labelLarge,
              ),
              Wrap(
                spacing: 24,
                runSpacing: 4,
                children: [
                  DetailsFigure(
                    label: 'Amount',
                    value: formatAmount(advance.advanceAmount),
                  ),
                  DetailsFigure(
                    label: 'Recovered',
                    value: formatAmount(advance.recoveredAmount),
                    color: Colors.green,
                  ),
                  DetailsFigure(
                    label: 'Outstanding',
                    value: formatAmount(advance.remainingBalance),
                    color: outstanding > 0 ? AppTheme.dangerColor : null,
                  ),
                ],
              ),
              LinearProgressIndicator(
                borderRadius: BorderRadius.circular(6),
                value: (advance.recoveredPercentage / 100).clamp(0.0, 1.0),
                minHeight: 6,
                color: advance.isSettled ? Colors.green : AppTheme.primaryColor,
              ),
              Text(
                '${advance.recoveredPercentage.toStringAsFixed(0)}% recovered',
                style: textTheme.labelMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
