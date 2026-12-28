import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/purchase_order_models.dart';
import '../../providers/procurementManagementProviders/purchase_order_list_provider.dart';
import '../../repositories/procurementManagementRepositories/purchase_order_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/erp/erp_date_field.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/purchase_order_modals.dart';
import 'utils/purchase_order_widgets.dart';

/// Opens an order's own page. [companyId] is whose order it is.
Future<Object?> openPurchaseOrder(String id, {String? companyId}) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.purchaseOrderDetails,
      arguments: (id: id, companyId: companyId),
    );

/// What the company has ordered from its suppliers.
class PurchaseOrderScreen extends StatelessWidget {
  const PurchaseOrderScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        PurchaseOrderListProvider(context.read<PurchaseOrderRepository>()),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final PurchaseOrderListProvider _provider = context
      .read<PurchaseOrderListProvider>();

  late final _supplierSearch = DebouncedSearchController(
    (q) => _provider.options.suppliers.search(q),
  );
  late final _rfqSearch = DebouncedSearchController(
    (q) => _provider.options.rfqs.search(q),
  );
  late final _raisedSearch = DebouncedSearchController(
    (q) => _provider.options.raisedForOrders.search(q),
  );

  @override
  void dispose() {
    _supplierSearch.dispose();
    _rfqSearch.dispose();
    _raisedSearch.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openPurchaseOrder(id, companyId: _provider.companyId);
    // It may have been edited, submitted or decided there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final created = await showCreatePurchaseOrder(
      context,
      companyId: _provider.companyId!,
    );
    if (created == null || !mounted) return;
    await _provider.fetch(silent: true);
    if (created.id.isNotEmpty && mounted) await _open(created.id);
  }

  void _history(PurchaseOrderRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.purchaseOrderHistoryById(row.id),
    title: 'Purchase Order History',
    name: row.poNo,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<PurchaseOrderRow, PurchaseOrderListProvider>(
        route: AppRoutes.purchaseOrders,
        title: 'Purchase Orders',
        searchHint: 'Search by PO number, supplier or requisition...',
        emptyIcon: Icons.receipt_long_outlined,
        emptyText: 'No purchase orders yet.',
        filteredEmptyText: 'No purchase orders match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.purchaseOrder,
          PermissionAction.view,
        ),
        pickers: {
          'supplier': _supplierSearch,
          'rfq': _rfqSearch,
          'raised_for_po': _raisedSearch,
        },
        filters: _filters,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.purchaseOrderHistory,
                model: 'PurchaseOrder',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Purchase Order',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(PurchaseOrderListProvider provider, double width) => [
    ErpChoiceField(
      label: 'Status',
      hint: 'All Statuses',
      icon: Icons.flag_outlined,
      isDense: true,
      width: width,
      choices: provider.choices.statuses,
      value: provider.filter(PurchaseOrderListProvider.statusFilter),
      onChanged: (v) =>
          provider.setFilter(PurchaseOrderListProvider.statusFilter, v),
    ),
    ErpPickerField(
      picker: provider.options.suppliers,
      search: _supplierSearch,
      label: 'Supplier',
      hint: 'All Suppliers',
      icon: Icons.storefront_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(PurchaseOrderListProvider.supplierFilter),
      onChanged: (id) =>
          provider.setFilter(PurchaseOrderListProvider.supplierFilter, id),
    ),
    ErpPickerField(
      picker: provider.options.rfqs,
      search: _rfqSearch,
      label: 'RFQ',
      hint: 'All RFQs',
      icon: Icons.request_quote_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(PurchaseOrderListProvider.rfqFilter),
      onChanged: (id) =>
          provider.setFilter(PurchaseOrderListProvider.rfqFilter, id),
    ),
    ErpPickerField(
      picker: provider.options.raisedForOrders,
      search: _raisedSearch,
      label: 'Raised Requisition',
      hint: 'All Raised Requisitions',
      icon: Icons.shopping_cart_checkout_rounded,
      isDense: true,
      width: width,
      selectedId: provider.filter(PurchaseOrderListProvider.raisedFilter),
      onChanged: (id) =>
          provider.setFilter(PurchaseOrderListProvider.raisedFilter, id),
    ),
    ErpChoiceField(
      label: 'Creation Mode',
      hint: 'All Modes',
      icon: Icons.alt_route_rounded,
      isDense: true,
      width: width,
      choices: provider.modes,
      value: provider.filter(PurchaseOrderListProvider.modeFilter),
      onChanged: (v) =>
          provider.setFilter(PurchaseOrderListProvider.modeFilter, v),
    ),
    ErpDateField(
      label: 'Created From',
      isDense: true,
      value: provider.filter(PurchaseOrderListProvider.fromFilter),
      onChanged: (v) =>
          provider.setFilter(PurchaseOrderListProvider.fromFilter, v),
    ),
    ErpDateField(
      label: 'Created Until',
      isDense: true,
      value: provider.filter(PurchaseOrderListProvider.toFilter),
      onChanged: (v) =>
          provider.setFilter(PurchaseOrderListProvider.toFilter, v),
    ),
  ];

  Widget _card(PurchaseOrderListProvider provider, PurchaseOrderRow row) {
    final currency = row.currencyCode.isEmpty ? '' : '${row.currencyCode} ';
    return ErpCard(
      tag: row.poNo,
      title: row.isEmployeeSettled
          ? 'Paid by ${erpOrDash(row.settlementEmployeeName)}'
          : row.supplierName.isEmpty
          ? 'No supplier yet'
          : row.supplierName,
      subtitle: row.supplierCode.isEmpty || row.isEmployeeSettled
          ? null
          : row.supplierCode,
      onTap: () => _open(row.id),
      status: row.status.isEmpty
          ? null
          : (
              label: row.statusLabel.isEmpty ? row.status : row.statusLabel,
              color: purchaseOrderStatusColor(row.status),
            ),
      details: [
        if (row.requisitionNo.isNotEmpty)
          CardDetail('Requisition', row.requisitionNo),
        if (row.rfqNo.isNotEmpty) CardDetail('RFQ', row.rfqNo),
        CardDetail('Lines', '${row.lineCount}'),
        CardDetail('Grand Total', '$currency${erpMoney(row.grandTotal)}'),
        if (row.expectedDeliveryDate != null)
          CardDetail('Expected Delivery', erpDate(row.expectedDeliveryDate)),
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
      ],
    );
  }
}
