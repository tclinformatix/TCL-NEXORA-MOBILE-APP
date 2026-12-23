import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/comparative_statement_models.dart';
import '../../providers/procurementManagementProviders/comparative_statement_details_provider.dart';
import '../../repositories/procurementManagementRepositories/comparative_statement_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/download_manager.dart';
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
import 'modals/comparative_statement_modals.dart';
import 'purchase_order_screen.dart';
import 'utils/comparative_statement_widgets.dart';

/// One comparative statement: its overview, the prices side by side with who
/// each item goes to, and the quotations compared.
class ComparativeStatementDetailsScreen extends StatelessWidget {
  final String id;

  /// Whose RFQ it is on; null for the user's own company.
  final String? companyId;

  const ComparativeStatementDetailsScreen({
    super.key,
    required this.id,
    this.companyId,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => ComparativeStatementDetailsProvider(
      repository: context.read<ComparativeStatementRepository>(),
      downloadManager: context.read<DownloadManager>(),
      id: id,
      companyId: companyId,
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
  late final ComparativeStatementDetailsProvider _provider = context
      .read<ComparativeStatementDetailsProvider>();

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

  void _openSignatories(ComparisonRecord record) => showSignatoryModal(
    context,
    SignatoryDetailsSection.erp(
      taskType: SignatoryTaskType.supplierquotationcomparison,
      taskObjectId: record.id,
      title: 'Comparative Statement Signatories',
      signatories: record.signatoryDetails,
      history: record.signatoryHistory,
      refreshData: _provider.refreshAfterDecision,
    ),
  );

  Future<void> _submit(ComparisonRecord record) async {
    final unawarded = record.unawardedCount;
    final confirmed = await confirmErpAction(
      context,
      title: 'Submit Comparative Statement',
      subtitle: unawarded == 0
          ? 'Submit ${record.comparisonNo} for approval?'
          : 'Submit ${record.comparisonNo} for approval? $unawarded '
                '${unawarded == 1 ? 'item has' : 'items have'} no award yet, '
                'and it cannot be approved until every item has one.',
      confirmLabel: 'Submit',
      icon: Icons.send_rounded,
      color: AppTheme.primaryColor,
    );
    if (confirmed && mounted) await _provider.submit();
  }

  Future<void> _redraft(ComparisonRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Return To Draft',
      subtitle:
          'Return ${record.comparisonNo} to a draft so its awards can be '
          'changed?',
      confirmLabel: 'Return To Draft',
      icon: Icons.edit_note_rounded,
      color: AppTheme.primaryColor,
    );
    if (confirmed && mounted) await _provider.redraft();
  }

  Future<void> _cancel(ComparisonRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Cancel Comparative Statement',
      subtitle: 'Cancel ${record.comparisonNo}?',
      confirmLabel: 'Cancel Statement',
      icon: Icons.cancel_outlined,
      color: AppTheme.dangerColor,
      irreversible: true,
    );
    if (confirmed && mounted) await _provider.cancel();
  }

  Future<void> _awardAll(ComparisonRecord record) => showErpSheet<void>(
    context,
    AwardAllModal(
      quotations: record.quotations,
      onSave: (quotationId, notes) =>
          _provider.awardAll(quotationId: quotationId, notes: notes),
    ),
  );

  Future<void> _award(
    ComparisonLine line,
    ComparedQuotation quotation,
    ComparisonPrice price,
  ) => showErpSheet<void>(
    context,
    AwardLineModal(
      line: line,
      quotation: quotation,
      onSave: (notes) => _provider.awardLine(
        rfqLineId: line.rfqLineId,
        quotationLineId: price.quotationLineId,
        notes: notes,
      ),
    ),
  );

  Future<void> _removeAward(ComparisonLine line) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Remove Award',
      subtitle:
          'Take back the award of ${line.itemName}'
          '${line.award == null ? '' : ' from ${line.award!.supplierName}'}?',
      confirmLabel: 'Remove Award',
      icon: Icons.block_rounded,
      color: AppTheme.dangerColor,
    );
    if (confirmed && mounted) {
      await _provider.awardLine(
        rfqLineId: line.rfqLineId,
        quotationLineId: null,
      );
    }
  }

  void _history(ComparisonRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.comparisonHistoryById(record.id),
    title: 'Comparative Statement History',
    name: record.comparisonNo,
  );

  void _openRfq(ComparisonRecord record) =>
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.rfqDetails,
        arguments: (id: record.rfqId, companyId: _provider.companyId),
      );

  void _openRequisition(ComparisonRecord record) =>
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.requisitionDetails,
        arguments: record.requisitionId,
      );

  Future<void> _showOrders(ComparisonRecord record) => showErpSheet<void>(
    context,
    ComparisonOrdersModal(
      orders: record.orders,
      onOpen: _provider.canOpenPurchaseOrder
          ? (id) => openPurchaseOrder(id, companyId: _provider.companyId)
          : null,
    ),
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  List<Widget> _appBarActions(
    ComparativeStatementDetailsProvider provider,
    ComparisonRecord record,
  ) => buildDetailsAppBarActions(
    // Whether the viewer may decide is the server's call, never a permission's.
    signatories: record.signatoryDetails.isEmpty
        ? null
        : DetailsBarAction(
            label: 'Signatories',
            icon: Icons.groups_rounded,
            onPressed: () => _openSignatories(record),
          ),
    actions: [
      if (provider.hasExportPermission)
        DetailsBarAction(
          label: 'Export PDF',
          icon: Icons.picture_as_pdf_outlined,
          loading: provider.isExporting,
          onPressed: provider.exportPdf,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ComparativeStatementDetailsProvider>();
    final record = provider.record;

    return ErpTabbedRecordPage(
      fallbackTitle: 'Comparative Statement',
      title: record?.comparisonNo,
      subtitle: record?.rfqNo,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.comparativeStatement,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      appBarActions: record == null
          ? const []
          : _appBarActions(provider, record),
      tabCount: 3,
      tabs: () => [
        ErpRecordTab(
          key: 'overview',
          title: 'Overview',
          icon: Icons.dashboard_outlined,
          sliver: erpCardsSliver(_overview(provider, record!)),
          fab: _overviewFab(provider, record),
        ),
        ErpRecordTab(
          key: 'comparison',
          title: 'Comparison',
          icon: Icons.compare_arrows_rounded,
          sliver: _comparison(provider, record),
          fab: erpFab([
            if (provider.canAward && record.quotations.isNotEmpty)
              ActionButton(
                icon: Icons.emoji_events_outlined,
                color: AppTheme.primaryColor,
                tooltip: 'Award All Items',
                onPressed: () => _awardAll(record),
              ),
          ]),
        ),
        ErpRecordTab(
          key: 'quotations',
          title: 'Quotations',
          icon: Icons.price_change_outlined,
          sliver: _quotations(record),
        ),
      ],
    );
  }

  Widget? _overviewFab(
    ComparativeStatementDetailsProvider provider,
    ComparisonRecord record,
  ) => erpFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    if (provider.canSubmit)
      ActionButton(
        icon: Icons.send_rounded,
        color: Colors.teal,
        tooltip: 'Submit Comparative Statement',
        onPressed: () => _submit(record),
      ),
    if (provider.canReDraft)
      ActionButton(
        icon: Icons.edit_note_rounded,
        color: AppTheme.primaryColor,
        tooltip: 'Return To Draft',
        onPressed: () => _redraft(record),
      ),
    if (provider.canCancel)
      ActionButton(
        icon: Icons.cancel_outlined,
        color: AppTheme.dangerColor,
        tooltip: 'Cancel Comparative Statement',
        onPressed: () => _cancel(record),
      ),
  ]);

  // ── Overview ──────────────────────────────────────────────────────────────

  List<Widget> _overview(
    ComparativeStatementDetailsProvider provider,
    ComparisonRecord record,
  ) => [
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.compare_arrows_rounded,
      color: AppTheme.secondaryColor,
      title: 'Overview',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: erpChipValue(
            record.statusLabel.isEmpty ? record.status : record.statusLabel,
            comparisonStatusColor(record.status),
          ),
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Comparison No',
          value: erpOrDash(record.comparisonNo),
        ),
        InfoRow(
          icon: Icons.request_quote_outlined,
          label: 'RFQ No',
          value: erpOrDash(record.rfqNo),
        ),
        if (provider.canOpenRfq)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _openRfq(record),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Open RFQ'),
            ),
          ),
        InfoRow(
          icon: Icons.assignment_outlined,
          label: 'Requisition No',
          value: erpOrDash(record.requisitionNo),
        ),
        if (provider.canOpenRequisition)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _openRequisition(record),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Open Requisition'),
            ),
          ),
        InfoRow(
          icon: Icons.receipt_long_outlined,
          label: 'Purchase Orders',
          value: '${record.orders.length}',
        ),
        if (record.orders.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _showOrders(record),
              icon: const Icon(Icons.list_alt_rounded, size: 16),
              label: const Text('View Purchase Orders'),
            ),
          ),
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.emoji_events_outlined,
      color: Colors.teal,
      title: 'Awards',
      rows: [
        InfoRow(
          icon: Icons.price_change_outlined,
          label: 'Quotations Compared',
          value: '${record.quotations.length}',
        ),
        InfoRow(
          icon: Icons.check_circle_outline_rounded,
          label: 'Awarded Items',
          value: '${record.awardedCount}',
        ),
        InfoRow(
          icon: Icons.pending_outlined,
          label: 'Unawarded Items',
          value: '${record.unawardedCount}',
        ),
        for (final total in record.supplierTotals)
          InfoRow(
            icon: Icons.storefront_outlined,
            label: total.supplierName,
            value:
                '${total.lineCount} '
                '${total.lineCount == 1 ? 'item' : 'items'} · '
                '${erpMoney(total.total)}',
          ),
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.history_edu_outlined,
      color: Colors.indigo,
      title: 'Record',
      rows: [
        InfoRow(
          icon: Icons.person_outline_rounded,
          label: 'Created By',
          value: erpOrDash(record.createdByName),
        ),
        InfoRow(
          icon: Icons.schedule_rounded,
          label: 'Created At',
          value: erpDateTime(record.createdAt),
        ),
        if (record.lastUpdatedAt != null)
          InfoRow(
            icon: Icons.update_rounded,
            label: 'Last Updated',
            value: erpDateTime(record.lastUpdatedAt),
          ),
        if (record.approvedAt != null)
          InfoRow(
            icon: Icons.verified_outlined,
            label: 'Approved At',
            value: erpDateTime(record.approvedAt),
          ),
        if (record.approvedByName.isNotEmpty)
          InfoRow(
            icon: Icons.how_to_reg_outlined,
            label: 'Approved By',
            value: record.approvedByName,
          ),
      ],
    ),
    ErpTextCard(
      title: 'Recommendation Notes',
      icon: Icons.notes_rounded,
      text: record.notes,
    ),
    if (record.rejectionReason.isNotEmpty)
      ErpTextCard(
        title: 'Rejection Reason',
        icon: Icons.report_gmailerrorred_outlined,
        text: record.rejectionReason,
      ),
  ];

  // ── Comparison ────────────────────────────────────────────────────────────

  Widget _comparison(
    ComparativeStatementDetailsProvider provider,
    ComparisonRecord record,
  ) {
    if (record.lines.isEmpty) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.compare_arrows_rounded,
          text: 'The RFQ has no items to compare.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          for (final line in record.lines) _lineCard(provider, record, line),
        ],
      ),
    );
  }

  /// What one supplier asks for an item, marked where it is the lowest price or
  /// the one awarded.
  String _price(ComparisonLine line, String supplierId) {
    final price = line.prices[supplierId];
    if (price == null) return '—';
    final marks = [
      if (line.isAwardedTo(supplierId)) 'Awarded',
      if (line.lowestSupplierId == supplierId) 'Lowest',
    ];
    return [
      '${erpMoney(price.unitPrice)} each · ${erpMoney(price.lineTotal)}',
      ...marks,
    ].join(' · ');
  }

  Widget _lineCard(
    ComparativeStatementDetailsProvider provider,
    ComparisonRecord record,
    ComparisonLine line,
  ) {
    final award = line.award;
    return ErpCard(
      tag: '#${line.lineNo}',
      tagColor: Colors.teal,
      title: line.itemName.isEmpty ? '—' : line.itemName,
      subtitle: 'Quantity ${erpAmount(line.quantity)}',
      status: (
        label: award == null ? 'Unawarded' : 'Awarded: ${award.supplierName}',
        color: award == null ? Colors.orange : AppTheme.primaryColor,
      ),
      details: [
        for (final quotation in record.quotations)
          CardDetail(
            quotation.supplierName,
            _price(line, quotation.supplierId),
            maxLines: 3,
          ),
      ],
      actions: [
        if (provider.canAward) ...[
          for (final quotation in record.quotations)
            if (line.prices[quotation.supplierId] != null &&
                !line.isAwardedTo(quotation.supplierId))
              (
                icon: Icons.emoji_events_outlined,
                label: 'Award to ${quotation.supplierName}',
                onTap: () =>
                    _award(line, quotation, line.prices[quotation.supplierId]!),
              ),
          if (award != null)
            (
              icon: Icons.block_rounded,
              label: 'Remove Award',
              onTap: () => _removeAward(line),
            ),
        ],
      ],
    );
  }

  // ── Quotations ────────────────────────────────────────────────────────────

  Widget _quotations(ComparisonRecord record) {
    if (record.quotations.isEmpty) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.price_change_outlined,
          text: 'No quotations are being compared.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          for (final quotation in record.quotations)
            ErpCard(
              tag: quotation.quotationNo,
              tagColor: Colors.teal,
              title: quotation.supplierName.isEmpty
                  ? '—'
                  : quotation.supplierName,
              details: [
                CardDetail('Grand Total', erpMoney(quotation.grandTotal)),
              ],
            ),
        ],
      ),
    );
  }
}
