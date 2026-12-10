import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_company_model.dart';
import '../../providers/assetManagementProviders/asset_class_list_provider.dart';
import '../../repositories/assetManagementRepositories/asset_setup_repository.dart';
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
import 'modals/asset_setup_modals.dart';
import 'utils/asset_setup_widgets.dart';

/// Opens a category's or sub category's own page.
Future<Object?> openAssetClass(
  AssetClassKind kind,
  String id,
  String companyId,
) async => AppRoutes.navigatorKey.currentState?.pushNamed(
  kind.isCategory
      ? AppRoutes.assetCategoryDetails
      : AppRoutes.assetSubCategoryDetails,
  arguments: (id: id, companyId: companyId),
);

/// The body of the Asset Categories and Asset Sub Categories pages.
class AssetClassListView extends StatelessWidget {
  final AssetClassKind kind;

  const AssetClassListView({super.key, required this.kind});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => AssetClassListProvider(
      repository: context.read<AssetSetupRepository>(),
      kind: kind,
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
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  late final DebouncedSearchController _categorySearch;
  Timer? _searchDebounce;

  late final AssetClassListProvider _provider = context
      .read<AssetClassListProvider>();

  AssetClassKind get _kind => _provider.kind;

  @override
  void initState() {
    super.initState();
    _categorySearch = DebouncedSearchController(_provider.searchCategories);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Back navigation returning here brings the user's filters back.
      final restored = AppNavigation.bindRestorable(
        context,
        _provider,
        extra: () => {
          'picks': captureFilterPicks({'category': _categorySearch}),
        },
      );
      if (restored != null) {
        _provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {'category': _categorySearch});
      }
      _load();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _jumpController.dispose();
    _categorySearch.dispose();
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

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(AssetClassRow row) async {
    await openAssetClass(_kind, row.id, _provider.companyId!);
    // It may have been renamed or deleted there.
    if (mounted) await _provider.fetch();
  }

  void _create() => showAssetSheet<void>(
    context,
    _kind.isCategory
        ? AssetCategoryFormModal(
            choices: _provider.choices,
            onSave: _provider.create,
          )
        : AssetSubCategoryFormModal(
            categories: _provider,
            onSave: _provider.create,
          ),
  );

  Future<void> _delete(AssetClassRow row) async {
    final confirmed = await confirmAssetDelete(
      context,
      title: 'Delete ${_kind.label}',
      subtitle: 'Delete ${row.name}?',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(AssetClassRow row) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: _kind.isCategory
        ? ApiEndpoints.assetCategoryHistoryById(row.id)
        : ApiEndpoints.assetSubCategoryHistoryById(row.id),
    title: '${_kind.label} History',
    name: row.name,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetClassListProvider>();
    final showList = provider.rows.isNotEmpty;

    return AppShell(
      currentRoute: _kind.isCategory
          ? AppRoutes.assetCategory
          : AppRoutes.assetSubCategory,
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
                    endpoint: _kind.modelHistoryEndpoint,
                    model: _kind.label,
                  ),
                ),
              if (provider.canCreate)
                ActionButton(
                  icon: Icons.add_rounded,
                  color: AppTheme.primaryColor,
                  tooltip: 'New ${_kind.label}',
                  onPressed: _create,
                ),
            ]),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _load,
          child: CustomScrollView(
            key: PageStorageKey(_kind.name),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: _kind.plural,
                subtitle: provider.company?.companyName,
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search by name or code...',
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
                          isLabelVisible: provider.categoryId != null,
                          label: const Text('1'),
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
      return Consumer<AssetClassListProvider>(
        builder: (context, provider, _) => FeatureFilterDrawer(
          width: width,
          maxHeight: constraints.maxHeight,
          utilsStatus: provider.utilsStatus,
          utilsError: provider.utilsError,
          skeletonItemCount: 2,
          onReset: () {
            _searchDebounce?.cancel();
            _searchController.clear();
            _categorySearch.clear();
            provider.resetFilters();
            setState(() {});
          },
          children: [
            CompanyFilterDropdown<UtilsCompanyModel>(
              isDense: true,
              width: width,
              defaultValue: 'Select company',
              items: provider.choices.companies,
              displayText: (c) => c.companyName,
              idOf: (c) => c.id,
              selectedId: provider.companyId,
              filterLocally: true,
              onChanged: (id) {
                _categorySearch.clear();
                provider.selectCompany(id as String?);
              },
            ),
            if (!provider.kind.isCategory)
              EntityFilterDropdown<AssetOption>(
                label: 'Category',
                icon: Icons.category_outlined,
                isDense: true,
                width: width,
                defaultValue: 'All Categories',
                items: provider.categoryOptions.items,
                displayText: (o) => o.label,
                idOf: (o) => o.id,
                selectedId: provider.categoryId,
                searchController: _categorySearch,
                searchHint: 'Search categories',
                hasMore: provider.categoryOptions.hasMore,
                isLoadingMore: provider.categoryOptions.isLoadingMore,
                onLoadMore: provider.loadMoreCategories,
                onChanged: (id) => provider.selectCategory(id as String?),
              ),
          ],
        ),
      );
    },
  );

  List<Widget> _body(AssetClassListProvider provider) {
    const skeleton = SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 6, itemHeight: 90),
    );
    bool waiting(DataUiStatus status) =>
        status == DataUiStatus.initial || status == DataUiStatus.loading;
    Widget centred(Widget child) =>
        SliverFillRemaining(hasScrollBody: false, child: Center(child: child));

    if (waiting(provider.permissionStatus)) return const [skeleton];
    if (!provider.canView) {
      return [
        centred(
          NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              _kind.feature,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (waiting(provider.utilsStatus)) return const [skeleton];
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        centred(
          AssetMessage(
            icon: Icons.error_outline_rounded,
            text: provider.utilsError!,
            onRetry: _load,
          ),
        ),
      ];
    }
    final plural = _kind.plural.toLowerCase();
    return switch (provider.listStatus) {
      DataUiStatus.initial || DataUiStatus.loading => const [skeleton],
      DataUiStatus.error => [
        centred(
          AssetMessage(
            icon: Icons.error_outline_rounded,
            text: provider.listError!,
            onRetry: provider.fetch,
          ),
        ),
      ],
      DataUiStatus.empty => [
        centred(
          AssetMessage(
            icon: Icons.category_outlined,
            text: provider.hasActiveFilters
                ? 'No $plural match these filters.'
                : 'There are no $plural yet.',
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
              return AssetClassCard(
                row: row,
                methods: provider.choices.depreciationMethods,
                onTap: () => _open(row),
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
            },
          ),
        ),
      ],
    };
  }
}

