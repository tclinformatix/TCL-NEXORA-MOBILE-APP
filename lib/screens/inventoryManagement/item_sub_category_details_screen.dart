import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/common/erp_utils_models.dart';
import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_sub_category_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/item_sub_category_details_provider.dart';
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
import 'item_category_screen.dart' show openItemCategory;
import 'item_screen.dart' show openItem;
import 'modals/item_modals.dart';
import 'modals/item_sub_category_modals.dart';

/// One item sub-category, with the items under it.
class ItemSubCategoryDetailsScreen extends StatelessWidget {
  final String id;

  const ItemSubCategoryDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => ItemSubCategoryDetailsProvider(
      repository: context.read<ItemSubCategoryRepository>(),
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
  late final ItemSubCategoryDetailsProvider _provider = context
      .read<ItemSubCategoryDetailsProvider>();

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

  Future<void> _openCategory(String id) async {
    await openItemCategory(id);
    // It may have been renamed there.
    if (mounted) await _provider.load();
  }

  Future<void> _edit(ItemSubCategory record) => showErpSheet<void>(
    context,
    ItemSubCategoryFormModal(
      record: record,
      onSave: (name, _) => _provider.rename(name),
    ),
  );

  Future<void> _delete(ItemSubCategory record) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Item Subcategory',
      subtitle: 'Are you sure you want to delete "${record.name}"?',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete()) _back();
  }

  void _history(ItemSubCategory record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.itemSubCategoryHistoryById(record.id),
    title: 'Item Subcategory History',
    name: record.name,
  );

  Future<void> _openItem(String id) async {
    await openItem(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.load();
  }

  Future<void> _createItem(ItemSubCategory record) async {
    final created = await showCreateItem(
      context,
      companyId: record.companyId,
      category: ErpOption(
        id: record.categoryId,
        label: '${record.categoryName} (${record.categoryCode})',
      ),
      subCategory: ErpOption(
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
    final provider = context.watch<ItemSubCategoryDetailsProvider>();
    final record = provider.record;

    return ErpTabbedRecordPage(
      fallbackTitle: 'Item Sub Category',
      title: record?.name,
      subtitle: record?.code,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.itemSubCategory,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      tabCount: 2,
      tabs: () => [
        ErpRecordTab(
          key: 'overview',
          title: 'Overview',
          icon: Icons.info_outline_rounded,
          sliver: erpCardsSliver([_specifications(record!)]),
          fab: _overviewFab(provider, record),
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
          create: provider.canCreateItem ? 'Create Item' : null,
          onCreate: () => _createItem(record),
        ),
      ],
    );
  }

  Widget? _overviewFab(
    ItemSubCategoryDetailsProvider provider,
    ItemSubCategory record,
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
        tooltip: 'Edit Subcategory',
        onPressed: () => _edit(record),
      ),
    if (provider.canDelete)
      ActionButton(
        icon: Icons.delete_outline_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Delete Subcategory',
        onPressed: () => _delete(record),
      ),
  ]);

  Widget _specifications(ItemSubCategory record) => InfoCardDetailed(
    margin: erpCardMargin,
    icon: Icons.account_tree_outlined,
    color: AppTheme.secondaryColor,
    title: 'Subcategory Specifications',
    rows: [
      InfoRow(
        icon: Icons.label_outline_rounded,
        label: 'Subcategory Name',
        value: erpOrDash(record.name),
      ),
      InfoRow(
        icon: Icons.tag_rounded,
        label: 'Code',
        value: erpOrDash(record.code),
      ),
      InfoRow(
        icon: Icons.category_outlined,
        label: 'Category Name',
        value: erpOrDash(record.categoryName),
      ),
      InfoRow(
        icon: Icons.qr_code_rounded,
        label: 'Category Code',
        value: record.categoryId.isEmpty
            ? erpOrDash(record.categoryCode)
            : null,
        valueWidget: record.categoryId.isEmpty
            ? null
            : erpLinkValue(
                erpOrDash(record.categoryCode),
                tooltip: 'View Category',
                onTap: () => _openCategory(record.categoryId),
              ),
      ),
      InfoRow(
        icon: Icons.business_outlined,
        label: 'Company',
        value: erpOrDash(record.companyName),
      ),
      InfoRow(
        icon: Icons.inventory_2_outlined,
        label: 'Items Count',
        value: '${record.itemCount}',
      ),
    ],
  );
}
