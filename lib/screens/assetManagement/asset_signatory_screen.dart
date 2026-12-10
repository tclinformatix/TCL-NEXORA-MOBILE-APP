import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_company_model.dart';
import '../../providers/assetManagementProviders/asset_signatory_provider.dart';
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
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/asset_setup_modals.dart';
import 'utils/asset_setup_widgets.dart';

/// Who approves asset requests, sub category by sub category.
class AssetSignatoryScreen extends StatelessWidget {
  const AssetSignatoryScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        AssetSignatoryProvider(context.read<AssetSetupRepository>()),
    child: const _SignatoryPage(),
  );
}

class _SignatoryPage extends StatefulWidget {
  const _SignatoryPage();

  @override
  State<_SignatoryPage> createState() => _SignatoryPageState();
}

class _SignatoryPageState extends State<_SignatoryPage> {
  late final AssetSignatoryProvider _provider = context
      .read<AssetSignatoryProvider>();

  late final DebouncedSearchController _categorySearch;
  late final DebouncedSearchController _subCategorySearch;

  Map<String, TextEditingController> get _pickers => {
    'category': _categorySearch,
    'subCategory': _subCategorySearch,
  };

  @override
  void initState() {
    super.initState();
    _categorySearch = DebouncedSearchController(_provider.searchCategories);
    _subCategorySearch = DebouncedSearchController(
      _provider.searchSubCategories,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final restored = AppNavigation.bindRestorable(
        context,
        _provider,
        extra: () => {'picks': captureFilterPicks(_pickers)},
      );
      if (restored != null) {
        _provider.restoreNavigationState(restored);
        restoreFilterPicks(restored['picks'], _pickers);
      }
      _load();
    });
  }

  @override
  void dispose() {
    _categorySearch.dispose();
    _subCategorySearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.loadUtils();
    if (!mounted) return;
    await _provider.fetchLevels();
  }

  void _openForm([AssetApprovalLevel? level]) => showAssetSheet<void>(
    context,
    AssetApprovalLevelModal(provider: _provider, level: level),
  );

  Future<void> _delete(AssetApprovalLevel level) async {
    final confirmed = await confirmAssetDelete(
      context,
      title: 'Delete Level ${level.number}',
      subtitle: 'Remove ${level.name} from the approval chain?',
    );
    if (confirmed && mounted) await _provider.deleteLevel(level.id);
  }

  void _history(AssetApprovalLevel level) => showAssetHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.assetApprovalLevelHistory(level.id),
    title: 'Approval Level History',
    name: level.name,
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetSignatoryProvider>();
    final ready = provider.utilsStatus == DataUiStatus.loaded;
    final chainShown =
        provider.levelsStatus == DataUiStatus.loaded ||
        provider.levelsStatus == DataUiStatus.empty;

    final picked = [
      provider.categoryId,
      provider.subCategoryId,
    ].nonNulls.length;
    final selection = [
      provider.categoryName,
      provider.subCategoryName,
    ].nonNulls.join(' · ');

    return AppShell(
      currentRoute: AppRoutes.assetSubCategorySignatory,
      endDrawer: _filters(),
      floatingActionButton: !ready
          ? null
          : assetFab([
              if (provider.canViewAllHistory)
                ActionButton(
                  icon: Icons.history_rounded,
                  color: AppTheme.secondaryColor,
                  tooltip: 'View All History',
                  onPressed: () => showAllAssetHistory(
                    context,
                    endpoint: ApiEndpoints.assetApprovalLevelModelHistory,
                    model: 'Approval Level',
                  ),
                ),
              // A level is numbered after the ones already there.
              if (provider.canCreate && chainShown)
                ActionButton(
                  icon: Icons.add_rounded,
                  color: AppTheme.primaryColor,
                  tooltip: 'Add Approval Level',
                  onPressed: _openForm,
                ),
            ]),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _load,
          child: CustomScrollView(
            key: const PageStorageKey('asset_signatories'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Asset Signatories',
                subtitle: selection.isEmpty
                    ? provider.company?.companyName
                    : selection,
                actions: [
                  if (provider.canView)
                    IconButton(
                      tooltip: 'Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: Badge(
                        isLabelVisible: picked > 0,
                        label: Text('$picked'),
                        child: const Icon(Icons.filter_alt_rounded),
                      ),
                    ),
                ],
              ),
              ..._body(
                provider,
                openFilters: () => Scaffold.of(context).openEndDrawer(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(
    AssetSignatoryProvider provider, {
    required VoidCallback openFilters,
  }) {
    const skeleton = SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 4, itemHeight: 90),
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
              AssetSignatoryProvider.feature,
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
    return [_chain(provider, openFilters)];
  }

  Widget _filters() => LayoutBuilder(
    builder: (context, constraints) {
      final double width = constraints.maxWidth > 600
          ? 300
          : constraints.maxWidth;
      return Consumer<AssetSignatoryProvider>(
        builder: (context, provider, _) => FeatureFilterDrawer(
          width: width,
          maxHeight: constraints.maxHeight,
          utilsStatus: provider.utilsStatus,
          utilsError: provider.utilsError,
          onReset: () {
            _categorySearch.clear();
            _subCategorySearch.clear();
            provider.selectCategory(null);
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
                _subCategorySearch.clear();
                provider.selectCompany(id as String?);
              },
            ),
            EntityFilterDropdown<AssetOption>(
              label: 'Category',
              icon: Icons.category_outlined,
              isDense: true,
              width: width,
              defaultValue: 'Select a category',
              items: provider.categoryOptions.items,
              displayText: (o) => o.label,
              idOf: (o) => o.id,
              selectedId: provider.categoryId,
              searchController: _categorySearch,
              searchHint: 'Search categories',
              hasMore: provider.categoryOptions.hasMore,
              isLoadingMore: provider.categoryOptions.isLoadingMore,
              onLoadMore: provider.loadMoreCategories,
              onChanged: (id) {
                _subCategorySearch.clear();
                provider.selectCategory(id as String?);
              },
            ),
            EntityFilterDropdown<AssetOption>(
              label: 'Sub Category',
              icon: Icons.account_tree_outlined,
              isDense: true,
              width: width,
              defaultValue: 'Select a sub category',
              enabled: provider.categoryId != null,
              disabledHint: 'Select a category first',
              items: provider.subCategoryOptions.items,
              displayText: (o) => o.label,
              idOf: (o) => o.id,
              selectedId: provider.subCategoryId,
              searchController: _subCategorySearch,
              searchHint: 'Search sub categories',
              hasMore: provider.subCategoryOptions.hasMore,
              isLoadingMore: provider.subCategoryOptions.isLoadingMore,
              onLoadMore: provider.loadMoreSubCategories,
              onChanged: (id) => provider.selectSubCategory(id as String?),
            ),
          ],
        ),
      );
    },
  );

  Widget _chain(AssetSignatoryProvider provider, VoidCallback openFilters) {
    Widget centred(Widget child) =>
        SliverFillRemaining(hasScrollBody: false, child: Center(child: child));

    return switch (provider.levelsStatus) {
      DataUiStatus.initial => centred(
        AssetMessage(
          icon: Icons.how_to_reg_outlined,
          text: 'Pick a sub category to see who approves its requests.',
          actionLabel: 'Open Filters',
          actionIcon: Icons.filter_alt_rounded,
          onAction: openFilters,
        ),
      ),
      DataUiStatus.loading => const SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 3, itemHeight: 90),
      ),
      DataUiStatus.error => centred(
        AssetMessage(
          icon: Icons.error_outline_rounded,
          text: provider.levelsError!,
          onRetry: provider.fetchLevels,
        ),
      ),
      DataUiStatus.empty => centred(
        const AssetMessage(
          icon: Icons.how_to_reg_outlined,
          text: 'No approval levels yet for this sub category.',
        ),
      ),
      _ => SliverPadding(
        padding: const EdgeInsets.only(bottom: 72),
        sliver: SliverList.builder(
          itemCount: provider.levels.length,
          itemBuilder: (context, index) {
            final level = provider.levels[index];
            return AssetCard(
              title: 'Level ${level.number} · ${level.name}',
              subtitle: assetCount(
                level.signatories.length,
                'signatory',
                'signatories',
              ),
              lines: [
                for (final person in level.signatories)
                  (
                    Icons.person_outline_rounded,
                    [person.label, ?person.designation].join(' · '),
                  ),
              ],
              actions: [
                if (provider.canUpdate)
                  (
                    icon: Icons.edit_rounded,
                    label: 'Edit',
                    onTap: () => _openForm(level),
                  ),
                if (provider.canViewHistory)
                  (
                    icon: Icons.history_rounded,
                    label: 'View History',
                    onTap: () => _history(level),
                  ),
                // Only the last level can go: the chain cannot have a gap.
                if (provider.canDelete && index == provider.levels.length - 1)
                  (
                    icon: Icons.delete_outline_rounded,
                    label: 'Delete',
                    onTap: () => _delete(level),
                  ),
              ],
            );
          },
        ),
      ),
    };
  }
}
