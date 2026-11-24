import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_structure_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../providers/salaryProviders/salary_structure_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/salary_structure_action_modals.dart';
import 'modals/salary_structure_analytics_modal.dart';
import 'modals/salary_structure_compare_modal.dart';
import 'modals/salary_structure_form_modal.dart';
import 'utils/salary_structure_utils.dart';
import 'utils/salary_type_utils.dart';
import '../../routes/app_navigation.dart';

/// Salary Structures (`salary-structures`): a paginated list with a filter
/// drawer and a search. A card opens the details page, where edit, delete, the
/// components and the assigned employees live; the card's own menu holds clone
/// and the record's audit history. The app bar offers the company analytics and
/// the side-by-side comparison (both need the `analysis` permission).
class SalaryStructuresScreen extends StatefulWidget {
  const SalaryStructuresScreen({super.key});

  @override
  State<SalaryStructuresScreen> createState() => _SalaryStructuresScreenState();
}

class _SalaryStructuresScreenState extends State<SalaryStructuresScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterGradeSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _gradeDebounce;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // grade search is driven by listening on its controller.
    _filterGradeSearchController.addListener(_onGradeSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<SalaryStructureProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({'grade': _filterGradeSearchController}),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'grade': _filterGradeSearchController,
        });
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
    _filterGradeSearchController.dispose();
    _searchDebounce?.cancel();
    _gradeDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<SalaryStructureProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<SalaryStructureProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<SalaryStructureProvider>().clearSearch();
  }

  void _onGradeSearchChanged() {
    _gradeDebounce?.cancel();
    _gradeDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      final provider = context.read<SalaryStructureProvider>();
      final text = _filterGradeSearchController.text.trim();
      // Reset and company changes empty the box without wanting a re-search.
      if (text == provider.gradeSearchText) return;
      provider.searchGrades(text);
    });
  }

  // ── Sheets ────────────────────────────────────────────────────────────────

  void _openDetails(int id) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.salaryStructureDetails,
      arguments: id,
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.salaryStructureModelHistory,
        fallbackModelName: 'Salary Structure',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    SalaryStructureModel structure,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<SalaryStructureProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: structure.id, force: true),
            title: 'Salary Structure History',
            moduleHeaderWidget: Text(
              structure.structureName,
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
    SalaryStructureProvider provider,
  ) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => SalaryStructureFormModal(
        companies: provider.filterCompanies,
        salaryTypes: provider.salaryTypes,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createStructure(result);
  }

  Future<void> _cloneStructure(
    BuildContext context,
    SalaryStructureProvider provider,
    SalaryStructureModel structure,
  ) async {
    final name = await askSalaryStructureCloneName(
      context,
      structureName: structure.structureName,
    );
    if (name == null || !context.mounted) return;
    await provider.cloneStructure(structure.id, name);
  }

  void _openAnalytics(BuildContext context, SalaryStructureProvider provider) {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryStructureAnalyticsModal(
        companyId: companyId,
        companyName: provider.selectedCompany?.name,
      ),
    );
  }

  void _openCompare(BuildContext context, SalaryStructureProvider provider) {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryStructureCompareModal(companyId: companyId),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructureProvider>();

    return AppShell(
      currentRoute: AppRoutes.salaryStructures,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.structures.isNotEmpty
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
              key: const PageStorageKey('salary_structures'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Salary Structures',
                  subtitle: provider.selectedCompany?.name,
                  actions: _appBarActions(context, provider),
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
                        hint: 'Search by name or grade...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Salary Structure Filters',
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
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.salaryStructures,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                  _messageView(provider.utilsError ?? 'Failed to load filters'),
                ] else if (provider.selectedCompany == null &&
                    provider.utilsStatus == DataUiStatus.loaded) ...[
                  _noCompanySelectedView(),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.listError ?? 'Failed to load salary structures',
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

  /// Analytics and Compare, for a user with `analysis` and a company picked.
  List<Widget>? _appBarActions(
    BuildContext context,
    SalaryStructureProvider provider,
  ) {
    if (!provider.hasViewPermission ||
        !provider.hasAnalysisPermission ||
        provider.selectedCompany == null) {
      return null;
    }
    return [
      IconButton(
        tooltip: 'Compare Structures',
        onPressed: () => _openCompare(context, provider),
        icon: const Icon(Icons.compare_arrows_rounded),
      ),
      IconButton(
        tooltip: 'Salary Structure Analytics',
        onPressed: () => _openAnalytics(context, provider),
        icon: const Icon(Icons.analytics_outlined),
      ),
    ];
  }

  Widget? _buildFab(BuildContext context, SalaryStructureProvider provider) {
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
          tooltip: 'View Salary Structure History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Salary Structure',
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

  Widget _buildListView(SalaryStructureProvider provider) {
    final items = provider.structures;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return SalaryStructureListCard(
            structure: item,
            salaryTypes: provider.salaryTypes,
            hasCreatePermission: provider.hasCreatePermission,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(item.id),
            onClone: () => _cloneStructure(context, provider, item),
            onViewHistory: () => _openHistoryByIdModal(context, item),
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
        return Consumer<SalaryStructureProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 4,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterGradeSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<SalaryTypeCompanyModel>(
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
                    _filterGradeSearchController.clear();
                  },
                ),

                EntityFilterDropdown<SalaryStructureGradeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Salary Grade',
                  icon: Icons.stacked_bar_chart_rounded,
                  defaultValue: 'All Salary Grades',
                  items: provider.gradeOptions,
                  displayText: (g) => g.label,
                  idOf: (g) => g.id,
                  selectedId: provider.selectedGradeId,
                  searchController: _filterGradeSearchController,
                  isLoading: provider.optionsStatus == DataUiStatus.loading,
                  hasMore: provider.gradesHasMore,
                  isLoadingMore: provider.gradesLoadingMore,
                  onLoadMore: provider.loadMoreGrades,
                  onChanged: (id) {
                    provider.selectGrade(id as int?);
                    _filterGradeSearchController.clear();
                  },
                ),

                EntityFilterDropdown<SalaryTypeChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Salary Type',
                  icon: Icons.payments_outlined,
                  defaultValue: 'All Salary Types',
                  items: provider.salaryTypes,
                  displayText: (c) => c.label,
                  idOf: (c) => c.value,
                  selectedId: provider.selectedSalaryType,
                  onChanged: (value) =>
                      provider.selectSalaryType(value as String?),
                ),

                EntityFilterDropdown<SalaryTypeFlagOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.toggle_on_outlined,
                  defaultValue: 'All Statuses',
                  items: provider.statusOptions,
                  displayText: (o) => o.label,
                  idOf: (o) => o.value,
                  selectedId: provider.selectedStatus,
                  onChanged: (value) => provider.selectStatus(value as bool?),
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

  Widget _noItemsView(SalaryStructureProvider provider) {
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
                isFiltered ? Icons.search_off_rounded : Icons.layers_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Salary Structures Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No salary structures found. Create the first one.',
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
                  label: const Text('Create Salary Structure'),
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
            'No Company Selected.\nSelect a company from filters to load Salary Structures.',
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

// ── Salary Structure List Card ────────────────────────────────────────────────

/// One structure. The card opens the details page; the menu holds clone (needs
/// `create`) and the record's audit history, and is absent when neither is
/// permitted.
class SalaryStructureListCard extends StatelessWidget {
  final SalaryStructureModel structure;
  final List<SalaryTypeChoice> salaryTypes;
  final bool hasCreatePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onClone;
  final VoidCallback? onViewHistory;

  const SalaryStructureListCard({
    super.key,
    required this.structure,
    this.salaryTypes = defaultSalaryStructureTypes,
    required this.hasCreatePermission,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onClone,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final canClone = hasCreatePermission && onClone != null;
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;
    final hasMenu = canClone || canViewHistory;
    final grade = structure.salaryGradeName;

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, right: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                GenericChip(
                                  label: grade == null || grade.isEmpty
                                      ? 'No grade'
                                      : grade,
                                  color: AppTheme.primaryColor,
                                  fontSize: chipFontSize,
                                ),

                                SolidColorChip(
                                  label: salaryTypeStatusLabel(
                                    structure.isActive,
                                  ),
                                  color: salaryTypeStatusColor(
                                    structure.isActive,
                                  ),
                                  fontSize: chipFontSize,
                                ),
                              ],
                            ),
                          ),

                          Text(
                            structure.structureName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (hasMenu) ...[
                    PopupMenuButton(
                      itemBuilder: (context) => [
                        if (canClone)
                          PopupMenuItem(
                            onTap: onClone,
                            child: const Text('Clone'),
                          ),
                        if (canViewHistory)
                          PopupMenuItem(
                            onTap: onViewHistory,
                            child: const Text('View History'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),

              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  spacing: 30,
                  runSpacing: 2,
                  children: [
                    TitleValueText(
                      title: 'Type:',
                      value: salaryStructureTypeLabel(
                        structure.salaryType,
                        choices: salaryTypes,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),

                    TitleValueText(
                      title: structure.isHourly ? 'Rate:' : 'Salary:',
                      value: formatSalaryStructureAmount(
                        structure.amount,
                        hourly: structure.isHourly,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(top: 4, right: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    GenericChip(
                      label: salaryStructureCountLabel(
                        structure.allowancesCount,
                        'Allowance',
                      ),
                      color: Colors.green,
                      fontSize: chipFontSize,
                    ),
                    GenericChip(
                      label: salaryStructureCountLabel(
                        structure.deductionsCount,
                        'Deduction',
                      ),
                      color: Colors.orange,
                      fontSize: chipFontSize,
                    ),
                    GenericChip(
                      label: salaryStructureCountLabel(
                        structure.employeesCount,
                        'Employee',
                      ),
                      color: Colors.indigo,
                      fontSize: chipFontSize,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
