import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/common/erp_utils_models.dart';
import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/item_list_provider.dart';
import '../../repositories/common/report_file_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_bulk_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/inventory_item_card.dart';
import '../../widgets/erp/erp_list_tools.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import 'item_sub_category_screen.dart' show openItemSubCategory;
import 'modals/item_modals.dart';
import 'modals/item_summary_sheet.dart';

/// Opens an item's own page.
Future<Object?> openItem(String id) async => AppRoutes.navigatorKey.currentState
    ?.pushNamed(AppRoutes.itemDetails, arguments: id);

/// A company's items.
class ItemScreen extends StatelessWidget {
  const ItemScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => ItemListProvider(
      context.read<ItemRepository>(),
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
  late final ItemListProvider _provider = context.read<ItemListProvider>();

  late final _categorySearch = DebouncedSearchController(
    (q) => _provider.options.categories.search(q),
  );
  late final _subCategorySearch = DebouncedSearchController(
    (q) => _provider.options.subCategories.search(q),
  );

  /// What the two filters are set to, kept for when a search has moved them off
  /// the loaded page.
  ErpOption? _category;
  ErpOption? _subCategory;

  @override
  void dispose() {
    _categorySearch.dispose();
    _subCategorySearch.dispose();
    super.dispose();
  }

  /// [option] while the filter [key] is still set to it.
  ErpOption? _chosen(ErpOption? option, String key) =>
      option != null && option.id == _provider.filter(key) ? option : null;

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openItem(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    bool filtered(String key) => _provider.filter(key) == 'true';
    final created = await showCreateItem(
      context,
      companyId: _provider.companyId!,
      category: _chosen(_category, ItemListProvider.categoryFilter),
      subCategory: _chosen(_subCategory, ItemListProvider.subCategoryFilter),
      // A new item starts as what the list is narrowed to, as on the web.
      kind: filtered(ItemListProvider.stockFilter)
          ? ItemKind.stock
          : filtered(ItemListProvider.serviceFilter)
          ? ItemKind.service
          : ItemKind.neither,
      isProducible: filtered(ItemListProvider.producibleFilter),
      isTool: filtered(ItemListProvider.toolFilter),
    );
    if (created == null || !mounted) return;
    // As on the web, the new item opens.
    if (created.id.isEmpty) {
      await _provider.fetch(silent: true);
    } else {
      await _open(created.id);
    }
  }

  Future<void> _delete(InventoryItem row) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Delete Item',
      subtitle:
          'Are you sure you want to delete "${row.name}"? It is kept, marked '
          'inactive.',
      confirmLabel: 'Delete',
      icon: Icons.delete_outline_rounded,
      color: AppTheme.dangerColor,
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  Future<void> _clone(InventoryItem row) => showErpSheet<void>(
    context,
    ItemCloneModal(item: row, onSave: (name) => _provider.clone(row.id, name)),
  );

  Future<void> _openSubCategory(String id) async {
    await openItemSubCategory(id);
    // It may have been renamed there.
    if (mounted) await _provider.fetch(silent: true);
  }

  void _history(InventoryItem row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.itemHistoryById(row.id),
    title: 'Item History',
    name: row.name,
  );

  Future<void> _setSelectedActive(bool active) async {
    final count = erpCount(_provider.selectedCount, 'item');
    final verb = active ? 'Activate' : 'Deactivate';
    final confirmed = await confirmErpAction(
      context,
      title: '$verb Items',
      subtitle: 'Are you sure you want to ${verb.toLowerCase()} $count?',
      confirmLabel: verb,
      icon: active ? Icons.check_circle_outline_rounded : Icons.block_rounded,
      color: active ? AppTheme.primaryColor : AppTheme.dangerColor,
    );
    if (confirmed && mounted) await _provider.setSelectedActive(active);
  }

  Future<void> _summary() => showErpSheet<void>(
    context,
    ItemSummarySheet(
      fetch: _provider.fetchSummary,
      companyName: _provider.company?.companyName ?? '',
      onCategory: (id, name) {
        _category = ErpOption(id: id, label: name);
        _categorySearch.clear();
        _subCategorySearch.clear();
        _provider.setFilter(ItemListProvider.categoryFilter, id);
      },
    ),
  );

  List<DetailsBarAction> _appBarActions(ItemListProvider provider) {
    final company = provider.company;
    if (!provider.canView || company == null) return const [];
    return [
      DetailsBarAction(
        label: 'Item Summary',
        icon: Icons.analytics_outlined,
        onPressed: _summary,
        pinned: true,
      ),
      // Both bulk changes are updates to the server.
      if (provider.canEdit)
        DetailsBarAction(
          label: 'Select Items',
          icon: Icons.checklist_rounded,
          onPressed: provider.enterSelectionMode,
        ),
      if (provider.canExport)
        erpExportAction(
          exporting: provider.isExporting,
          onExport: provider.export,
        ),
      erpBulkAction(
        context,
        repository: context.read<ItemBulkRepository>(),
        companyId: company.id,
        companyName: company.companyName,
        formats: provider.bulkFormats,
        noun: 'Item',
        intro: 'Create items for ',
        rowNoun: 'item',
        onCompleted: () {
          if (mounted) provider.fetch(silent: true);
        },
      ),
    ];
  }

  ErpListSelection? _selection(ItemListProvider provider) {
    if (!provider.isSelectionMode) return null;
    final count = provider.selectedCount;
    Widget button(String label, IconData icon, Color color, bool active) =>
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          ),
          onPressed: provider.hasSelection
              ? () => _setSelectedActive(active)
              : null,
          icon: Icon(icon, size: 18),
          label: Text('$label ($count)'),
        );

