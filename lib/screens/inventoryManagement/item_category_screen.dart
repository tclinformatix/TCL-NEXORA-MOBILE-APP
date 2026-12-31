import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/common/erp_utils_models.dart';
import '../../models/inventoryManagement/item_category_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/item_category_list_provider.dart';
import '../../providers/inventoryManagementProviders/item_category_options.dart';
import '../../repositories/common/report_file_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_category_bulk_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_category_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/erp/erp_list_tools.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/item_category_analytics_modal.dart';
import 'modals/item_category_modals.dart';

/// Opens a category's own page.
Future<Object?> openItemCategory(String id) async => AppRoutes
    .navigatorKey
    .currentState
    ?.pushNamed(AppRoutes.itemCategoryDetails, arguments: id);

/// The chip of a category's active flag.
CardStatus itemCategoryStatus(bool isActive) => isActive
    ? (label: 'Active', color: Colors.green)
    : (label: 'Inactive', color: Colors.blueGrey);

/// A company's item categories.
class ItemCategoryScreen extends StatelessWidget {
  const ItemCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => ItemCategoryListProvider(
      context.read<ItemCategoryRepository>(),
      reports: context.read<ReportFileRepository>(),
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
  late final ItemCategoryListProvider _provider = context
      .read<ItemCategoryListProvider>();

  late final _parentSearch = DebouncedSearchController(
    (q) => _provider.options.parents.search(q),
  );

  /// The parent the filter is set to, kept for when a search has moved it off
  /// the loaded page.
  ErpOption? _parent;

  @override
  void dispose() {
    _parentSearch.dispose();
    super.dispose();
  }

  /// [_parent] while the filter is still set to it.
  ErpOption? get _chosenParent =>
      _parent?.id == _provider.filter(ItemCategoryListProvider.parentFilter)
      ? _parent
      : null;

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openItemCategory(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.reload();
  }

  Future<void> _create() async {
    ItemCategory? created;
    final status = _provider.filter(ItemCategoryListProvider.statusFilter);
    await showErpSheet<void>(
      context,
      ItemCategoryFormModal(
        valuationMethods: _provider.valuationMethods,
        options: ItemCategoryOptions(
          _provider.repository,
          companyId: _provider.companyId,
        ),
        initialParent: _chosenParent,
        initialValuationMethod: _provider.filter(
          ItemCategoryListProvider.valuationFilter,
        ),
        initialActive: status != 'false',
        onSave: (draft) async {
          created = await _provider.create(draft);
          return created != null;
        },
      ),
    );
    // As on the web, the new category opens.
    final id = created?.id;
    if (id != null && id.isNotEmpty && mounted) await _open(id);
  }

  Future<void> _delete(ItemCategory row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Item Category',
      subtitle: 'Are you sure you want to delete "${row.name}"?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(ItemCategory row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.itemCategoryHistoryById(row.id),
    title: 'Item Category History',
    name: row.name,
  );

  List<Widget> _appBarActions(ItemCategoryListProvider provider) {
    final company = provider.company;
    if (!provider.canView || company == null) return const [];
    return [
      IconButton(
        tooltip: 'Category Analytics',
        icon: const Icon(Icons.analytics_outlined),
        onPressed: () => showItemCategoryAnalytics(
          context,
          repository: provider.repository,
          companyId: company.id,
          companyName: company.companyName,
        ),
      ),
      if (provider.canExport)
        ErpExportMenu(
          exporting: provider.isExporting,
          onExport: provider.export,
        ),
      ErpBulkMenu(
        repository: context.read<ItemCategoryBulkRepository>(),
        companyId: company.id,
        companyName: company.companyName,
        formats: provider.bulkFormats,
        noun: 'Item Category',
        intro: 'Create item categories for ',
        rowNoun: 'category',
        onCompleted: () {
          // Imported categories become parents to filter by, too.
          if (mounted) provider.reload();
        },
      ),
    ];
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<ItemCategory, ItemCategoryListProvider>(
        route: AppRoutes.itemCategory,
        title: 'Item Category',
        searchHint: 'Search by name or code...',
        emptyIcon: Icons.category_outlined,
        emptyText: 'No Item Categories Found.',
        filteredEmptyText: 'No categories match this search.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.itemCategory,
          PermissionAction.view,
        ),
        pickers: {'parent': _parentSearch},
        filters: _filters,
        appBarActions: _appBarActions,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.itemCategoryHistory,
                model: 'Item Category',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Category',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(ItemCategoryListProvider provider, double width) => [
    ErpPickerField(
      picker: provider.options.parents,
      search: _parentSearch,
      label: 'Parent Category',
      hint: 'All Parents',
      icon: Icons.account_tree_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(ItemCategoryListProvider.parentFilter),
      known: _parent,
      onChanged: (id) {
        _parent = provider.options.parents.byId(id);
        provider.setFilter(ItemCategoryListProvider.parentFilter, id);
      },
    ),
    ErpChoiceField(
      label: 'Valuation Method',
      hint: 'All Methods',
      icon: Icons.calculate_outlined,
      isDense: true,
      width: width,
      choices: provider.valuationMethods,
      value: provider.filter(ItemCategoryListProvider.valuationFilter),
      onChanged: (value) =>
          provider.setFilter(ItemCategoryListProvider.valuationFilter, value),
    ),
    ErpChoiceField(
      label: 'Status',
      hint: 'All Statuses',
      icon: Icons.toggle_on_outlined,
      isDense: true,
      width: width,
      choices: const {'true': 'Active', 'false': 'Inactive'},
      value: provider.filter(ItemCategoryListProvider.statusFilter),
      onChanged: (value) =>
          provider.setFilter(ItemCategoryListProvider.statusFilter, value),
    ),
  ];

  Widget _card(ItemCategoryListProvider provider, ItemCategory row) => ErpCard(
    tag: row.code,
    title: row.name,
    status: itemCategoryStatus(row.isActive),
    details: [
      CardDetail('Valuation Method', erpOrDash(row.valuationLabel)),
      for (final account in const [
        CategoryAccount.inventory,
        CategoryAccount.cogs,
        CategoryAccount.adjustment,
      ])
        CardDetail(account.label, erpOrDash(row.accountName(account))),
      CardDetail('Priority', '${row.priority}'),
    ],
    onTap: () => _open(row.id),
    actions: [
      if (provider.canViewHistory)
        (
          icon: Icons.history_rounded,
          label: 'View History',
          onTap: () => _history(row),
        ),
      if (provider.canDelete)
        (
          icon: Icons.delete_outline_rounded,
          label: 'Delete',
          onTap: () => _delete(row),
        ),
    ],
  );
}
