import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/loan/loan_settlement_models.dart';
import '../../../repositories/loanRepositories/loan_settlement_repository.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/error_message.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/dialogs/app_dialog.dart';
import '../../../widgets/dialogs/app_sheet.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../payroll/utils/payroll_disbursement_utils.dart';
import '../../payroll/utils/payroll_disbursement_widgets.dart';
import '../modals/loan_settlement_form_modal.dart';

// Pieces shared by the loan settlement page, its form and the My Loan page.

Color loanSettlementStatusColor(String status) => switch (status) {
  'DRAFT' => Colors.blueGrey,
  'PENDING' => Colors.orange,
  'APPROVED' => Colors.teal,
  'PARTIALLY_RECEIVED' => Colors.blue,
  'COMPLETED' => Colors.green,
  'REJECTED' => AppTheme.dangerColor,
  _ => Colors.grey,
};

/// What happens next with a settlement, in the words of whoever asked for it.
String loanSettlementNextStep(LoanSettlement s) => switch (s.status) {
  'DRAFT' => 'Not sent yet. Submit it for approval when it is ready.',
  'PENDING' =>
    'Waiting for approval. Payroll keeps deducting as usual until the money is received.',
  'APPROVED' =>
    'Approved. The loan goes down once Finance confirms the money has arrived.',
  'PARTIALLY_RECEIVED' =>
    'Part of the money has arrived. The rest is still to be paid.',
  'COMPLETED' when s.closedShort =>
    'Closed before the full amount was paid. The rest stays with payroll.',
  'COMPLETED' => 'All of the money has been received.',
  'REJECTED' => 'Not approved. The loan carries on as before.',
  'CANCELLED' => 'Cancelled. The loan carries on as before.',
  _ => '',
};

/// Asks before anything that can't be undone. True if confirmed.
Future<bool> confirmLoanSettlement(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required IconData icon,
  required Color color,
}) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: icon,
        primaryColor: color,
        title: title,
        subtitle: message,
        isIrreversible: true,
        confirmLabel: confirmLabel,
        confirmIcon: icon,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    ) ==
    true;

/// What the loan costs to pay off on a day, line by line.
class LoanSettlementQuoteCard extends StatelessWidget {
  final LoanSettlementQuote quote;

  /// The part payment typed so far; null for a full settlement.
  final double? partAmount;

  const LoanSettlementQuoteCard({
    super.key,
    required this.quote,
    this.partAmount,
  });

  @override
  Widget build(BuildContext context) {
    final part = partAmount;
    // Overdue interest is taken out of a part payment before the balance.
    final balanceAfter = part == null
        ? 0.0
        : (quote.principalOutstanding -
                  (part - quote.interestDue).clamp(0, double.infinity))
              .clamp(0, double.infinity)
              .toDouble();
    return InfoCardDetailed(
      icon: Icons.calculate_outlined,
      color: AppTheme.primaryColor,
      title: part == null ? 'To clear the loan' : 'Your part payment',
      subtitle: 'As of ${payrollDate(quote.date)}',
      rows: [
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Loan balance',
          value: payrollMoney(quote.principalOutstanding),
        ),
        if (quote.interestEnabled || quote.interestDue > 0)
          InfoRow(
            icon: Icons.percent_rounded,
            label: part == null ? 'Interest' : 'Overdue interest',
            value: quote.interestWaived
                ? 'Waived'
                : payrollMoney(quote.interestDue),
          ),
        if (part == null)
          InfoRow(
            icon: Icons.payments_outlined,
            label: 'Total to pay',
            value: payrollMoney(quote.payoff),
          )
        else
          InfoRow(
            icon: Icons.trending_down_rounded,
            label: 'Balance after it',
            value: payrollMoney(balanceAfter),
          ),
      ],
    );
  }
}

/// The settlements of one of the employee's loans, with the way to start one.
/// It reads its own list, so a failure here leaves the rest of the page alone.
class MyLoanSettlementsTab extends StatefulWidget {
  final int loanId;

  /// The loan is being repaid and the employee may ask for a settlement.
  final bool canSettle;

