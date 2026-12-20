import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_fuel_log_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_fuel_log_provider.dart';
import '../../providers/assetManagementProviders/asset_log_providers.dart';
import '../../repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import '../requisitionManagement/utils/requisition_widgets.dart'
    show RequisitionDateField;
import 'modals/asset_fuel_log_modals.dart';
import 'utils/asset_log_totals.dart';
import 'utils/asset_paged_list_view.dart';
import 'utils/asset_setup_widgets.dart';

/// Opens a fuel log's own page.
Future<Object?> openAssetFuelLog(String id) async => AppRoutes
    .navigatorKey
    .currentState
    ?.pushNamed(AppRoutes.assetFuelLogDetails, arguments: id);

/// The fuel put into the company's assets.
class AssetFuelLogScreen extends StatelessWidget {
  const AssetFuelLogScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        AssetFuelLogListProvider(context.read<AssetFuelLogRepository>()),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final AssetFuelLogListProvider _provider = context
      .read<AssetFuelLogListProvider>();

  late final _assetSearch = DebouncedSearchController(
    (q) => _provider.options.assets.search(q),
  );

  @override
  void dispose() {
    _assetSearch.dispose();
    super.dispose();
  }

  Future<void> _open(String id) async {
    await openAssetFuelLog(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final id = await showAssetFuelLogCreate(
      context,
      companyId: _provider.companyId!,
      choices: _provider.choices,
    );
    if (id == null || !mounted) return;
    await _provider.fetch();
    if (mounted && id.isNotEmpty) await _open(id);
  }

  Future<void> _delete(FuelLogRow row) async {
    final confirmed = await confirmAssetDelete(
      context,
      title: 'Delete Fuel Log',
      subtitle: 'Delete the fuel log of ${row.assetName}?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(FuelLogRow row) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetFuelLogHistoryById(row.id),
    title: 'Fuel Log History',
    name: row.assetName,
  );

  Map<String, String> _types(AssetFuelLogListProvider provider) =>
      provider.choices.fuelTypes.isEmpty
      ? assetFuelTypeNames
      : provider.choices.fuelTypes;

  @override
  Widget build(BuildContext context) =>
      AssetPagedListView<FuelLogRow, AssetFuelLogListProvider>(
        route: AppRoutes.assetFuelLog,
        title: 'Fuel Logs',
        searchHint: 'Search by asset, fuel type or slip...',
        emptyIcon: Icons.local_gas_station_outlined,
        emptyText: 'There are no fuel logs yet.',
        filteredEmptyText: 'No fuel logs match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.assetFuelLog,
          PermissionAction.view,
        ),
        pickers: {'asset': _assetSearch},
        filters: _filters,
        header: (p) => AssetLogTotals(
          label: 'Fuel Cost',
          icon: Icons.local_gas_station_rounded,
          all: p.totals.all,
          filtered: p.totals.filtered,
          isFiltered: p.hasActiveFilters,
        ),
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllAssetHistory(
                context,
                endpoint: ApiEndpoints.assetFuelLogModelHistory,
                model: 'AssetFuelLog',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'New Fuel Log',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(AssetFuelLogListProvider provider, double width) => [
    AssetPickerField(
      picker: provider.options.assets,
      search: _assetSearch,
      label: 'Asset',
      hint: 'All Assets',
      icon: Icons.inventory_2_outlined,
      isDense: true,
      width: width,
      selectedId: provider.filter(AssetLogListProvider.assetFilter),
      onChanged: (id) =>
          provider.setFilter(AssetLogListProvider.assetFilter, id),
    ),
    AssetChoiceField(
      label: 'Fuel Type',
      hint: 'All Fuel Types',
      icon: Icons.opacity_rounded,
      isDense: true,
      width: width,
      choices: _types(provider),
      value: provider.filter(AssetFuelLogListProvider.fuelTypeFilter),
      onChanged: (v) =>
          provider.setFilter(AssetFuelLogListProvider.fuelTypeFilter, v),
    ),
    RequisitionDateField(
      label: 'Date From',
      isDense: true,
      value: provider.filter(AssetLogListProvider.fromFilter),
      onChanged: (v) => provider.setFilter(AssetLogListProvider.fromFilter, v),
    ),
    RequisitionDateField(
      label: 'Date To',
      isDense: true,
      value: provider.filter(AssetLogListProvider.toFilter),
      onChanged: (v) => provider.setFilter(AssetLogListProvider.toFilter, v),
    ),
  ];

  Widget _card(AssetFuelLogListProvider provider, FuelLogRow row) => AssetCard(
    tag: row.assetCode,
    title: row.assetName,
    onTap: () => _open(row.id),
    status: row.fuelType.isEmpty
        ? null
        : (
            label: assetChoiceLabel(_types(provider), row.fuelType),
            color: AppTheme.secondaryColor,
          ),
    details: [
      if (row.fuelDate != null) CardDetail('Date', assetDate(row.fuelDate)),
      CardDetail(
        'Quantity',
        '${assetQuantity(row.quantity)} ${assetFuelUnitNames[row.unit] ?? row.unit}'
            .trim(),
      ),
      CardDetail('Rate / Unit', assetQuantity(row.rate)),
      CardDetail('Total Cost', assetQuantity(row.totalCost)),
      if (row.supplierName != null) CardDetail('Supplier', row.supplierName!),
      if (row.slipNo.isNotEmpty) CardDetail('Slip No', row.slipNo),
    ],
    actions: [
      if (provider.canViewHistory)
        (
          icon: Icons.history_rounded,
          label: 'View History',
          onTap: () => _history(row),
        ),
      if (provider.canDelete && row.canDelete)
        (
          icon: Icons.delete_outline_rounded,
          label: 'Delete',
          onTap: () => _delete(row),
        ),
    ],
  );
}