    return ErpListSelection(
      selected: count,
      selectable: provider.rows.length,
      onToggleSelectAll: () => count >= provider.rows.length
          ? provider.deselectAll()
          : provider.selectAll([for (final row in provider.rows) row.id]),
      onCancel: provider.exitSelectionMode,
      actions: [
        button(
          'Activate',
          Icons.check_circle_outline_rounded,
          AppTheme.primaryColor,
          true,
        ),
        button('Deactivate', Icons.block_rounded, AppTheme.dangerColor, false),
      ],
    );
  }

  List<ActionButton> _actions(ItemListProvider provider) {
    return [
      if (provider.canViewAllHistory)
        ActionButton(
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View All History',
          onPressed: () => showAllErpHistory(
            context,
            endpoint: ApiEndpoints.itemHistory,
            model: 'Item',
          ),
        ),
      if (provider.canCreate)
        ActionButton(
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Item',
          onPressed: _create,
        ),
    ];
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<InventoryItem, ItemListProvider>(
        route: AppRoutes.item,
        title: 'Item',
        searchHint: 'Search by name or SKU...',
        emptyIcon: Icons.inventory_2_outlined,
        emptyText: 'No Items Found.',
        filteredEmptyText: 'No items match this search.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.item,
          PermissionAction.view,
        ),
        pickers: {
          'category': _categorySearch,
          'subCategory': _subCategorySearch,
        },
        filters: _filters,
        appBarActions: _appBarActions,
        actions: _actions,
        selection: _selection,
        card: _card,
      );

  List<Widget> _filters(ItemListProvider provider, double width) {
    const yesNo = {'true': 'Yes', 'false': 'No'};
    Widget choice(
      String key,
      String label, {
      Map<String, String> choices = yesNo,
      String hint = 'All',
    }) => ErpChoiceField(
      label: label,
      hint: hint,
      choices: choices,
      value: provider.filter(key),
      isDense: true,
      width: width,
      onChanged: (value) => provider.setFilter(key, value),
    );

    return [
      ErpPickerField(
        picker: provider.options.categories,
        search: _categorySearch,
        label: 'Category',
        hint: 'All Categories',
        icon: Icons.category_outlined,
        isDense: true,
        width: width,
        selectedId: provider.filter(ItemListProvider.categoryFilter),
        known: _category,
        onChanged: (id) {
          _category = provider.options.categories.byId(id);
          _subCategorySearch.clear();
          provider.setFilter(ItemListProvider.categoryFilter, id);
        },
      ),
      ErpPickerField(
        picker: provider.options.subCategories,
        search: _subCategorySearch,
        label: 'Sub Category',
        hint: 'All Sub Categories',
        icon: Icons.account_tree_outlined,
        isDense: true,
        width: width,
        enabled: provider.filter(ItemListProvider.categoryFilter) != null,
        disabledHint: 'Choose a category first',
        selectedId: provider.filter(ItemListProvider.subCategoryFilter),
        known: _subCategory,
        onChanged: (id) {
          _subCategory = provider.options.subCategories.byId(id);
          provider.setFilter(ItemListProvider.subCategoryFilter, id);
        },
      ),
      choice(
        ItemListProvider.activeFilter,
        'Status',
        choices: const {'true': 'Active', 'false': 'Inactive'},
        hint: 'All Statuses',
      ),
      choice(ItemListProvider.stockFilter, 'Stock Item'),
      choice(ItemListProvider.serviceFilter, 'Is Service'),
      choice(ItemListProvider.producibleFilter, 'Is Producible'),
      choice(ItemListProvider.toolFilter, 'Is Tool'),
    ];
  }

  Widget _card(ItemListProvider provider, InventoryItem row) {
    final selecting = provider.isSelectionMode;
    void toggle() => provider.toggleSelection(row.id);

    return SelectableListItem(
      isSelectionMode: selecting,
      isSelected: provider.isSelected(row.id),
      onLongPress: !selecting && provider.canEdit
          ? () => provider.enterSelectionMode(row.id)
          : null,
      onTap: () => _open(row.id),
      onToggleSelected: toggle,
      onRangeSelect: () =>
          provider.selectRangeTo(provider.list.items, row, idOf: (i) => i.id),
      child: InventoryItemCard(
        item: row,
        // The row insets itself.
        margin: const EdgeInsets.symmetric(vertical: 6),
        subtitle: [
          row.categoryName,
          row.subCategoryName,
        ].where((name) => name.isNotEmpty).join(' › '),
        moreDetails: [
          if (row.brand.isNotEmpty) CardDetail('Brand', row.brand),
          if (row.manufacturer.isNotEmpty) CardDetail('Mfg', row.manufacturer),
        ],
        // While selecting, the row takes the tap: it knows the modifier keys.
        onTap: selecting ? null : () => _open(row.id),
        actions: [
          if (!selecting) ...[
            if (provider.canViewHistory)
              (
                icon: Icons.history_rounded,
                label: 'View History',
                onTap: () => _history(row),
              ),
            if (provider.canEdit)
              (
                icon: Icons.copy_rounded,
                label: 'Clone',
                onTap: () => _clone(row),
              ),
            if (row.subCategoryId.isNotEmpty)
              (
                icon: Icons.account_tree_outlined,
                label: 'View Sub Category',
                onTap: () => _openSubCategory(row.subCategoryId),
              ),
            if (provider.canDelete && row.isActive)
              (
                icon: Icons.delete_outline_rounded,
                label: 'Delete',
                onTap: () => _delete(row),
              ),
          ],
        ],
      ),
    );
  }
}