  /// The loan may have moved: read it again.
  final Future<void> Function() onChanged;

  const MyLoanSettlementsTab({
    super.key,
    required this.loanId,
    required this.canSettle,
    required this.onChanged,
  });

  @override
  State<MyLoanSettlementsTab> createState() => _MyLoanSettlementsTabState();
}

class _MyLoanSettlementsTabState extends State<MyLoanSettlementsTab>
    with AutomaticKeepAliveClientMixin {
  List<LoanSettlement>? _settlements;
  String? _error;
  bool _creating = false;

  @override
  bool get wantKeepAlive => true;

  LoanSettlementRepository get _repository =>
      context.read<LoanSettlementRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<LoanSettlement>? settlements;
    String? error;
    try {
      settlements = await _repository.fetchMine(widget.loanId);
    } catch (e) {
      error = describeError(e, fallback: 'Failed to load the settlements');
    }
    if (!mounted) return;
    setState(() {
      _settlements = settlements ?? _settlements;
      _error = error;
    });
  }

  Future<void> _refresh() => Future.wait([_load(), widget.onChanged()]);

  Future<void> _open(int id) async {
    await Navigator.of(
      context,
    ).pushNamed(AppRoutes.myLoanSettlementDetails, arguments: id);
    if (mounted) await _refresh();
  }

  Future<void> _create() async {
    final repository = _repository;
    final payload = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => LoanSettlementFormModal(loanId: widget.loanId),
    );
    if (payload == null || !mounted) return;
    setState(() => _creating = true);
    LoanSettlementDetails? created;
    try {
      created = await repository.create(payload);
      CustomToast.showToast(
        'Draft saved. Add proof if you have it, then submit it.',
        type: ToastType.success,
      );
    } catch (e) {
      CustomToast.showToast(
        describeError(e, fallback: 'Failed to create the settlement'),
        type: ToastType.error,
      );
    }
    if (!mounted) return;
    setState(() => _creating = false);
    if (created != null) await _open(created.id);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final settlements = _settlements;
    final mayCreate =
        widget.canSettle &&
        settlements != null &&
        !settlements.any((s) => s.isOpen);
    return Scaffold(
      floatingActionButton: mayCreate
          ? FloatingActionButton.extended(
              onPressed: _creating ? null : _create,
              icon: const Icon(Icons.price_check_rounded),
              label: const Text('Settle Loan'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(slivers: [_body(settlements)]),
      ),
    );
  }

  Widget _body(List<LoanSettlement>? settlements) {
    if (settlements == null) {
      final error = _error;
      return error == null
          ? const SliverFillRemaining(
              child: GenericSkeletonLoader(itemCount: 3, itemHeight: 110),
            )
          : PayrollListMessage(
              icon: Icons.error_outline_rounded,
              title: 'Could not load the settlements',
              message: error,
              action: OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            );
    }
    if (settlements.isEmpty) {
      return PayrollListMessage(
        icon: Icons.price_check_rounded,
        title: 'No settlements yet',
        message: widget.canSettle
            ? 'You can pay this loan off early, or make a part payment, without waiting for payroll.'
            : 'Payments made on this loan outside payroll appear here.',
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      sliver: SliverList.separated(
        itemCount: settlements.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, index) => LoanSettlementCard(
          settlement: settlements[index],
          onTap: () => _open(settlements[index].id),
        ),
      ),
    );
  }
}

class LoanSettlementCard extends StatelessWidget {
  final LoanSettlement settlement;
  final VoidCallback onTap;

  const LoanSettlementCard({
    super.key,
    required this.settlement,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = settlement;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      '${s.settlementTypeLabel} #${s.id}',
                      style: text.titleSmall,
                    ),
                  ),
                  SolidColorChip(
                    label: s.statusLabel,
                    color: loanSettlementStatusColor(s.status),
                  ),
                ],
              ),
              Text(payrollMoney(s.amount), style: text.titleMedium),
              Text(
                [
                  'Pay by ${payrollDate(s.settlementDate)}',
                  if (s.amountReceived > 0)
                    '${payrollMoney(s.amountReceived)} received',
                ].join('  •  '),
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
