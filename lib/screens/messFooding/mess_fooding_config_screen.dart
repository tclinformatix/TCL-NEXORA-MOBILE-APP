import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_config_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/messFoodingProviders/mess_fooding_config_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/mess_fooding_config_modals.dart';
import '../../routes/app_navigation.dart';

/// Mess Fooding Config (`mess-fooding-config`): the company + location pairs a
/// mess is set up for. A paginated list with a filter drawer; tapping a card
/// opens a read-only sheet, and delete / history are the card's own menu.
class MessFoodingConfigScreen extends StatefulWidget {
  const MessFoodingConfigScreen({super.key});

  @override
  State<MessFoodingConfigScreen> createState() =>
      _MessFoodingConfigScreenState();
}

class _MessFoodingConfigScreenState extends State<MessFoodingConfigScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterLocationSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _locationSearchDebounce;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side location search is driven by listening on the controller.
    _filterLocationSearchController.addListener(_onLocationSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<MessFoodingConfigProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider, extra: () => {'picks': captureFilterPicks({'location': _filterLocationSearchController})});
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {'location': _filterLocationSearchController});
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterLocationSearchController
      ..removeListener(_onLocationSearchChanged)
      ..dispose();
    _searchDebounce?.cancel();
    _locationSearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<MessFoodingConfigProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<MessFoodingConfigProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<MessFoodingConfigProvider>().clearSearch();
  }

  void _onLocationSearchChanged() {
    _locationSearchDebounce?.cancel();
    _locationSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<MessFoodingConfigProvider>().searchFilterLocations(
        _filterLocationSearchController.text,
      );
    });
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetailsModal(BuildContext context, MessFoodingConfigModel config) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => MessFoodingConfigDetailsModal(config: config),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.messFoodingConfigModelHistory,
        fallbackModelName: 'Mess Fooding',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    MessFoodingConfigModel config,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<MessFoodingConfigProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(config.id, force: true),
            title: 'Mess Fooding Config History',
            moduleHeaderWidget: Text(
              config.locationName,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Future<void> _openCreateModal(
    BuildContext context,
    MessFoodingConfigProvider provider,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => MessFoodingConfigFormModal(company: company),
    );

    if (result == null || !context.mounted) return;
    await provider.createConfig(result);
  }

  Widget _configSummary(BuildContext context, MessFoodingConfigModel config) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          config.locationName,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(config.companyName, style: theme.textTheme.labelLarge),
      ],
    );
  }

  void _confirmDelete(
    BuildContext context,
    MessFoodingConfigProvider provider,
    MessFoodingConfigModel config,
  ) {
    var busy = false;
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Mess Fooding Config',
        subtitle: 'Are you sure you want to delete this mess fooding config?',
        content: _configSummary(dialogContext, config),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          await provider.deleteConfig(config.id);
          if (!dialogContext.mounted) return;
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessFoodingConfigProvider>();

    return AppShell(
      currentRoute: AppRoutes.messFoodingConfig,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.configs.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Mess Fooding Config',
                  subtitle: provider.selectedCompany?.name,
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 16,
                        right: 16,
                        bottom: 8,
                        top: 6,
                      ),
                      child: CustomTextFormField(
                        controller: _searchController,
                        hint: 'Search by location name...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Mess Fooding Config Filters',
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

                if (provider.permissionStatus == DataUiStatus.initial ||
                    provider.permissionStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 70),
                  ),
                ] else if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.messFoodingConfig,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 70),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.utilsError ?? 'Failed to load filter data',
                  ),
                ] else if (provider.selectedCompany == null &&
                    provider.utilsStatus == DataUiStatus.loaded) ...[
                  _noCompanySelectedView(),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.listError ?? 'Failed to load mess fooding configs',
                  ),
                ] else if (provider.listStatus == DataUiStatus.empty) ...[
                  _noItemsView(provider),
                ] else if (provider.listStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  _buildListView(provider),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget? _buildFab(BuildContext context, MessFoodingConfigProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;
    final canShowModelHistory = provider.hasAuditViewModelPermission;

    final actions = [
      if (canShowModelHistory)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Mess Fooding Config History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Mess Fooding Config',
          onPressed: () => _openCreateModal(context, provider),
        ),
    ];

    if (actions.isEmpty) return null;

    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }

    return ExpandableFab(
      distance: 112,
      children: [
        for (final action in actions)
          ActionButton(
            onPressed: action.onPressed,
            icon: action.icon,
            color: action.color,
            tooltip: action.tooltip,
          ),
      ],
    );
  }

  Widget _buildListView(MessFoodingConfigProvider provider) {
    final configs = provider.configs;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: configs.length,
        itemBuilder: (context, index) {
          final config = configs[index];
          return MessFoodingConfigListCard(
            config: config,
            hasDeletePermission: provider.hasDeletePermission,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetailsModal(context, config),
            onDelete: () => _confirmDelete(context, provider, config),
            onViewHistory: () => _openHistoryByIdModal(context, config),
          );
        },
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<MessFoodingConfigProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 2,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterLocationSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<MessFoodingCompanyModel>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _filterCompanySearchController.clear();
                    _filterLocationSearchController.clear();
                  },
                ),

                EntityFilterDropdown<MessFoodingLocationOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                  defaultValue: 'All Locations',
                  items: provider.filterLocations,
                  displayText: (l) => l.label,
                  idOf: (l) => l.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _filterLocationSearchController,
                  hasMore: provider.filterLocationsHasMore,
                  isLoadingMore: provider.filterLocationsLoadingMore,
                  onLoadMore: provider.loadMoreFilterLocations,
                  onChanged: (id) {
                    provider.selectLocation(id as int?);
                    _filterLocationSearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _messageView(String message) {
    return SliverFillRemaining(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _noItemsView(MessFoodingConfigProvider provider) {
    final isFiltered = provider.hasActiveFilters;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered
                    ? Icons.search_off_rounded
                    : Icons.restaurant_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered
                    ? 'No Results Found'
                    : 'No Mess Fooding Configs Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No mess fooding configs found. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered &&
                  provider.hasCreatePermission &&
                  provider.selectedCompany != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Mess Fooding Config'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect a company from filters to load Mess Fooding Configs.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

// ── Mess Fooding Config List Card ─────────────────────────────────────────────

/// One config. The card opens the details sheet; the menu holds the record's
/// actions, each only when its permission is held (and the menu is absent when
/// none is).
class MessFoodingConfigListCard extends StatelessWidget {
  final MessFoodingConfigModel config;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const MessFoodingConfigListCard({
    super.key,
    required this.config,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canDelete = hasDeletePermission && onDelete != null;
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;
    final hasMenu = canDelete || canViewHistory;

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  12,
                  12,
                  hasMenu ? 0 : 12,
                  12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    Text(
                      config.locationName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      config.companyName,
                      style: theme.textTheme.labelLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
            if (hasMenu)
              PopupMenuButton(
                itemBuilder: (context) => [
                  if (canDelete)
                    PopupMenuItem(
                      onTap: onDelete,
                      child: const Text('Delete'),
                    ),
                  if (canViewHistory)
                    PopupMenuItem(
                      onTap: onViewHistory,
                      child: const Text('View History'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
