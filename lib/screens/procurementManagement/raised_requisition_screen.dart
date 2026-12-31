import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/raised_requisition_models.dart';
import '../../providers/procurementManagementProviders/raised_requisition_list_provider.dart';
import '../../repositories/procurementManagementRepositories/raised_requisition_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import 'modals/raised_requisition_modals.dart';
import 'modals/raised_summary_modal.dart';
import 'utils/raised_requisition_widgets.dart';
import '../../widgets/erp/erp_date_field.dart';

/// Opens a raised requisition's own page.
Future<Object?> openRaisedRequisition(String id, {String? companyId}) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.raisedRequisitionDetails,
      arguments: (id: id, companyId: companyId),
    );

/// Approved requisitions claimed into procurement, on their way to a quotation
/// or a purchase order.
class RaisedRequisitionScreen extends StatelessWidget {
  const RaisedRequisitionScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => RaisedRequisitionListProvider(
      context.read<RaisedRequisitionRepository>(),
    ),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final RaisedRequisitionListProvider _provider = context
      .read<RaisedRequisitionListProvider>();

  late final _requisitionSearch = DebouncedSearchController(
    (q) => _provider.options.requisitions.search(q),
  );

  @override
  void dispose() {
    _requisitionSearch.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openRaisedRequisition(id, companyId: _provider.companyId);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _raise() async {
    final raised = await showRaiseRequisition(
      context,
      companyId: _provider.companyId!,
    );
    if (raised == null || !mounted) return;
    // Raising more of a requisition adds to its open raise, so the list may
    // have changed whichever record it opens.
    await _provider.fetch(silent: true);
    if (raised.id.isNotEmpty && mounted) await _open(raised.id);
  }

  Future<void> _delete(RaisedRequisitionRow row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Raised Requisition',
      subtitle: 'Delete ${row.raiseNo}? Its items can then be raised again.',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(RaisedRequisitionRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.raisedForPoHistoryById(row.id),
    title: 'Raised Requisition History',
    name: row.raiseNo,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<RaisedRequisitionRow, RaisedRequisitionListProvider>(
        route: AppRoutes.raisedRequisitions,
        title: 'Raised Requisitions',
        searchHint: 'Search by number, project or requisition...',
        emptyIcon: Icons.shopping_cart_checkout_rounded,
        emptyText: 'No requisitions have been raised yet.',
        filteredEmptyText: 'No raised requisitions match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.raisedRequisitionsForPurchase,
          PermissionAction.view,
        ),
        pickers: {'requisition': _requisitionSearch},
        filters: _filters,
        appBarActions: (p) => [
          if (p.canView)
            DetailsBarAction(
              label: 'Raised Requisition Summary',
              onPressed: () => showRaisedSummary(context, p),
              icon: Icons.analytics_outlined,
            ),
        ],
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.raisedForPoHistory,
                model: 'RequisitionRaisedForPO',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Raise Requisition',
              onPressed: _raise,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(RaisedRequisitionListProvider provider, double width) =>
      [
        ErpPickerField(
          picker: provider.options.requisitions,
          search: _requisitionSearch,
          label: 'Requisition',
          hint: 'All Requisitions',
          icon: Icons.request_page_outlined,
          isDense: true,
          width: width,
          selectedId: provider.filter(
            RaisedRequisitionListProvider.requisitionFilter,
          ),
          onChanged: (id) => provider.setFilter(
            RaisedRequisitionListProvider.requisitionFilter,
            id,
          ),
        ),
        ErpChoiceField(
          label: 'Status',
          hint: 'All Statuses',
          icon: Icons.flag_outlined,
          isDense: true,
          width: width,
          choices: provider.choices.statuses,
          value: provider.filter(RaisedRequisitionListProvider.statusFilter),
          onChanged: (v) =>
              provider.setFilter(RaisedRequisitionListProvider.statusFilter, v),
        ),
        ErpDateField(
          label: 'Raised From',
          isDense: true,
          value: provider.filter(RaisedRequisitionListProvider.fromFilter),
          onChanged: (v) =>
              provider.setFilter(RaisedRequisitionListProvider.fromFilter, v),
        ),
        ErpDateField(
          label: 'Raised Until',
          isDense: true,
          value: provider.filter(RaisedRequisitionListProvider.toFilter),
          onChanged: (v) =>
              provider.setFilter(RaisedRequisitionListProvider.toFilter, v),
        ),
      ];

  Widget _card(
    RaisedRequisitionListProvider provider,
    RaisedRequisitionRow row,
  ) {
    final project = row.projectName.isEmpty ? row.projectCode : row.projectName;
    return ErpCard(
      tag: row.raiseNo,
      title: project,
      subtitle: row.projectName.isEmpty ? null : row.projectCode,
      onTap: () => _open(row.id),
      status: row.status.isEmpty
          ? null
          : (
              label: row.statusLabel.isEmpty ? row.status : row.statusLabel,
              color: raisedStatusColor(row.status),
            ),
      details: [
        if (row.requisitionNo.isNotEmpty)
          CardDetail('Requisition', row.requisitionNo),
        CardDetail('Items', '${row.lineCount}'),
        if (row.remarks.isNotEmpty)
          CardDetail('Remarks', row.remarks, maxLines: 2),
        if (row.createdByName.isNotEmpty)
          CardDetail('Created By', row.createdByName),
      ],
      footer: row.createdAt == null
          ? null
          : 'Created ${erpDateTime(row.createdAt)}',
      actions: [
        if (provider.canViewHistory)
          (
            icon: Icons.history_rounded,
            label: 'View History',
            onTap: () => _history(row),
          ),
        if (provider.canDelete && row.isPending)
          (
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            onTap: () => _delete(row),
          ),
      ],
    );
  }
}
