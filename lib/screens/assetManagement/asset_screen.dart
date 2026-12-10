import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_record_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_company_model.dart';
import '../../providers/assetManagementProviders/asset_list_provider.dart';
import '../../repositories/assetManagementRepositories/asset_repository.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/debounced_search_controller.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/asset_form_modals.dart';
import 'utils/asset_setup_widgets.dart';

/// Opens an asset's own page.
Future<Object?> openAsset(String id) async => AppRoutes
    .navigatorKey
    .currentState
    ?.pushNamed(AppRoutes.assetDetails, arguments: id);

/// The assets of one company.
class AssetScreen extends StatelessWidget {
  const AssetScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetListProvider(context.read<AssetRepository>()),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final AssetListProvider _provider = context.read<AssetListProvider>();

  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _searchDebounce;

  late final _categorySearch = DebouncedSearchController(
    (q) => _provider.options.categories.search(q),
  );
  late final _subCategorySearch = DebouncedSearchController(
    (q) => _provider.options.subCategories.search(q),
  );
  late final _locationSearch = DebouncedSearchController(
    (q) => _provider.options.locations.search(q),
  );
  late final _projectSearch = DebouncedSearchController(
    (q) => _provider.options.projects.search(q),
  );
  late final _custodianSearch = DebouncedSearchController(
    (q) => _provider.options.employees.search(q),
  );

