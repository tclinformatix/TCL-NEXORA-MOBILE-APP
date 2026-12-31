import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_category_models.dart';
import '../../models/inventoryManagement/item_sub_category_models.dart';
import '../../models/permission_models.dart';
import '../../providers/common/paged_list.dart';
import '../../providers/inventoryManagementProviders/item_category_details_provider.dart';
import '../../providers/inventoryManagementProviders/item_category_options.dart';
import '../../repositories/inventoryManagementRepositories/item_category_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_tabbed_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/general/show_toast_message.dart';
import 'item_category_screen.dart' show itemCategoryStatus;
import 'modals/item_category_modals.dart';

/// One item category, with the sub-categories and items under it.
class ItemCategoryDetailsScreen extends StatelessWidget {
  final String id;

  const ItemCategoryDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => ItemCategoryDetailsProvider(
      repository: context.read<ItemCategoryRepository>(),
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

  /// The sub-category and item pages are not in the app yet.
  void _notYet(String page) => CustomToast.showToast(
    'The $page page is not in the app yet.',
    type: ToastType.info,
  );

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
        _listTab<ItemSubCategory>(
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
          onCreate: () => _notYet('Item Sub Category'),
        ),
        _listTab<InventoryItem>(
          key: 'items',
          title: 'Items',
          icon: Icons.inventory_2_outlined,
          list: provider.items,
          search: _itemSearch,
          searching: provider.itemSearch != null,
          searchHint: 'Search by name or SKU...',
          emptyText: 'No Items Found.',
          card: _itemCard,
          create: provider.canEdit ? 'Create Item' : null,
          onCreate: () => _notYet('Item'),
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
    final status = itemCategoryStatus(record.isActive);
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

  /// A tab of rows read a page at a time, under its own search box. [create]
  /// names its button; null shows none.
  ErpRecordTab _listTab<T>({
    required String key,
    required String title,
    required IconData icon,
    required PagedList<T> list,
    required TextEditingController search,
    required bool searching,
    required String searchHint,
    required String emptyText,
    required Widget Function(T row) card,
    required String? create,
    required VoidCallback onCreate,
  }) => ErpRecordTab(
    key: key,
    title: title,
    icon: icon,
    paged: list,
    header: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: ValueListenableBuilder(
        valueListenable: search,
        builder: (context, value, _) => CustomTextFormField(
          controller: search,
          hint: searchHint,
          prefixIcon: const Icon(Icons.search_rounded),
          suffix: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: search.clear,
                  icon: const Icon(Icons.close_rounded),
                ),
          maxLines: 1,
        ),
      ),
    ),
    sliver: _rows(
      list,
      icon: icon,
      emptyText: searching ? 'Nothing matches this search.' : emptyText,
      card: card,
    ),
    fab: create == null
        ? null
        : erpFab([
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: create,
              onPressed: onCreate,
            ),
          ]),
  );

  Widget _rows<T>(
    PagedList<T> list, {
    required IconData icon,
    required String emptyText,
    required Widget Function(T row) card,
  }) {
    // Rows already read stay on screen while they are read again.
    if (list.items.isEmpty) {
      return erpCentredSliver(switch (list.status) {
        DataUiStatus.error => ErpMessage(
          icon: Icons.error_outline_rounded,
          text: list.error ?? 'Something went wrong.',
          onRetry: list.refresh,
        ),
        DataUiStatus.empty ||
        DataUiStatus.loaded => ErpMessage(icon: icon, text: emptyText),
        _ => const CircularProgressIndicator(),
      });
    }
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.only(top: 8),
          sliver: SliverList.builder(
            itemCount: list.items.length,
            itemBuilder: (context, index) => card(list.items[index]),
          ),
        ),
        PagedListFooter(list: list),
      ],
    );
  }

  Widget _subCategoryCard(ItemSubCategory row) => ErpCard(
    tag: row.code,
    title: row.name,
    details: [CardDetail('Items', '${row.itemCount}')],
    onTap: () => _notYet('Item Sub Category'),
  );

  Widget _itemCard(InventoryItem item) => ErpCard(
    tag: item.sku,
    title: item.name,
    subtitle: item.subCategoryName,
    status: itemCategoryStatus(item.isActive),
    details: [
      CardDetail('Base UoM', erpOrDash(item.baseUom)),
      CardDetail('Type', erpOrDash(item.kinds.join(', '))),
      CardDetail(
        'Min / Reorder',
        '${erpQuantity(item.minStockLevel)} / '
            '${erpQuantity(item.reorderQty)}',
      ),
      CardDetail('Batch / Serial', erpOrDash(item.tracking.join(', '))),
    ],
    onTap: () => _notYet('Item'),
  );
}
