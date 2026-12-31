import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/inventoryManagement/item_models.dart';
import '../../models/inventoryManagement/uom_conversion_models.dart';
import '../../models/inventoryManagement/uom_models.dart';
import '../../models/permission_models.dart';
import '../../providers/inventoryManagementProviders/item_details_provider.dart';
import '../../providers/inventoryManagementProviders/item_options.dart';
import '../../providers/inventoryManagementProviders/uom_conversion_list_provider.dart';
import '../../providers/inventoryManagementProviders/uom_conversion_options.dart';
import '../../providers/inventoryManagementProviders/uom_list_provider.dart';
import '../../repositories/common/report_file_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_repository.dart';
import '../../repositories/inventoryManagementRepositories/uom_conversion_repository.dart';
import '../../repositories/inventoryManagementRepositories/uom_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_status_colors.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/cards/unit_cards.dart';
import '../../widgets/charts/app_charts.dart';
import '../../widgets/erp/erp_paged_record_tab.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_tabbed_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'item_category_screen.dart' show openItemCategory;
import 'item_sub_category_screen.dart' show openItemSubCategory;
import 'modals/item_modals.dart';
import 'modals/uom_conversion_modals.dart';
import 'modals/uom_modals.dart';
import 'uom_conversion_screen.dart' show openUomConversion;
import 'uom_screen.dart' show openUom;

/// One item, with its stock, its suppliers and the company's units.
class ItemDetailsScreen extends StatelessWidget {
  final String id;

  const ItemDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        ItemDetailsProvider(repository: context.read<ItemRepository>(), id: id),
    child: const _DetailsPage(),
  );
}

class _DetailsPage extends StatefulWidget {
  const _DetailsPage();

  @override
  State<_DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<_DetailsPage> {
  late final ItemDetailsProvider _provider = context
      .read<ItemDetailsProvider>();

  late final _supplierSearch = DebouncedSearchController(
    (q) => _provider.searchSuppliers(q),
  );
  late final _unitSearch = DebouncedSearchController(
    (q) async => _units?.search(q),
  );

  /// The lists of the company's units and conversions, as their own pages read
  /// them. Made once the item's company is known.
  UomListProvider? _units;
  UomConversionListProvider? _rules;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _supplierSearch.dispose();
    _unitSearch.dispose();
    _units?.dispose();
    _rules?.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.load();
    if (!mounted || _provider.record == null) return;
    await Future.wait([_loadUnits(), _loadConversions()]);
  }

  Future<void> _loadUnits() async {
    if (!_provider.canViewUnits) return;
    var units = _units;
    if (units == null) {
      units = UomListProvider(
        context.read<UomRepository>(),
        reports: context.read<ReportFileRepository>(),
      )..companyId = _provider.record!.companyId;
      setState(() => _units = units);
    }
    await units.checkPermissions(context);
    await units.fetch();
  }

  Future<void> _loadConversions() async {
    if (!_provider.canViewConversions) return;
    final company = _provider.record!.companyId;
    var rules = _rules;
    if (rules == null) {
      rules = UomConversionListProvider(context.read<UomConversionRepository>())
        ..companyId = company;
      setState(() => _rules = rules);
    }
    await rules.checkPermissions(context);
    // The form's choices.
    await rules.loadUtils();
    rules.companyId = company;
    await rules.fetch();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Item ──────────────────────────────────────────────────────────────────

  Future<void> _openCategory(String id) async {
    await openItemCategory(id);
    // It may have been renamed there.
    if (mounted) await _provider.load();
  }

  Future<void> _openSubCategory(String id) async {
    await openItemSubCategory(id);
    if (mounted) await _provider.load();
  }

  Future<void> _edit(ItemDetail record) =>
      showEditItem(context, record: record, onSave: _provider.update);

  Future<void> _delete(ItemDetail record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Delete Item',
      subtitle:
          'Are you sure you want to delete "${record.name}"? It is kept, '
          'marked inactive.',
      confirmLabel: 'Delete',
      icon: Icons.delete_outline_rounded,
      color: AppTheme.dangerColor,
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete()) _back();
  }

  void _history(ItemDetail record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.itemHistoryById(record.id),
    title: 'Item History',
    name: record.name,
  );

  // ── Suppliers ─────────────────────────────────────────────────────────────

  Future<void> _linkSupplier(ItemDetail record) {
    final options = ItemOptions(
      _provider.repository,
      companyId: record.companyId,
    );
    return showErpSheet<void>(
      context,
      ItemSupplierFormModal(
        options: options,
        suppliers: options.suppliers,
        onSave: (supplier, draft) => _provider.linkSupplier(supplier!, draft),
      ),
    );
  }

