import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/rfq_models.dart';
import '../../providers/procurementManagementProviders/rfq_list_provider.dart';
import '../../repositories/procurementManagementRepositories/rfq_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/erp/erp_date_field.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/rfq_modals.dart';
import 'utils/rfq_widgets.dart';

/// Opens an RFQ's own page. [companyId] is whose suppliers it can be edited
/// with.
Future<Object?> openRfq(String id, {String? companyId}) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.rfqDetails,
      arguments: (id: id, companyId: companyId),
    );

/// What suppliers have been asked to quote.
class RfqScreen extends StatelessWidget {
  const RfqScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => RfqListProvider(context.read<RfqRepository>()),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final RfqListProvider _provider = context.read<RfqListProvider>();

  late final _supplierSearch = DebouncedSearchController(
    (q) => _provider.options.suppliers.search(q),
  );
  late final _raisedSearch = DebouncedSearchController(
    (q) => _provider.options.raisedRequisitions.search(q),
  );
  late final _orderSearch = DebouncedSearchController(
    (q) => _provider.options.purchaseOrders.search(q),
  );

  @override
  void dispose() {
    _supplierSearch.dispose();
    _raisedSearch.dispose();
    _orderSearch.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openRfq(id, companyId: _provider.companyId);
    // It may have been changed there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final raised = await showRaiseRfq(context, companyId: _provider.companyId!);
    if (raised == null || !mounted) return;
    await _provider.fetch(silent: true);
    if (raised.id.isNotEmpty && mounted) await _open(raised.id);
  }

  void _history(RfqRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.rfqHistoryById(row.id),
    title: 'RFQ History',
    name: row.rfqNo,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<RfqRow, RfqListProvider>(
        route: AppRoutes.requestForQuotations,
        title: 'Requests For Quotation',
        searchHint: 'Search by RFQ or requisition number...',
        emptyIcon: Icons.request_quote_outlined,
        emptyText: 'No requests for quotation yet.',
        filteredEmptyText: 'No requests for quotation match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.requestForQuotation,
          PermissionAction.view,
        ),
        pickers: {
          'supplier': _supplierSearch,
          'raised': _raisedSearch,
          'order': _orderSearch,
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
                endpoint: ApiEndpoints.rfqHistory,
                model: 'RequestForQuotation',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create RFQ',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(RfqListProvider provider, double width) => [
    ErpChoiceField(
      label: 'Status',
      hint: 'All Statuses',
      icon: Icons.flag_outlined,
      isDense: true,
      width: width,
      choices: provider.choices.statuses,
      value: provider.filter(RfqListProvider.statusFilter),
      onChanged: (v) => provider.setFilter(RfqListProvider.statusFilter, v),
    ),
    ErpPickerField(
      picker: provider.options.suppliers,
      search: _supplierSearch,
      label: 'Supplier',
      hint: 'All Suppliers',
      icon: Icons.storefront_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(RfqListProvider.supplierFilter),
      onChanged: (id) => provider.setFilter(RfqListProvider.supplierFilter, id),
    ),
    ErpPickerField(
      picker: provider.options.raisedRequisitions,
      search: _raisedSearch,
      label: 'Raised Requisition',
      hint: 'All Raised Requisitions',
      icon: Icons.shopping_cart_checkout_rounded,
      isDense: true,
      width: width,
      selectedId: provider.filter(RfqListProvider.raisedFilter),
      onChanged: (id) => provider.setFilter(RfqListProvider.raisedFilter, id),
    ),
    ErpPickerField(
      picker: provider.options.purchaseOrders,
      search: _orderSearch,
      label: 'Purchase Order',
      hint: 'All Purchase Orders',
      icon: Icons.receipt_long_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(RfqListProvider.poFilter),
      onChanged: (id) => provider.setFilter(RfqListProvider.poFilter, id),
    ),
    ErpDateField(
      label: 'Created From',
      isDense: true,
      value: provider.filter(RfqListProvider.fromFilter),
      onChanged: (v) => provider.setFilter(RfqListProvider.fromFilter, v),
    ),
    ErpDateField(
      label: 'Created Until',
      isDense: true,
      value: provider.filter(RfqListProvider.toFilter),
      onChanged: (v) => provider.setFilter(RfqListProvider.toFilter, v),
    ),
  ];

  Widget _card(RfqListProvider provider, RfqRow row) => ErpCard(
    tag: row.rfqNo,
    title: row.deliveryLocation.isEmpty ? '—' : row.deliveryLocation,
    onTap: () => _open(row.id),
    status: row.status.isEmpty
        ? null
        : (
            label: row.statusLabel.isEmpty ? row.status : row.statusLabel,
            color: rfqStatusColor(row.status),
          ),
    details: [
      CardDetail('Deadline', erpDate(row.deadline)),
      CardDetail('Suppliers', '${row.supplierCount}'),
      CardDetail('Items', '${row.lineCount}'),
      CardDetail('Quotations', '${row.quotationCount}'),
      if (row.createdByName.isNotEmpty)
        CardDetail('Created By', row.createdByName),
    ],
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
