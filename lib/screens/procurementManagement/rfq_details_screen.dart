import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/rfq_models.dart';
import '../../providers/procurementManagementProviders/rfq_details_provider.dart';
import '../../repositories/procurementManagementRepositories/rfq_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_tabbed_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/show_toast_message.dart';
import 'modals/rfq_modals.dart';
import 'supplier_quotation_screen.dart';
import 'utils/rfq_widgets.dart';

/// One request for quotation: what was asked, of whom, and the items.
class RfqDetailsScreen extends StatelessWidget {
  final String id;

  /// Whose suppliers it can be edited with; null for the user's own company.
  final String? companyId;

  const RfqDetailsScreen({super.key, required this.id, this.companyId});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => RfqDetailsProvider(
      repository: context.read<RfqRepository>(),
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
  late final RfqDetailsProvider _provider = context.read<RfqDetailsProvider>();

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

  Future<void> _publish(RfqRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Publish RFQ',
      subtitle:
          'Publish ${record.rfqNo}? Its items and suppliers can no longer be '
          'changed.',
      confirmLabel: 'Publish',
      icon: Icons.publish_rounded,
      color: AppTheme.primaryColor,
    );
    if (confirmed && mounted) await _provider.publish();
  }

  Future<void> _cancel(RfqRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Cancel RFQ',
      subtitle:
          'Cancel ${record.rfqNo}? Quotations not yet submitted are cancelled '
          'with it.',
      confirmLabel: 'Cancel RFQ',
      icon: Icons.cancel_outlined,
      color: AppTheme.dangerColor,
      irreversible: true,
    );
    if (confirmed && mounted) await _provider.cancel();
  }

  Future<void> _edit(RfqRecord record) async {
    final company = await _provider.resolveCompany();
    if (!mounted) return;
    if (company == null) {
      CustomToast.showToast(
        'Could not load your company. Please try again.',
        type: ToastType.error,
      );
      return;
    }
    await showErpSheet<void>(
      context,
      EditRfqModal(
        repository: _provider.repository,
        companyId: company,
        record: record,
        onSave: _provider.update,
      ),
    );
  }

  Future<void> _editLine(RfqLine line) => showErpSheet<void>(
    context,
    RfqLineModal(
      line: line,
      onSave: ({required quantity, required description}) => _provider
          .updateLine(line.id, quantity: quantity, description: description),
    ),
  );

  void _history(RfqRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.rfqHistoryById(record.id),
    title: 'RFQ History',
    name: record.rfqNo,
  );

  void _lineHistory(RfqLine line) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.rfqLineHistoryById(line.id),
    title: 'Line Item History',
    name: line.itemName,
  );

  Future<void> _openQuotation(String id) async {
    await openSupplierQuotation(id, companyId: _provider.companyId);
    // It may have been submitted or cancelled there.
    if (mounted) await _provider.load();
  }

  void _openRaised(RfqRecord record) =>
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.raisedRequisitionDetails,
        arguments: (id: record.raisedId, companyId: _provider.companyId),
      );

  void _openRequisition(RfqRecord record) =>
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.requisitionDetails,
        arguments: record.requisitionId,
      );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RfqDetailsProvider>();
    final record = provider.record;

    return ErpTabbedRecordPage(
      fallbackTitle: 'Request For Quotation',
      title: record?.rfqNo,
      subtitle: record == null
          ? null
          : (record.isFromOrder ? record.purchaseOrderNo : record.raiseNo),
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.requestForQuotation,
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
                  endpoint: ApiEndpoints.rfqLineHistory,
                  model: 'RFQLineItem',
                ),
              ),
          ]),
        ),
      ],
    );
  }

  Widget? _fab(RfqDetailsProvider provider, RfqRecord record) => erpFab([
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
        tooltip: 'Edit RFQ',
        onPressed: () => _edit(record),
      ),
    if (provider.canPublish)
      ActionButton(
        icon: Icons.publish_rounded,
        color: Colors.teal,
        tooltip: 'Publish RFQ',
        onPressed: () => _publish(record),
      ),
    if (provider.canCancel)
      ActionButton(
        icon: Icons.cancel_outlined,
        color: AppTheme.dangerColor,
        tooltip: 'Cancel RFQ',
        onPressed: () => _cancel(record),
      ),
  ]);

  List<Widget> _overview(RfqDetailsProvider provider, RfqRecord record) => [
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.request_quote_outlined,
      color: AppTheme.secondaryColor,
      title: 'Overview',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: erpChipValue(
            record.statusLabel.isEmpty ? record.status : record.statusLabel,
            rfqStatusColor(record.status),
          ),
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'RFQ No',
          value: erpOrDash(record.rfqNo),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Deadline',
          value: erpDate(record.deadline),
        ),
        InfoRow(
          icon: Icons.place_outlined,
          label: 'Delivery Location',
          value: erpOrDash(record.deliveryLocation),
        ),
        if (record.isFromOrder) ...[
          InfoRow(
            icon: Icons.local_shipping_outlined,
            label: 'Item Required Delivery Date',
            value: erpDate(record.itemRequiredBy),
          ),
          InfoRow(
            icon: Icons.gavel_rounded,
            label: 'Terms & Conditions ID',
            value: erpOrDash(record.termsId),
          ),
        ],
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
        if (record.updatedByName != null)
          InfoRow(
            icon: Icons.update_rounded,
            label: 'Last Updated',
            value:
                '${erpDateTime(record.updatedAt)} by ${record.updatedByName}',
          ),
      ],
    ),
    _source(provider, record),
    _suppliers(provider, record),
    ErpTextCard(title: 'Notes', icon: Icons.notes_rounded, text: record.notes),
  ];

  Widget _source(RfqDetailsProvider provider, RfqRecord record) {
    final fromOrder = record.isFromOrder;
    return InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.account_tree_outlined,
      color: Colors.indigo,
      title: 'Source',
      rows: [
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Raised From',
          value: fromOrder ? 'Purchase Order' : 'Requisition',
        ),
        if (fromOrder)
          InfoRow(
            icon: Icons.receipt_long_outlined,
            label: 'Purchase Order',
            value: erpOrDash(record.purchaseOrderNo),
          )
        else ...[
          InfoRow(
            icon: Icons.shopping_cart_checkout_rounded,
            label: 'Raise No',
            value: erpOrDash(record.raiseNo),
          ),
          InfoRow(
            icon: Icons.request_page_outlined,
            label: 'Requisition No',
            value: erpOrDash(record.requisitionNo),
          ),
        ],
        if (provider.canOpenRaised || provider.canOpenRequisition)
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              if (provider.canOpenRaised)
                TextButton.icon(
                  onPressed: () => _openRaised(record),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Open Raise'),
                ),
              if (provider.canOpenRequisition)
                TextButton.icon(
                  onPressed: () => _openRequisition(record),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Open Requisition'),
                ),
            ],
          ),
      ],
    );
  }

  /// A supplier with a quotation leads to it.
  Widget _supplier(RfqDetailsProvider provider, RfqSupplier supplier) {
    if (supplier.quotationId.isEmpty || !provider.canOpenQuotations) {
      return GenericChip(label: supplier.name, color: Colors.teal);
    }
    void open() => _openQuotation(supplier.quotationId);
    return InkWell(
      onTap: open,
      borderRadius: BorderRadius.circular(12),
      child: GenericChipWithAction(
        label: supplier.name,
        color: Colors.teal,
        actionIcon: Icons.open_in_new_rounded,
        action: open,
      ),
    );
  }

  Widget _suppliers(
    RfqDetailsProvider provider,
    RfqRecord record,
  ) => InfoCardDetailed(
    margin: erpCardMargin,
    icon: Icons.storefront_outlined,
    color: Colors.teal,
    title: 'Suppliers',
    rows: [
      if (record.suppliers.isEmpty)
        const InfoRow(
          icon: Icons.storefront_outlined,
          label: 'Suppliers',
          value: 'None selected',
        )
      else ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final supplier in record.suppliers)
                  _supplier(provider, supplier),
              ],
            ),
          ),
        ),
        InfoRow(
          icon: Icons.task_alt_rounded,
          label: 'Quotations Submitted',
          value:
              '${record.submittedQuotationCount} of ${record.suppliers.length}',
        ),
      ],
    ],
  );

  static String _sourceType(String type) => switch (type) {
    'REQUISITION' => 'Requisition',
    'PO' => 'Purchase Order',
    _ => '—',
  };

  Widget _lines(RfqDetailsProvider provider, RfqRecord record) {
    if (record.lines.isEmpty) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.checklist_rounded,
          text: 'This RFQ has no items.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          for (final line in record.lines)
            ErpCard(
              tag: '#${line.lineNo}',
              tagColor: Colors.teal,
              title: line.itemName,
              subtitle: line.itemSku,
              details: [
                CardDetail('Quantity', erpAmount(line.quantity)),
                CardDetail('Source Quantity', erpAmount(line.sourceQuantity)),
                CardDetail('Source Type', _sourceType(line.sourceType)),
                if (line.description.isNotEmpty)
                  CardDetail('Description', line.description, maxLines: 4),
              ],
              actions: [
                if (provider.canEdit)
                  (
                    icon: Icons.edit_rounded,
                    label: 'Edit',
                    onTap: () => _editLine(line),
                  ),
                if (provider.canViewHistory)
                  (
                    icon: Icons.history_rounded,
                    label: 'View History',
                    onTap: () => _lineHistory(line),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
