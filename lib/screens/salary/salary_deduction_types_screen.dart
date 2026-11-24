import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salary/salary_deduction_type_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/salaryProviders/salary_deduction_type_provider.dart';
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
import 'modals/salary_deduction_type_modals.dart';
import 'utils/salary_type_utils.dart';
import '../../routes/app_navigation.dart';

/// Salary Deduction Types (`salary-deduction-type`): a paginated list with a
/// filter drawer. A card opens the details page, where edit and delete live;
/// the card's own menu only holds the record's audit history.
class SalaryDeductionTypesScreen extends StatefulWidget {
  const SalaryDeductionTypesScreen({super.key});

  @override
  State<SalaryDeductionTypesScreen> createState() =>
      _SalaryDeductionTypesScreenState();
}

class _SalaryDeductionTypesScreenState
    extends State<SalaryDeductionTypesScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<SalaryDeductionTypeProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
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
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<SalaryDeductionTypeProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<SalaryDeductionTypeProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<SalaryDeductionTypeProvider>().clearSearch();
  }

  // ── Sheets ────────────────────────────────────────────────────────────────

  void _openDetails(int id) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.salaryDeductionTypeDetails,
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
        baseEndpoint: ApiEndpoints.salaryDeductionTypeModelHistory,
        fallbackModelName: 'Salary Deduction Type',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    SalaryDeductionTypeModel deductionType,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<SalaryDeductionTypeProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: deductionType.id, force: true),
            title: 'Salary Deduction Type History',
            moduleHeaderWidget: Text(
              deductionType.deductionCode.isEmpty
                  ? deductionType.deductionName
                  : '${deductionType.deductionName} '
                        '(${deductionType.deductionCode})',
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
    SalaryDeductionTypeProvider provider,
  ) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => SalaryDeductionTypeFormModal(
        companies: provider.filterCompanies,
        calculationTypes: provider.calculationTypes,
        categories: provider.categories,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createDeductionType(result);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryDeductionTypeProvider>();

    return AppShell(
      currentRoute: AppRoutes.salaryDeductionTypes,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.deductionTypes.isNotEmpty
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
              key: const PageStorageKey('salary_deduction_types'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Salary Deduction Types',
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
                        hint: 'Search by name or code...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Salary Deduction Type Filters',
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
                        PermissionFeature.salaryDeductionType,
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
                    provider.listError ??
                        'Failed to load salary deduction types',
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

  Widget? _buildFab(
    BuildContext context,
    SalaryDeductionTypeProvider provider,
  ) {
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
          tooltip: 'View Salary Deduction Type History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Salary Deduction Type',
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

  Widget _buildListView(SalaryDeductionTypeProvider provider) {
    final items = provider.deductionTypes;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return SalaryDeductionTypeListCard(
            deductionType: item,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(item.id),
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
        return Consumer<SalaryDeductionTypeProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 5,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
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
                  },
                ),

                EntityFilterDropdown<SalaryTypeChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Category',
                  icon: Icons.category_outlined,
                  defaultValue: 'All Categories',
                  items: provider.categories,
                  displayText: (c) => c.label,
                  idOf: (c) => c.value,
                  selectedId: provider.selectedCategory,
                  onChanged: (value) =>
                      provider.selectCategory(value as String?),
                ),

                EntityFilterDropdown<SalaryTypeChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Calculation Type',
                  icon: Icons.calculate_outlined,
                  defaultValue: 'All Calculation Types',
                  items: provider.calculationTypes,
                  displayText: (c) => c.label,
                  idOf: (c) => c.value,
                  selectedId: provider.selectedCalculationType,
                  onChanged: (value) =>
                      provider.selectCalculationType(value as String?),
                ),

                EntityFilterDropdown<SalaryTypeFlagOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Mandatory Status',
                  icon: Icons.verified_outlined,
                  defaultValue: 'All',
                  items: provider.mandatoryOptions,
                  displayText: (o) => o.label,
                  idOf: (o) => o.value,
                  selectedId: provider.selectedMandatory,
                  onChanged: (value) =>
                      provider.selectMandatory(value as bool?),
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

  Widget _noItemsView(SalaryDeductionTypeProvider provider) {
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
                    : Icons.remove_circle_outline_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered
                    ? 'No Results Found'
                    : 'No Salary Deduction Types Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No salary deduction types found. Create the first one.',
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
                  label: const Text('Create Salary Deduction Type'),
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
            'No Company Selected.\nSelect a company from filters to load Salary Deduction Types.',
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

// ── Salary Deduction Type List Card ───────────────────────────────────────────

/// One deduction type. The card opens the details page; the menu holds the
/// record's audit history, and is absent when the permission is not held.
class SalaryDeductionTypeListCard extends StatelessWidget {
  final SalaryDeductionTypeModel deductionType;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onViewHistory;

  const SalaryDeductionTypeListCard({
    super.key,
    required this.deductionType,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMenu = hasAuditViewPermission && onViewHistory != null;
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final cap = deductionType.maxDeductionAmount;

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
                                  label: deductionType.deductionCode,
                                  color: AppTheme.primaryColor,
                                  fontSize: chipFontSize,
                                ),

                                SolidColorChip(
                                  label: salaryTypeStatusLabel(
                                    deductionType.isActive,
                                  ),
                                  color: salaryTypeStatusColor(
                                    deductionType.isActive,
                                  ),
                                  fontSize: chipFontSize,
                                ),
                              ],
                            ),
                          ),

                          Text(
                            deductionType.deductionName,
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
                      title: 'Calculation:',
                      value: salaryTypeCalculationLabel(
                        calculationType: deductionType.calculationType,
                        display: deductionType.calculationTypeDisplay,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),

                    TitleValueText(
                      title: 'Default:',
                      value: formatSalaryTypeDefault(
                        deductionType.defaultAmount,
                        isPercentage: deductionType.isPercentage,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),

                    if (cap != null)
                      TitleValueText(
                        title: 'Max Cap:',
                        value: formatSalaryTypeAmount(cap),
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
                      label: deductionType.categoryDisplay.isEmpty
                          ? deductionType.category
                          : deductionType.categoryDisplay,
                      color: salaryTypeCategoryColor(deductionType.category),
                      fontSize: chipFontSize,
                    ),
                    GenericChip(
                      label: deductionType.isMandatory
                          ? 'Mandatory'
                          : 'Optional',
                      color: deductionType.isMandatory
                          ? AppTheme.dangerColor
                          : Colors.grey,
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