/// A category or sub category in a list.
class AssetClassCard extends StatelessWidget {
  final AssetClassRow row;
  final Map<String, String> methods;
  final VoidCallback onTap;
  final List<AssetAction> actions;

  const AssetClassCard({
    super.key,
    required this.row,
    this.methods = const {},
    required this.onTap,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final subCategories = row.subCategoryCount;
    return AssetCard(
      title: row.name,
      subtitle: row.categoryName,
      onTap: onTap,
      actions: actions,
      chips: [
        if (row.code.isNotEmpty)
          GenericChip(label: row.code, color: Colors.indigo),
        if (row.isDepreciable != null)
          GenericChip(
            label: row.isDepreciable! ? 'Depreciable' : 'Not depreciable',
            color: row.isDepreciable! ? Colors.teal : Colors.blueGrey,
          ),
      ],
      lines: [
        if (row.isDepreciable == true && row.depreciationMethod != null)
          (
            Icons.trending_down_rounded,
            assetChoiceLabel(methods, row.depreciationMethod),
          ),
        (
          Icons.inventory_2_outlined,
          [
            if (subCategories != null)
              assetCount(subCategories, 'sub category', 'sub categories'),
            assetCount(row.assetCount, 'asset'),
          ].join(' · '),
        ),
      ],
    );
  }
}
