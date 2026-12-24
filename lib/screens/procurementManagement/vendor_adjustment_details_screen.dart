import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/vendor_adjustment_models.dart';
import '../../providers/procurementManagementProviders/vendor_adjustment_details_provider.dart';
import '../../repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_tabbed_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/vendor_adjustment_modals.dart';
import 'utils/procurement_links.dart';
import 'utils/vendor_adjustment_widgets.dart';
import 'vendor_bill_screen.dart';

/// One vendor adjustment: what it used, the bills it settled, and its steps.
class VendorAdjustmentDetailsScreen extends StatelessWidget {
  final String id;

  const VendorAdjustmentDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => VendorAdjustmentDetailsProvider(
      repository: context.read<VendorAdjustmentRepository>(),
      id: id,
    ),
    child: const _DetailsPage(),
  );
}

class _DetailsPage extends StatefulWidget {
  const _DetailsPage();

  @override
  State<_DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<_DetailsPage> {
  late final VendorAdjustmentDetailsProvider _provider = context
      .read<VendorAdjustmentDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.load();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Actions ───────────────────────────────────────────────────────────────

  void _openSignatories(VendorAdjustmentRecord record) => showSignatoryModal(
    context,
    SignatoryDetailsSection.erp(
      taskType: SignatoryTaskType.vendoradjustment,
      taskObjectId: record.id,
      title: 'Vendor Adjustment Signatories',
      signatories: record.signatoryDetails,
      history: record.signatoryHistory,
      refreshData: _provider.refreshAfterDecision,
    ),
  );

  Future<void> _edit(VendorAdjustmentRecord record) => showEditVendorAdjustment(
    context,
    id: record.id,
    record: record,
    onSave: _provider.update,
  );

  Future<void> _confirm({
    required String title,
    required String subtitle,
    required String confirmLabel,
    required IconData icon,
    required Color color,
    required Future<bool> Function() then,
  }) async {
    final confirmed = await confirmErpAction(
      context,
      title: title,
      subtitle: subtitle,
      confirmLabel: confirmLabel,
      icon: icon,
      color: color,
    );
    if (confirmed && mounted) await then();
  }

  Future<void> _reason(
    VendorAdjustmentRecord record,
    AdjustmentReasonKind kind,
  ) => showErpSheet<void>(
    context,
    AdjustmentReasonModal(
      kind: kind,
      adjustmentNo: record.adjustmentNo,
      onSave: (reason, date) => switch (kind) {
        AdjustmentReasonKind.reject => _provider.reject(reason),
        AdjustmentReasonKind.cancel => _provider.cancel(reason),
        AdjustmentReasonKind.reverse => _provider.reverse(
          date: date,
          reason: reason,
        ),
      },
    ),
  );

  void _history(VendorAdjustmentRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.vendorAdjustmentHistoryById(record.id),
    title: 'Vendor Adjustment History',
    name: record.adjustmentNo,
  );

  Future<void> _openBill(VendorAdjustmentLine line, String companyId) =>
      openVendorBill(line.billId, companyId: companyId);

  // ── Build ─────────────────────────────────────────────────────────────────

  List<Widget> _appBarActions(VendorAdjustmentRecord record) =>
      buildDetailsAppBarActions(
        // Whether the viewer may decide is the server's call, never a
        // permission's.
        signatories: record.signatoryDetails.isEmpty
            ? null
            : DetailsBarAction(
                label: 'Signatories',
                icon: Icons.groups_rounded,
                onPressed: () => _openSignatories(record),
              ),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VendorAdjustmentDetailsProvider>();
    final record = provider.record;

    return ErpTabbedRecordPage(
      fallbackTitle: 'Vendor Adjustment',
      title: record?.adjustmentNo,
      subtitle: record?.supplierName,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.vendorAdjustment,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      appBarActions: record == null ? const [] : _appBarActions(record),
      tabCount: 3,
      tabs: () => [
        ErpRecordTab(
          key: 'overview',
          title: 'Overview',
          icon: Icons.dashboard_outlined,
          sliver: erpCardsSliver(_overview(record!)),
          fab: _overviewFab(provider, record),
        ),
        ErpRecordTab(
          key: 'lines',
          title: 'Lines',
          icon: Icons.list_alt_rounded,
          sliver: _lines(record),
        ),
        ErpRecordTab(
          key: 'history',
          title: 'Status History',
          icon: Icons.timeline_rounded,
          sliver: _steps(record),
        ),
      ],
    );
  }

  Widget? _overviewFab(
    VendorAdjustmentDetailsProvider provider,
    VendorAdjustmentRecord record,
  ) => erpFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    if (provider.canEdit)
      ActionButton(
        icon: Icons.edit_outlined,
        color: Colors.orange,
        tooltip: 'Edit Draft',
        onPressed: () => _edit(record),
      ),
    if (provider.canSubmit)
      ActionButton(
        icon: Icons.send_rounded,
        color: Colors.teal,
        tooltip: 'Submit for Approval',
        onPressed: () => _confirm(
          title: 'Submit Vendor Adjustment',
          subtitle:
              'Submit this adjustment for approval? The approver must be '
              'someone other than you.',
          confirmLabel: 'Submit',
          icon: Icons.send_rounded,
          color: AppTheme.primaryColor,
          then: provider.submit,
        ),
      ),
    if (provider.canApprove)
      ActionButton(
        icon: Icons.check_circle_outline_rounded,
        color: Colors.green,
        tooltip: 'Approve Adjustment',
        onPressed: () => _confirm(
          title: 'Approve Vendor Adjustment',
          subtitle:
              'Approve this adjustment? The approver must be someone other '
              'than the submitter.',
          confirmLabel: 'Approve',
          icon: Icons.check_circle_outline_rounded,
          color: Colors.green,
          then: provider.approve,
        ),
      ),
    if (provider.canPost)
      ActionButton(
        icon: Icons.menu_book_outlined,
        color: Colors.indigo,
        tooltip: 'Post to Ledger',
        onPressed: () => _confirm(
          title: 'Post Vendor Adjustment',
          subtitle:
              'Post this adjustment to the general ledger? It settles the '
              'bills from the advances and cannot be edited afterwards.',
          confirmLabel: 'Post',
          icon: Icons.menu_book_outlined,
          color: Colors.indigo,
          then: provider.post,
        ),
      ),
    if (provider.canReject)
      ActionButton(
        icon: Icons.block_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Reject Adjustment',
        onPressed: () => _reason(record, AdjustmentReasonKind.reject),
      ),
    if (provider.canCancel)
      ActionButton(
        icon: Icons.cancel_outlined,
        color: Colors.blueGrey,
        tooltip: 'Cancel Adjustment',
        onPressed: () => _reason(record, AdjustmentReasonKind.cancel),
      ),
    if (provider.canReverse)
      ActionButton(
        icon: Icons.undo_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Reverse Adjustment',
        onPressed: () => _reason(record, AdjustmentReasonKind.reverse),
      ),
  ]);

  // ── Overview ──────────────────────────────────────────────────────────────

  InfoRow _amount(
    String label,
    double value, {
    String? hint,
    IconData icon = Icons.paid_outlined,
  }) => InfoRow(
    icon: icon,
    label: label,
    value: hint == null ? erpMoney(value) : '${erpMoney(value)}\n$hint',
  );

  List<Widget> _overview(VendorAdjustmentRecord record) => [
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.balance_outlined,
      color: AppTheme.secondaryColor,
      title: 'Adjustment',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: erpChipValue(
            vendorAdjustmentLabel(record.statusLabel, record.status),
            vendorAdjustmentStatusColor(record.status),
          ),
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Adjustment No',
          value: erpOrDash(record.adjustmentNo),
        ),
        InfoRow(
          icon: Icons.storefront_outlined,
          label: 'Supplier',
          value: erpOrDash(record.supplierName),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Adjustment Date',
          value: erpDate(record.date),
        ),
        InfoRow(
          icon: Icons.auto_awesome_outlined,
          label: 'Origin',
          value: record.isSystemSuggested
              ? 'Suggested by system'
              : 'Manual adjustment',
        ),
        InfoRow(
          icon: Icons.menu_book_outlined,
          label: 'Voucher',
          value: record.journalEntryNo.isNotEmpty
              ? record.journalEntryNo
              : record.isPosted
              ? 'No GL movement (AP credit on same cost center)'
              : '—',
        ),
        if (_provider.canOpenVoucher)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => openVoucher(record.journalEntryId),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Open Voucher'),
            ),
          ),
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.calculate_outlined,
      color: Colors.teal,
      title: 'Amounts',
      rows: [
        _amount(
          'Credit Used',
          record.usedTotal,
          hint:
              '${record.lines.length} allocation '
              '${record.lines.length == 1 ? 'line' : 'lines'}',
        ),
        _amount(
          'AP Settled on Bills',
          record.apTotal,
          hint: 'Reduces open bill payables',
        ),
        _amount(
          'Bill AIT Released',
          record.aitTotal,
          hint: 'Prevents double AIT withholding',
        ),
      ],
    ),
    ErpTextCard(
      title: 'Narration',
      icon: Icons.notes_rounded,
      text: record.narration,
    ),
    if (record.rejectionReason.isNotEmpty)
      ErpTextCard(
        title: 'Rejection Reason',
        icon: Icons.report_gmailerrorred_outlined,
        text: record.rejectionReason,
      ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.history_edu_outlined,
      color: Colors.indigo,
      title: 'Record',
      rows: [
        InfoRow(
          icon: Icons.schedule_rounded,
          label: 'Created At',
          value: erpDateTime(record.createdAt),
        ),
        if (record.postedAt != null)
          InfoRow(
            icon: Icons.menu_book_outlined,
            label: 'Posted At',
            value: erpDateTime(record.postedAt),
          ),
        if (record.reversedAt != null)
          InfoRow(
            icon: Icons.undo_rounded,
            label: 'Reversed At',
            value: erpDateTime(record.reversedAt),
          ),
      ],
    ),
  ];

  // ── Lines ─────────────────────────────────────────────────────────────────

  Widget _lines(VendorAdjustmentRecord record) {
    if (record.lines.isEmpty) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.list_alt_rounded,
          text: 'No adjustment lines.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          for (final line in record.lines)
            ErpCard(
              tag: '#${line.sequence}',
              tagColor: Colors.teal,
              title: line.advanceNo.isEmpty ? '—' : line.advanceNo,
              subtitle: vendorCreditKindLabel(line.advanceKind),
              onTap: line.billId.isEmpty
                  ? null
                  : () => _openBill(line, record.companyId),
              details: [
                CardDetail('Bill', erpOrDash(line.billNo)),
                CardDetail('Invoice', erpOrDash(line.invoiceNo)),
                if (line.poNo.isNotEmpty) CardDetail('PO', line.poNo),
                CardDetail('Used', erpMoney(line.amount)),
                CardDetail('AIT Released', erpMoney(line.aitReleased)),
                CardDetail('AP Settled', erpMoney(line.apSettled)),
              ],
            ),
          InfoCardDetailed(
            margin: erpCardMargin,
            icon: Icons.summarize_outlined,
            color: Colors.indigo,
            title: 'Totals',
            rows: [
              _amount('Total Credit Used', record.usedTotal),
              _amount('Bill AIT Released', record.aitTotal),
              _amount('Total AP Settled', record.apTotal),
            ],
          ),
        ],
      ),
    );
  }

  // ── Status history ────────────────────────────────────────────────────────

  Widget _steps(VendorAdjustmentRecord record) {
    if (record.steps.isEmpty) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.timeline_rounded,
          text: 'No status transitions recorded.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          for (final step in record.steps)
            ErpCard(
              tag: erpDateTime(step.at),
              title:
                  '${vendorAdjustmentStatuses[step.from] ?? erpOrDash(step.from)}'
                  ' → ${vendorAdjustmentStatuses[step.to] ?? erpOrDash(step.to)}',
              subtitle: step.note.isEmpty ? null : step.note,
              status: (
                label: vendorAdjustmentStatuses[step.to] ?? step.to,
                color: vendorAdjustmentStatusColor(step.to),
              ),
            ),
        ],
      ),
    );
  }
}
