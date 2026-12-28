import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../modals/audit_history_by_id_modal.dart';
import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../providers/requisitionManagementProviders/requisition_details_provider.dart';
import '../../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/general/chips.dart';
import '../modals/requisition_form_modal.dart';
import '../utils/requisition_widgets.dart';
import 'requisition_details_common.dart';

/// The requisition itself and how far it has got, with the actions on it.
class RequisitionOverviewTab extends StatefulWidget {
  final Future<void> Function() onRefresh;

  /// Goes to the line items with them ticked for a purchase order.
  final VoidCallback onRaiseForPo;

  const RequisitionOverviewTab({
    super.key,
    required this.onRefresh,
    required this.onRaiseForPo,
  });

  @override
  State<RequisitionOverviewTab> createState() => _RequisitionOverviewTabState();
}

class _RequisitionOverviewTabState extends State<RequisitionOverviewTab> {
  RequisitionDetailsProvider get _provider =>
      context.read<RequisitionDetailsProvider>();

  Future<bool> _apply(Future<bool> Function() action) =>
      applyToRequisition(context, action);

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _edit(RequisitionDetail details) async {
    final provider = _provider;
    final repository = provider.repository;
    final priorities = await _priorities(repository, details);
    if (!mounted) return;
    final data = await showRequisitionSheet<Map<String, dynamic>>(
      context,
      RequisitionFormModal(
        repository: repository,
        priorities: priorities,
        companyId: details.companyId,
        requisition: details,
      ),
    );
    if (data != null && mounted) await _apply(() => provider.update(data));
  }

  /// The priority choices; the record's own stands in if they can't load.
  Future<Map<String, String>> _priorities(
    RequisitionRepository repository,
    RequisitionDetail details,
  ) async {
    try {
      return (await repository.fetchStaticUtils()).priorities;
    } catch (_) {
      return {details.priority: details.priorityDisplay};
    }
  }

  Future<bool> _confirm({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
    required String confirmLabel,
  }) async =>
      await showAppDialog<bool>(
        context: context,
        builder: (context) => ActionConfirmationDialog(
          icon: icon,
          primaryColor: color,
          title: title,
          subtitle: message,
          isIrreversible: false,
          confirmLabel: confirmLabel,
          confirmIcon: icon,
          onConfirm: () => Navigator.pop(context, true),
        ),
      ) ==
      true;

  Future<void> _submit(RequisitionDetail details) async {
    final provider = _provider;
    final budget = details.budgetSummary;
    final confirmed = await _confirm(
      icon: Icons.send_rounded,
      color: AppTheme.primaryColor,
      title: 'Submit for Approval',
      message: [
        'Send ${details.requisitionNo} to its signatories?',
        if (budget != null && budget.overBudgetCount > 0)
          '${budget.overBudgetCount} item(s) are over budget.',
        if (budget != null && budget.itemsWithoutBudget > 0)
          '${budget.itemsWithoutBudget} item(s) have no budget.',
      ].join('\n'),
      confirmLabel: 'Submit',
    );
    if (confirmed && mounted) await _apply(provider.submit);
  }

  Future<void> _reopen(RequisitionDetail details) async {
    final provider = _provider;
    final confirmed = await _confirm(
      icon: Icons.restart_alt_rounded,
      color: AppTheme.secondaryColor,
      title: 'Reopen Requisition',
      message:
          '${details.requisitionNo} goes back to draft so it can be changed '
          'and submitted again.',
      confirmLabel: 'Reopen',
    );
    if (confirmed && mounted) await _apply(provider.reopen);
  }

