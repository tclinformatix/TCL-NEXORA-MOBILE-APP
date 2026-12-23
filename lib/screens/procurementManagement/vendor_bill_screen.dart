import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/vendor_bill_models.dart';
import '../../providers/procurementManagementProviders/vendor_bill_list_provider.dart';
import '../../repositories/procurementManagementRepositories/vendor_bill_repository.dart';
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
import 'modals/vendor_bill_modals.dart';
import 'utils/vendor_bill_widgets.dart';

/// Opens a bill's own page.
Future<Object?> openVendorBill(String id, {String? companyId}) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.vendorBillDetails,
      arguments: (id: id, companyId: companyId),
    );

/// Supplier invoices matched against the purchase order and the goods
/// received, then posted to Accounts Payable.
class VendorBillScreen extends StatelessWidget {
  const VendorBillScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        VendorBillListProvider(context.read<VendorBillRepository>()),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final VendorBillListProvider _provider = context
      .read<VendorBillListProvider>();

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
    await openVendorBill(id, companyId: _provider.companyId);
    // It may have been edited, submitted or decided there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final created = await showCreateVendorBill(
      context,
      companyId: _provider.companyId!,
    );
    if (created == null || !mounted) return;
    await _provider.fetch(silent: true);
    if (created.id.isNotEmpty && mounted) await _open(created.id);
  }

  Future<void> _edit(VendorBillRow row) async {
    final saved = await showEditVendorBill(context, billId: row.id);
    if (saved && mounted) await _provider.fetch(silent: true);
  }

  Future<void> _submit(VendorBillRow row) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Submit ${row.billNo.isEmpty ? 'Vendor Bill' : row.billNo}',
      subtitle:
          'Submit this bill for approval? This starts the signatory approval '
          'chain and locks the bill from edits.',
      confirmLabel: 'Submit for Approval',
      icon: Icons.send_rounded,
      color: AppTheme.primaryColor,
    );
    if (!confirmed || !mounted) return;
    final submitted = await submitVendorBill(context, row.id);
    if (submitted && mounted) await _provider.fetch(silent: true);
  }

  void _history(VendorBillRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.vendorBillHistoryById(row.id),
    title: 'Vendor Bill History',
    name: row.billNo,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<VendorBillRow, VendorBillListProvider>(
        route: AppRoutes.vendorBills,
        title: 'Vendor Bills',
        searchHint: 'Search by bill no, invoice no or PO no...',
        emptyIcon: Icons.receipt_long_outlined,
        emptyText: 'No vendor bills yet.',
        filteredEmptyText: 'No vendor bills match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.vendorBill,
          PermissionAction.view,
        ),
        pickers: {'supplier': _supplierSearch},
        filters: _filters,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'Feature Audit History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.vendorBillHistory,
                model: 'VendorBill',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Vendor Bill',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(VendorBillListProvider provider, double width) => [
    ErpChoiceField(
      label: 'Status',
      hint: 'All Statuses',
      icon: Icons.flag_outlined,
      isDense: true,
      width: width,
      choices: provider.choices.choice('status'),
      value: provider.filter(VendorBillListProvider.statusFilter),
      onChanged: (v) =>
          provider.setFilter(VendorBillListProvider.statusFilter, v),
    ),
    ErpChoiceField(
      label: 'Match Status',
      hint: 'All Match Statuses',
      icon: Icons.fact_check_outlined,
      isDense: true,
      width: width,
      choices: provider.choices.choice('match_status'),
      value: provider.filter(VendorBillListProvider.matchFilter),
      onChanged: (v) =>
          provider.setFilter(VendorBillListProvider.matchFilter, v),
    ),
    ErpPickerField(
      picker: provider.options.suppliers,
      search: _supplierSearch,
      label: 'Supplier',
      hint: 'All Suppliers',
      icon: Icons.storefront_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(VendorBillListProvider.supplierFilter),
      onChanged: (id) =>
          provider.setFilter(VendorBillListProvider.supplierFilter, id),
    ),
    ErpDateField(
      label: 'Invoice From',
      isDense: true,
      value: provider.filter(VendorBillListProvider.fromFilter),
      onChanged: (v) =>
          provider.setFilter(VendorBillListProvider.fromFilter, v),
    ),
    ErpDateField(
      label: 'Invoice Until',
      isDense: true,
      value: provider.filter(VendorBillListProvider.toFilter),
      onChanged: (v) => provider.setFilter(VendorBillListProvider.toFilter, v),
    ),
  ];

  Widget _card(VendorBillListProvider provider, VendorBillRow row) => ErpCard(
    tag: row.billNo,
    title: row.supplierName.isEmpty ? '—' : row.supplierName,
    subtitle: row.invoiceNo.isEmpty ? null : 'Invoice ${row.invoiceNo}',
    onTap: () => _open(row.id),
    status: row.status.isEmpty
        ? null
        : (
            label: vendorBillLabel(row.statusLabel, row.status),
            color: vendorBillStatusColor(row.status),
          ),
    details: [
      CardDetail('PO No', erpOrDash(row.poNo)),
      CardDetail('Invoice Date', erpDate(row.invoiceDate)),
      CardDetail('Payable', erpMoney(row.totalPayable)),
      if (row.matchStatus.isNotEmpty)
        CardDetail(
          'Match',
          vendorBillLabel(row.matchStatusLabel, row.matchStatus),
        ),
    ],
    footer: row.createdAt == null
        ? null
        : 'Created ${erpDateTime(row.createdAt)}',
    actions: [
      if (row.isDraft && provider.canEdit)
        (
          icon: Icons.edit_outlined,
          label: 'Edit Draft Bill',
          onTap: () => _edit(row),
        ),
      if (row.isDraft && provider.canSubmit)
        (
          icon: Icons.send_rounded,
          label: 'Submit for Approval',
          onTap: () => _submit(row),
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
