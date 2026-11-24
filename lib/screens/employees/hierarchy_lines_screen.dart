import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_hierarchy_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/hierarchy_lines_provider.dart';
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
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/hierarchy_line_modals.dart';
import 'utils/employee_widgets.dart';
import 'utils/hierarchy_navigation.dart';
import 'utils/hierarchy_widgets.dart';

/// Reporting Lines: every line of the company — who reports to whom, at which
/// level, and whether it is the primary one — as a paginated, searchable list
/// narrowed by location → department, designation and employee.
///
/// A card opens the employee's Reporting tab; its menu holds what can be done to
/// the line (view its chart, edit, deactivate, delete, history). The app bar has
/// **Bulk Assign** and **Reassign Manager**; the button at the bottom adds a line
/// and shows the feature's audit history.
class HierarchyLinesScreen extends StatefulWidget {
  const HierarchyLinesScreen({super.key});

  @override
  State<HierarchyLinesScreen> createState() => _HierarchyLinesScreenState();
}

class _HierarchyLinesScreenState extends State<HierarchyLinesScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();

  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a server-searched pick when the drawer is reopened.
  final _companySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  final _departmentSearchController = TextEditingController();
  final _designationSearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();

  Timer? _searchDebounce;
  final Map<TextEditingController, Timer?> _filterDebounce = {};

  @override
  void initState() {
    super.initState();
    _listenToSearch(
      _locationSearchController,
      (provider, text) => provider.searchLocations(text),
    );
    _listenToSearch(
      _departmentSearchController,
      (provider, text) => provider.searchDepartments(text),
    );
    _listenToSearch(
      _designationSearchController,
      (provider, text) => provider.searchDesignations(text),
    );
    _listenToSearch(
      _employeeSearchController,
      (provider, text) => provider.searchEmployees(text),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<HierarchyLinesProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  /// SearchableDropdown's search box has no onChanged of its own, so the
  /// server-side search is driven by listening on the controller.
  void _listenToSearch(
    TextEditingController controller,
    Future<void> Function(HierarchyLinesProvider provider, String text) search,
  ) {
    controller.addListener(() {
      _filterDebounce[controller]?.cancel();
      _filterDebounce[controller] = Timer(
        const Duration(milliseconds: 500),
        () {
          if (!mounted) return;
          search(context.read<HierarchyLinesProvider>(), controller.text);
        },
      );
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _departmentSearchController.dispose();
    _designationSearchController.dispose();
    _employeeSearchController.dispose();
    _searchDebounce?.cancel();
    for (final timer in _filterDebounce.values) {
      timer?.cancel();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<HierarchyLinesProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<HierarchyLinesProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<HierarchyLinesProvider>().clearSearch();
  }

  // ── Sheets ────────────────────────────────────────────────────────────────

  Future<void> _openCreate(HierarchyLinesProvider provider) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => HierarchyLineFormModal(
        repository: provider.repository,
        companyId: company.id,
        companies: provider.companies,
      ),
    );
    if (result == null || !mounted) return;
    await provider.createLine(result);
  }

  Future<void> _openEdit(
    HierarchyLinesProvider provider,
    HierarchyLine line,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => HierarchyLineFormModal(
        repository: provider.repository,
        companyId: company.id,
        companies: provider.companies,
        line: line,
      ),
    );
    if (result == null || !mounted) return;
    await provider.updateLine(line.id, result);
  }

  Future<void> _openBulkAssign(HierarchyLinesProvider provider) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await showModalBottomSheet<List<Map<String, dynamic>>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => HierarchyBulkAssignModal(
        repository: provider.repository,
        companyId: company.id,
        companies: provider.companies,
      ),
    );
    if (result == null || !mounted) return;
    await provider.bulkAssign(result);
  }

  Future<void> _openReassign(HierarchyLinesProvider provider) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await showModalBottomSheet<HierarchyReassignRequest>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => HierarchyReassignModal(
        repository: provider.repository,
        companyId: company.id,
        companies: provider.companies,
      ),
    );
    if (result == null || !mounted) return;
    await provider.reassignManager(
      fromManagerId: result.fromManagerId,
      toManagerId: result.toManagerId,
    );
  }

  Future<void> _deactivate(
    HierarchyLinesProvider provider,
    HierarchyLine line,
  ) async {
    final confirmed = await confirmEmployeeAction(
      context,
      title: 'Deactivate Reporting Line',
      message:
          'Retire ${line.summary}? The line is kept but stops counting as an '
          'approver from today.',
      confirmLabel: 'Deactivate',
      icon: Icons.block_rounded,
      confirmIcon: Icons.block_rounded,
      color: Colors.orange,
    );
    if (!confirmed || !mounted) return;
    await provider.deactivateLine(line);
  }

  Future<void> _delete(
    HierarchyLinesProvider provider,
    HierarchyLine line,
  ) async {
    await confirmEmployeeDelete(
      context,
      title: 'Delete Reporting Line',
      message: 'Delete ${line.summary}?',
      onDelete: () => provider.deleteLine(line),
    );
  }

  void _openModelHistory() {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeHierarchyModelHistory,
        fallbackModelName: 'Reporting Line',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistory(HierarchyLine line) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<HierarchyLinesProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById('${line.id}', force: true),
          title: 'Reporting Line History',
          moduleHeaderWidget: Text(
            line.summary,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  Future<void> _openChart(
    HierarchyLinesProvider provider,
    HierarchyLine line,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    await showEmployeeChartFullScreen(
      context,
      repository: provider.repository,
      companyId: company.id,
      employeeId: line.employeeId,
      employeeName: line.displayName,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HierarchyLinesProvider>();

    return AppShell(
      currentRoute: AppRoutes.employeeHierarchy,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.lines.isNotEmpty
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
      floatingActionButton: _buildFab(provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              key: const PageStorageKey('employee_hierarchy_lines'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  leading: IconButton(
                    tooltip: 'Back',
                    onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
                  title: 'Reporting Lines',
                  subtitle: provider.selectedCompany?.name,
                  actions: _buildAppBarActions(provider),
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
                        hint: 'Search by employee or manager...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Reporting Line Filters',
                          color: provider.hasActiveFilters
                              ? AppTheme.dangerColor
                              : null,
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
          );
        },
      ),
    );
  }

  List<Widget> _body(HierarchyLinesProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.employeeHierarchy,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        EmployeeMessageSliver(
          message: provider.utilsError ?? 'Failed to load filters',
          onRetry: () => provider.fetchUtils(force: true),
        ),
      ];
    }
    if (provider.selectedCompany == null &&
        provider.utilsStatus == DataUiStatus.loaded) {
      return const [
        EmployeeMessageSliver(
          message:
              'No Company Selected.\nSelect a company from filters to load '
              'reporting lines.',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.error) {
      return [
        EmployeeMessageSliver(
          message: provider.listError ?? 'Failed to load reporting lines',
          onRetry: () => provider.fetchLines(page: provider.currentPage),
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      return [
        EmployeeEmptySliver(
          filtered: provider.hasActiveFilters,
          title: 'No Reporting Lines Found',
          emptyMessage: 'No reporting lines have been set up for this company.',
          action: provider.hasCreatePermission
              ? ElevatedButton.icon(
                  onPressed: () => _openCreate(provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Reporting Line'),
                )
              : null,
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [_buildList(provider)];
  }

  /// Bulk Assign and Reassign Manager, each only for those who may update. Both
  /// need a company to act on.
  List<Widget> _buildAppBarActions(HierarchyLinesProvider provider) {
    final ready =
        provider.permissionStatus == DataUiStatus.loaded &&
        provider.hasViewPermission &&
        provider.hasUpdatePermission &&
        provider.selectedCompany != null;
    return [
      if (ready)
        IconButton(
          tooltip: 'Bulk Assign',
          onPressed: () => _openBulkAssign(provider),
          icon: const Icon(Icons.group_add_rounded),
        ),
      if (ready)
        IconButton(
          tooltip: 'Reassign Manager',
          onPressed: () => _openReassign(provider),
          icon: const Icon(Icons.swap_horiz_rounded),
        ),
    ];
  }

  Widget? _buildFab(HierarchyLinesProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Reporting Line History',
          onPressed: _openModelHistory,
        ),
      if (provider.hasCreatePermission && provider.selectedCompany != null)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Add Reporting Line',
          onPressed: () => _openCreate(provider),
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

  Widget _buildList(HierarchyLinesProvider provider) {
    final lines = provider.lines;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: lines.length,
        itemBuilder: (context, index) {
          final line = lines[index];
          return HierarchyLineCard(
            line: line,
            onTap: () => openEmployeeReporting(line.employeeId),
            onViewChart: () => _openChart(provider, line),
            onEdit: provider.hasUpdatePermission
                ? () => _openEdit(provider, line)
                : null,
            onDeactivate: provider.hasUpdatePermission && line.isActive
                ? () => _deactivate(provider, line)
                : null,
            onDelete: provider.hasDeletePermission
                ? () => _delete(provider, line)
                : null,
            onViewHistory: provider.hasAuditViewPermission
                ? () => _openHistory(line)
                : null,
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
        return Consumer<HierarchyLinesProvider>(
          builder: (context, provider, _) {
            final optionsLoading =
                provider.optionsStatus == DataUiStatus.initial ||
                provider.optionsStatus == DataUiStatus.loading;
            final noCompany = provider.selectedCompanyId == null;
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
                  for (final controller in [
                    _companySearchController,
                    _locationSearchController,
                    _departmentSearchController,
                    _designationSearchController,
                    _employeeSearchController,
                    _searchController,
                  ]) {
                    controller.clear();
                  }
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
                    _locationSearchController.clear();
                    _departmentSearchController.clear();
                    _designationSearchController.clear();
                    _employeeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<EmployeeLocationOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                  defaultValue: 'All Locations',
                  enabled: !noCompany,
                  disabledHint: 'Select a company first',
                  items: provider.locations,
                  displayText: (l) => l.label,
                  idOf: (l) => l.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _locationSearchController,
                  isLoading: optionsLoading,
                  hasMore: provider.locationsHasMore,
                  isLoadingMore: provider.locationsLoadingMore,
                  onLoadMore: provider.loadMoreLocations,
                  onChanged: (id) {
                    provider.selectLocation(id as int?);
                    _locationSearchController.clear();
                    _departmentSearchController.clear();
                    _employeeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<HierarchyDepartmentOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Department',
                  icon: Icons.apartment_outlined,
                  defaultValue: 'All Departments',
                  enabled: !noCompany,
                  disabledHint: 'Select a company first',
                  items: provider.departments,
                  displayText: (d) => d.label,
                  idOf: (d) => d.id,
                  selectedId: provider.selectedDepartmentId,
                  searchController: _departmentSearchController,
                  isLoading: optionsLoading,
                  hasMore: provider.departmentsHasMore,
                  isLoadingMore: provider.departmentsLoadingMore,
                  onLoadMore: provider.loadMoreDepartments,
                  onChanged: (id) {
                    provider.selectDepartment(id as int?);
                    _departmentSearchController.clear();
                    _employeeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<EmployeeDesignationOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Designation',
                  icon: Icons.work_outline_rounded,
                  defaultValue: 'All Designations',
                  enabled: !noCompany,
                  disabledHint: 'Select a company first',
                  items: provider.designations,
                  displayText: (d) => d.label,
                  idOf: (d) => d.id,
                  selectedId: provider.selectedDesignationId,
                  searchController: _designationSearchController,
                  isLoading: optionsLoading,
                  hasMore: provider.designationsHasMore,
                  isLoadingMore: provider.designationsLoadingMore,
                  onLoadMore: provider.loadMoreDesignations,
                  onChanged: (id) {
                    provider.selectDesignation(id as int?);
                    _designationSearchController.clear();
                  },
                ),
                EntityFilterDropdown<HierarchyEmployeeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Employee',
                  icon: Icons.person_outline_rounded,
                  defaultValue: 'All Employees',
                  enabled: !noCompany,
                  disabledHint: 'Select a company first',
                  items: provider.employees,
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
              ],
            );
          },
        );
      },
    );
  }
}
