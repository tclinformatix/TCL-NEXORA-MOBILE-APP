import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/loan/loan_settlement_models.dart';
import '../../models/permission_models.dart';
import '../../providers/loanProviders/loan_settlement_details_provider.dart';
import '../../repositories/loanRepositories/loan_settlement_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../utils/pick_documents.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/app_sheet.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import '../payroll/utils/payroll_disbursement_utils.dart';
import '../payroll/utils/payroll_disbursement_widgets.dart';
import 'modals/loan_settlement_form_modal.dart';
import 'utils/loan_settlement_widgets.dart';

/// One loan settlement. [own]: the employee's request, which they follow and,
/// while it is theirs to change, edit, submit, cancel or add proof to.
/// Otherwise it is the approver's view, where the Signatories action decides.
/// Finance confirms the money on the web, so nothing here receives it.
class LoanSettlementDetailsScreen extends StatelessWidget {
  final int settlementId;
  final bool own;

  const LoanSettlementDetailsScreen({
    super.key,
    required this.settlementId,
    required this.own,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => LoanSettlementDetailsProvider(
        repository: context.read<LoanSettlementRepository>(),
        id: settlementId,
        own: own,
      ),
      child: const _SettlementView(),
    );
  }
}

class _SettlementView extends StatefulWidget {
  const _SettlementView();

  @override
  State<_SettlementView> createState() => _SettlementViewState();
}

