import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/purchase_order_models.dart';
import '../../providers/procurementManagementProviders/purchase_order_details_provider.dart';
import '../../repositories/procurementManagementRepositories/purchase_order_repository.dart';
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
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/purchase_order_modals.dart';
import 'modals/rfq_modals.dart';
import 'rfq_screen.dart';
import 'utils/procurement_links.dart';
import 'utils/purchase_order_form_widgets.dart';
import 'utils/purchase_order_panels.dart';
import 'utils/purchase_order_widgets.dart';
import 'vendor_bill_screen.dart';

/// One purchase order: its overview and money, and the items ordered.
class PurchaseOrderDetailsScreen extends StatelessWidget {
  final String id;

  /// Whose order it is; null for the user's own company.
  final String? companyId;

  const PurchaseOrderDetailsScreen({
    super.key,
    required this.id,
    this.companyId,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => PurchaseOrderDetailsProvider(
      repository: context.read<PurchaseOrderRepository>(),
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
  late final PurchaseOrderDetailsProvider _provider = context
      .read<PurchaseOrderDetailsProvider>();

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

  /// The company the pickers of a form belong to; says so when it is unknown.
  Future<String?> _company() async {
    final company = await _provider.resolveCompany();
    if (company == null && mounted) {
      CustomToast.showToast(
        'Could not load your company. Please try again.',
        type: ToastType.error,
      );
    }
    return company;
  }

  void _openSignatories(PurchaseOrderRecord record) => showSignatoryModal(
    context,
    SignatoryDetailsSection.erp(
      taskType: SignatoryTaskType.purchaseorder,
      taskObjectId: record.id,
      title: 'Purchase Order Signatories',
      signatories: record.signatoryDetails,
      history: record.signatoryHistory,
      refreshData: _provider.refreshAfterDecision,
    ),
  );

  Future<void> _submit(
    PurchaseOrderRecord record, {
    required bool again,
  }) async {
    final confirmed = await confirmErpAction(
      context,
      title: again ? 'Resubmit Purchase Order' : 'Submit Purchase Order',
      subtitle: again
          ? 'Resubmit ${record.poNo} for approval?'
          : 'Submit ${record.poNo} for approval?',
      confirmLabel: again ? 'Resubmit' : 'Submit',
      icon: Icons.send_rounded,
      color: AppTheme.primaryColor,
    );
    if (confirmed && mounted) await _provider.submit();
  }

  Future<void> _cancel(PurchaseOrderRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Cancel Purchase Order',
      subtitle: 'Cancel ${record.poNo}?',
      confirmLabel: 'Cancel Order',
      icon: Icons.cancel_outlined,
      color: AppTheme.dangerColor,
      irreversible: true,
    );
    if (confirmed && mounted) await _provider.cancel();
  }

  Future<void> _edit(PurchaseOrderRecord record) async {
    final company = await _company();
    if (company == null || !mounted) return;
    await showErpSheet<void>(
      context,
      EditPurchaseOrderModal(
        repository: _provider.repository,
        companyId: company,
        record: record,
        onSave: (input, {required applyVat, required applyAit}) =>
            _provider.saveHeader(input, applyVat: applyVat, applyAit: applyAit),
      ),
    );
  }

  Future<void> _assignSupplier() async {
    final company = await _company();
    if (company == null || !mounted) return;
    await showErpSheet<void>(
      context,
      AssignSupplierModal(
        repository: _provider.repository,
        companyId: company,
        onSave: _provider.assignSupplier,
      ),
    );
  }

  Future<void> _addLine(PurchaseOrderRecord record) async {
    final company = await _company();
    if (company == null || !mounted) return;
    await showErpSheet<void>(
      context,
      PurchaseOrderLineModal(
        repository: _provider.repository,
        companyId: company,
        record: record,
        onSave: _provider.addLine,
      ),
    );
  }

  Future<void> _editLine(PurchaseOrderRecord record, PoLine line) async {
    final company = await _company();
    if (company == null || !mounted) return;
    await showErpSheet<void>(
      context,
      PurchaseOrderLineModal(
        repository: _provider.repository,
        companyId: company,
        record: record,
        line: line,
        onSave: (input) => _provider.updateLine(line.id, input),
      ),
    );
  }

  Future<void> _deleteLine(PoLine line) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Delete Line Item',
      subtitle: 'Delete ${line.itemName} from this purchase order?',
      confirmLabel: 'Delete',
      icon: Icons.delete_outline_rounded,
      color: AppTheme.dangerColor,
      irreversible: true,
    );
    if (confirmed && mounted) await _provider.deleteLine(line.id);
  }

