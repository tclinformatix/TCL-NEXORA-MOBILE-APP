import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_assignment_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_assignment_list_provider.dart';
import '../../repositories/assetManagementRepositories/asset_assignment_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../requisitionManagement/utils/requisition_widgets.dart'
    show RequisitionDateField;
import 'modals/asset_assignment_modals.dart';
import 'utils/asset_paged_list_view.dart';
import 'utils/asset_setup_widgets.dart';

/// Opens an assignment's own page.
Future<Object?> openAssetAssignment(String id) async => AppRoutes
    .navigatorKey
    .currentState
    ?.pushNamed(AppRoutes.assetAssignmentDetails, arguments: id);

/// Who has which asset.
class AssetAssignmentScreen extends StatelessWidget {
  const AssetAssignmentScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        AssetAssignmentListProvider(context.read<AssetAssignmentRepository>()),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final AssetAssignmentListProvider _provider = context
      .read<AssetAssignmentListProvider>();

  late final _operatorSearch = DebouncedSearchController(
    (q) => _provider.options.employees.search(q),
  );
  late final _locationSearch = DebouncedSearchController(
    (q) => _provider.options.locations.search(q),
  );
  late final _projectSearch = DebouncedSearchController(
    (q) => _provider.options.projects.search(q),
  );

  @override
  void dispose() {
    _operatorSearch.dispose();
    _locationSearch.dispose();
    _projectSearch.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openAssetAssignment(id);
    // It may have been changed or removed there.
    if (mounted) await _provider.fetch();
  }

  Future<void> _create() async {
    final id = await showAssetAssignmentCreate(
      context,
      companyId: _provider.companyId!,
    );
    if (id == null || !mounted) return;
    await _provider.fetch(page: 1);
  }

  Future<void> _remove(AssetAssignmentRow row) async {
    final confirmed = await confirmAssetAction(
      context,
      title: 'Remove Assignment',
      subtitle:
          'Take ${row.assetName} back from '
          '${row.operatorName ?? 'its operator'}?',
      confirmLabel: 'Remove',
      icon: Icons.link_off_rounded,
      color: AppTheme.dangerColor,
      irreversible: true,
    );
    if (confirmed && mounted) await _provider.remove(row.id);
  }

  void _history(AssetAssignmentRow row) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetAssignmentHistoryById(row.id),
    title: 'Assignment History',
    name: row.assetName,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      AssetPagedListView<AssetAssignmentRow, AssetAssignmentListProvider>(
        route: AppRoutes.assetAssignments,
        title: 'Asset Assignments',
        searchHint: 'Search by asset or person...',
        emptyIcon: Icons.assignment_ind_outlined,
        emptyText: 'No assets have been assigned yet.',
        filteredEmptyText: 'No assignments match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.assetAssignment,
          PermissionAction.view,
        ),
        pickers: {
          'operator': _operatorSearch,
          'location': _locationSearch,
          'project': _projectSearch,
        },
        filters: _filters,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllAssetHistory(
                context,
                endpoint: ApiEndpoints.assetAssignmentHistory,
                model: 'AssetAssignment',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'New Assignment',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(AssetAssignmentListProvider provider, double width) {
    final options = provider.options;
    return [
      AssetChoiceField(
        label: 'Status',
        hint: 'All Statuses',
        icon: Icons.flag_outlined,
        isDense: true,
        width: width,
        choices: provider.choices.statuses,
        value: provider.filter(AssetAssignmentListProvider.statusFilter),
        onChanged: (v) =>
            provider.setFilter(AssetAssignmentListProvider.statusFilter, v),
      ),
      AssetPickerField(
        picker: options.employees,
        search: _operatorSearch,
        label: 'Operator',
        hint: 'All Operators',
        icon: Icons.person_outline_rounded,
        isDense: true,
        width: width,
        selectedId: provider.filter(AssetAssignmentListProvider.operatorFilter),
        onChanged: (id) =>
            provider.setFilter(AssetAssignmentListProvider.operatorFilter, id),
      ),
      AssetPickerField(
        picker: options.locations,
        search: _locationSearch,
        label: 'Location',
        hint: 'All Locations',
        icon: Icons.place_outlined,
        isDense: true,
        width: width,
        selectedId: provider.filter(AssetAssignmentListProvider.locationFilter),
        onChanged: (id) =>
            provider.setFilter(AssetAssignmentListProvider.locationFilter, id),
      ),
      AssetPickerField(
        picker: options.projects,
        search: _projectSearch,
        label: 'Project',
        hint: 'All Projects',
        icon: Icons.work_outline_rounded,
        isDense: true,
        width: width,
        selectedId: provider.filter(AssetAssignmentListProvider.projectFilter),
        onChanged: (id) =>
            provider.setFilter(AssetAssignmentListProvider.projectFilter, id),
      ),
      RequisitionDateField(
        label: 'Assigned From',
        isDense: true,
        value: provider.filter(AssetAssignmentListProvider.fromFilter),
        onChanged: (v) =>
            provider.setFilter(AssetAssignmentListProvider.fromFilter, v),
      ),
      RequisitionDateField(
        label: 'Assigned Until',
        isDense: true,
        value: provider.filter(AssetAssignmentListProvider.toFilter),
        onChanged: (v) =>
            provider.setFilter(AssetAssignmentListProvider.toFilter, v),
      ),
    ];
  }

  Widget _card(AssetAssignmentListProvider provider, AssetAssignmentRow row) {
    final operator = row.operatorName;
    final from = row.assignedFrom;
    final until = row.assignedTo;
    return AssetCard(
      title: row.assetName,
      subtitle: row.assetCode,
      onTap: () => _open(row.id),
      chips: [
        if (row.status.isNotEmpty)
          GenericChip(
            label: row.status,
            color: assetAllocationColor(row.status),
          ),
        if (row.requesterName != null)
          const GenericChip(label: 'For a Request', color: Colors.teal),
      ],
      lines: [
        if (operator != null)
          (
            Icons.person_outline_rounded,
            '$operator (${row.operatorId ?? '—'})',
          ),
        if (from != null)
          (
            Icons.event_outlined,
            until == null
                ? 'Since ${assetDate(from)}'
                : '${assetDate(from)} to ${assetDate(until)}',
          ),
      ],
      actions: [
        if (provider.canViewHistory)
          (
            icon: Icons.history_rounded,
            label: 'View History',
            onTap: () => _history(row),
          ),
        if (provider.canRemove && row.canRemove)
          (
            icon: Icons.link_off_rounded,
            label: 'Remove',
            onTap: () => _remove(row),
          ),
      ],
    );
  }
}
