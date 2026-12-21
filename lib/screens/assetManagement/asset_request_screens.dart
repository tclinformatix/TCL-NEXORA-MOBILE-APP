import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_request_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_request_list_provider.dart';
import '../../repositories/assetManagementRepositories/asset_request_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/asset_request_modals.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import 'utils/asset_status_colors.dart';
import '../../models/assetManagement/asset_choices.dart';

/// Opens a request's own page, as [scope] sees it.
Future<Object?> openAssetRequest(AssetRequestScope scope, String id) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      scope.isMine
          ? AppRoutes.myAssetRequestDetails
          : AppRoutes.allAssetRequestDetails,
      arguments: id,
    );

/// The requests the signed-in employee has made.
class MyAssetRequestScreen extends StatelessWidget {
  const MyAssetRequestScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const _RequestList(scope: AssetRequestScope.mine);
}

/// Everyone's requests.
class AllAssetRequestScreen extends StatelessWidget {
  const AllAssetRequestScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const _RequestList(scope: AssetRequestScope.all);
}

class _RequestList extends StatelessWidget {
  final AssetRequestScope scope;

  const _RequestList({required this.scope});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        AssetRequestListProvider(context.read<AssetRequestRepository>(), scope),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final AssetRequestListProvider _provider = context
      .read<AssetRequestListProvider>();

  late final _categorySearch = DebouncedSearchController(
    (q) => _provider.options.categories.search(q),
  );
  late final _subCategorySearch = DebouncedSearchController(
    (q) => _provider.options.subCategories.search(q),
  );
  late final _projectSearch = DebouncedSearchController(
    (q) => _provider.options.projects.search(q),
  );

  AssetRequestScope get _scope => _provider.scope;

  @override
  void dispose() {
    _categorySearch.dispose();
    _subCategorySearch.dispose();
    _projectSearch.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openAssetRequest(_scope, id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final choices = _provider.choices;
    final id = await showAssetRequestCreate(
      context,
      companyId: _provider.companyId!,
      requestTypes: choices.requestTypes.isEmpty
          ? assetRequestTypeNames
          : choices.requestTypes,
      durationTypes: choices.durationTypes.isEmpty
          ? assetDurationTypeNames
          : choices.durationTypes,
    );
    if (id == null || !mounted) return;
    await _provider.fetch();
    if (mounted && id.isNotEmpty) await _open(id);
  }

  Future<void> _delete(AssetRequestRow row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Asset Request',
      subtitle: 'Delete the request for ${row.subCategoryName}?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(AssetRequestRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetRequestHistoryById(_scope.baseUrl, row.id),
    title: 'Asset Request History',
    name: row.subCategoryName,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<AssetRequestRow, AssetRequestListProvider>(
        route: _scope.isMine
            ? AppRoutes.myAssetRequests
            : AppRoutes.allAssetRequests,
        title: _scope.title,
        searchHint: 'Search requests...',
        emptyIcon: Icons.assignment_outlined,
        emptyText: _scope.isMine
            ? 'You have not requested an asset yet.'
            : 'There are no asset requests yet.',
        filteredEmptyText: 'No requests match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          _scope.feature,
          PermissionAction.view,
        ),
        pickers: {
          'category': _categorySearch,
          'subCategory': _subCategorySearch,
          'project': _projectSearch,
        },
        filters: _filters,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.assetRequestHistory(_scope.baseUrl),
                model: 'AssetRequest',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'New Request',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(AssetRequestListProvider provider, double width) {
    final options = provider.options;
    final category = provider.filter(AssetRequestListProvider.categoryFilter);
    final types = provider.choices.requestTypes;

    return [
      ErpPickerField(
        picker: options.categories,
        search: _categorySearch,
        label: 'Category',
        hint: 'All Categories',
        icon: Icons.category_outlined,
        isDense: true,
        width: width,
        selectedId: category,
        onChanged: (id) {
          _subCategorySearch.clear();
          provider.setFilter(AssetRequestListProvider.categoryFilter, id);
        },
      ),
      ErpPickerField(
        picker: options.subCategories,
        search: _subCategorySearch,
        label: 'Sub Category',
        hint: 'All Sub Categories',
        icon: Icons.account_tree_outlined,
        isDense: true,
        width: width,
        enabled: category != null,
        disabledHint: 'Select a category first',
        selectedId: provider.filter(AssetRequestListProvider.subCategoryFilter),
        onChanged: (id) =>
            provider.setFilter(AssetRequestListProvider.subCategoryFilter, id),
      ),
      ErpChoiceField(
        label: 'Status',
        hint: 'All Statuses',
        icon: Icons.flag_outlined,
        isDense: true,
        width: width,
        choices: provider.choices.statuses,
        value: provider.filter(AssetRequestListProvider.statusFilter),
        onChanged: (v) =>
            provider.setFilter(AssetRequestListProvider.statusFilter, v),
      ),
      ErpChoiceField(
        label: 'Request Type',
        hint: 'All Types',
        icon: Icons.sell_outlined,
        isDense: true,
        width: width,
        // The all-requests utils sends no types.
        choices: types.isEmpty ? assetRequestTypeNames : types,
        value: provider.filter(AssetRequestListProvider.typeFilter),
        onChanged: (v) =>
            provider.setFilter(AssetRequestListProvider.typeFilter, v),
      ),
      ErpPickerField(
        picker: options.projects,
        search: _projectSearch,
        label: 'Project',
        hint: 'All Projects',
        icon: Icons.work_outline_rounded,
        isDense: true,
        width: width,
        selectedId: provider.filter(AssetRequestListProvider.projectFilter),
        onChanged: (id) =>
            provider.setFilter(AssetRequestListProvider.projectFilter, id),
      ),
    ];
  }

  Widget _card(AssetRequestListProvider provider, AssetRequestRow row) {
    // Only an approved request is waiting for, or has, an asset.
    final allocation = row.statusKey == 'APPROVED' ? row.assignmentStatus : '';
    return ErpCard(
      tag: row.requestType,
      title: row.subCategoryName,
      subtitle: row.categoryName,
      onTap: () => _open(row.id),
      status: row.status.isEmpty
          ? null
          : (label: row.status, color: assetRequestStatusColor(row.statusKey)),
      details: [
        if (!_scope.isMine)
          CardDetail('Requester', '${row.requesterName} (${row.requesterId})'),
        CardDetail('Qty', '${row.quantity}'),
        if (row.project != null) CardDetail('Project', row.project!),
        if (row.requiredDate != null)
          CardDetail('Required By', erpDate(row.requiredDate)),
        if (row.description != null)
          CardDetail('Description', row.description!, maxLines: 2),
      ],
      footer: row.createdAt == null
          ? null
          : 'Created ${erpDateTime(row.createdAt)}',
      footerChips: [
        if (allocation.isNotEmpty)
          GenericChip(
            label: allocation,
            color: assetAllocationColor(allocation),
          ),
      ],
      actions: [
        if (provider.canViewHistory)
          (
            icon: Icons.history_rounded,
            label: 'View History',
            onTap: () => _history(row),
          ),
        if (provider.canDelete && row.statusKey == 'DRAFT')
          (
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            onTap: () => _delete(row),
          ),
      ],
    );
  }
}
