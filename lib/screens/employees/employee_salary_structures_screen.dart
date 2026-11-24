import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/employee/add_employee_models.dart'
    show EmployeeSalaryStructureOption;
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_salary_structure_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../providers/employeeProviders/employee_salary_structures_provider.dart';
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
import '../salary/utils/salary_structure_utils.dart';
import '../salary/utils/salary_type_utils.dart';
import 'employee_salary_structure_details_screen.dart';
import 'modals/employee_salary_structure_form_modal.dart';
import 'utils/employee_salary_structure_utils.dart';
import 'utils/employee_widgets.dart';
import '../../routes/app_navigation.dart';

/// Employee Salary Structures (`employee-salary-structures`): which salary
/// structure each employee is paid on. A paginated list with a filter drawer
/// (company → employee / salary structure, and the status) and a search. A card
/// opens the details page, where edit, delete and the salary breakdown live; the
/// card's own menu holds the record's audit history, and the button at the
/// bottom assigns a structure and shows the feature's audit history.
class EmployeeSalaryStructuresScreen extends StatefulWidget {
  const EmployeeSalaryStructuresScreen({super.key});

  @override
  State<EmployeeSalaryStructuresScreen> createState() =>
      _EmployeeSalaryStructuresScreenState();
}

class _EmployeeSalaryStructuresScreenState
    extends State<EmployeeSalaryStructuresScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();

  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a server-searched pick when the drawer is reopened.
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _structureSearchController = TextEditingController();

  Timer? _searchDebounce;
  Timer? _employeeDebounce;
  Timer? _structureDebounce;

  @override
  void initState() {
    super.initState();
    _employeeSearchController.addListener(
      () => _debounceLookup(
        _employeeDebounce,
        (timer) => _employeeDebounce = timer,
        (provider) => provider.searchEmployees(_employeeSearchController.text),
      ),
    );
    _structureSearchController.addListener(
      () => _debounceLookup(
        _structureDebounce,
        (timer) => _structureDebounce = timer,
        (provider) =>
            provider.searchStructures(_structureSearchController.text),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<EmployeeSalaryStructuresProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'employee': _employeeSearchController,
            'structure': _structureSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'employee': _employeeSearchController,
          'structure': _structureSearchController,
        });
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _structureSearchController.dispose();
    _searchDebounce?.cancel();
    _employeeDebounce?.cancel();
    _structureDebounce?.cancel();
    super.dispose();
  }

  /// Runs [search] 500 ms after the last keystroke in a filter's search box.
  void _debounceLookup(
    Timer? current,
    void Function(Timer timer) keep,
    void Function(EmployeeSalaryStructuresProvider provider) search,
  ) {
    current?.cancel();
    keep(
      Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        search(context.read<EmployeeSalaryStructuresProvider>());
      }),
    );
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeeSalaryStructuresProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<EmployeeSalaryStructuresProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<EmployeeSalaryStructuresProvider>().clearSearch();
  }

  // ── Sheets ────────────────────────────────────────────────────────────────

  void _openDetails(
    EmployeeSalaryStructureModel assignment,
    EmployeeSalaryStructuresProvider provider,
  ) {
    final company = provider.selectedCompany;
    if (company == null) return;
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeeSalaryStructureDetails,
      arguments: EmployeeSalaryStructureDetailsArgs(
        id: assignment.id,
        companyId: company.id,
      ),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint:
            ApiEndpoints.employeeSalaryStructureAssignmentModelHistory,
        fallbackModelName: 'Employee Salary Structure',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    EmployeeSalaryStructureModel assignment,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<EmployeeSalaryStructuresProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById('${assignment.id}', force: true),
            title: 'Employee Salary Structure History',
            moduleHeaderWidget: Text(
              '${assignment.displayName} - ${assignment.structureName}',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            data: provider.historyById,
            status: provider.historyStatus,
            error: provider.historyError,
          );
        },
      ),
    );
  }

  Future<void> _openCreateModal(
    BuildContext context,
    EmployeeSalaryStructuresProvider provider,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => EmployeeSalaryStructureFormModal(
        companyId: company.id,
        companies: provider.companies,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createAssignment(result);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeSalaryStructuresProvider>();

    return AppShell(
      currentRoute: AppRoutes.employeeSalaryStructures,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.assignments.isNotEmpty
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
              key: const PageStorageKey('employee_salary_structures'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Employee Salary Structures',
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
                        hint: 'Search by employee ID, name or structure...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Employee Salary Structure Filters',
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
                        PermissionFeature.employeeSalaryStructures,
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
                  EmployeeMessageSliver(
                    message: provider.utilsError ?? 'Failed to load filters',
                    onRetry: () => provider.fetchUtils(force: true),
                  ),
                ] else if (provider.selectedCompany == null &&
                    provider.utilsStatus == DataUiStatus.loaded) ...[
                  const EmployeeMessageSliver(
                    message:
                        'No Company Selected.\nSelect a company from filters '
                        'to load Employee Salary Structures.',
                  ),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  EmployeeMessageSliver(
                    message:
                        provider.listError ??
                        'Failed to load employee salary structures',
                    onRetry: () =>
                        provider.fetchAssignments(page: provider.currentPage),
                  ),
                ] else if (provider.listStatus == DataUiStatus.empty) ...[
                  EmployeeEmptySliver(
                    filtered: provider.hasActiveFilters,
                    title: 'No Salary Structure Assignments Found',
                    emptyMessage:
                        'No employee has a salary structure yet. Assign the '
                        'first one.',
                    action: provider.hasCreatePermission
                        ? ElevatedButton.icon(
                            onPressed: () =>
                                _openCreateModal(context, provider),
                            icon: const Icon(Icons.add),
                            label: const Text('Assign Salary Structure'),
                          )
                        : null,
                  ),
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
    EmployeeSalaryStructuresProvider provider,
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
          tooltip: 'View Employee Salary Structure History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Assign Salary Structure',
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

  Widget _buildListView(EmployeeSalaryStructuresProvider provider) {
    final items = provider.assignments;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return EmployeeSalaryStructureListCard(
            assignment: item,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(item, provider),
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
        return Consumer<EmployeeSalaryStructuresProvider>(
          builder: (context, provider, _) {
            final optionsLoading =
                provider.optionsStatus == DataUiStatus.initial ||
                provider.optionsStatus == DataUiStatus.loading;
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
                  _companySearchController.clear();
                  _employeeSearchController.clear();
                  _structureSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<EmployeeCompanyOption>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.companies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _companySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _companySearchController.clear();
                    _employeeSearchController.clear();
                    _structureSearchController.clear();
                  },
                ),

                EntityFilterDropdown<EmployeeSalaryStructureEmployeeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Employee',
                  icon: Icons.person_outline_rounded,
                  defaultValue: 'All Employees',
                  items: provider.employeeOptions,
                  displayText: (e) => e.label,
                  idOf: (e) => e.employeeId,
                  selectedId: provider.selectedEmployeeId,
                  searchController: _employeeSearchController,
                  isLoading: optionsLoading,
                  hasMore: provider.employeesHasMore,
                  isLoadingMore: provider.employeesLoadingMore,
                  onLoadMore: provider.loadMoreEmployees,
                  onChanged: (id) {
                    provider.selectEmployee(id as String?);
                    _employeeSearchController.clear();
                  },
                ),

                EntityFilterDropdown<EmployeeSalaryStructureOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Salary Structure',
                  icon: Icons.account_balance_wallet_outlined,
                  defaultValue: 'All Salary Structures',
                  items: provider.structureOptions,
                  displayText: (s) => s.label,
                  idOf: (s) => s.id,
                  selectedId: provider.selectedStructureId,
                  searchController: _structureSearchController,
                  isLoading: optionsLoading,
                  hasMore: provider.structuresHasMore,
                  isLoadingMore: provider.structuresLoadingMore,
                  onLoadMore: provider.loadMoreStructures,
                  onChanged: (id) {
                    provider.selectStructure(id as int?);
                    _structureSearchController.clear();
                  },
                ),

                EntityFilterDropdown<SalaryTypeFlagOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.toggle_on_outlined,
                  defaultValue: 'All Statuses',
                  items: employeeSalaryStatusOptions,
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
}

// ── Employee Salary Structure List Card ───────────────────────────────────────

/// One assignment. The card opens the details page; the menu holds the record's
/// audit history, and is absent when that permission is not held.
class EmployeeSalaryStructureListCard extends StatelessWidget {
  final EmployeeSalaryStructureModel assignment;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onViewHistory;

  const EmployeeSalaryStructureListCard({
    super.key,
    required this.assignment,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final hasMenu = hasAuditViewPermission && onViewHistory != null;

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
                                  label: assignment.employeeId,
                                  color: AppTheme.primaryColor,
                                  fontSize: chipFontSize,
                                ),

                                SolidColorChip(
                                  label: salaryTypeStatusLabel(
                                    assignment.isActive,
                                  ),
                                  color: salaryTypeStatusColor(
                                    assignment.isActive,
                                  ),
                                  fontSize: chipFontSize,
                                ),
                              ],
                            ),
                          ),

                          Text(
                            assignment.displayName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),

                          Text(
                            assignment.structureName,
                            style: theme.textTheme.labelLarge,
                            maxLines: 1,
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
                margin: const EdgeInsets.only(right: 8, top: 2),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  spacing: 30,
                  children: [
                    TitleValueText(
                      title: assignment.isHourly ? 'Rate:' : 'Salary:',
                      value: formatSalaryStructureAmount(
                        assignment.amount,
                        hourly: assignment.isHourly,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),

                    TitleValueText(
                      title: 'Type:',
                      value: salaryStructureTypeLabel(assignment.salaryType),
                      style: theme.textTheme.labelLarge,
                    ),

                    TitleValueText(
                      title: 'Period:',
                      value: employeeSalaryPeriodLabel(
                        assignment.effectiveFrom,
                        assignment.effectiveTo,
                      ),
                      style: theme.textTheme.labelLarge,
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
