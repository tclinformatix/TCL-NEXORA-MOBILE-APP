import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_return_models.dart';
import '../../models/permission_models.dart';
import '../../providers/assetManagementProviders/asset_return_list_provider.dart';
import '../../repositories/assetManagementRepositories/asset_return_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/asset_return_modals.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import 'utils/asset_status_colors.dart';

/// Opens a return request's own page, as [scope] sees it.
Future<Object?> openAssetReturn(AssetReturnScope scope, String id) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      scope.isMine
          ? AppRoutes.myAssetReturnDetails
          : AppRoutes.allAssetReturnDetails,
      arguments: id,
    );

/// The assets the signed-in employee has asked to give back.
class MyAssetReturnScreen extends StatelessWidget {
  const MyAssetReturnScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const _ReturnList(scope: AssetReturnScope.mine);
}

/// Everyone's return requests.
class AllAssetReturnScreen extends StatelessWidget {
  const AllAssetReturnScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const _ReturnList(scope: AssetReturnScope.all);
}

class _ReturnList extends StatelessWidget {
  final AssetReturnScope scope;

  const _ReturnList({required this.scope});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        AssetReturnListProvider(context.read<AssetReturnRepository>(), scope),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final AssetReturnListProvider _provider = context
      .read<AssetReturnListProvider>();

  late final _categorySearch = DebouncedSearchController(
    (q) => _provider.options.categories.search(q),
  );
  late final _subCategorySearch = DebouncedSearchController(
    (q) => _provider.options.subCategories.search(q),
  );

  AssetReturnScope get _scope => _provider.scope;

  @override
  void dispose() {
    _categorySearch.dispose();
    _subCategorySearch.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openAssetReturn(_scope, id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    final id = await showAssetReturnCreate(
      context,
      companyId: _provider.companyId!,
    );
    if (id == null || !mounted) return;
    await _provider.fetch();
    if (mounted && id.isNotEmpty) await _open(id);
  }

  Future<void> _delete(AssetReturnRow row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Return Request',
      subtitle: 'Delete the request to return ${row.assignment.assetName}?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(AssetReturnRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetReturnHistoryById(_scope.baseUrl, row.id),
    title: 'Return Request History',
    name: row.assignment.assetName,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(
    BuildContext context,
  ) => ErpPagedListView<AssetReturnRow, AssetReturnListProvider>(
    route: _scope.isMine ? AppRoutes.myAssetReturns : AppRoutes.allAssetReturns,
    title: _scope.title,
    searchHint: 'Search by asset...',
    emptyIcon: Icons.assignment_return_outlined,
    emptyText: _scope.isMine
        ? 'You have not asked to return an asset.'
        : 'There are no return requests yet.',
    filteredEmptyText: 'No return requests match these filters.',
    canView: (p) => p.canView,
    viewPermission: PermissionCheckRequest(
      _scope.feature,
      PermissionAction.view,
    ),
    pickers: {'category': _categorySearch, 'subCategory': _subCategorySearch},
    filters: _filters,
    actions: (p) => [
      if (p.canViewAllHistory)
        ActionButton(
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View All History',
          onPressed: () => showAllErpHistory(
            context,
            endpoint: ApiEndpoints.assetReturnHistory(_scope.baseUrl),
            model: 'AssetReturnRequest',
          ),
        ),
      if (p.canCreate)
        ActionButton(
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'New Return Request',
          onPressed: _create,
        ),
    ],
    card: _card,
  );

  List<Widget> _filters(AssetReturnListProvider provider, double width) {
    final options = provider.options;
    final category = provider.filter(AssetReturnListProvider.categoryFilter);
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
          provider.setFilter(AssetReturnListProvider.categoryFilter, id);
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
        selectedId: provider.filter(AssetReturnListProvider.subCategoryFilter),
        onChanged: (id) =>
            provider.setFilter(AssetReturnListProvider.subCategoryFilter, id),
      ),
      ErpChoiceField(
        label: 'Status',
        hint: 'All Statuses',
        icon: Icons.flag_outlined,
        isDense: true,
        width: width,
        choices: provider.choices.statuses,
        value: provider.filter(AssetReturnListProvider.statusFilter),
        onChanged: (v) =>
            provider.setFilter(AssetReturnListProvider.statusFilter, v),
      ),
    ];
  }

  Widget _card(AssetReturnListProvider provider, AssetReturnRow row) {
    final assignment = row.assignment;
    final operator = assignment.operatorName;
    return ErpCard(
      tag: assignment.assetCode,
      title: assignment.assetName,
      onTap: () => _open(row.id),
      status: row.status.isEmpty
          ? null
          : (label: row.status, color: assetReturnStatusColor(row.statusKey)),
      details: [
        if (!_scope.isMine && operator != null)
          CardDetail('Operator', '$operator (${assignment.operatorId ?? '—'})'),
        if (assignment.status.isNotEmpty)
          CardDetail('Assignment', assignment.status),
        if (assignment.assignedFrom != null)
          CardDetail('Assigned From', erpDate(assignment.assignedFrom)),
        if (assignment.assignedTo != null)
          CardDetail('Assigned To', erpDate(assignment.assignedTo)),
        if (row.condition.isNotEmpty) CardDetail('Condition', row.condition),
        if (row.reason.isNotEmpty)
          CardDetail('Reason', row.reason, maxLines: 2),
      ],
      actions: [
        if (provider.canViewHistory)
          (
            icon: Icons.history_rounded,
            label: 'View History',
            onTap: () => _history(row),
          ),
        if (provider.canDelete && row.statusKey == 'PENDING')
          (
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            onTap: () => _delete(row),
          ),
      ],
    );
  }
}
