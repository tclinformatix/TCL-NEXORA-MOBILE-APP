import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_run_models.dart' show BankAdviceGenerated;
import '../../providers/payrollProviders/payroll_disbursement_details_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/payroll_run_bank_advice_modal.dart';
import 'payroll_disbursement_actions.dart';
import 'utils/payroll_disbursement_cards.dart';
import 'utils/payroll_disbursement_utils.dart';
import 'utils/payroll_disbursement_widgets.dart';

/// The **Payments** tab: the run's payment ledger, newest first. Every part
/// payment is its own row with its batch, advice and voucher; a reversed
/// payment is struck through, not hidden.
class PayrollPaymentsTab extends StatefulWidget {
  const PayrollPaymentsTab({super.key});

  @override
  State<PayrollPaymentsTab> createState() => _PayrollPaymentsTabState();
}

class _PayrollPaymentsTabState extends State<PayrollPaymentsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<PayrollDisbursementDetailsProvider>();
      if (provider.payments.status == DataUiStatus.initial) {
        provider.fetchPayments();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<PayrollDisbursementDetailsProvider>();
    final list = provider.payments;
    final status = list.status;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      bottomNavigationBar: list.items.isNotEmpty
          ? PayrollPageBar(
              currentPage: list.currentPage,
              totalPages: list.totalPages,
              pageSize: list.pageSize,
              isLoading: list.isLoading,
              onGoToPage: provider.paymentsGoTo,
              onPageSizeChanged: provider.paymentsChangePageSize,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: provider.refreshAfterChange,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: PayrollSearchBar(
                hint: 'Search name, ID, advice or batch...',
                initialText: list.search,
                onSearch: provider.searchPayments,
              ),
            ),
            if (status == DataUiStatus.initial ||
                status == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 5, itemHeight: 120),
              )
            else if (status == DataUiStatus.error)
              PayrollListMessage(
                icon: Icons.error_outline_rounded,
                title: 'Could not load the payments',
                message: list.error ?? 'Failed to load the payments',
                action: OutlinedButton.icon(
                  onPressed: () => provider.fetchPayments(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              )
            else if (status == DataUiStatus.empty)
              PayrollListMessage(
                icon: list.search.isEmpty
                    ? Icons.receipt_long_outlined
                    : Icons.search_off_rounded,
                title: list.search.isEmpty
                    ? 'No Payments Yet'
                    : 'No Results Found',
                message: list.search.isEmpty
                    ? 'Nothing has been paid against this run.'
                    : 'No payment matches your search.',
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 24),
                sliver: SliverList.builder(
                  itemCount: list.items.length,
                  itemBuilder: (context, index) =>
                      PayrollPaymentCard(payment: list.items[index]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The **Bank Advices** tab: the salary advice letters raised for the run. The
/// voucher says what the ledger recorded; the advice says what the bank was
/// told to do. An issued letter can be paid straight from here, and a new one
/// can be raised: the app then opens the letter it just raised, as the web does.
class PayrollAdvicesTab extends StatefulWidget {
  const PayrollAdvicesTab({super.key});

  @override
  State<PayrollAdvicesTab> createState() => _PayrollAdvicesTabState();
}

class _PayrollAdvicesTabState extends State<PayrollAdvicesTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<PayrollDisbursementDetailsProvider>();
      if (provider.advicesStatus == DataUiStatus.initial) {
        provider.fetchAdvices();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<PayrollDisbursementDetailsProvider>();
    final status = provider.advicesStatus;
    final canGenerate =
        provider.run?.canDisburse == true && provider.canCreateAdvice;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canGenerate
          ? FloatingActionButton.extended(
              onPressed: () => _generate(provider),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Generate'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchAdvices(silent: true),
        child: CustomScrollView(
          slivers: [
            if (status == DataUiStatus.initial ||
                status == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 4, itemHeight: 130),
              )
            else if (status == DataUiStatus.error)
              PayrollListMessage(
                icon: Icons.error_outline_rounded,
                title: 'Could not load the bank advices',
                message:
                    provider.advicesError ?? 'Failed to load the bank advices',
                action: OutlinedButton.icon(
                  onPressed: () => provider.fetchAdvices(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              )
            else if (status == DataUiStatus.empty)
              const PayrollListMessage(
                icon: Icons.mail_outline_rounded,
                title: 'No Bank Advice',
                message:
                    'No salary advice has been raised for this run. Generate one '
                    'per location, then hand it to the bank before disbursing.',
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(top: 8, bottom: 24),
                sliver: SliverList.builder(
                  itemCount: provider.advices.length,
                  itemBuilder: (context, index) {
                    final advice = provider.advices[index];
                    return PayrollAdviceCard(
                      advice: advice,
                      onTap: () async {
                        await AppRoutes.navigatorKey.currentState?.pushNamed(
                          AppRoutes.bankAdviceDetails,
                          arguments: advice.id,
                        );
                        // The letter may have been issued or cancelled over there,
                        // which changes whether it can be paid against.
                        if (context.mounted) {
                          await provider.fetchAdvices(silent: true);
                        }
                      },
                      onDisburse: provider.canPay && advice.isIssued
                          ? () => openPayrollDisburseSheet(
                              context,
                              adviceId: advice.id,
                              lockAdvice: true,
                            )
                          : null,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Raises a letter for the run, then opens it. Falls back to a refresh when
  /// the server did not say which letter it raised.
  Future<void> _generate(PayrollDisbursementDetailsProvider provider) async {
    final run = provider.run;
    final runId = provider.runId;
    if (run == null || runId == null) return;
    final raised = await showModalBottomSheet<BankAdviceGenerated>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          PayrollRunBankAdviceModal(runId: runId, companyId: run.company),
    );
    if (raised == null || !mounted) return;
    await provider.fetchAdvices(silent: true);
    if (!mounted || raised.id == 0) return;
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.bankAdviceDetails,
      arguments: raised.id,
    );
    // The letter may have been issued or cancelled over there.
    if (mounted) await provider.fetchAdvices(silent: true);
  }
}

/// The **Vouchers** tab, as the web page lays it out: **Linked Documents** (the
/// run → accrual → advice → payment batch → voucher chain) above **Ledger
/// Vouchers** (every voucher in the order the money moved). Both cards are
/// always there; an empty run says so inside them rather than replacing the
/// page.
///
/// The accrual recognises the salary expense and is posted once, on approval;
/// a disbursement voucher settles it and there is one per payment batch. A
/// voucher is raised Submitted and moves no ledger balance until finance posts
/// it. Retrying a failed posting, and opening a voucher in accounting, belong
/// to screens the app does not have yet.
class PayrollVouchersTab extends StatelessWidget {
  const PayrollVouchersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollDisbursementDetailsProvider>();
    final run = provider.run;
    final vouchers = run?.vouchers ?? const PayrollRunVouchers();

    return RefreshIndicator(
      onRefresh: provider.refreshAfterChange,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          PayrollLinkedDocumentsCard(
            runName: run?.runName ?? 'This run',
            periodName: run?.payPeriodName ?? '',
            vouchers: vouchers,
            advices: provider.advices,
          ),
          const SizedBox(height: 12),
          PayrollLedgerVouchersCard(vouchers: vouchers),
        ],
      ),
    );
  }
}

/// A bordered section with an icon + title header, like the web's cards.
class _VoucherSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? trailing;
  final List<Widget> children;

  const _VoucherSection({
    required this.icon,
    required this.title,
    required this.children,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              spacing: 8,
              children: [
                Icon(icon, size: 20, color: AppTheme.primaryColor),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (trailing != null)
                  Text(trailing!, style: theme.textTheme.labelLarge),
              ],
            ),
          ),
          Divider(height: 1, color: theme.dividerColor),
          ...children,
        ],
      ),
    );
  }
}

/// One document in the chain: what it is, its number and a line under it.
/// Muted when it does not exist (yet) or was reversed.
class _TraceStep extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? sub;
  final bool muted;

  const _TraceStep({
    required this.icon,
    required this.label,
    required this.value,
    this.sub,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: muted ? 0.6 : 1,
      child: Container(
        constraints: const BoxConstraints(minWidth: 130, maxWidth: 190),
        padding: const EdgeInsets.all(8),
        decoration: ShapeDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withAlpha(110),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            Row(
              spacing: 4,
              children: [
                Icon(icon, size: 14, color: AppTheme.primaryColor),
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    style: theme.textTheme.labelMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (sub != null && sub!.isNotEmpty)
              Text(sub!, style: theme.textTheme.labelLarge),
          ],
        ),
      ),
    );
  }
}

class _TraceArrow extends StatelessWidget {
  const _TraceArrow();

  @override
  Widget build(BuildContext context) =>
      const Icon(Icons.arrow_forward_rounded, size: 16);
}

class _TraceRow extends StatelessWidget {
  final List<Widget> steps;

  const _TraceRow({required this.steps});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: steps,
    );
  }
}

