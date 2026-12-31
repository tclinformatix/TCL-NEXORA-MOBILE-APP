import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/common/erp_utils_models.dart';
import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_category_models.dart';
import '../../models/inventoryManagement/item_sub_category_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/item_category_details_provider.dart';
import '../../providers/inventoryManagementProviders/item_category_options.dart';
import '../../providers/inventoryManagementProviders/item_sub_category_options.dart';
import '../../repositories/inventoryManagementRepositories/item_category_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/cards/inventory_item_card.dart';
import '../../widgets/erp/erp_paged_record_tab.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_tabbed_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'item_screen.dart' show openItem;
import 'modals/item_modals.dart';
import 'item_sub_category_screen.dart' show openItemSubCategory;
import 'modals/item_category_modals.dart';
import 'modals/item_sub_category_modals.dart';

/// One item category, with the sub-categories and items under it.
class ItemCategoryDetailsScreen extends StatelessWidget {
  final String id;

  const ItemCategoryDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => ItemCategoryDetailsProvider(
      repository: context.read<ItemCategoryRepository>(),
      subCategoryRepository: context.read<ItemSubCategoryRepository>(),
      id: id,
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
  late final ItemCategoryDetailsProvider _provider = context
      .read<ItemCategoryDetailsProvider>();

  late final _subSearch = DebouncedSearchController(
    (q) => _provider.searchSubCategories(q),
  );
  late final _itemSearch = DebouncedSearchController(
    (q) => _provider.searchItems(q),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _subSearch.dispose();
    _itemSearch.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.load();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _edit(ItemCategory record) => showErpSheet<void>(
    context,
    ItemCategoryFormModal(
      record: record,
      valuationMethods: _provider.valuationMethods,
      options: ItemCategoryOptions(
        _provider.repository,
        companyId: record.companyId,
      ),
      onSave: _provider.update,
    ),
  );

  Future<void> _delete(ItemCategory record) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Item Category',
      subtitle: 'Are you sure you want to delete "${record.name}"?',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete()) _back();
  }

  void _history(ItemCategory record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.itemCategoryHistoryById(record.id),
    title: 'Item Category History',
    name: record.name,
  );

  Future<void> _openSubCategory(String id) async {
    await openItemSubCategory(id);
    // It may have been renamed or deleted there.
    if (mounted) await _provider.load();
  }

  Future<void> _createSubCategory(ItemCategory record) async {
    ItemSubCategory? created;
    await showErpSheet<void>(
      context,
      ItemSubCategoryFormModal(
        options: ItemSubCategoryOptions(
          _provider.subCategoryRepository,
          companyId: record.companyId,
        ),
        initialCategory: ErpOption(
          id: record.id,
          label: '${record.name} (${record.code})',
        ),
        onSave: (name, categoryId) async {
          created = await _provider.createSubCategory(
            categoryId: categoryId!,
            name: name,
          );
          return created != null;
        },
      ),
    );
    // As on the web, the new sub-category opens.
    final id = created?.id;
    if (id != null && id.isNotEmpty && mounted) await _openSubCategory(id);
  }

  Future<void> _openItem(String id) async {
    await openItem(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.load();
  }

  Future<void> _createItem(ItemCategory record) async {
    final created = await showCreateItem(
      context,
      companyId: record.companyId,
      category: ErpOption(
        id: record.id,
        label: '${record.name} (${record.code})',
      ),
    );
    if (created == null || !mounted) return;
    // As on the web, the new item opens.
    await _openItem(created.id);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ItemCategoryDetailsProvider>();
    final record = provider.record;

    return ErpTabbedRecordPage(
      fallbackTitle: 'Item Category',
      title: record?.name,
      subtitle: record?.code,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.itemCategory,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      tabCount: 3,
      tabs: () => [
        ErpRecordTab(
          key: 'overview',
          title: 'Overview',
          icon: Icons.info_outline_rounded,
          sliver: erpCardsSliver(_cards(record!)),
          fab: _overviewFab(provider, record),
        ),
        erpPagedRecordTab<ItemSubCategory>(
          key: 'subcategories',
          title: 'Subcategories',
          icon: Icons.account_tree_outlined,
          list: provider.subCategories,
          search: _subSearch,
          searching: provider.subCategorySearch != null,
          searchHint: 'Search by name or code...',
          emptyText: 'No Item Subcategories Found.',
          card: _subCategoryCard,
          create: provider.canEdit ? 'Create Subcategory' : null,
          onCreate: () => _createSubCategory(record),
        ),
        erpPagedRecordTab<InventoryItem>(
          key: 'items',
          title: 'Items',
          icon: Icons.inventory_2_outlined,
          list: provider.items,
          search: _itemSearch,
          searching: provider.itemSearch != null,
          searchHint: 'Search by name or SKU...',
          emptyText: 'No Items Found.',
          card: (item) =>
              InventoryItemCard(item: item, onTap: () => _openItem(item.id)),
          create: provider.canEdit ? 'Create Item' : null,
          onCreate: () => _createItem(record),
        ),
      ],
    );
  }

  Widget? _overviewFab(
    ItemCategoryDetailsProvider provider,
    ItemCategory record,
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
        icon: Icons.edit_outlined,
        color: AppTheme.primaryColor,
        tooltip: 'Edit Category',
        onPressed: () => _edit(record),
      ),
    if (provider.canDelete)
      ActionButton(
        icon: Icons.delete_outline_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Delete Category',
        onPressed: () => _delete(record),
      ),
  ]);

  List<Widget> _cards(ItemCategory record) {
    final status = erpActiveStatus(record.isActive);
    return [
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.category_outlined,
        color: AppTheme.secondaryColor,
        title: 'Category Specifications',
        rows: [
          InfoRow(
            icon: Icons.tag_rounded,
            label: 'Category Code',
            value: erpOrDash(record.code),
          ),
          InfoRow(
            icon: Icons.label_outline_rounded,
            label: 'Category Name',
            value: erpOrDash(record.name),
          ),
          InfoRow(
            icon: Icons.business_outlined,
            label: 'Company',
            value: erpOrDash(record.companyName),
          ),
          InfoRow(
            icon: Icons.account_tree_outlined,
            label: 'Parent Category',
            value: erpOrDash(record.parentName),
          ),
          InfoRow(
            icon: Icons.calculate_outlined,
            label: 'Valuation Method',
            value: erpOrDash(record.valuationLabel),
          ),
          InfoRow(
            icon: Icons.low_priority_rounded,
            label: 'Category Priority',
            value: '${record.priority}',
          ),
          InfoRow(
            icon: Icons.toggle_on_outlined,
            label: 'Status',
            valueWidget: erpChipValue(status.label, status.color),
          ),
          InfoRow(
            icon: Icons.subdirectory_arrow_right_rounded,
            label: 'Children Count',
            value: '${record.childrenCount}',
          ),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.account_balance_outlined,
        color: Colors.teal,
        title: 'Ledger Accounts',
        rows: [
          for (final account in CategoryAccount.values)
            InfoRow(
              icon: Icons.account_balance_wallet_outlined,
              label: account.label,
              value: erpOrDash(record.accountName(account)),
            ),
        ],
      ),
    ];
  }

  Widget _subCategoryCard(ItemSubCategory row) => ErpCard(
    tag: row.code,
    title: row.name,
    details: [CardDetail('Items', '${row.itemCount}')],
    onTap: () => _openSubCategory(row.id),
  );
}
