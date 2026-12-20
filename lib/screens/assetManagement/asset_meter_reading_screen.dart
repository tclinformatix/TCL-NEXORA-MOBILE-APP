import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_meter_reading_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_log_providers.dart';
import '../../providers/assetManagementProviders/asset_meter_reading_provider.dart';
import '../../repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import '../requisitionManagement/utils/requisition_widgets.dart'
    show RequisitionDateField;
import 'modals/asset_meter_reading_modals.dart';
import 'utils/asset_paged_list_view.dart';
import 'utils/asset_setup_widgets.dart';

/// Opens a meter reading's own page.
Future<Object?> openAssetMeterReading(String id) async => AppRoutes
    .navigatorKey
    .currentState
    ?.pushNamed(AppRoutes.assetMeterReadingDetails, arguments: id);

/// What the meters of the company's assets have read.
class AssetMeterReadingScreen extends StatelessWidget {
  const AssetMeterReadingScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetMeterReadingListProvider(
      context.read<AssetMeterReadingRepository>(),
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
  late final AssetMeterReadingListProvider _provider = context
      .read<AssetMeterReadingListProvider>();

  late final _assetSearch = DebouncedSearchController(
    (q) => _provider.options.assets.search(q),
  );

  @override
  void dispose() {
    _assetSearch.dispose();
    super.dispose();
  }

  Future<void> _open(String id) async {
    await openAssetMeterReading(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final id = await showAssetMeterReadingCreate(
      context,
      companyId: _provider.companyId!,
      meterTypes: _provider.choices.meterTypes,
    );
    if (id == null || !mounted) return;
    await _provider.fetch();
    if (mounted && id.isNotEmpty) await _open(id);
  }

  Future<void> _delete(MeterReadingRow row) async {
    final confirmed = await confirmAssetDelete(
      context,
      title: 'Delete Meter Reading',
      subtitle: 'Delete the reading of ${row.assetName}?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(MeterReadingRow row) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetMeterReadingHistoryById(row.id),
    title: 'Meter Reading History',
    name: row.assetName,
  );

  @override
  Widget build(BuildContext context) =>
      AssetPagedListView<MeterReadingRow, AssetMeterReadingListProvider>(
        route: AppRoutes.assetMeterReading,
        title: 'Meter Readings',
        searchHint: 'Search by asset code or meter type...',
        emptyIcon: Icons.speed_rounded,
        emptyText: 'There are no meter readings yet.',
        filteredEmptyText: 'No meter readings match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.assetMeterReading,
          PermissionAction.view,
        ),
        pickers: {'asset': _assetSearch},
        filters: _filters,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllAssetHistory(
                context,
                endpoint: ApiEndpoints.assetMeterReadingModelHistory,
                model: 'AssetMeterReading',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'New Meter Reading',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(
    AssetMeterReadingListProvider provider,
    double width,
  ) => [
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
      label: 'Meter Type',
      hint: 'All Meter Types',
      icon: Icons.speed_rounded,
      isDense: true,
      width: width,
      choices: _types(provider),
      value: provider.filter(AssetMeterReadingListProvider.meterTypeFilter),
      onChanged: (v) =>
          provider.setFilter(AssetMeterReadingListProvider.meterTypeFilter, v),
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

  Map<String, String> _types(AssetMeterReadingListProvider provider) =>
      provider.choices.meterTypes.isEmpty
      ? assetMeterTypeNames
      : provider.choices.meterTypes;

  Widget _card(AssetMeterReadingListProvider provider, MeterReadingRow row) =>
      AssetCard(
        tag: row.assetCode,
        title: row.assetName,
        onTap: () => _open(row.id),
        status: row.meterType.isEmpty
            ? null
            : (
                label: assetChoiceLabel(_types(provider), row.meterType),
                color: AppTheme.secondaryColor,
              ),
        details: [
          CardDetail('Reading', assetQuantity(row.value)),
          if (row.readingAt != null)
            CardDetail('Read At', assetDateTime(row.readingAt)),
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