/// Run → accrual, then one row per payment batch (advice → batch → voucher). An
/// advice raised but not yet paid has a row of its own, since "raised, not yet
/// paid" is a state somebody needs to see.
class PayrollLinkedDocumentsCard extends StatelessWidget {
  final String runName;
  final String periodName;
  final PayrollRunVouchers vouchers;
  final List<PayrollBankAdvice> advices;

  const PayrollLinkedDocumentsCard({
    super.key,
    required this.runName,
    required this.periodName,
    required this.vouchers,
    required this.advices,
  });

  /// `(voucher, advice)` per batch: vouchers keyed by batch, advices attached
  /// to theirs, the rest standing alone.
  List<({PayrollVoucherLink? voucher, PayrollBankAdvice? advice})> _batches() {
    final byBatch =
        <String, ({PayrollVoucherLink? voucher, PayrollBankAdvice? advice})>{};
    for (final (i, v) in vouchers.disbursements.indexed) {
      byBatch[v.batchSeq.isEmpty ? 'voucher-$i' : v.batchSeq] = (
        voucher: v,
        advice: null,
      );
    }
    for (final a in advices) {
      final key = a.disbursementBatchSeq;
      if (key.isNotEmpty && byBatch.containsKey(key)) {
        byBatch[key] = (voucher: byBatch[key]!.voucher, advice: a);
      } else {
        byBatch['advice-${a.id}'] = (voucher: null, advice: a);
      }
    }
    return byBatch.values.toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accrual = vouchers.accrual;
    final batches = _batches();

    return _VoucherSection(
      icon: Icons.link_rounded,
      title: 'Linked Documents',
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              _TraceRow(
                steps: [
                  _TraceStep(
                    icon: Icons.event_note_outlined,
                    label: 'Payroll Run',
                    value: runName,
                    sub: periodName,
                  ),
                  const _TraceArrow(),
                  if (accrual != null)
                    _TraceStep(
                      icon: Icons.description_outlined,
                      label: 'Salary Accrual',
                      value: accrual.voucherNo.isEmpty
                          ? 'Raised'
                          : accrual.voucherNo,
                      sub:
                          '${accrual.status} · ${payrollMoney(accrual.amount)}',
                      muted: accrual.status == 'REVERSED',
                    )
                  else
                    const _TraceStep(
                      icon: Icons.description_outlined,
                      label: 'Salary Accrual',
                      value: 'Not raised',
                      sub: 'Posts when the run is approved',
                      muted: true,
                    ),
                ],
              ),
              if (batches.isEmpty)
                Text(
                  'Nothing has been paid yet. Once a batch is disbursed, the '
                  'advice it was paid against and the voucher that recorded it '
                  'appear here together.',
                  style: theme.textTheme.labelLarge,
                )
              else
                for (final batch in batches) ...[
                  Divider(height: 1, color: theme.dividerColor),
                  _TraceRow(
                    steps: [
                      if (batch.advice != null)
                        _TraceStep(
                          icon: Icons.mail_outline_rounded,
                          label: 'Bank Advice',
                          value: batch.advice!.referenceNo,
                          sub:
                              '${batch.advice!.locationNames.isEmpty ? 'selected employees' : batch.advice!.locationNames}'
                              ' · ${batch.advice!.statusDisplay.isEmpty ? batch.advice!.status : batch.advice!.statusDisplay}',
                        )
                      else
                        const _TraceStep(
                          icon: Icons.mail_outline_rounded,
                          label: 'Bank Advice',
                          value: 'None',
                          sub: 'Paid without a letter',
                          muted: true,
                        ),
                      const _TraceArrow(),
                      if (batch.voucher != null) ...[
                        _TraceStep(
                          icon: Icons.payments_outlined,
                          label: 'Payment Batch',
                          value: batch.voucher!.batchSeq.isEmpty
                              ? '—'
                              : batch.voucher!.batchSeq,
                          sub: batch.voucher!.postedAt == null
                              ? 'not posted'
                              : payrollDate(batch.voucher!.postedAt),
                        ),
                        const _TraceArrow(),
                        _TraceStep(
                          icon: Icons.receipt_outlined,
                          label: 'Disbursement Voucher',
                          value: batch.voucher!.voucherNo.isEmpty
                              ? 'Raised'
                              : batch.voucher!.voucherNo,
                          sub:
                              '${batch.voucher!.status} · ${payrollMoney(batch.voucher!.amount)}',
                          muted: batch.voucher!.status == 'REVERSED',
                        ),
                      ] else
                        _TraceStep(
                          icon: Icons.payments_outlined,
                          label: 'Payment',
                          value: 'Awaiting disbursement',
                          sub:
                              '${payrollMoney(batch.advice?.totalAmount ?? 0)} advised',
                          muted: true,
                        ),
                    ],
                  ),
                ],
              if (vouchers.awaitingPostingCount > 0) ...[
                Divider(height: 1, color: theme.dividerColor),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    SolidColorChip(
                      label:
                          '${vouchers.awaitingPostingCount} awaiting posting',
                      color: Colors.orange,
                      labelStyle: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '${payrollMoney(vouchers.totalAwaitingPosting)} is '
                        'raised in ERP but moves no balance until a finance '
                        'user posts it.',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Every voucher the run produced, in the order the money moved. Empty, it
/// says what posts when; a failure shows ERP's own message, which names the
/// account to set or the employees still needing a cost centre.
class PayrollLedgerVouchersCard extends StatelessWidget {
  final PayrollRunVouchers vouchers;

  /// Re-attempts a failed posting. Offered only while the server says
  /// something is re-postable ([PayrollRunVouchers.canRetryAny]).
  final VoidCallback? onRetry;
  final bool retrying;

  const PayrollLedgerVouchersCard({
    super.key,
    required this.vouchers,
    this.onRetry,
    this.retrying = false,
  });

  static String _label(PayrollVoucherLink v, int batchCount, int index) {
    if (v.isAccrual) return 'Salary accrual';
    if (v.paymentMethod.isNotEmpty) {
      return 'Salary disbursement — ${v.paymentMethod.toLowerCase()}';
    }
    return batchCount > 1
        ? 'Salary disbursement — batch ${index + 1}'
        : 'Salary disbursement';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (vouchers.isEmpty) {
      return _VoucherSection(
        icon: Icons.description_outlined,
        title: 'Ledger Vouchers',
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: Text(
              'Nothing has reached the ledger yet. The salary accrual posts '
              'when the run is approved, and a disbursement voucher when it is '
              'marked paid.',
              style: theme.textTheme.labelLarge,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    final rows = <(String, PayrollVoucherLink)>[
      if (vouchers.accrual != null) ('Salary accrual', vouchers.accrual!),
      for (final (i, v) in vouchers.disbursements.indexed)
        (_label(v, vouchers.disbursements.length, i), v),
    ];

    return _VoucherSection(
      icon: Icons.description_outlined,
      title: 'Ledger Vouchers',
      trailing: '${payrollMoney(vouchers.totalPosted)} posted',
      children: [
        if (vouchers.hasFailure)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: AppTheme.dangerColor.withAlpha(30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  "A voucher for this run could not be posted. The message "
                  "below is ERP's own — fix what it names, then retry.",
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppTheme.dangerColor,
                  ),
                ),
                if (onRetry != null && vouchers.canRetryAny)
                  FilledButton.tonalIcon(
                    onPressed: retrying ? null : onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(retrying ? 'Retrying…' : 'Retry posting'),
                  ),
              ],
            ),
          ),
        for (final (i, (label, v)) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, color: theme.dividerColor),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${i + 1}', style: theme.textTheme.labelLarge),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      v.amount > 0 ? payrollMoney(v.amount) : '—',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 22),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Posted ${v.postedAt == null ? '—' : payrollDate(v.postedAt)}',
                        style: theme.textTheme.labelLarge,
                      ),
                      Text(
                        v.voucherNo.isEmpty ? '—' : v.voucherNo,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SolidColorChip(
                        label: v.status.isEmpty ? 'Unknown' : v.status,
                        color: payrollVoucherStatusColor(v.status),
                        labelStyle: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                if (v.lastError.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 22),
                    child: Text(
                      '${v.lastError}'
                      '${v.attempts > 1 ? ' (${v.attempts} attempts)' : ''}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