  Map<String, TextEditingController> get _pickers => {
    'category': _categorySearch,
    'subCategory': _subCategorySearch,
    'location': _locationSearch,
    'project': _projectSearch,
    'custodian': _custodianSearch,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Back navigation returning here brings the user's filters back.
      final restored = AppNavigation.bindRestorable(
        context,
        _provider,
        extra: () => {'picks': captureFilterPicks(_pickers)},
      );
      if (restored != null) {
        _provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], _pickers);
      }
      _load();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _jumpController.dispose();
    for (final controller in _pickers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.loadUtils();
    if (!mounted) return;
    await _provider.fetch();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 800),
      () => _provider.search(value),
    );
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    _provider.search('');
  }

  void _clearPickers() {
    for (final controller in _pickers.values) {
      controller.clear();
    }
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openAsset(id);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch();
  }

  Future<void> _create() async {
    final id = await showAssetCreate(context, companyId: _provider.companyId!);
    if (id == null || !mounted) return;
    await _provider.fetch(page: 1);
    if (mounted && id.isNotEmpty) await _open(id);
  }

  Future<void> _delete(AssetRow row) async {
    final confirmed = await confirmAssetDelete(
      context,
      title: 'Delete Asset',
      subtitle: 'Delete ${row.name} (${row.code})?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(AssetRow row) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetHistoryById(row.id),
    title: 'Asset History',
    name: row.name,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetListProvider>();
    final showList = provider.rows.isNotEmpty;

    return AppShell(
      currentRoute: AppRoutes.asset,
      endDrawer: _filters(),
      bottomNavBar: showList
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage,
              totalPages: provider.totalPages,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: () => provider.jumpToPage(provider.currentPage - 1),
              onNext: () => provider.jumpToPage(provider.currentPage + 1),
              onFirst: () => provider.jumpToPage(1),
              onLast: () => provider.jumpToPage(provider.totalPages),
              jumpToPage: provider.jumpToPage,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: provider.utilsStatus != DataUiStatus.loaded
          ? null
          : assetFab([
              if (provider.canViewAllHistory)
                ActionButton(
                  icon: Icons.history_rounded,
                  color: AppTheme.secondaryColor,
                  tooltip: 'View All History',
                  onPressed: () => showAllAssetHistory(
                    context,
                    endpoint: ApiEndpoints.assetHistory,
                    model: 'Asset',
                  ),
                ),
              if (provider.canCreate)
                ActionButton(
                  icon: Icons.add_rounded,
                  color: AppTheme.primaryColor,
                  tooltip: 'New Asset',
                  onPressed: _create,
                ),
            ]),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _load,
          child: CustomScrollView(
            key: const PageStorageKey('assets'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Assets',
                subtitle: provider.company?.companyName,
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search assets...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null,
                      suffixIcon: IconButton(
                        tooltip: 'Filters',
                        onPressed: () => Scaffold.of(context).openEndDrawer(),
                        icon: Badge(
                          isLabelVisible: provider.activeFilterCount > 0,
                          label: Text('${provider.activeFilterCount}'),
                          child: const Icon(Icons.filter_alt_rounded),
                        ),
                      ),
                      onChanged: (v) => _onSearchChanged(v ?? ''),
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
              ..._body(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filters() => LayoutBuilder(
    builder: (context, constraints) {
      final double width = constraints.maxWidth > 600
          ? 300
          : constraints.maxWidth;
      return ListenableBuilder(
        listenable: Listenable.merge([_provider, _provider.options]),
        builder: (context, _) {
          final options = _provider.options;
          final category = _provider.filter(AssetListProvider.categoryFilter);
          return FeatureFilterDrawer(
            width: width,
            maxHeight: constraints.maxHeight,
            utilsStatus: _provider.utilsStatus,
            utilsError: _provider.utilsError,
            skeletonItemCount: 6,
            onReset: () {
              _searchDebounce?.cancel();
              _searchController.clear();
              _clearPickers();
              _provider.resetFilters();
              setState(() {});
            },
            children: [
              CompanyFilterDropdown<UtilsCompanyModel>(
                isDense: true,
                width: width,
                defaultValue: 'Select company',
                items: _provider.choices.companies,
                displayText: (c) => c.companyName,
                idOf: (c) => c.id,
                selectedId: _provider.companyId,
                filterLocally: true,
                onChanged: (id) {
                  _clearPickers();
                  _provider.selectCompany(id as String?);
                },
              ),
              AssetPickerField(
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
                  _provider.setFilter(AssetListProvider.categoryFilter, id);
                },
              ),
              AssetPickerField(
                picker: options.subCategories,
                search: _subCategorySearch,
                label: 'Sub Category',
                hint: 'All Sub Categories',
                icon: Icons.account_tree_outlined,
                isDense: true,
                width: width,
                enabled: category != null,
                disabledHint: 'Select a category first',
                selectedId: _provider.filter(
                  AssetListProvider.subCategoryFilter,
                ),
                onChanged: (id) => _provider.setFilter(
                  AssetListProvider.subCategoryFilter,
                  id,
                ),
              ),
              AssetPickerField(
                picker: options.locations,
                search: _locationSearch,
                label: 'Location',
                hint: 'All Locations',
                icon: Icons.location_on_outlined,
                isDense: true,
                width: width,
                selectedId: _provider.filter(AssetListProvider.locationFilter),
                onChanged: (id) =>
                    _provider.setFilter(AssetListProvider.locationFilter, id),
              ),
              AssetPickerField(
                picker: options.projects,
                search: _projectSearch,
                label: 'Project',
                hint: 'All Projects',
                icon: Icons.work_outline_rounded,
                isDense: true,
                width: width,
                selectedId: _provider.filter(AssetListProvider.projectFilter),
                onChanged: (id) =>
                    _provider.setFilter(AssetListProvider.projectFilter, id),
              ),
              AssetPickerField(
                picker: options.employees,
                search: _custodianSearch,
                label: 'Custodian',
                hint: 'All Custodians',
                icon: Icons.person_outline_rounded,
                isDense: true,
                width: width,
                selectedId: _provider.filter(AssetListProvider.custodianFilter),
                onChanged: (id) =>
                    _provider.setFilter(AssetListProvider.custodianFilter, id),
              ),
              EntityFilterDropdown<MapEntry<String, String>>(
                label: 'Status',
                icon: Icons.flag_outlined,
                isDense: true,
                width: width,
                defaultValue: 'All Statuses',
                items: _provider.choices.statuses.entries.toList(
                  growable: false,
                ),
                displayText: (e) => e.value,
                idOf: (e) => e.key,
                selectedId: _provider.filter(AssetListProvider.statusFilter),
                filterLocally: true,
                onChanged: (v) => _provider.setFilter(
                  AssetListProvider.statusFilter,
                  v as String?,
                ),
              ),
            ],
          );
        },
      );
    },
  );

  List<Widget> _body(AssetListProvider provider) {
    const skeleton = SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 6, itemHeight: 110),
    );
    bool waiting(DataUiStatus status) =>
        status == DataUiStatus.initial || status == DataUiStatus.loading;

    if (waiting(provider.permissionStatus)) return const [skeleton];
    if (!provider.canView) {
      return [
        assetCentredSliver(
          NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              AssetListProvider.feature,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (waiting(provider.utilsStatus)) return const [skeleton];
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        assetCentredSliver(
          AssetMessage(
            icon: Icons.error_outline_rounded,
            text: provider.utilsError!,
            onRetry: _load,
          ),
        ),
      ];
    }
    return switch (provider.listStatus) {
      DataUiStatus.initial || DataUiStatus.loading => const [skeleton],
      DataUiStatus.error => [
        assetCentredSliver(
          AssetMessage(
            icon: Icons.error_outline_rounded,
            text: provider.listError!,
            onRetry: provider.fetch,
          ),
        ),
      ],
      DataUiStatus.empty => [
        assetCentredSliver(
          AssetMessage(
            icon: Icons.inventory_2_outlined,
            text: provider.hasActiveFilters
                ? 'No assets match these filters.'
                : 'There are no assets yet.',
          ),
        ),
      ],
      _ => [
        SliverPadding(
          padding: const EdgeInsets.only(top: 4, bottom: 72),
          sliver: SliverList.builder(
            itemCount: provider.rows.length,
            itemBuilder: (context, index) {
              final row = provider.rows[index];
              return _card(provider, row);
            },
          ),
        ),
      ],
    };
  }

  Widget _card(AssetListProvider provider, AssetRow row) {
    final kind = [?row.categoryName, ?row.subCategoryName].join(' · ');
    return AssetCard(
      title: row.name,
      subtitle: row.code,
      onTap: () => _open(row.id),
      chips: [
        if (row.status.isNotEmpty)
          GenericChip(
            label: assetChoiceLabel(provider.choices.statuses, row.status),
            color: assetStatusColor(row.status),
          ),
      ],
      lines: [
        if (kind.isNotEmpty) (Icons.category_outlined, kind),
        if (row.location != null) (Icons.location_on_outlined, row.location!),
        if (row.custodian != null)
          (Icons.person_outline_rounded, row.custodian!),
        if (row.purchaseCost != null || row.purchaseDate != null)
          (
            Icons.sell_outlined,
            [
              if (row.purchaseCost != null) assetMoney(row.purchaseCost!),
              if (row.purchaseDate != null)
                'Bought ${assetDate(row.purchaseDate)}',
            ].join(' · '),
          ),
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
}
