import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/common/erp_utils_models.dart';
import '../../models/inventoryManagement/item_sub_category_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/item_sub_category_list_provider.dart';
import '../../providers/inventoryManagementProviders/item_sub_category_options.dart';
import '../../repositories/common/report_file_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_sub_category_bulk_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/charts/catalogue_analytics_sheet.dart';
import '../../widgets/erp/erp_list_tools.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/item_sub_category_modals.dart';

/// Opens a sub-category's own page.
Future<Object?> openItemSubCategory(String id) async => AppRoutes
    .navigatorKey
    .currentState
    ?.pushNamed(AppRoutes.itemSubCategoryDetails, arguments: id);

/// A company's item sub-categories.
class ItemSubCategoryScreen extends StatelessWidget {
  const ItemSubCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => ItemSubCategoryListProvider(
      context.read<ItemSubCategoryRepository>(),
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
  late final ItemSubCategoryListProvider _provider = context
      .read<ItemSubCategoryListProvider>();

  late final _categorySearch = DebouncedSearchController(
    (q) => _provider.options.categories.search(q),
  );

  /// The category the filter is set to, kept for when a search has moved it off
  /// the loaded page.
  ErpOption? _category;

  @override
  void dispose() {
    _categorySearch.dispose();
    super.dispose();
  }

  /// [_category] while the filter is still set to it.
  ErpOption? get _chosenCategory =>
      _category?.id ==
          _provider.filter(ItemSubCategoryListProvider.categoryFilter)
      ? _category
      : null;

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openItemSubCategory(id);
    // It may have been renamed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    ItemSubCategory? created;
    await showErpSheet<void>(
      context,
      ItemSubCategoryFormModal(
        options: ItemSubCategoryOptions(
          _provider.repository,
          companyId: _provider.companyId,
        ),
        initialCategory: _chosenCategory,
        onSave: (name, categoryId) async {
          created = await _provider.create(categoryId: categoryId!, name: name);
          return created != null;
        },
      ),
    );
    // As on the web, the new sub-category opens.
    final id = created?.id;
    if (id != null && id.isNotEmpty && mounted) await _open(id);
  }

  Future<void> _delete(ItemSubCategory row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Item Subcategory',
      subtitle: 'Are you sure you want to delete "${row.name}"?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(ItemSubCategory row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.itemSubCategoryHistoryById(row.id),
    title: 'Item Subcategory History',
    name: row.name,
  );

  List<DetailsBarAction> _appBarActions(ItemSubCategoryListProvider provider) {
    final company = provider.company;
    if (!provider.canView || company == null) return const [];
    return [
      DetailsBarAction(
        label: 'Catalogue Analytics',
        icon: Icons.analytics_outlined,
        onPressed: () => showCatalogueAnalytics(
          context,
          repository: provider.repository,
          companyId: company.id,
          companyName: company.companyName,
          title: 'Catalogue Analytics',
        ),
      ),
      if (provider.canExport)
        erpExportAction(
          exporting: provider.isExporting,
          onExport: provider.export,
        ),
      erpBulkAction(
        context,
        repository: context.read<ItemSubCategoryBulkRepository>(),
        companyId: company.id,
        companyName: company.companyName,
        formats: provider.bulkFormats,
        noun: 'Item Subcategory',
        intro: 'Create item subcategories for ',
        rowNoun: 'subcategory',
        onCompleted: () {
          if (mounted) provider.fetch(silent: true);
        },
      ),
    ];
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<ItemSubCategory, ItemSubCategoryListProvider>(
        route: AppRoutes.itemSubCategory,
        title: 'Item Sub Category',
        searchHint: 'Search by name or code...',
        emptyIcon: Icons.account_tree_outlined,
        emptyText: 'No Item Subcategories Found.',
        filteredEmptyText: 'No subcategories match this search.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.itemSubCategory,
          PermissionAction.view,
        ),
        pickers: {'category': _categorySearch},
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
                endpoint: ApiEndpoints.itemSubCategoryHistory,
                model: 'Item Subcategory',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Subcategory',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(ItemSubCategoryListProvider provider, double width) => [
    ErpPickerField(
      picker: provider.options.categories,
      search: _categorySearch,
      label: 'Category',
      hint: 'All Categories',
      icon: Icons.category_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(ItemSubCategoryListProvider.categoryFilter),
      known: _category,
      onChanged: (id) {
        _category = provider.options.categories.byId(id);
        provider.setFilter(ItemSubCategoryListProvider.categoryFilter, id);
      },
    ),
  ];

  Widget _card(ItemSubCategoryListProvider provider, ItemSubCategory row) =>
      ErpCard(
        tag: row.code,
        title: row.name,
        details: [
          CardDetail('Category', erpOrDash(row.categoryName)),
          CardDetail('Items', '${row.itemCount}'),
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
