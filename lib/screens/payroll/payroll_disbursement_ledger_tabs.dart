import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/payrollProviders/payroll_disbursement_details_provider.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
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
/// told to do. An issued letter can be paid straight from here. Opening a
/// letter, and raising one, belong to screens the app does not have yet.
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

    return RefreshIndicator(
      onRefresh: () => provider.fetchAdvices(silent: true),
      child: CustomScrollView(
        slivers: [
          if (status == DataUiStatus.initial || status == DataUiStatus.loading)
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
                    onTap: () =>
                        showPayrollNavigationPlaceholder('Bank advice'),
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
    );
  }
}

/// The **Vouchers** tab: the accounting trail of the run — the accrual that
/// booked the month's payroll and one voucher per payment batch. A voucher is
/// raised Submitted and moves no ledger balance until finance posts it.
class PayrollVouchersTab extends StatelessWidget {
  const PayrollVouchersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollDisbursementDetailsProvider>();
    final vouchers = provider.run?.vouchers;
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: provider.refreshAfterChange,
      child: CustomScrollView(
        slivers: [
          if (vouchers == null || vouchers.isEmpty)
            const PayrollListMessage(
              icon: Icons.description_outlined,
              title: 'No Vouchers Yet',
              message:
                  'No accounting voucher has been raised for this run. One is '
                  'posted for the payroll accrual, and one for each payment '
                  'batch.',
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(top: 8, bottom: 24),
              sliver: SliverList.list(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Wrap(
                      spacing: 24,
                      runSpacing: 4,
                      children: [
                        Text(
                          'Raised ${payrollMoney(vouchers.totalPosted)}',
                          style: theme.textTheme.labelLarge,
                        ),
                        if (vouchers.awaitingPostingCount > 0)
                          Text(
                            '${vouchers.awaitingPostingCount} awaiting posting '
                            '(${payrollMoney(vouchers.totalAwaitingPosting)})',
                            style: theme.textTheme.labelLarge,
                          ),
                      ],
                    ),
                  ),
                  if (vouchers.accrual != null)
                    PayrollVoucherCard(
                      title: 'Payroll accrual',
                      voucher: vouchers.accrual!,
                    ),
                  for (final v in vouchers.disbursements)
                    PayrollVoucherCard(
                      title: v.batchSeq.isEmpty
                          ? 'Payment batch'
                          : 'Payment batch ${v.batchSeq}',
                      voucher: v,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
