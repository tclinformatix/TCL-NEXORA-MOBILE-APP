import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/raised_requisition_models.dart';
import '../../providers/procurementManagementProviders/raised_requisition_details_provider.dart';
import '../../repositories/procurementManagementRepositories/raised_requisition_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_tabbed_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/show_toast_message.dart';
import 'modals/raised_requisition_modals.dart';
import 'modals/rfq_modals.dart';
import 'rfq_screen.dart';
import 'utils/raised_requisition_widgets.dart';

/// One raised requisition: where it stands, the requisition it came from and
/// the items raised.
class RaisedRequisitionDetailsScreen extends StatelessWidget {
  final String id;

  /// Whose suppliers a new RFQ picks from; null for the user's own company.
  final String? companyId;

  const RaisedRequisitionDetailsScreen({
    super.key,
    required this.id,
    this.companyId,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => RaisedRequisitionDetailsProvider(
      repository: context.read<RaisedRequisitionRepository>(),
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
  late final RaisedRequisitionDetailsProvider _provider = context
      .read<RaisedRequisitionDetailsProvider>();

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

  Future<void> _editRemarks(RaisedRequisitionRecord record) =>
      showErpSheet<void>(
        context,
        RaisedRemarksModal(
          remarks: record.remarks,
          onSave: _provider.updateRemarks,
        ),
      );

  Future<void> _delete(RaisedRequisitionRecord record) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Raised Requisition',
      subtitle: 'Delete ${record.raiseNo}? Its items can then be raised again.',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete()) _back();
  }

  Future<void> _raiseRfq(RaisedRequisitionRecord record) async {
    final company = await _provider.resolveCompany();
    if (!mounted) return;
    if (company == null) {
      CustomToast.showToast(
        'Could not load your company. Please try again.',
        type: ToastType.error,
      );
      return;
    }
    final raised = await showRaiseRfq(
      context,
      companyId: company,
      raisedId: record.id,
      raiseNo: record.raiseNo,
    );
    if (raised == null || !mounted) return;
    if (raised.id.isNotEmpty) await openRfq(raised.id, companyId: company);
    // The raise is now on an RFQ.
    if (mounted) await _provider.load();
  }

  void _history(RaisedRequisitionRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.raisedForPoHistoryById(record.id),
    title: 'Raised Requisition History',
    name: record.raiseNo,
  );

  void _openRequisition(RaisedRequisitionRecord record) =>
      AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.requisitionDetails,
        arguments: record.requisitionId,
      );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RaisedRequisitionDetailsProvider>();
    final record = provider.record;

