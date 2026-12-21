import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_work_log_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_log_providers.dart';
import '../../providers/assetManagementProviders/asset_work_log_provider.dart';
import '../../repositories/assetManagementRepositories/asset_work_log_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/asset_work_log_modals.dart';
import 'utils/asset_log_totals.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/erp/erp_date_field.dart';

/// Opens a work log's own page. The company lets its edit list the asset's
/// meter readings and fuel logs.
Future<Object?> openAssetWorkLog(String id, {String? companyId}) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.assetWorkLogDetails,
      arguments: companyId == null ? id : {'id': id, 'companyId': companyId},
    );

/// What the company's assets did, day by day.
class AssetWorkLogScreen extends StatelessWidget {
  const AssetWorkLogScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        AssetWorkLogListProvider(context.read<AssetWorkLogRepository>()),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final AssetWorkLogListProvider _provider = context
      .read<AssetWorkLogListProvider>();

  late final _assetSearch = DebouncedSearchController(
    (q) => _provider.options.assets.search(q),
  );
  late final _projectSearch = DebouncedSearchController(
    (q) => _provider.options.projects.search(q),
  );
  late final _operatorSearch = DebouncedSearchController(
    (q) => _provider.options.operators.search(q),
  );

  @override
  void dispose() {
    _assetSearch.dispose();
    _projectSearch.dispose();
    _operatorSearch.dispose();
    super.dispose();
  }

  Future<void> _open(String id) async {
    await openAssetWorkLog(id, companyId: _provider.companyId);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final id = await showAssetWorkLogCreate(
      context,
      companyId: _provider.companyId!,
    );
    if (id == null || !mounted) return;
    await _provider.fetch();
    if (mounted && id.isNotEmpty) await _open(id);
  }

  Future<void> _delete(WorkLogRow row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Work Log',
      subtitle:
          'Delete the work log of ${row.assetName} on ${erpDate(row.workDate)}?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(WorkLogRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetWorkLogHistoryById(row.id),
    title: 'Work Log History',
    name: row.assetName,
  );

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<WorkLogRow, AssetWorkLogListProvider>(
        route: AppRoutes.assetWorkLog,
        title: 'Work Logs',
        searchHint: 'Search by asset, project or operator...',
        emptyIcon: Icons.construction_outlined,
        emptyText: 'There are no work logs yet.',
        filteredEmptyText: 'No work logs match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.assetWorkLog,
          PermissionAction.view,
        ),
        pickers: {
          'asset': _assetSearch,
          'project': _projectSearch,
          'operator': _operatorSearch,
        },
        filters: _filters,
        header: (p) => AssetLogTotals(
          label: 'Run Hours',
          icon: Icons.timer_outlined,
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
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.assetWorkLogModelHistory,
                model: 'AssetWorkLog',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'New Work Log',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(AssetWorkLogListProvider provider, double width) => [
    ErpPickerField(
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
    ErpPickerField(
      picker: provider.options.projects,
      search: _projectSearch,
      label: 'Project',
      hint: 'All Projects',
      icon: Icons.work_outline_rounded,
      isDense: true,
      width: width,
      selectedId: provider.filter(AssetWorkLogListProvider.projectFilter),
      onChanged: (id) =>
          provider.setFilter(AssetWorkLogListProvider.projectFilter, id),
    ),
    ErpPickerField(
      picker: provider.options.operators,
      search: _operatorSearch,
      label: 'Operator',
      hint: 'All Operators',
      icon: Icons.person_outline_rounded,
      isDense: true,
      width: width,
      selectedId: provider.filter(AssetWorkLogListProvider.operatorFilter),
      onChanged: (id) =>
          provider.setFilter(AssetWorkLogListProvider.operatorFilter, id),
    ),
    ErpDateField(
      label: 'Date From',
      isDense: true,
      value: provider.filter(AssetLogListProvider.fromFilter),
      onChanged: (v) => provider.setFilter(AssetLogListProvider.fromFilter, v),
    ),
    ErpDateField(
      label: 'Date To',
      isDense: true,
      value: provider.filter(AssetLogListProvider.toFilter),
      onChanged: (v) => provider.setFilter(AssetLogListProvider.toFilter, v),
    ),
  ];

  Widget _card(AssetWorkLogListProvider provider, WorkLogRow row) {
    final times = [
      row.startTime,
      row.endTime,
    ].whereType<String>().map(_clock).join(' – ');
    return ErpCard(
      tag: row.assetCode,
      title: row.assetName,
      onTap: () => _open(row.id),
      details: [
        if (row.workDate != null) CardDetail('Date', erpDate(row.workDate)),
        if (times.isNotEmpty) CardDetail('Time', times),
        CardDetail('Run Hours', erpQuantity(row.runHours)),
        if (row.projectName != null) CardDetail('Project', row.projectName!),
        if (row.costCenterName != null)
          CardDetail('Cost Center', row.costCenterName!),
        if (row.operatorName != null) CardDetail('Operator', row.operatorName!),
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

  /// `13:05:00` as "13:05".
  static String _clock(String time) =>
      time.length >= 5 ? time.substring(0, 5) : time;
}
