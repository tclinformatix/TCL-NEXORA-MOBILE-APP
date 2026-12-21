import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/supplier_quotation_models.dart';
import '../../providers/procurementManagementProviders/supplier_quotation_details_provider.dart';
import '../../repositories/procurementManagementRepositories/supplier_quotation_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_tabbed_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/supplier_quotation_modals.dart';
import 'utils/supplier_quotation_widgets.dart';

/// One supplier's quotation: its terms and figures, and each priced item.
class SupplierQuotationDetailsScreen extends StatelessWidget {
  final String id;

  /// Whose items it can price; null for the user's own company.
  final String? companyId;

  const SupplierQuotationDetailsScreen({
    super.key,
    required this.id,
    this.companyId,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => SupplierQuotationDetailsProvider(
      repository: context.read<SupplierQuotationRepository>(),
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
  late final SupplierQuotationDetailsProvider _provider = context
      .read<SupplierQuotationDetailsProvider>();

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

  Future<void> _submit(SupplierQuotationRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Submit Quotation',
      subtitle: 'Submit ${record.quotationNo} for approval?',
      confirmLabel: 'Submit',
      icon: Icons.send_rounded,
      color: AppTheme.primaryColor,
    );
    if (confirmed && mounted) await _provider.submit();
  }

  Future<void> _cancel(SupplierQuotationRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Cancel Quotation',
      subtitle: 'Cancel ${record.quotationNo}?',
      confirmLabel: 'Cancel Quotation',
      icon: Icons.cancel_outlined,
      color: AppTheme.dangerColor,
      irreversible: true,
    );
    if (confirmed && mounted) await _provider.cancel();
  }

  Future<void> _edit(SupplierQuotationRecord record) => showErpSheet<void>(
    context,
    QuotationTaxesModal(record: record, onSave: _provider.updateTaxes),
  );

  Future<void> _addLine() async {
    final lines = await _provider.unquotedLines();
    if (!mounted) return;
    await showErpSheet<void>(
      context,
      QuotationLineModal(rfqLines: lines, onSave: _provider.addLine),
    );
  }

  Future<void> _editLine(SupplierQuotationLine line) => showErpSheet<void>(
    context,
    QuotationLineModal(
      line: line,
      onSave: (_, prices) => _provider.updateLine(line.id, prices),
    ),
  );

  Future<void> _deleteLine(SupplierQuotationLine line) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Delete Line Item',
      subtitle: 'Delete ${line.itemName} from this quotation?',
      confirmLabel: 'Delete',
      icon: Icons.delete_outline_rounded,
      color: AppTheme.dangerColor,
      irreversible: true,
    );
    if (confirmed && mounted) await _provider.deleteLine(line.id);
  }

  void _history(SupplierQuotationRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.supplierQuotationHistoryById(record.id),
    title: 'Quotation History',
    name: record.quotationNo,
  );

  void _lineHistory(SupplierQuotationLine line) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.supplierQuotationLineHistoryById(line.id),
    title: 'Line Item History',
    name: line.itemName,
  );

  void _openRfq(SupplierQuotationRecord record) =>
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.rfqDetails,
        arguments: (id: record.rfqId, companyId: _provider.companyId),
      );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SupplierQuotationDetailsProvider>();
    final record = provider.record;

    return ErpTabbedRecordPage(
      fallbackTitle: 'Supplier Quotation',
      title: record?.quotationNo,
      subtitle: record?.supplierName,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.supplierQuotation,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      tabCount: 2,
      tabs: () => [
        ErpRecordTab(
          key: 'overview',
          title: 'Overview',
          icon: Icons.dashboard_outlined,
          sliver: erpCardsSliver(_overview(provider, record!)),
          fab: _fab(provider, record),
        ),
        ErpRecordTab(
          key: 'lines',
          title: 'Line Items',
          icon: Icons.checklist_rounded,
          sliver: _lines(provider, record),
          fab: erpFab([
            if (provider.canViewAllLineHistory)
              ActionButton(
                icon: Icons.history_rounded,
                color: AppTheme.secondaryColor,
                tooltip: 'View All Line History',
                onPressed: () => showAllErpHistory(
                  context,
                  endpoint: ApiEndpoints.supplierQuotationLineHistory,
                  model: 'SupplierQuotationLineItems',
                ),
              ),
            if (provider.canEdit)
              ActionButton(
                icon: Icons.add_rounded,
                color: AppTheme.primaryColor,
                tooltip: 'Add Line Item',
                onPressed: _addLine,
              ),
          ]),
        ),
      ],
    );
  }

  Widget? _fab(
    SupplierQuotationDetailsProvider provider,
    SupplierQuotationRecord record,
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
        icon: Icons.edit_note_rounded,
        color: AppTheme.primaryColor,
        tooltip: 'Edit Quotation',
        onPressed: () => _edit(record),
      ),
    if (provider.canSubmit)
      ActionButton(
        icon: Icons.send_rounded,
        color: Colors.teal,
        tooltip: 'Submit Quotation',
        onPressed: () => _submit(record),
      ),
    if (provider.canCancel)
      ActionButton(
        icon: Icons.cancel_outlined,
        color: AppTheme.dangerColor,
        tooltip: 'Cancel Quotation',
        onPressed: () => _cancel(record),
      ),
  ]);

  List<Widget> _overview(
    SupplierQuotationDetailsProvider provider,
    SupplierQuotationRecord record,
  ) => [
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.price_change_outlined,
      color: AppTheme.secondaryColor,
      title: 'Overview',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: erpChipValue(
            record.statusLabel.isEmpty ? record.status : record.statusLabel,
            quotationStatusColor(record.status),
          ),
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Quotation No',
          value: erpOrDash(record.quotationNo),
        ),
        InfoRow(
          icon: Icons.request_quote_outlined,
          label: 'RFQ No',
          value: erpOrDash(record.rfqNo),
        ),
        InfoRow(
          icon: Icons.storefront_outlined,
          label: 'Supplier',
          value: erpOrDash(
            record.supplierCode.isEmpty
                ? record.supplierName
                : '${record.supplierName} (${record.supplierCode})',
          ),
        ),
        if (record.currencyCode.isNotEmpty)
          InfoRow(
            icon: Icons.currency_exchange_rounded,
            label: 'Currency',
            value: record.exchangeRate.isEmpty
                ? record.currencyCode
                : '${record.currencyCode} (rate ${record.exchangeRate})',
          ),
        if (record.quotationDate != null)
          InfoRow(
            icon: Icons.event_outlined,
            label: 'Quotation Date',
            value: erpDate(record.quotationDate),
          ),
        if (record.validityDate != null)
          InfoRow(
            icon: Icons.event_available_outlined,
            label: 'Valid Until',
            value: erpDate(record.validityDate),
          ),
        if (record.proposedDeliveryDate != null)
          InfoRow(
            icon: Icons.local_shipping_outlined,
            label: 'Proposed Delivery',
            value: erpDate(record.proposedDeliveryDate),
          ),
        if (record.deliveryTerms.isNotEmpty)
          InfoRow(
            icon: Icons.inventory_outlined,
            label: 'Delivery Terms',
            value: record.deliveryTerms,
          ),
        if (record.paymentTerms.isNotEmpty)
          InfoRow(
            icon: Icons.payments_outlined,
            label: 'Payment Terms',
            value: record.paymentTerms,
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
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.calculate_outlined,
      color: Colors.teal,
      title: 'Taxes & Discount',
      rows: [
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'VAT %',
          value: erpAmount(record.vatPercentage),
        ),
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'AIT %',
          value: erpAmount(record.aitPercentage),
        ),
        InfoRow(
          icon: Icons.sell_outlined,
          label: 'Discount Amount',
          value: erpMoney(record.discount),
        ),
        InfoRow(
          icon: Icons.functions_rounded,
          label: 'Grand Total',
          value: erpMoney(record.grandTotal),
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
        if (record.submittedByName != null) ...[
          InfoRow(
            icon: Icons.how_to_reg_outlined,
            label: 'Submitted By',
            value: record.submittedByName!,
          ),
          InfoRow(
            icon: Icons.send_outlined,
            label: 'Submitted At',
            value: erpDateTime(record.submittedAt),
          ),
        ],
      ],
    ),
    ErpTextCard(title: 'Notes', icon: Icons.notes_rounded, text: record.notes),
  ];

  /// One card to a priced item, and the quotation's totals under them.
  Widget _lines(
    SupplierQuotationDetailsProvider provider,
    SupplierQuotationRecord record,
  ) {
    if (record.lines.isEmpty) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.checklist_rounded,
          text: 'No items have been priced yet.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          for (final line in record.lines) _lineCard(provider, line),
          _totals(record),
        ],
      ),
    );
  }

  static String _taxed(double amount, double percentage) =>
      '${erpMoney(amount)} (${erpAmount(percentage)}%)';

  Widget _lineCard(
    SupplierQuotationDetailsProvider provider,
    SupplierQuotationLine line,
  ) {
    final unit = line.unit.isEmpty ? '' : ' ${line.unit}';
    return ErpCard(
      tag: '#${line.lineNo}',
      tagColor: Colors.teal,
      title: line.itemName,
      subtitle: line.itemSku,
      details: [
        CardDetail('Quantity', '${erpAmount(line.quantity)}$unit'),
        CardDetail('Unit Price', erpMoney(line.prices.unitPrice)),
        CardDetail('Subtotal', erpMoney(line.subtotal)),
        CardDetail('VAT', _taxed(line.vatAmount, line.prices.vatPercentage)),
        CardDetail('AIT', _taxed(line.aitAmount, line.prices.aitPercentage)),
        CardDetail('Discount', erpMoney(line.prices.discount)),
        CardDetail('Total', erpMoney(line.total)),
        if (line.prices.notes.isNotEmpty)
          CardDetail('Notes', line.prices.notes, maxLines: 4),
      ],
      actions: [
        if (provider.canEdit) ...[
          (
            icon: Icons.edit_rounded,
            label: 'Edit',
            onTap: () => _editLine(line),
          ),
          (
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            onTap: () => _deleteLine(line),
          ),
        ],
        if (provider.canViewHistory)
          (
            icon: Icons.history_rounded,
            label: 'View History',
            onTap: () => _lineHistory(line),
          ),
      ],
    );
  }

  Widget _totals(SupplierQuotationRecord record) => InfoCardDetailed(
    margin: erpCardMargin,
    icon: Icons.functions_rounded,
    color: AppTheme.primaryColor,
    title: 'Totals',
    rows: [
      for (final (label, value) in [
        ('Subtotal', record.subtotal),
        ('VAT', record.vatAmount),
        ('AIT', record.aitAmount),
        ('Discount', record.discount),
        ('Grand Total', record.grandTotal),
      ])
        InfoRow(
          icon: Icons.payments_outlined,
          label: label,
          value: erpMoney(value),
        ),
    ],
  );
}
