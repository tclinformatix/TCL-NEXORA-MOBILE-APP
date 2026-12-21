import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/supplier_quotation_models.dart';
import '../../providers/procurementManagementProviders/supplier_quotation_list_provider.dart';
import '../../repositories/procurementManagementRepositories/supplier_quotation_repository.dart';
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
import 'utils/supplier_quotation_widgets.dart';

/// Opens a quotation's own page. [companyId] is whose items it can price.
Future<Object?> openSupplierQuotation(String id, {String? companyId}) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.supplierQuotationDetails,
      arguments: (id: id, companyId: companyId),
    );

/// What suppliers have quoted against the requests sent to them.
class SupplierQuotationScreen extends StatelessWidget {
  const SupplierQuotationScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => SupplierQuotationListProvider(
      context.read<SupplierQuotationRepository>(),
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
  late final SupplierQuotationListProvider _provider = context
      .read<SupplierQuotationListProvider>();

  late final _rfqSearch = DebouncedSearchController(
    (q) => _provider.options.rfqs.search(q),
  );
  late final _supplierSearch = DebouncedSearchController(
    (q) => _provider.options.suppliers.search(q),
  );

  @override
  void dispose() {
    _rfqSearch.dispose();
    _supplierSearch.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openSupplierQuotation(id, companyId: _provider.companyId);
    // Opening one marks it viewed, and it may have been changed there.
    if (mounted) await _provider.fetch(silent: true);
  }

  void _history(SupplierQuotationRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.supplierQuotationHistoryById(row.id),
    title: 'Quotation History',
    name: row.quotationNo,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<SupplierQuotationRow, SupplierQuotationListProvider>(
        route: AppRoutes.supplierQuotations,
        title: 'Supplier Quotations',
        searchHint: 'Search by quotation or requisition number...',
        emptyIcon: Icons.price_change_outlined,
        emptyText: 'No supplier quotations yet.',
        filteredEmptyText: 'No supplier quotations match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.supplierQuotation,
          PermissionAction.view,
        ),
        pickers: {'rfq': _rfqSearch, 'supplier': _supplierSearch},
        filters: _filters,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.supplierQuotationHistory,
                model: 'SupplierQuotation',
              ),
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(
    SupplierQuotationListProvider provider,
    double width,
  ) => [
    ErpChoiceField(
      label: 'Status',
      hint: 'All Statuses',
      icon: Icons.flag_outlined,
      isDense: true,
      width: width,
      choices: provider.choices.statuses,
      value: provider.filter(SupplierQuotationListProvider.statusFilter),
      onChanged: (v) =>
          provider.setFilter(SupplierQuotationListProvider.statusFilter, v),
    ),
    ErpPickerField(
      picker: provider.options.rfqs,
      search: _rfqSearch,
      label: 'RFQ',
      hint: 'All RFQs',
      icon: Icons.request_quote_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(SupplierQuotationListProvider.rfqFilter),
      onChanged: (id) =>
          provider.setFilter(SupplierQuotationListProvider.rfqFilter, id),
    ),
    ErpPickerField(
      picker: provider.options.suppliers,
      search: _supplierSearch,
      label: 'Supplier',
      hint: 'All Suppliers',
      icon: Icons.storefront_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(SupplierQuotationListProvider.supplierFilter),
      onChanged: (id) =>
          provider.setFilter(SupplierQuotationListProvider.supplierFilter, id),
    ),
    ErpDateField(
      label: 'Created From',
      isDense: true,
      value: provider.filter(SupplierQuotationListProvider.fromFilter),
      onChanged: (v) =>
          provider.setFilter(SupplierQuotationListProvider.fromFilter, v),
    ),
    ErpDateField(
      label: 'Created Until',
      isDense: true,
      value: provider.filter(SupplierQuotationListProvider.toFilter),
      onChanged: (v) =>
          provider.setFilter(SupplierQuotationListProvider.toFilter, v),
    ),
  ];

  Widget _card(
    SupplierQuotationListProvider provider,
    SupplierQuotationRow row,
  ) => ErpCard(
    tag: row.quotationNo,
    title: row.supplierName.isEmpty ? '—' : row.supplierName,
    subtitle: row.supplierCode,
    onTap: () => _open(row.id),
    status: row.status.isEmpty
        ? null
        : (
            label: row.statusLabel.isEmpty ? row.status : row.statusLabel,
            color: quotationStatusColor(row.status),
          ),
    details: [
      CardDetail('RFQ No', erpOrDash(row.rfqNo)),
      CardDetail('Grand Total', erpMoney(row.grandTotal)),
      CardDetail('Items', '${row.lineCount}'),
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
    ],
  );
}