class _SettlementViewState extends State<_SettlementView> {
  LoanSettlementDetailsProvider get _provider =>
      context.read<LoanSettlementDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = _provider;
    await provider.checkPermissions(context);
    if (mounted && provider.canView) await provider.fetch();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _edit(LoanSettlementDetails s) async {
    final provider = _provider;
    final payload = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => LoanSettlementFormModal(loanId: s.loanId, initial: s),
    );
    if (payload != null) await provider.update(payload);
  }

  Future<void> _submit(LoanSettlementDetails s) async {
    final provider = _provider;
    if (await confirmLoanSettlement(
      context,
      title: 'Submit Settlement',
      message:
          'Send this ${payrollMoney(s.amount)} settlement for approval? You can still cancel it until it is approved.',
      confirmLabel: 'Submit',
      icon: Icons.send_rounded,
      color: Colors.teal,
    )) {
      await provider.submit();
    }
  }

  Future<void> _cancel() async {
    final provider = _provider;
    if (await confirmLoanSettlement(
      context,
      title: 'Cancel Settlement',
      message: 'Take this request back? The loan carries on through payroll.',
      confirmLabel: 'Cancel Settlement',
      icon: Icons.undo_rounded,
      color: AppTheme.dangerColor,
    )) {
      await provider.cancel();
    }
  }

  Future<void> _delete() async {
    final provider = _provider;
    final navigator = Navigator.of(context);
    if (!await confirmLoanSettlement(
      context,
      title: 'Delete Settlement',
      message: 'Delete this draft and any proof added to it?',
      confirmLabel: 'Delete',
      icon: Icons.delete_rounded,
      color: AppTheme.dangerColor,
    )) {
      return;
    }
    if (await provider.delete() && mounted) navigator.pop();
  }

  Future<void> _addProof() async {
    final provider = _provider;
    final files = await pickDocuments(
      extensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      maxMegabytes: 10,
    );
    if (files.isNotEmpty) await provider.addProof(files);
  }

  Future<void> _removeProof(LoanSettlementAttachment file) async {
    final provider = _provider;
    if (await confirmLoanSettlement(
      context,
      title: 'Remove File',
      message: 'Remove ${file.fileName}?',
      confirmLabel: 'Remove',
      icon: Icons.delete_rounded,
      color: AppTheme.dangerColor,
    )) {
      await provider.removeProof(file.id);
    }
  }

  void _openSignatories(LoanSettlementDetails s) {
    final provider = _provider;
    final signatories = s.signatoryDetails!;
    const title = 'Settlement Signatories';
    showSignatoryModal(
      context,
      provider.own
          ? SignatoryDetailsSection.viewOnly(
              title: title,
              signatories: signatories.layers,
              reportedStatus: signatories.overallStatus,
              history: s.signatoryHistory,
            )
          : SignatoryDetailsSection.hrm(
              details: signatories,
              title: title,
              history: s.signatoryHistory,
              refreshData: provider.fetch,
            ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LoanSettlementDetailsProvider>();
    final s = provider.canView ? provider.details : null;
    return Scaffold(
      bottomNavigationBar: s == null ? null : _actionBar(provider, s),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: 'Settlement #${provider.id}',
              subtitle: s?.loanTypeName,
              actions: buildDetailsAppBarActions(
                signatories: s?.signatoryDetails?.layers.isNotEmpty == true
                    ? DetailsBarAction(
                        label: 'Signatories',
                        icon: Icons.groups_rounded,
                        onPressed: () => _openSignatories(s!),
                      )
                    : null,
              ),
            ),
            if (provider.busy)
              const SliverToBoxAdapter(
                child: LinearProgressIndicator(minHeight: 3),
              ),
            _body(provider, s),
          ],
        ),
      ),
    );
  }

  Widget _body(
    LoanSettlementDetailsProvider provider,
    LoanSettlementDetails? s,
  ) {
    if (provider.permissionStatus == DataUiStatus.loaded && !provider.canView) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            provider.feature,
            PermissionAction.view,
          ),
        ),
      );
    }
    if (s != null) {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        sliver: SliverList.list(children: _cards(provider, s)),
      );
    }
    if (provider.status == DataUiStatus.error) {
      return PayrollListMessage(
        icon: Icons.error_outline_rounded,
        title: 'Could not load the settlement',
        message: provider.error ?? '',
        action: OutlinedButton.icon(
          onPressed: provider.fetch,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Retry'),
        ),
      );
    }
    return const SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 3, itemHeight: 170),
    );
  }

  /// The employee's next steps, in reach of the thumb. Null when there are none.
  Widget? _actionBar(
    LoanSettlementDetailsProvider provider,
    LoanSettlementDetails s,
  ) {
    VoidCallback? unlessBusy(VoidCallback action) =>
        provider.busy ? null : action;
    final buttons = <Widget>[
      if (provider.mayDelete && s.isDraft)
        TextButton(
          onPressed: unlessBusy(_delete),
          style: TextButton.styleFrom(foregroundColor: AppTheme.dangerColor),
          child: const Text('Delete'),
        ),
      if (provider.mayUpdate && s.canEdit)
        OutlinedButton(
          onPressed: unlessBusy(() => _edit(s)),
          child: const Text('Edit'),
        ),
      if (provider.maySubmit && s.isDraft)
        ElevatedButton(
          onPressed: unlessBusy(() => _submit(s)),
          child: const Text('Submit'),
        ),
      if (provider.maySubmit && s.canCancel)
        OutlinedButton(
          onPressed: unlessBusy(_cancel),
          child: const Text('Cancel Settlement'),
        ),
    ];
    if (buttons.isEmpty) return null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 8,
          overflowSpacing: 4,
          children: buttons,
        ),
      ),
    );
  }

  List<Widget> _cards(
    LoanSettlementDetailsProvider provider,
    LoanSettlementDetails s,
  ) {
    const gap = SizedBox(height: 12);
    final quote = s.quote;
    return [
      PayrollNote(
        icon: Icons.info_outline_rounded,
        text: [
          loanSettlementNextStep(s),
          if (s.closeReason.isNotEmpty) s.closeReason,
        ].join('\n'),
        color: loanSettlementStatusColor(s.status),
      ),
      gap,
      _summaryCard(s),
      if (quote != null && s.isFull) ...[
        gap,
        LoanSettlementQuoteCard(quote: quote),
      ],
      gap,
      _loanCard(provider, s),
      gap,
      _receiptsCard(s),
      gap,
      _proofCard(provider, s),
    ];
  }

  Widget _summaryCard(LoanSettlementDetails s) {
    final color = loanSettlementStatusColor(s.status);
    return InfoCardDetailed(
      icon: Icons.price_check_rounded,
      color: color,
      title: 'Settlement',
      subtitle: s.settlementTypeLabel,
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: SolidColorChip(label: s.statusLabel, color: color),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Amount',
          value: payrollMoney(s.amount),
        ),
        InfoRow(
          icon: Icons.download_done_rounded,
          label: 'Received',
          value: payrollMoney(s.amountReceived),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Payment date',
          value: payrollDate(s.settlementDate),
        ),
        if (s.preferredPaymentMethodLabel.isNotEmpty)
          InfoRow(
            icon: Icons.account_balance_outlined,
            label: 'Paying by',
            value: s.preferredPaymentMethodLabel,
          ),
        if (!s.isFull)
          InfoRow(
            icon: Icons.event_repeat_rounded,
            label: 'Afterwards',
            value: s.rescheduleOptionLabel,
          ),
        if (s.waiverReason.isNotEmpty)
          InfoRow(
            icon: Icons.percent_rounded,
            label: 'Interest waived',
            value: s.waiverReason,
          ),
        if (s.reason.isNotEmpty)
          InfoRow(icon: Icons.notes_rounded, label: 'Reason', value: s.reason),
        if (s.remarks.isNotEmpty)
          InfoRow(
            icon: Icons.notes_rounded,
            label: 'Remarks',
            value: s.remarks,
          ),
      ],
    );
  }

  Widget _loanCard(
    LoanSettlementDetailsProvider provider,
    LoanSettlementDetails s,
  ) {
    return InfoCardDetailed(
      icon: Icons.request_quote_outlined,
      color: AppTheme.primaryColor,
      title: 'Loan',
      subtitle: '${s.loanTypeName} #${s.loanId}',
      rows: [
        if (!provider.own)
          InfoRow(
            icon: Icons.person_outline_rounded,
            label: 'Employee',
            value: '${s.employeeName} (${s.employeeId})',
          ),
        InfoRow(
          icon: Icons.upload_outlined,
          label: 'Loan amount',
          value: payrollMoney(s.loanAmount),
        ),
        InfoRow(
          icon: Icons.download_done_rounded,
          label: 'Paid so far',
          value: payrollMoney(s.loanPaid),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Balance',
          value: payrollMoney(s.loanBalance),
        ),
        InfoRow(
          icon: Icons.event_repeat_rounded,
          label: 'Installment',
          value: payrollMoney(s.installmentAmount),
        ),
      ],
    );
  }

  Widget _receiptsCard(LoanSettlementDetails s) {
    final text = Theme.of(context).textTheme;
    return InfoCardDetailed(
      icon: Icons.receipt_long_outlined,
      color: Colors.green,
      title: 'Payments Received',
      subtitle: s.receipts.isEmpty ? null : payrollMoney(s.amountReceived),
      rows: [
        if (s.receipts.isEmpty)
          Text(
            'Nothing yet. Finance records each payment when it arrives.',
            style: text.bodyMedium,
          ),
        for (final receipt in s.receipts)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              payrollMoney(receipt.amount),
              style: receipt.isVoided
                  ? const TextStyle(decoration: TextDecoration.lineThrough)
                  : null,
            ),
            subtitle: Text(
              [
                [
                  payrollDate(receipt.receiptDate),
                  receipt.paymentMethodLabel,
                  if (receipt.chequeNumber.isNotEmpty)
                    'Cheque ${receipt.chequeNumber}',
                  if (receipt.referenceNo.isNotEmpty)
                    'Ref ${receipt.referenceNo}',
                ].join('  •  '),
                if (receipt.interestAmount > 0)
                  'Principal ${payrollMoney(receipt.principalAmount)}, interest ${payrollMoney(receipt.interestAmount)}',
                if (receipt.isVoided && receipt.voidReason.isNotEmpty)
                  receipt.voidReason,
              ].join('\n'),
            ),
            trailing: receipt.isVoided
                ? SolidColorChip(
                    label: receipt.statusLabel,
                    color: AppTheme.dangerColor,
                  )
                : null,
          ),
      ],
    );
  }

  Widget _proofCard(
    LoanSettlementDetailsProvider provider,
    LoanSettlementDetails s,
  ) {
    final text = Theme.of(context).textTheme;
    final mayChange = provider.mayUpdate && !provider.busy;
    return InfoCardDetailed(
      icon: Icons.attach_file_rounded,
      color: Colors.blueGrey,
      title: 'Proof of Payment',
      rows: [
        if (s.attachments.isEmpty)
          Text('No file added.', style: text.bodyMedium),
        for (final file in s.attachments)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              file.fileName.toLowerCase().endsWith('.pdf')
                  ? Icons.picture_as_pdf_rounded
                  : Icons.image_outlined,
            ),
            title: Text(file.fileName),
            subtitle: Text(payrollDate(file.uploadedAt)),
            onTap: () => provider.openProof(file),
            trailing: mayChange && s.canRemoveProof
                ? IconButton(
                    tooltip: 'Remove file',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => _removeProof(file),
                  )
                : null,
          ),
        if (provider.mayAddProof && s.canAddProof)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: provider.busy ? null : _addProof,
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text('Add file (PDF, JPG or PNG)'),
            ),
          ),
      ],
    );
  }
}