  Future<void> _includeLines(PurchaseOrderRecord record) => showErpSheet<void>(
    context,
    IncludePurchaseOrderLinesModal(
      record: record,
      onSave: _provider.includeLines,
    ),
  );

  Future<void> _raiseRfq(PurchaseOrderRecord record) async {
    final company = await _company();
    if (company == null || !mounted) return;
    final raised = await showRaiseRfq(
      context,
      companyId: company,
      purchaseOrderId: record.id,
      purchaseOrderNo: record.poNo,
    );
    if (raised == null || !mounted) return;
    if (raised.id.isNotEmpty) await openRfq(raised.id, companyId: company);
    if (mounted) await _provider.load();
  }

  Future<void> _statusLog(PurchaseOrderRecord record) =>
      showPurchaseOrderStatusLog(
        context,
        load: _provider.loadStatusLog,
        poNo: record.poNo,
      );

  void _history(PurchaseOrderRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.purchaseOrderHistoryById(record.id),
    title: 'Purchase Order History',
    name: record.poNo,
  );

  void _lineHistory(PoLine line) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.purchaseOrderLineHistoryById(line.id),
    title: 'Line Item History',
    name: line.itemName,
  );

  void _openRfq(PurchaseOrderRecord record) =>
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.rfqDetails,
        arguments: (id: record.rfqId, companyId: _provider.companyId),
      );

  void _openRequisition(PurchaseOrderRecord record) =>
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.requisitionDetails,
        arguments: record.requisition!.requisitionId,
      );

  // ── Build ─────────────────────────────────────────────────────────────────

  List<Widget> _appBarActions(
    PurchaseOrderDetailsProvider provider,
    PurchaseOrderRecord record,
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
      if (provider.hasExcelPermission)
        DetailsBarAction(
          label: 'Export Excel',
          icon: Icons.table_chart_outlined,
          loading: provider.isExporting,
          onPressed: provider.exportExcel,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PurchaseOrderDetailsProvider>();
    final record = provider.record;

    return ErpTabbedRecordPage(
      fallbackTitle: 'Purchase Order',
      title: record?.poNo,
      subtitle: record == null
          ? null
          : record.isEmployeeSettled
          ? 'Purchased by: ${erpOrDash(record.settlementEmployeeName)} · '
                '${record.shopBillCount} shop bill'
                '${record.shopBillCount == 1 ? '' : 's'}'
          : record.supplierName,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.purchaseOrder,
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
      tabCount: 4,
      tabs: () => [
        ErpRecordTab(
          key: 'overview',
          title: 'Overview',
          icon: Icons.dashboard_outlined,
          sliver: erpCardsSliver(_overview(provider, record!)),
          fab: _overviewFab(provider, record),
        ),
        ErpRecordTab(
          key: 'lines',
          title: 'Line Items',
          icon: Icons.checklist_rounded,
          sliver: _lines(provider, record),
          fab: erpFab([
            ActionButton(
              icon: Icons.help_outline_rounded,
              color: Colors.blueGrey,
              tooltip: 'How Totals Work',
              onPressed: () => showPoTotalExplanation(context),
            ),
            if (provider.canIncludeLines)
              ActionButton(
                icon: Icons.playlist_add_rounded,
                color: Colors.teal,
                tooltip: 'Include Requisition Lines',
                onPressed: () => _includeLines(record),
              ),
            if (provider.canAddLine)
              ActionButton(
                icon: Icons.add_rounded,
                color: AppTheme.primaryColor,
                tooltip: 'Add Line Item',
                onPressed: () => _addLine(record),
              ),
          ]),
        ),
        ErpRecordTab(
          key: 'financial',
          title: 'Financial Summary',
          icon: Icons.account_balance_wallet_outlined,
          sliver: erpCardsSliver(poFinancialSummary(context, record)),
          fab: erpFab([
            ActionButton(
              icon: Icons.help_outline_rounded,
              color: Colors.blueGrey,
              tooltip: 'How Totals Work',
              onPressed: () => showPoTotalExplanation(context),
            ),
          ]),
        ),
        ErpRecordTab(
          key: 'analytics',
          title: 'Analytics',
          icon: Icons.insights_rounded,
          sliver: _AnalyticsTab(
            record: record,
            onCompare: (line) => _compare(record, line),
          ),
        ),
      ],
    );
  }

  /// What the item cost on earlier purchases.
  void _compare(PurchaseOrderRecord record, PoLine line) => showPoPriceHistory(
    context,
    load: () => _provider.loadPriceHistory(line.itemId),
    itemName: line.itemName.isEmpty ? 'Item' : line.itemName,
    currentPrice: line.unitPrice,
  );

  Widget? _overviewFab(
    PurchaseOrderDetailsProvider provider,
    PurchaseOrderRecord record,
  ) => erpFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    ActionButton(
      icon: Icons.timeline_rounded,
      color: Colors.indigo,
      tooltip: 'Status History',
      onPressed: () => _statusLog(record),
    ),
    if (provider.canEdit)
      ActionButton(
        icon: Icons.edit_note_rounded,
        color: AppTheme.primaryColor,
        tooltip: 'Edit Purchase Order',
        onPressed: () => _edit(record),
      ),
    if (provider.canAssignSupplier)
      ActionButton(
        icon: Icons.storefront_outlined,
        color: Colors.orange,
        tooltip: 'Assign Supplier',
        onPressed: _assignSupplier,
      ),
    if (provider.canRaiseRfq)
      ActionButton(
        icon: Icons.request_quote_outlined,
        color: Colors.deepPurple,
        tooltip: 'Raise RFQ',
        onPressed: () => _raiseRfq(record),
      ),
    if (provider.canSubmit)
      ActionButton(
        icon: Icons.send_rounded,
        color: Colors.teal,
        tooltip: 'Submit Purchase Order',
        onPressed: () => _submit(record, again: false),
      ),
    if (provider.canResubmit)
      ActionButton(
        icon: Icons.send_rounded,
        color: Colors.teal,
        tooltip: 'Resubmit Purchase Order',
        onPressed: () => _submit(record, again: true),
      ),
    if (provider.canCancel)
      ActionButton(
        icon: Icons.cancel_outlined,
        color: AppTheme.dangerColor,
        tooltip: 'Cancel Purchase Order',
        onPressed: () => _cancel(record),
      ),
  ]);

  // ── Overview ──────────────────────────────────────────────────────────────

  static Widget _link(String label, VoidCallback onPressed) => Align(
    alignment: Alignment.centerRight,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.open_in_new_rounded, size: 16),
      label: Text(label),
    ),
  );

  /// The mirrored document in the sister company of an inter-company order.
  List<Widget> _intercompany(PoIntercompany link) => [
    InfoRow(
      icon: Icons.sync_alt_rounded,
      label: '${link.label} · ${link.company}',
      value: link.number.isEmpty
          ? (link.linkStatus == 'AWAITING_GRN'
                ? 'Waiting for the buyer receipt'
                : '—')
          : link.number,
    ),
    if (link.shownStatus.isNotEmpty)
      InfoRow(
        icon: Icons.flag_outlined,
        label: 'Other Side Status',
        valueWidget: erpChipValue(
          link.shownStatus
              .toLowerCase()
              .split('_')
              .map(
                (w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}',
              )
              .join(' '),
          switch (link.shownStatus) {
            'CANCELLED' || 'EXCEPTION' => AppTheme.dangerColor,
            'AWAITING_GRN' => Colors.orange,
            _ => AppTheme.primaryColor,
          },
        ),
      ),
    if (link.message.isNotEmpty)
      Text(
        link.message,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: AppTheme.dangerColor),
      ),
  ];

  List<Widget> _overview(
    PurchaseOrderDetailsProvider provider,
    PurchaseOrderRecord record,
  ) {
    return [
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.receipt_long_outlined,
        color: AppTheme.secondaryColor,
        title: 'Overview',
        rows: [
          InfoRow(
            icon: Icons.flag_outlined,
            label: 'Status',
            valueWidget: erpChipValue(
              record.statusLabel.isEmpty ? record.status : record.statusLabel,
              purchaseOrderStatusColor(record.status),
            ),
          ),
          InfoRow(
            icon: Icons.tag_rounded,
            label: 'PO No',
            value: erpOrDash(record.poNo),
          ),
          InfoRow(
            icon: Icons.alt_route_rounded,
            label: 'Creation Mode',
            value:
                PurchaseOrderMode.labels[record.mode] ?? erpOrDash(record.mode),
          ),
          if (record.isEmployeeSettled)
            InfoRow(
              icon: Icons.person_outline_rounded,
              label: 'Paid By',
              value: erpOrDash(record.settlementEmployeeName),
            )
          else
            InfoRow(
              icon: Icons.storefront_outlined,
              label: 'Supplier',
              value: record.supplierName.isEmpty
                  ? 'Not assigned yet'
                  : record.supplierCode.isEmpty
                  ? record.supplierName
                  : '${record.supplierName} (${record.supplierCode})',
            ),
          if (record.requisitionNo.isNotEmpty)
            InfoRow(
              icon: Icons.assignment_outlined,
              label: 'Requisition No',
              value: record.requisitionNo,
            ),
          if (provider.canOpenRequisition)
            _link('Open Requisition', () => _openRequisition(record)),
          if (record.rfqNo.isNotEmpty)
            InfoRow(
              icon: Icons.request_quote_outlined,
              label: 'RFQ No',
              value: record.rfqNo,
            ),
          if (provider.canOpenRfq) _link('Open RFQ', () => _openRfq(record)),
          if (record.purchaserName.isNotEmpty)
            InfoRow(
              icon: Icons.badge_outlined,
              label: 'Purchaser',
              value: record.purchaserName,
            ),
          InfoRow(
            icon: Icons.payments_outlined,
            label: 'Currency',
            value:
                '${erpOrDash(record.purchaseCurrencyCode)} → '
                '${erpOrDash(record.exchangeCurrencyCode)} '
                '@ ${erpAmount(record.exchangeRate)}',
          ),
          if (record.intercompany != null)
            ..._intercompany(record.intercompany!),
        ],
      ),
      if (record.isEmployeeSettled) PoShopBillsCard(record: record),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.local_shipping_outlined,
        color: Colors.blueGrey,
        title: 'Delivery',
        rows: [
          InfoRow(
            icon: Icons.event_outlined,
            label: 'Expected Delivery',
            value: erpDate(record.expectedDeliveryDate),
          ),
          InfoRow(
            icon: Icons.location_on_outlined,
            label: 'Address',
            value: erpOrDash(record.deliveryAddress),
          ),
          InfoRow(
            icon: Icons.person_outline_rounded,
            label: 'Contact Person',
            value: erpOrDash(record.deliveryContactPersonName),
          ),
          InfoRow(
            icon: Icons.phone_outlined,
            label: 'Contact No',
            value: erpOrDash(record.deliveryContactNo),
          ),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.percent_rounded,
        color: Colors.deepPurple,
        title: 'Rates',
        rows: [
          InfoRow(
            icon: Icons.percent_rounded,
            label: 'Default VAT',
            value: '${erpAmount(record.defaultVatPercentage)}%',
          ),
          InfoRow(
            icon: Icons.percent_rounded,
            label: 'Default AIT',
            value: '${erpAmount(record.defaultAitPercentage)}%',
          ),
          InfoRow(
            icon: Icons.savings_outlined,
            label: 'Advance Recovery',
            value: record.advanceRecoveryPercent == null
                ? 'As much as available'
                : '${erpAmount(record.advanceRecoveryPercent!)}%',
          ),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.gavel_rounded,
        color: Colors.brown,
        title: 'Terms & Conditions',
        rows: [
          InfoRow(
            icon: Icons.description_outlined,
            label: 'Template',
            value: erpOrDash(record.termsTitle),
          ),
          if (record.termsModified)
            const InfoRow(
              icon: Icons.edit_note_rounded,
              label: 'Changes',
              value: 'Modified from template',
            ),
          if (record.termsText.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showPurchaseOrderTerms(context, record),
                icon: const Icon(Icons.article_outlined, size: 16),
                label: const Text('View Terms & Conditions'),
              ),
            ),
        ],
      ),
      ErpTextCard(
        title: 'Remarks',
        icon: Icons.notes_rounded,
        text: record.remarks,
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
    ];
  }

  // ── Line items ────────────────────────────────────────────────────────────

  Widget _lines(
    PurchaseOrderDetailsProvider provider,
    PurchaseOrderRecord record,
  ) {
    if (record.lines.isEmpty && record.excludedLines.isEmpty) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.checklist_rounded,
          text: 'No items have been added yet.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          for (final line in record.lines) _lineCard(provider, record, line),
          if (record.lines.isNotEmpty) _lineTotals(record),
          if (record.excludedLines.isNotEmpty) _excluded(record),
        ],
      ),
    );
  }

  static String _taxed(double amount, double percentage) =>
      '${erpMoney(amount)} (${erpAmount(percentage)}%)';

  Widget _lineCard(
    PurchaseOrderDetailsProvider provider,
    PurchaseOrderRecord record,
    PoLine line,
  ) {
    final unit = line.unit.isEmpty ? '' : ' ${line.unit}';
    final allocation = record.costAllocation[line.id];
    final stockCost = allocation?.itemCost;
    return ErpCard(
      tag: '#${line.lineNo}',
      tagColor: Colors.teal,
      title: line.itemName,
      subtitle: line.itemSku,
      // The breakdown of the line's total, and of its cost in stock.
      onTap: () => showPoLineReceipt(
        context,
        line: line,
        currency: record.purchaseCurrencyCode,
        allocation: allocation,
      ),
      details: [
        CardDetail('Quantity', '${erpAmount(line.quantity)}$unit'),
        CardDetail('Unit Price', erpMoney(line.unitPrice)),
        CardDetail('Subtotal', erpMoney(line.figures.gross)),
        CardDetail(
          'VAT${line.vatCode.isEmpty ? '' : ' (${line.vatCode})'}',
          _taxed(line.vatAmount, line.vatPercentage),
          valueColor: _differs(line.vatPercentage, record.defaultVatPercentage),
        ),
        CardDetail(
          'AIT${line.aitCode.isEmpty ? '' : ' (${line.aitCode})'}',
          _taxed(line.aitAmount, line.aitPercentage),
          valueColor: _differs(line.aitPercentage, record.defaultAitPercentage),
        ),
        CardDetail('Discount', erpMoney(line.discount)),
        CardDetail('Total', erpMoney(line.total)),
        if (stockCost != null) ...[
          CardDetail('Stock Cost', erpMoney(stockCost)),
          CardDetail(
            'Stock Unit Cost',
            erpMoney(allocation!.unitItemCost),
            valueColor: allocation.differs ? null : Colors.blueGrey,
          ),
        ],
        if (record.hasFulfilment) ...[
          CardDetail('Received', '${erpAmount(line.receivedQuantity)}$unit'),
          CardDetail('Billed', '${erpAmount(line.billedQuantity)}$unit'),
        ],
        if (line.shopName.isNotEmpty)
          CardDetail(
            'Shop Bill',
            line.challanDocumentNo.isEmpty
                ? line.shopName
                : '${line.shopName} — ${line.challanDocumentNo}',
            maxLines: 2,
          ),
        if (line.description.isNotEmpty)
          CardDetail('Description', line.description, maxLines: 4),
      ],
      actions: [
        if (provider.canEditLines) ...[
          (
            icon: Icons.edit_rounded,
            label: 'Edit',
            onTap: () => _editLine(record, line),
          ),
          (
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            onTap: () => _deleteLine(line),
          ),
        ],
        if (line.itemId.isNotEmpty)
          (
            icon: Icons.insights_rounded,
            label: 'Price History',
            onTap: () => _compare(record, line),
          ),
        if (provider.canViewHistory)
          (
            icon: Icons.history_rounded,
            label: 'View History',
            onTap: () => _lineHistory(line),
          ),
      ],
    );
  }

  /// A line whose rate is not the order's default stands out.
  static Color? _differs(double own, double standard) =>
      poRound(own) == poRound(standard) ? null : Colors.orange.shade800;

  /// The columns of the line items added up.
  Widget _lineTotals(PurchaseOrderRecord record) {
    final currency = record.purchaseCurrencyCode.isEmpty
        ? ''
        : '${record.purchaseCurrencyCode} ';
    String money(double value) => '$currency${erpMoney(value)}';
    return InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.functions_rounded,
      color: AppTheme.primaryColor,
      title: 'Totals',
      rows: [
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Subtotal',
          value: money(record.subtotal),
        ),
        InfoRow(
          icon: Icons.sell_outlined,
          label: 'Discount',
          value: money(record.discountAmount),
        ),
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'VAT',
          value: money(record.vatAmount),
        ),
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'AIT Withheld',
          value: money(record.aitAmount),
        ),
        InfoRow(
          icon: Icons.functions_rounded,
          label: 'Lines Total',
          value: money(record.linesTotal),
        ),
        if (record.stockCostTotal != null)
          InfoRow(
            icon: Icons.inventory_2_outlined,
            label: 'Stock Cost',
            value: money(record.stockCostTotal!),
          ),
      ],
    );
  }

  /// The source requisition's items this order does not (fully) take.
  Widget _excluded(PurchaseOrderRecord record) => InfoCardDetailed(
    margin: erpCardMargin,
    icon: Icons.playlist_remove_rounded,
    color: Colors.orange,
    title: 'Not On This Order (${record.excludedLines.length})',
    rows: [
      for (final line in record.excludedLines)
        InfoRow(
          icon: Icons.inventory_2_outlined,
          label: line.itemSku.isEmpty
              ? line.itemName
              : '${line.itemName} (${line.itemSku})',
          value:
              'Requested ${erpAmount(line.requisitionQuantity)}'
              '${line.unit.isEmpty ? '' : ' ${line.unit}'} · '
              'ordered ${erpAmount(line.orderedQuantity)}',
        ),
    ],
  );
}