    return ErpTabbedRecordPage(
      fallbackTitle: 'Raised Requisition',
      title: record?.raiseNo,
      subtitle: record?.projectName,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.raisedRequisitionsForPurchase,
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
          title: 'Raised Line Items',
          icon: Icons.checklist_rounded,
          sliver: _lines(record),
          fab: _historyFab(provider, record),
        ),
      ],
    );
  }

  Widget? _historyFab(
    RaisedRequisitionDetailsProvider provider,
    RaisedRequisitionRecord record,
  ) => erpFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
  ]);

  Widget? _fab(
    RaisedRequisitionDetailsProvider provider,
    RaisedRequisitionRecord record,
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
        tooltip: 'Edit Remarks',
        onPressed: () => _editRemarks(record),
      ),
    if (provider.canRaiseRfq)
      ActionButton(
        icon: Icons.request_quote_outlined,
        color: Colors.teal,
        tooltip: 'Raise RFQ',
        onPressed: () => _raiseRfq(record),
      ),
    if (provider.canDelete)
      ActionButton(
        icon: Icons.delete_outline_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Delete Raised Requisition',
        onPressed: () => _delete(record),
      ),
  ]);

  List<Widget> _overview(
    RaisedRequisitionDetailsProvider provider,
    RaisedRequisitionRecord record,
  ) => [
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.shopping_cart_checkout_rounded,
      color: AppTheme.secondaryColor,
      title: 'Overview',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: erpChipValue(
            record.statusLabel.isEmpty ? record.status : record.statusLabel,
            raisedStatusColor(record.status),
          ),
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Raise No',
          value: erpOrDash(record.raiseNo),
        ),
        InfoRow(
          icon: Icons.person_outline_rounded,
          label: 'Created By',
          value: record.createdByName.isEmpty
              ? '—'
              : '${record.createdByName} (${erpOrDash(record.createdById)})',
        ),
        InfoRow(
          icon: Icons.schedule_rounded,
          label: 'Created At',
          value: erpDateTime(record.createdAt),
        ),
        if (record.updatedAt != null)
          InfoRow(
            icon: Icons.update_rounded,
            label: 'Last Updated',
            value:
                '${erpDateTime(record.updatedAt)}'
                '${record.updatedByName == null ? '' : ' by ${record.updatedByName}'}',
          ),
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.request_page_outlined,
      color: Colors.indigo,
      title: 'Requisition',
      rows: [
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Requisition No',
          value: erpOrDash(record.requisitionNo),
        ),
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Requisition Status',
          value: erpOrDash(record.requisitionStatus),
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Project',
          value: erpOrDash(record.projectName),
        ),
        InfoRow(
          icon: Icons.qr_code_rounded,
          label: 'Project Code',
          value: erpOrDash(record.projectCode),
        ),
        if (record.requestedBy != null)
          InfoRow(
            icon: Icons.person_outline_rounded,
            label: 'Requested By',
            value: record.requestedBy,
          ),
        if (record.requiredBy != null)
          InfoRow(
            icon: Icons.event_outlined,
            label: 'Required By',
            value: erpDate(record.requiredBy),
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
      ],
    ),
    ErpTextCard(
      title: 'Remarks',
      icon: Icons.notes_rounded,
      text: record.remarks,
    ),
  ];

  /// One card to a raised item, as in any list, and the total under them.
  Widget _lines(RaisedRequisitionRecord record) {
    if (record.lines.isEmpty) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.checklist_rounded,
          text: 'No items have been raised.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          for (final line in record.lines) _lineCard(line),
          _total(record),
        ],
      ),
    );
  }

  static Color _progress(String label) {
    final text = label.toLowerCase();
    if (text.startsWith('not')) return Colors.blueGrey;
    return text.contains('partial') ? Colors.blue : Colors.teal;
  }

  Widget _lineCard(RaisedLine line) {
    final unit = line.unit.isEmpty ? '' : ' ${line.unit}';
    return ErpCard(
      tag: '#${line.lineNo}',
      tagColor: Colors.teal,
      title: line.itemName,
      subtitle: [
        if (line.itemSku.isNotEmpty) line.itemSku,
        if (line.itemType.isNotEmpty) line.itemType,
      ].join(' · '),
      status: line.orderStatus.isEmpty
          ? null
          : (label: line.orderStatus, color: _progress(line.orderStatus)),
      details: [
        CardDetail('Quantity', '${erpAmount(line.quantity)}$unit'),
        CardDetail('Unit Price', erpMoney(line.unitPrice)),
        CardDetail('Line Total', erpMoney(line.lineTotal)),
        CardDetail('Ordered', '${erpAmount(line.orderedQuantity)}$unit'),
        if (line.receiveStatus.isNotEmpty)
          CardDetail(
            'Received',
            '${line.receiveStatus} · ${erpAmount(line.receivedQuantity)}$unit',
          ),
        if (line.specification.isNotEmpty)
          CardDetail('Specification', line.specification, maxLines: 3),
        if (line.remarks.isNotEmpty)
          CardDetail('Remarks', line.remarks, maxLines: 3),
      ],
    );
  }

  Widget _total(RaisedRequisitionRecord record) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          spacing: 12,
          children: [
            Icon(Icons.functions_rounded, color: theme.colorScheme.primary),
            Expanded(
              child: Text(
                'Total · ${erpCount(record.lines.length, 'item')}',
                style: theme.textTheme.labelLarge,
              ),
            ),
            Text(
              erpMoney(record.linesTotal),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
