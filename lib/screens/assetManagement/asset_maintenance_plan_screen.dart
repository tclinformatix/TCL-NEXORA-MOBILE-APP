import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_maintenance_plan_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_log_providers.dart';
import '../../providers/assetManagementProviders/asset_maintenance_plan_provider.dart';
import '../../repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/asset_maintenance_plan_modals.dart';
import 'utils/asset_paged_list_view.dart';
import 'utils/asset_setup_widgets.dart';

/// Opens a maintenance plan's own page.
Future<Object?> openAssetMaintenancePlan(String id) async => AppRoutes
    .navigatorKey
    .currentState
    ?.pushNamed(AppRoutes.assetMaintenancePlanDetails, arguments: id);

/// When the company's assets are next due for servicing.
class AssetMaintenancePlanScreen extends StatelessWidget {
  const AssetMaintenancePlanScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetMaintenancePlanListProvider(
      context.read<AssetMaintenancePlanRepository>(),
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
  late final AssetMaintenancePlanListProvider _provider = context
      .read<AssetMaintenancePlanListProvider>();

  late final _assetSearch = DebouncedSearchController(
    (q) => _provider.options.assets.search(q),
  );

  @override
  void dispose() {
    _assetSearch.dispose();
    super.dispose();
  }

  Future<void> _open(String id) async {
    await openAssetMaintenancePlan(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final id = await showAssetMaintenancePlanCreate(
      context,
      companyId: _provider.companyId!,
    );
    if (id == null || !mounted) return;
    await _provider.fetch();
    if (mounted && id.isNotEmpty) await _open(id);
  }

  Future<void> _delete(MaintenancePlanRow row) async {
    final confirmed = await confirmAssetDelete(
      context,
      title: 'Delete Maintenance Plan',
      subtitle: 'Delete the plan "${row.name}" of ${row.assetName}?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(MaintenancePlanRow row) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetMaintenancePlanHistoryById(row.id),
    title: 'Maintenance Plan History',
    name: row.name,
  );

  Map<String, String> _statuses(AssetMaintenancePlanListProvider provider) =>
      provider.choices.statuses.isEmpty
      ? assetMaintenanceStatusNames
      : provider.choices.statuses;

  @override
  Widget build(BuildContext context) =>
      AssetPagedListView<MaintenancePlanRow, AssetMaintenancePlanListProvider>(
        route: AppRoutes.assetMaintenancePlan,
        title: 'Maintenance Plans',
        searchHint: 'Search by plan, asset or status...',
        emptyIcon: Icons.build_circle_outlined,
        emptyText: 'There are no maintenance plans yet.',
        filteredEmptyText: 'No maintenance plans match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.assetMaintenancePlan,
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
                endpoint: ApiEndpoints.assetMaintenancePlanModelHistory,
                model: 'AssetMaintenancePlan',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'New Maintenance Plan',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(
    AssetMaintenancePlanListProvider provider,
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
      label: 'Status',
      hint: 'All Statuses',
      icon: Icons.flag_outlined,
      isDense: true,
      width: width,
      choices: _statuses(provider),
      value: provider.filter(AssetMaintenancePlanListProvider.statusFilter),
      onChanged: (v) =>
          provider.setFilter(AssetMaintenancePlanListProvider.statusFilter, v),
    ),
    AssetChoiceField(
      label: 'Active State',
      hint: 'All Plans',
      icon: Icons.toggle_on_outlined,
      isDense: true,
      width: width,
      choices: const {'true': 'Active Only', 'false': 'Inactive Only'},
      value: provider.filter(AssetMaintenancePlanListProvider.activeFilter),
      onChanged: (v) =>
          provider.setFilter(AssetMaintenancePlanListProvider.activeFilter, v),
    ),
  ];

  Widget _card(
    AssetMaintenancePlanListProvider provider,
    MaintenancePlanRow row,
  ) => AssetCard(
    tag: row.assetCode,
    title: row.name,
    subtitle: row.assetName,
    onTap: () => _open(row.id),
    status: (
      label: row.active ? 'Active' : 'Inactive',
      color: row.active ? Colors.teal : Colors.blueGrey,
    ),
    details: [
      if (row.intervalDays != null)
        CardDetail('Interval', assetCount(row.intervalDays!, 'day')),
      if (row.intervalHours != null)
        CardDetail('Interval', '${assetQuantity(row.intervalHours)} hrs'),
      if (row.nextDueDate != null)
        CardDetail('Next Due', assetDate(row.nextDueDate)),
      if (row.nextDueHours != null)
        CardDetail('Next Due Hours', '${assetQuantity(row.nextDueHours)} hrs'),
      if (row.lastServiceDate != null)
        CardDetail('Last Service', assetDate(row.lastServiceDate)),
      if (row.lastServiceHours != null)
        CardDetail(
          'Last Service Hours',
          '${assetQuantity(row.lastServiceHours)} hrs',
        ),
    ],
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
