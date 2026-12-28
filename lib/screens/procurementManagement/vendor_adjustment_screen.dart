import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/vendor_adjustment_models.dart';
import '../../providers/procurementManagementProviders/vendor_adjustment_list_provider.dart';
import '../../repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/erp/erp_date_field.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/vendor_adjustment_modals.dart';
import 'utils/vendor_adjustment_widgets.dart';

/// Opens an adjustment's own page.
Future<Object?> openVendorAdjustment(String id, {String? companyId}) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.vendorAdjustmentDetails,
      arguments: (id: id, companyId: companyId),
    );

/// A supplier's advances and credits used against their posted bills.
class VendorAdjustmentScreen extends StatelessWidget {
  const VendorAdjustmentScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => VendorAdjustmentListProvider(
      context.read<VendorAdjustmentRepository>(),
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
  late final VendorAdjustmentListProvider _provider = context
      .read<VendorAdjustmentListProvider>();

  late final _supplierSearch = DebouncedSearchController(
    (q) => _provider.options.suppliers.search(q),
  );

  @override
  void dispose() {
    _supplierSearch.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openVendorAdjustment(id, companyId: _provider.companyId);
    // It may have been edited, submitted or decided there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final created = await showCreateVendorAdjustment(
      context,
      companyId: _provider.companyId!,
    );
    if (created == null || !mounted) return;
    await _provider.fetch(silent: true);
    if (created.id.isNotEmpty && mounted) await _open(created.id);
  }

  Future<void> _edit(VendorAdjustmentRow row) async {
    final saved = await showEditVendorAdjustment(context, id: row.id);
    if (saved && mounted) await _provider.fetch(silent: true);
  }

  void _history(VendorAdjustmentRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.vendorAdjustmentHistoryById(row.id),
    title: 'Vendor Adjustment History',
    name: row.adjustmentNo,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<VendorAdjustmentRow, VendorAdjustmentListProvider>(
        route: AppRoutes.vendorAdjustments,
        title: 'Vendor Adjustments',
        searchHint: 'Search by adjustment no, supplier...',
        emptyIcon: Icons.balance_outlined,
        emptyText: 'No Vendor Adjustments found.',
        filteredEmptyText: 'No vendor adjustments match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.vendorAdjustment,
          PermissionAction.view,
        ),
        pickers: {'supplier': _supplierSearch},
        filters: _filters,
        actions: (p) => [
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Vendor Adjustment',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(
    VendorAdjustmentListProvider provider,
    double width,
  ) => [
    ErpChoiceField(
      label: 'Status',
      hint: 'All Statuses',
      icon: Icons.flag_outlined,
      isDense: true,
      width: width,
      choices: provider.choices.choice('status'),
      value: provider.filter(VendorAdjustmentListProvider.statusFilter),
      onChanged: (v) =>
          provider.setFilter(VendorAdjustmentListProvider.statusFilter, v),
    ),
    ErpPickerField(
      picker: provider.options.suppliers,
      search: _supplierSearch,
      label: 'Supplier',
      hint: 'All Suppliers',
      icon: Icons.storefront_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(VendorAdjustmentListProvider.supplierFilter),
      onChanged: (id) =>
          provider.setFilter(VendorAdjustmentListProvider.supplierFilter, id),
    ),
    ErpDateField(
      label: 'From Date',
      isDense: true,
      value: provider.filter(VendorAdjustmentListProvider.fromFilter),
      onChanged: (v) =>
          provider.setFilter(VendorAdjustmentListProvider.fromFilter, v),
    ),
    ErpDateField(
      label: 'To Date',
      isDense: true,
      value: provider.filter(VendorAdjustmentListProvider.toFilter),
      onChanged: (v) =>
          provider.setFilter(VendorAdjustmentListProvider.toFilter, v),
    ),
  ];

  Widget _card(
    VendorAdjustmentListProvider provider,
    VendorAdjustmentRow row,
  ) => ErpCard(
    tag: row.adjustmentNo,
    title: row.supplierName.isEmpty ? '—' : row.supplierName,
    subtitle: row.isSystemSuggested ? 'Suggested by system' : null,
    onTap: () => _open(row.id),
    status: row.status.isEmpty
        ? null
        : (
            label: vendorAdjustmentLabel(row.statusLabel, row.status),
            color: vendorAdjustmentStatusColor(row.status),
          ),
    details: [
      CardDetail('Date', erpDate(row.date)),
      CardDetail('Credit Used', erpMoney(row.totalAmount)),
    ],
    actions: [
      if (row.isDraft && provider.canCreate)
        (
          icon: Icons.edit_outlined,
          label: 'Edit Draft',
          onTap: () => _edit(row),
        ),
      if (provider.canViewHistory)
        (
          icon: Icons.history_rounded,
          label: 'View History',
          onTap: () => _history(row),
        ),
    ],
  );
}