  Future<void> _delete(RequisitionDetail details) async {
    final provider = _provider;
    final navigator = Navigator.of(context);
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Requisition',
        subtitle: 'Delete ${details.requisitionNo} and all its line items?',
        isIrreversible: true,
        onDelete: () => Navigator.pop(context, true),
      ),
    );
    if (confirmed != true || !mounted) return;
    final deleted = await applyToRequisition(context, provider.delete);
    if (deleted) navigator.pop();
  }

  void _openHistory(RequisitionDetail details) {
    final provider = _provider;
    showRequisitionSheet<void>(
      context,
      ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: provider.fetchHistory,
          title: 'Requisition History',
          moduleHeaderWidget: requisitionHistoryHeader(
            context,
            details.requisitionNo,
          ),
          data: provider.history,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionDetailsProvider>();
    final details = provider.details!;
    final budget = details.budgetSummary;

    return Scaffold(
      floatingActionButton: provider.isBusy ? null : _fab(provider, details),
      body: RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                RequisitionStatusChip(
                  status: details.status,
                  label: details.statusDisplay,
                ),
                RequisitionPriorityChip(
                  priority: details.priority,
                  label: '${details.priorityDisplay} Priority',
                ),
                if (details.status == 'APPROVED' ||
                    details.fulfilmentStatus != 'NOT_STARTED')
                  GenericChip(
                    label: fulfilmentLabel(details.fulfilmentStatus),
                    color: Colors.teal,
                  ),
              ],
            ),
            if (details.status == 'REJECTED' && details.rejectionReason != null)
              _notice(
                'Rejected'
                '${details.rejectedByName == null ? '' : ' by ${details.rejectedByName}'}: '
                '${details.rejectionReason}',
              ),
            if (budget != null && budget.hasWarnings)
              _notice(
                [
                  if (budget.overBudgetCount > 0)
                    '${budget.overBudgetCount} item(s) over budget',
                  if (budget.itemsWithoutBudget > 0)
                    '${budget.itemsWithoutBudget} item(s) without a budget',
                ].join(' · '),
              ),
            const SizedBox(height: 8),
            _overviewCard(details),
            const SizedBox(height: 8),
            _progressCard(details),
          ],
        ),
      ),
    );
  }

  Widget? _fab(
    RequisitionDetailsProvider provider,
    RequisitionDetail details,
  ) => requisitionFab([
    if (provider.hasAuditViewPermission)
      (
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'View Requisition History',
        onPressed: () => _openHistory(details),
      ),
    if (details.canDelete && provider.hasDeletePermission)
      (
        icon: Icons.delete_outline_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Delete Requisition',
        onPressed: () => _delete(details),
      ),
    if (details.canEdit && provider.hasUpdatePermission)
      (
        icon: Icons.edit_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Edit Requisition',
        onPressed: () => _edit(details),
      ),
    if (details.canReopen && provider.hasUpdatePermission)
      (
        icon: Icons.restart_alt_rounded,
        color: AppTheme.primaryColor,
        tooltip: 'Reopen as Draft',
        onPressed: () => _reopen(details),
      ),
    if (provider.canRaiseLines && provider.lines.isNotEmpty)
      (
        icon: Icons.shopping_cart_checkout_rounded,
        color: Colors.indigo,
        tooltip: 'Raise for PO',
        onPressed: widget.onRaiseForPo,
      ),
    if (details.canSubmit && provider.hasSubmitPermission)
      (
        icon: Icons.send_rounded,
        color: Colors.green,
        tooltip: 'Submit for Approval',
        onPressed: () => _submit(details),
      ),
  ]);

  Widget _notice(String text) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: scheme.errorContainer,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Text(text, style: TextStyle(color: scheme.onErrorContainer)),
    );
  }

  Widget _overviewCard(RequisitionDetail d) {
    InfoRow row(IconData icon, String label, String value) =>
        InfoRow(icon: icon, label: label, value: value);
    String store(String? name, String? code, String? type) =>
        [code == null ? name ?? '—' : '$name ($code)', ?type].join('\n');

    return InfoCardDetailed(
      margin: EdgeInsets.zero,
      icon: Icons.assignment_outlined,
      color: AppTheme.primaryColor,
      title: d.projectName,
      subtitle: [d.projectCode, ?d.projectShortName].join(' · '),
      rows: [
        row(
          Icons.account_balance_wallet_outlined,
          'Cost Center',
          [d.costCenterName ?? '—', ?d.costCenterShortName].join('\n'),
        ),
        row(
          Icons.warehouse_outlined,
          'From Store',
          d.fromStoreId == null
              ? 'Vendor purchase (no store)'
              : store(d.fromStoreName, d.fromStoreCode, d.fromStoreType),
        ),
        row(
          Icons.store_mall_directory_outlined,
          'To Store',
          store(d.toStoreName, d.toStoreCode, d.toStoreType),
        ),
        row(
          Icons.event_rounded,
          'Required By',
          requisitionDate(d.requiredByDate),
        ),
        row(
          Icons.local_shipping_outlined,
          'Expected Delivery',
          requisitionDate(d.expectedDeliveryDate),
        ),
        if (d.description != null)
          row(Icons.notes_rounded, 'Description', d.description!),
        if (d.remarks != null)
          row(Icons.comment_outlined, 'Remarks', d.remarks!),
        row(Icons.format_list_numbered_rounded, 'Items', '${d.lineItemCount}'),
        row(
          Icons.scale_outlined,
          'Total Quantity',
          requisitionQuantity(d.totalQuantity),
        ),
        row(
          Icons.payments_outlined,
          'Total Amount',
          requisitionMoney(d.totalAmount),
        ),
      ],
    );
  }

  Widget _progressCard(RequisitionDetail d) {
    InfoRow row(IconData icon, String label, String? name, DateTime? at) =>
        InfoRow(
          icon: icon,
          label: label,
          value: [?name, if (at != null) requisitionDateTime(at)].join('\n'),
        );

    return InfoCardDetailed(
      margin: EdgeInsets.zero,
      icon: Icons.timeline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Progress',
      subtitle: d.statusDisplay,
      rows: [
        if (d.requestedByName != null)
          row(
            Icons.person_outline_rounded,
            'Requested By',
            d.requestedById == null
                ? d.requestedByName
                : '${d.requestedByName} (${d.requestedById})',
            null,
          ),
        row(Icons.add_rounded, 'Created', d.createdByName, d.createdAt),
        if (d.submittedAt != null)
          row(
            Icons.send_rounded,
            'Submitted',
            d.submittedByName,
            d.submittedAt,
          ),
        if (d.approvalDate != null)
          InfoRow(
            icon: Icons.verified_outlined,
            label: 'Approved',
            value: requisitionDate(d.approvalDate),
          ),
        if (d.rejectedAt != null)
          row(Icons.block_rounded, 'Rejected', d.rejectedByName, d.rejectedAt),
        if (d.lastUpdatedAt != null)
          row(
            Icons.update_rounded,
            'Last Updated',
            d.lastUpdatedByName,
            d.lastUpdatedAt,
          ),
        if (d.raisedForPo)
          InfoRow(
            icon: Icons.receipt_long_rounded,
            label: 'Purchase Order',
            value: d.purchaseOrderNos.isEmpty
                ? 'Raised, no order yet'
                : d.purchaseOrderNos.join(', '),
          ),
      ],
    );
  }
}