  Future<void> _editSupplier(ItemSupplier link) => showErpSheet<void>(
    context,
    ItemSupplierFormModal(
      link: link,
      onSave: (_, draft) => _provider.updateSupplier(link.id, draft),
    ),
  );

  Future<void> _unlinkSupplier(ItemSupplier link) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Remove Supplier',
      subtitle: 'Are you sure you want to remove "${link.supplierName}"?',
    );
    if (confirmed && mounted) await _provider.unlinkSupplier(link);
  }

  // ── Units ─────────────────────────────────────────────────────────────────

  Future<void> _openUnit(String id) async {
    await openUom(id);
    if (mounted) await _units?.fetch(silent: true);
  }

  Future<void> _createUnit(UomListProvider units) async {
    UomRow? created;
    await showErpSheet<void>(
      context,
      UomFormModal(
        onSave: (draft) async {
          created = await units.create(draft);
          return created != null;
        },
      ),
    );
    // As on the web, the new unit opens.
    final id = created?.id;
    if (id != null && id.isNotEmpty && mounted) await _openUnit(id);
  }

  Future<void> _deleteUnit(UomListProvider units, UomRow row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete UOM',
      subtitle: 'Are you sure you want to delete "${row.name}"?',
    );
    if (confirmed && mounted) await units.delete(row.id);
  }

  Future<void> _openRule(String id) async {
    await openUomConversion(id);
    if (mounted) await _rules?.fetch(silent: true);
  }

  Future<void> _createRule(UomConversionListProvider rules) async {
    UomConversion? created;
    await showErpSheet<void>(
      context,
      UomConversionFormModal(
        choices: rules.conversionChoices,
        options: UomConversionOptions(
          rules.repository,
          companyId: rules.companyId,
        ),
        onSave: (draft, from, to) async {
          created = await rules.create(
            fromId: from!.id,
            toId: to!.id,
            draft: draft,
          );
          return created != null;
        },
      ),
    );
    final id = created?.id;
    if (id != null && id.isNotEmpty && mounted) await _openRule(id);
  }

  Future<void> _deleteRule(
    UomConversionListProvider rules,
    UomConversion row,
  ) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete UOM Conversion',
      subtitle:
          'Are you sure you want to delete the conversion from '
          '"${row.fromName}" to "${row.toName}"?',
    );
    if (confirmed && mounted) await rules.delete(row.id);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ItemDetailsProvider>();

    return ListenableBuilder(
      listenable: Listenable.merge([_units, _rules]),
      builder: (context, _) => _page(provider),
    );
  }

  Widget _page(ItemDetailsProvider provider) {
    final record = provider.record;
    // Which tabs there are depends on the item, so an edit that changes them
    // builds the page's tabs anew.
    final shown = [
      'overview',
      if (provider.showsStock) 'stock',
      'suppliers',
      if (provider.canViewUnits) 'units',
      if (provider.canViewConversions) 'conversions',
      if (provider.showsSerials) 'serials',
      if (provider.showsBatches) 'batches',
    ];

    return ErpTabbedRecordPage(
      key: ValueKey(record == null ? '' : shown.join()),
      fallbackTitle: 'Item',
      title: record?.name,
      subtitle: record == null ? null : 'SKU: ${record.sku}',
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.item,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: _refresh,
      onRefresh: _refresh,
      onBack: _back,
      tabCount: shown.length,
      tabs: () => [
        for (final tab in shown)
          switch (tab) {
            'overview' => ErpRecordTab(
              key: tab,
              title: 'Overview',
              icon: Icons.info_outline_rounded,
              sliver: erpCardsSliver(_cards(provider, record!)),
              fab: _overviewFab(provider, record),
            ),
            'stock' => ErpRecordTab(
              key: tab,
              title: 'Stock',
              icon: Icons.warehouse_outlined,
              sliver: _stock(provider),
            ),
            'suppliers' => _suppliersTab(provider, record!),
            'units' => _unitsTab(),
            'conversions' => _conversionsTab(),
            'serials' => _missingTab(
              tab,
              'Serial Numbers',
              Icons.qr_code_2_rounded,
              'Serial',
            ),
            _ => _missingTab(tab, 'Batches', Icons.layers_outlined, 'Batch'),
          },
      ],
    );
  }

  /// A tab of the web's whose page is not in the app yet.
  ErpRecordTab _missingTab(
    String key,
    String title,
    IconData icon,
    String page,
  ) => ErpRecordTab(
    key: key,
    title: title,
    icon: icon,
    sliver: erpCentredSliver(
      ErpMessage(icon: icon, text: 'The $page page is not in the app yet.'),
    ),
  );

  Widget? _overviewFab(ItemDetailsProvider provider, ItemDetail record) =>
      erpFab([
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
            tooltip: 'Edit Item',
            onPressed: () => _edit(record),
          ),
        if (provider.canDelete && record.isActive)
          ActionButton(
            icon: Icons.delete_outline_rounded,
            color: AppTheme.dangerColor,
            tooltip: 'Delete Item',
            onPressed: () => _delete(record),
          ),
      ]);

  // ── Overview ──────────────────────────────────────────────────────────────

  Widget _card(String title, IconData icon, List<Widget> rows) =>
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: icon,
        color: AppTheme.secondaryColor,
        title: title,
        rows: rows,
      );

  InfoRow _row(IconData icon, String label, String? value) =>
      InfoRow(icon: icon, label: label, value: erpOrDash(value));

  /// A value that leads to the record it names, when its id is known.
  InfoRow _linked(
    IconData icon,
    String label,
    String value, {
    required String tooltip,
    required VoidCallback? onTap,
  }) => InfoRow(
    icon: icon,
    label: label,
    value: onTap == null ? erpOrDash(value) : null,
    valueWidget: onTap == null
        ? null
        : erpLinkValue(erpOrDash(value), tooltip: tooltip, onTap: onTap),
  );

  InfoRow _account(String label, ItemAccount? account) => _linked(
    Icons.account_balance_outlined,
    label,
    account == null
        ? ''
        : account.code.isEmpty
        ? account.name
        : '${account.name} (${account.code})',
    tooltip: 'Open in Financial Reports',
    onTap: account == null ? null : () => erpPageNotInApp('Financial Reports'),
  );

  List<Widget> _cards(ItemDetailsProvider provider, ItemDetail record) {
    final status = erpActiveStatus(record.isActive);
    final types = [
      if (record.isStockItem) 'Stock Item',
      if (record.isService) 'Service',
      if (record.isProducible) 'Producible',
      if (record.isTool) 'Tool',
      if (record.isBatchTracked) 'Batch Tracked',
      if (record.isSerialTracked) 'Serial Tracked',
    ];
    final valuation = record.valuationMethod;

    return [
      _card('Item Specifications', Icons.inventory_2_outlined, [
        _row(Icons.label_outline_rounded, 'Item Name', record.name),
        _row(Icons.tag_rounded, 'SKU', record.sku),
        InfoRow(
          icon: Icons.toggle_on_outlined,
          label: 'Status',
          valueWidget: erpChipValue(status.label, status.color),
        ),
        _row(Icons.style_outlined, 'Type', types.join(', ')),
        _linked(
          Icons.category_outlined,
          'Category',
          record.categoryName,
          tooltip: 'View Category',
          onTap: record.categoryId.isEmpty
              ? null
              : () => _openCategory(record.categoryId),
        ),
        _linked(
          Icons.account_tree_outlined,
          'Sub Category',
          record.subCategoryName,
          tooltip: 'View Sub Category',
          onTap: record.subCategoryId.isEmpty
              ? null
              : () => _openSubCategory(record.subCategoryId),
        ),
        _row(Icons.business_outlined, 'Company', record.companyName),
      ]),
      _card('Units & Stock Control', Icons.straighten_rounded, [
        _row(Icons.straighten_rounded, 'Base UoM', record.baseUom?.label),
        _row(
          Icons.shopping_cart_outlined,
          'Purchase UoM',
          record.purchaseUom?.label,
        ),
        _row(Icons.sell_outlined, 'Sale UoM', record.saleUom?.label),
        _row(
          Icons.vertical_align_bottom_rounded,
          'Min Stock Level',
          erpQuantity(record.minStockLevel),
        ),
        _row(
          Icons.replay_rounded,
          'Reorder Quantity',
          erpQuantity(record.reorderQty),
        ),
        _row(
          Icons.calculate_outlined,
          'Valuation Method Override',
          valuation == null
              ? 'System Default'
              : erpChoiceLabel(provider.valuationMethods, valuation),
        ),
        _row(
          Icons.local_shipping_outlined,
          'Preferred Supplier',
          record.preferredSupplierName,
        ),
      ]),
      _card('Accounting', Icons.account_balance_outlined, [
        _account('Inventory Account', record.inventoryAccount),
        _account('COGS Account', record.cogsAccount),
        _account('Adjustment Account', record.adjustmentAccount),
      ]),
      _card('Catalogue Details', Icons.sell_outlined, [
        _row(Icons.qr_code_rounded, 'Barcode', record.barcode),
        _row(Icons.branding_watermark_outlined, 'Brand', record.brand),
        _row(Icons.factory_outlined, 'Manufacturer', record.manufacturer),
        _row(Icons.public_rounded, 'HS Code', record.hsCode),
        _row(Icons.scale_outlined, 'Weight', record.weight),
        _row(Icons.aspect_ratio_rounded, 'L x W x H', record.dimensions),
      ]),
      if (record.description.isNotEmpty)
        ErpTextCard(
          title: 'Description',
          icon: Icons.notes_rounded,
          text: record.description,
        ),
      if (record.specification.isNotEmpty)
        ErpTextCard(
          title: 'Specification',
          icon: Icons.fact_check_outlined,
          text: record.specification,
        ),
    ];
  }

  // ── Stock ─────────────────────────────────────────────────────────────────

  static StatusTone _tone(String status) => switch (status) {
    ItemStockBalance.available => StatusTone.success,
    ItemStockBalance.quarantine => StatusTone.warning,
    ItemStockBalance.rejected => StatusTone.danger,
    _ => StatusTone.neutral,
  };

  Widget _stock(ItemDetailsProvider provider) {
    switch (provider.stockStatus) {
      case DataUiStatus.initial || DataUiStatus.loading
          when provider.stock.balances.isEmpty:
        return erpCentredSliver(const CircularProgressIndicator());
      case DataUiStatus.error:
        return erpCentredSliver(
          ErpMessage(
            icon: Icons.error_outline_rounded,
            text: provider.stockError!,
            onRetry: provider.loadStock,
          ),
        );
      default:
    }
    final stock = provider.stock;
    final balances = stock.balances;

    return erpCardsSliver([
      _card('Stock Position', Icons.warehouse_outlined, [
        _row(Icons.inventory_2_outlined, 'On Hand', erpAmount(stock.onHand)),
        _row(
          Icons.check_circle_outline_rounded,
          'Available (ATP)',
          erpAmount(stock.availableToPromise),
        ),
        _row(Icons.lock_outline_rounded, 'Reserved', erpAmount(stock.reserved)),
        _row(
          Icons.hourglass_empty_rounded,
          'Quarantine',
          erpAmount(stock.quantityIn(ItemStockBalance.quarantine)),
        ),
        _row(
          Icons.cancel_outlined,
          'Rejected',
          erpAmount(stock.quantityIn(ItemStockBalance.rejected)),
        ),
        _row(
          Icons.account_balance_wallet_outlined,
          'Total Value',
          erpQuantity(stock.value),
        ),
        _row(Icons.place_outlined, 'Locations', '${balances.length}'),
      ]),
      if (stock.value > 0)
        _card('Value by Status', Icons.donut_large_rounded, [
          AppDonutChart(
            data: [
              for (final status in const [
                ItemStockBalance.available,
                ItemStockBalance.quarantine,
                ItemStockBalance.rejected,
              ])
                ChartDataPoint(
                  name: ItemStockBalance(id: '', status: status).statusLabel,
                  value: stock.valueIn(status),
                  color: AppStatusColors.base(_tone(status)),
                ),
            ],
            fallbackColor: AppTheme.primaryColor,
            valueFormatter: (value) => erpQuantity(value.toDouble()),
          ),
        ]),
      if (balances.isEmpty)
        const ErpMessage(
          icon: Icons.location_off_outlined,
          text: 'This item is not currently stocked in any warehouse.',
        ),
      for (final balance in balances)
        ErpCard(
          title: balance.warehouseName,
          subtitle: balance.place,
          status: (
            label: balance.statusLabel,
            color: AppStatusColors.base(_tone(balance.status)),
          ),
          details: [
            CardDetail('On Hand', erpAmount(balance.quantity)),
            CardDetail('Value', erpQuantity(balance.value)),
          ],
          onTap: () => erpPageNotInApp('Stock Balance'),
        ),
    ]);
  }

  // ── Tabs of rows ──────────────────────────────────────────────────────────

  ErpRecordTab _suppliersTab(ItemDetailsProvider provider, ItemDetail record) =>
      erpPagedRecordTab<ItemSupplier>(
        key: 'suppliers',
        title: 'Suppliers',
        icon: Icons.local_shipping_outlined,
        list: provider.suppliers,
        search: _supplierSearch,
        searching: provider.supplierSearch != null,
        searchHint: 'Search by supplier, item or SKU...',
        emptyText: 'No suppliers linked to this item.',
        card: (link) => _supplierCard(provider, link),
        create: provider.canEdit ? 'Link Supplier' : null,
        onCreate: () => _linkSupplier(record),
      );

  Widget _supplierCard(ItemDetailsProvider provider, ItemSupplier link) =>
      ErpCard(
        title: link.supplierName,
        status: link.isPreferred
            ? (
                label: 'Preferred',
                color: AppStatusColors.base(StatusTone.warning),
              )
            : null,
        details: [
          CardDetail('Supplier SKU', erpOrDash(link.supplierSku)),
          CardDetail(
            'Last Price',
            link.lastPurchasePrice?.toStringAsFixed(2) ?? '—',
          ),
          CardDetail('Lead Time (Days)', '${link.leadTimeDays ?? '—'}'),
        ],
        onTap: provider.canEdit ? () => _editSupplier(link) : null,
        actions: [
          if (provider.canEdit && !link.isPreferred)
            (
              icon: Icons.star_outline_rounded,
              label: 'Set as Preferred',
              onTap: () => provider.preferSupplier(link),
            ),
          if (provider.canEdit)
            (
              icon: Icons.edit_outlined,
              label: 'Edit',
              onTap: () => _editSupplier(link),
            ),
          if (provider.canDelete)
            (
              icon: Icons.delete_outline_rounded,
              label: 'Remove Supplier',
              onTap: () => _unlinkSupplier(link),
            ),
        ],
      );

  ErpRecordTab _waitingTab(String key, String title, IconData icon) =>
      ErpRecordTab(
        key: key,
        title: title,
        icon: icon,
        sliver: erpCentredSliver(const CircularProgressIndicator()),
      );

  ErpRecordTab _unitsTab() {
    final units = _units;
    const icon = Icons.straighten_rounded;
    if (units == null) return _waitingTab('units', 'Units', icon);
    return erpPagedRecordTab<UomRow>(
      key: 'units',
      title: 'Units',
      icon: icon,
      list: units.list,
      search: _unitSearch,
      searching: units.searchQuery != null,
      searchHint: 'Search by name or symbol...',
      emptyText: 'No UOMs Found.',
      card: (row) => UomCard(
        unit: row,
        onTap: () => _openUnit(row.id),
        onHistory: units.canViewHistory
            ? () => showErpHistory(
                context,
                repository: units.repository,
                endpoint: ApiEndpoints.uomHistoryById(row.id),
                title: 'UOM History',
                name: row.name,
              )
            : null,
        onDelete: units.canDelete ? () => _deleteUnit(units, row) : null,
      ),
      create: units.canCreate ? 'Create UOM' : null,
      onCreate: () => _createUnit(units),
      actions: [
        if (units.canViewAllHistory)
          ActionButton(
            icon: Icons.history_rounded,
            color: AppTheme.secondaryColor,
            tooltip: 'View All History',
            onPressed: () => showAllErpHistory(
              context,
              endpoint: ApiEndpoints.uomHistory,
              model: 'Unit of Measure',
            ),
          ),
      ],
    );
  }

  ErpRecordTab _conversionsTab() {
    final rules = _rules;
    const icon = Icons.swap_horiz_rounded;
    if (rules == null) return _waitingTab('conversions', 'Conversions', icon);
    return erpPagedRecordTab<UomConversion>(
      key: 'conversions',
      title: 'Conversions',
      icon: icon,
      list: rules.list,
      emptyText: 'No UOM Conversions Found.',
      card: (row) => UomConversionCard(
        rule: row,
        onTap: () => _openRule(row.id),
        onHistory: rules.canViewHistory
            ? () => showErpHistory(
                context,
                repository: rules.repository,
                endpoint: ApiEndpoints.uomConversionHistoryById(row.id),
                title: 'UOM Conversion History',
                name: '${row.fromName} to ${row.toName}',
              )
            : null,
        onDelete: rules.canDelete ? () => _deleteRule(rules, row) : null,
      ),
      create: rules.canCreate ? 'Create Conversion' : null,
      onCreate: () => _createRule(rules),
      actions: [
        if (rules.canViewAllHistory)
          ActionButton(
            icon: Icons.history_rounded,
            color: AppTheme.secondaryColor,
            tooltip: 'View All History',
            onPressed: () => showAllErpHistory(
              context,
              endpoint: ApiEndpoints.uomConversionHistory,
              model: 'UoM Conversion',
            ),
          ),
      ],
    );
  }
}