// ── Analytics ───────────────────────────────────────────────────────────────

/// The tab of panels about the order: how it was fulfilled, what it compares
/// to, how it stands in the books and what became of the stock. Loaded when the
/// tab is first shown.
class _AnalyticsTab extends StatefulWidget {
  final PurchaseOrderRecord record;
  final void Function(PoLine line) onCompare;

  const _AnalyticsTab({required this.record, required this.onCompare});

  @override
  State<_AnalyticsTab> createState() => _AnalyticsTabState();
}

class _AnalyticsTabState extends State<_AnalyticsTab> {
  @override
  void initState() {
    super.initState();
    final provider = context.read<PurchaseOrderDetailsProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(provider.openAnalytics());
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PurchaseOrderDetailsProvider>();
    final record = widget.record;
    final retry = provider.loadAnalytics;
    return SliverPadding(
      padding: const EdgeInsets.only(top: 12, bottom: 88),
      sliver: SliverList.list(
        children: [
          if (!record.isEditable) ...[
            const PoHeading('Fulfilment'),
            PoFulfilmentCard(record: record),
          ],
          const PoHeading('Insights'),
          PoBudgetPanel(panel: provider.budget, onRetry: retry),
          PoPriceIntelligencePanel(record: record, onCompare: widget.onCompare),
          const PoHeading('Accounting'),
          PoAccountingPanel(
            panel: provider.accounting,
            currency: record.purchaseCurrencyCode,
            onRetry: retry,
            onOpenBill: provider.canOpenVendorBill
                ? (id) => openVendorBill(id, companyId: provider.companyId)
                : null,
            onOpenVoucher: provider.canOpenVoucher ? openVoucher : null,
          ),
          if (record.isEmployeeSettled)
            PoSettlementPanel(
              panel: provider.settlement,
              currency: record.purchaseCurrencyCode,
              onRetry: retry,
            ),
          const PoHeading('Stock'),
          PoConsumptionPanel(panel: provider.consumption, onRetry: retry),
          PoMovementPanel(panel: provider.movement, onRetry: retry),
        ],
      ),
    );
  }
}
