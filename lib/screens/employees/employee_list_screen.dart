import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/permission_models.dart';
import '../../providers/attendanceProviders/employee_report_source.dart';
import '../../providers/employeeProviders/employees_provider.dart';
import '../../routes/app_navigation.dart';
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
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/layout/master_detail_layout.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'employee_details_screen.dart';
import 'modals/employee_attendance_reports_sheet.dart';
import '../../widgets/bulk_upload/bulk_upload_modals.dart';
import 'modals/employee_export_modal.dart';
import 'utils/employee_widgets.dart';

/// Employee List: the company's employees, more of them as it is scrolled, narrowed by the
/// Company → Location → Department / Designation filters and the status
/// (Active until changed), searched by name or ID. A tap opens the employee's
/// details page; the card menu holds attendance reports, history and delete; the
/// app bar exports the report and bulk uploads; the button at the bottom adds
/// an employee and shows the audit history.
class EmployeeListScreen extends StatefulWidget {
  const EmployeeListScreen({super.key});

  @override
  State<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends State<EmployeeListScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a server-searched pick when the drawer is reopened.
  final _companySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  final _departmentSearchController = TextEditingController();
  final _designationSearchController = TextEditingController();

  /// The dropdowns whose picks go into the navigation snapshot.
  Map<String, TextEditingController> get _pickControllers => {
    'location': _locationSearchController,
    'department': _departmentSearchController,
    'designation': _designationSearchController,
  };

  /// The employee shown beside the list on a wide window, and the company it
  /// was picked in: another company's list drops it.
  String? _selectedId;
  int? _selectedCompanyId;

  Timer? _searchDebounce;
  Timer? _locationDebounce;
  Timer? _departmentDebounce;
  Timer? _designationDebounce;

  @override
  void initState() {
    super.initState();
    _locationSearchController.addListener(
      () => _debounceLookup(
        _locationDebounce,
        (timer) => _locationDebounce = timer,
        (provider) => provider.searchLocations(_locationSearchController.text),
      ),
    );
    _departmentSearchController.addListener(
      () => _debounceLookup(
        _departmentDebounce,
        (timer) => _departmentDebounce = timer,
        (provider) =>
            provider.searchDepartments(_departmentSearchController.text),
      ),
    );
    _designationSearchController.addListener(
      () => _debounceLookup(
        _designationDebounce,
        (timer) => _designationDebounce = timer,
        (provider) =>
            provider.searchDesignations(_designationSearchController.text),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<EmployeesProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {'picks': captureFilterPicks(_pickControllers)},
      );
      if (restored != null) _restore(provider, restored);
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  /// Applies a snapshot: the provider takes the filters, the screen puts the
  /// search text back in its box and re-seeds the dropdowns' remembered picks
  /// (a server-searched pick is not among the loaded options).
  void _restore(EmployeesProvider provider, Map<String, Object?> state) {
    provider.restoreNavigationState(state);
    _searchController.text = provider.searchQuery;
    restoreFilterPicks(state['picks'], _pickControllers);
    setState(() {});
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _departmentSearchController.dispose();
    _designationSearchController.dispose();
    _searchDebounce?.cancel();
    _locationDebounce?.cancel();
    _departmentDebounce?.cancel();
    _designationDebounce?.cancel();
    super.dispose();
  }

  /// Runs [search] 500 ms after the last keystroke in a filter's search box.
  void _debounceLookup(
    Timer? current,
    void Function(Timer timer) keep,
    void Function(EmployeesProvider provider) search,
  ) {
    current?.cancel();
    keep(
      Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        search(context.read<EmployeesProvider>());
      }),
    );
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeesProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<EmployeesProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<EmployeesProvider>().clearSearch();
  }

  void _clearFilterSearches() {
    _companySearchController.clear();
    _locationSearchController.clear();
    _departmentSearchController.clear();
    _designationSearchController.clear();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openAddEmployee() async {
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeesAddEmployee,
    );
    if (!mounted) return;
    // Back from the form: pick up whoever was added.
    final provider = context.read<EmployeesProvider>();
    if (provider.hasViewPermission) await provider.fetchEmployees(silent: true);
  }

  Future<void> _openDetails(EmployeeListItem employee) async {
    if (MasterDetailLayout.isSplit(context)) {
      setState(() {
        _selectedId = employee.employeeId;
        _selectedCompanyId = context
            .read<EmployeesProvider>()
            .selectedCompany
            ?.id;
      });
      return;
    }
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeesEmployeeDetails,
      arguments: employee.employeeId,
    );
    if (!mounted) return;
    // Back from the page: it may have edited or deleted the employee.
    final provider = context.read<EmployeesProvider>();
    if (provider.hasViewPermission) await provider.fetchEmployees(silent: true);
  }

  /// The pane closed (its close button, Esc, or a delete in it): like coming
  /// back from the page, the list re-reads what it may have changed.
  Future<void> _onDetailsClosed(Object? _) async {
    setState(() => _selectedId = null);
    final provider = context.read<EmployeesProvider>();
    if (provider.hasViewPermission) await provider.fetchEmployees(silent: true);
  }

  /// The selection, unless the company has changed since it was made.
  String? _selectionIn(EmployeesProvider provider) =>
      _selectedCompanyId == provider.selectedCompany?.id ? _selectedId : null;

  void _openAttendanceReports(
    EmployeeListItem employee,
    EmployeesProvider provider,
  ) {
    final company = provider.selectedCompany;
    if (company == null) return;
    showEmployeeAttendanceReports(
      context,
      subject: EmployeeReportSubject(
        employeeId: employee.employeeId,
        name: employee.displayName,
        designation: employee.designationName,
        department: employee.departmentName,
      ),
      companyId: company.id,
      companyName: company.name,
      canExportPdf: provider.hasPdfExportPermission,
      canExportExcel: provider.hasExcelExportPermission,
    );
  }

  void _openExport(EmployeesProvider provider) {
    final company = provider.selectedCompany;
    if (company == null) return;
    final selectedStatus = provider.selectedStatus;
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeExportModal(
        companyId: company.id,
        companyName: company.name,
        statusLabels: provider.statuses,
        canExportPdf: provider.hasPdfExportPermission,
        canExportExcel: provider.hasExcelExportPermission,
        initialLocations: [
          for (final location in provider.locations)
            if (location.id == provider.selectedLocationId) location,
        ],
        initialDepartments: [
          for (final department in provider.departments)
            if (department.id == provider.selectedDepartmentId) department,
        ],
        initialStatuses: selectedStatus == null ? const [] : [selectedStatus],
      ),
    );
  }

  void _openBulkUpload(EmployeesProvider provider) {
    final company = provider.selectedCompany;
    if (company == null) return;
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => BulkUploadModal(
        companyId: company.id,
        companyName: company.name,
        title: 'Bulk Upload Employees',
        intro: 'Create or update employees of ',
        rowNoun: 'employee',
        onCompleted: (_) {
          if (mounted) provider.fetchEmployees(silent: true);
        },
      ),
    );
  }

  void _openBulkHistory(EmployeesProvider provider) {
    final company = provider.selectedCompany;
    if (company == null) return;
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => BulkUploadHistoryModal(
        companyId: company.id,
        title: 'Employee Bulk Upload History',
        onCompleted: (_) {
          if (mounted) provider.fetchEmployees(silent: true);
        },
      ),
    );
  }

  void _openModelHistory() {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeModelHistory,
        fallbackModelName: 'Employee',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(EmployeeListItem employee) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeesProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(employee.employeeId, force: true),
          title: 'Employee History',
          moduleHeaderWidget: Text(
            employee.label,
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

  Future<void> _confirmDelete(
    EmployeeListItem employee,
    EmployeesProvider provider,
  ) async {
    final deleted = await confirmEmployeeDelete(
      context,
      title: 'Delete Employee',
      message:
          'Delete ${employee.label}? Their record and everything filed under '
          'it will be removed.',
      onDelete: () => provider.deleteEmployee(employee),
    );
    if (deleted && mounted && _selectedId == employee.employeeId) {
      setState(() => _selectedId = null);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeesProvider>();
    final fab = _buildFab(provider);
    final selected = _selectionIn(provider);
    final canSearch =
        provider.permissionStatus == DataUiStatus.loaded &&
        provider.hasViewPermission;
    return AppShell(
      currentRoute: AppRoutes.employeesEmployeeList,
      endDrawer: canSearch ? _buildFilters() : null,
      floatingActionButton: MasterDetailLayout.shellFab(context, fab),
      child: ScreenActions(
        onRefresh: _refresh,
        onNew: canSearch && provider.hasCreatePermission
            ? _openAddEmployee
            : null,
        searchFocusNode: canSearch ? _searchFocus : null,
        searchController: _searchController,
        child: MasterDetailLayout<String>(
          selectedId: selected,
          onClosed: _onDetailsClosed,
          listFloatingActionButton: fab,
          detailBuilder: (context, id) => EmployeeDetailsScreen(employeeId: id),
          list: Builder(
            builder: (context) {
              return RefreshIndicator(
                onRefresh: _refresh,
                child: InfiniteScroll(
                  list: provider.list,
                  child: CustomScrollView(
                    key: const PageStorageKey(AppRoutes.employeesEmployeeList),
                    slivers: [
                      CustomSliverAppBar(
                        floating: true,
                        pinned: true,
                        title: 'Employee List',
                        subtitle: provider.selectedCompany?.name,
                        actions: _buildAppBarActions(provider),
                        appBarBottomWidget: !canSearch
                            ? null
                            : PreferredSize(
                                preferredSize: const Size.fromHeight(
                                  kToolbarHeight + 6,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    left: 16,
                                    right: 16,
                                    bottom: 8,
                                    top: 6,
                                  ),
                                  child: CustomTextFormField(
                                    controller: _searchController,
                                    focusNode: _searchFocus,
                                    hint: 'Search by name or employee ID...',
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                    ),
                                    suffix: _searchController.text.isNotEmpty
                                        ? IconButton(
                                            onPressed: _clearSearch,
                                            tooltip: 'Clear search',
                                            icon: const Icon(
                                              Icons.close_rounded,
                                            ),
                                          )
                                        : null,
                                    suffixIcon: IconButton(
                                      tooltip: 'Employee Filters',
                                      color: provider.hasActiveFilters
                                          ? AppTheme.dangerColor
                                          : null,
                                      onPressed: () =>
                                          Scaffold.of(context).openEndDrawer(),
                                      icon: Badge(
                                        isLabelVisible:
                                            provider.activeFilterCount > 0,
                                        label: Text(
                                          '${provider.activeFilterCount}',
                                        ),
                                        child: const Icon(
                                          Icons.filter_alt_rounded,
                                        ),
                                      ),
                                    ),
                                    onChanged: (value) =>
                                        _onSearchChanged(value ?? ''),
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                      ),
                      ..._buildBody(provider, selected),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// The report export and the Bulk menu, each only for those who may use it.
  /// Both need a company to act on.
  List<Widget> _buildAppBarActions(EmployeesProvider provider) {
    final hasCompany = provider.selectedCompany != null;
    return [
      if (provider.hasExportPermission && hasCompany)
        IconButton(
          tooltip: 'Export Employee Report',
          onPressed: () => _openExport(provider),
          icon: const Icon(Icons.file_download_outlined),
        ),
      if (provider.hasBulkUploadPermission && hasCompany)
        _buildBulkMenu(provider),
    ];
  }

  Widget _buildBulkMenu(EmployeesProvider provider) {
    return PopupMenuButton<void>(
      tooltip: 'Bulk',
      icon: const Icon(Icons.layers_outlined),
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        PopupMenuItem(
          onTap: () => _openBulkUpload(provider),
          child: const _BulkMenuRow(
            icon: Icons.upload_file_rounded,
            label: 'Bulk Upload Employees',
          ),
        ),
        PopupMenuItem(
          onTap: () => _openBulkHistory(provider),
          child: const _BulkMenuRow(
            icon: Icons.manage_history_rounded,
            label: 'Bulk Upload History',
          ),
        ),
      ],
    );
  }

  Widget? _buildFab(EmployeesProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return null;
    }
    final canCreate = provider.hasCreatePermission;
    final actions = <ActionButton>[
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: _openModelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Employee Audit History',
        ),
      if (canCreate)
        ActionButton(
          onPressed: _openAddEmployee,
          icon: Icons.person_add_alt_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Add Employee',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.first;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        // A lone add button keeps the theme's own FAB colour.
        backgroundColor: canCreate ? null : action.color,
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(children: actions);
  }

  List<Widget> _buildBody(EmployeesProvider provider, String? selected) {
    const skeleton = [
      SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
      ),
    ];
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.employee,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        EmployeeMessageSliver(
          message: provider.utilsError ?? 'Failed to load the employee filters',
          onRetry: () => provider.fetchUtils(force: true),
        ),
      ];
    }
    if (provider.companies.isEmpty) {
      return const [
        EmployeeMessageSliver(
          message:
              'No company is available for your account, so there are no '
              'employees to list.',
        ),
      ];
    }
    return _buildList(provider, selected);
  }

  List<Widget> _buildList(EmployeesProvider provider, String? selected) {
    switch (provider.listStatus) {
      case DataUiStatus.initial:
        return const [];
      case DataUiStatus.loading:
        return [
          SliverList.list(
            children: const [
              SkeletonLoaderCard(height: 150),
              SkeletonLoaderCard(height: 150),
              SkeletonLoaderCard(height: 150),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          EmployeeMessageSliver(
            message: provider.listError ?? 'Failed to load employees',
            onRetry: provider.fetchEmployees,
          ),
        ];
      case DataUiStatus.empty:
        return [
          EmployeeEmptySliver(
            filtered: provider.hasActiveFilters || provider.isSearching,
            title: 'No Employees',
            emptyMessage: provider.selectedStatus == null
                ? 'This company has no employees yet.'
                : 'This company has no ${provider.statuses[provider.selectedStatus] ?? provider.selectedStatus} employees.',
            action: provider.hasCreatePermission
                ? ElevatedButton.icon(
                    onPressed: _openAddEmployee,
                    icon: const Icon(Icons.person_add_alt_rounded),
                    label: const Text('Add Employee'),
                  )
                : null,
          ),
        ];
      case DataUiStatus.loaded:
        return [
          SliverPadding(
            padding: const EdgeInsets.only(top: 4),
            sliver: SliverList.builder(
              itemCount: provider.items.length,
              itemBuilder: (context, index) {
                final employee = provider.items[index];
                return EmployeeListCard(
                  employee: employee,
                  selected: employee.employeeId == selected,
                  statusLabels: provider.statuses,
                  onTap: () => _openDetails(employee),
                  onAttendanceReports: provider.hasAttendanceReportsPermission
                      ? () => _openAttendanceReports(employee, provider)
                      : null,
                  onViewHistory: provider.hasAuditViewPermission
                      ? () => _openHistoryById(employee)
                      : null,
                  onDelete: provider.hasDeletePermission
                      ? () => _confirmDelete(employee, provider)
                      : null,
                );
              },
            ),
          ),
          PagedListFooter(list: provider.list),
        ];
    }
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        final provider = context.read<EmployeesProvider>();
        return ListenableBuilder(
          listenable: provider,
          builder: (context, _) {
            final hasCompany = provider.selectedCompanyId != null;
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 5,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(_searchController.clear);
                _clearFilterSearches();
              },
              children: [
                CompanyFilterDropdown<EmployeeCompanyOption>(
                  isDense: true,
                  isRequired: true,
                  width: width,
                  items: provider.companies,
                  displayText: (company) => company.name,
                  idOf: (company) => company.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _companySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _clearFilterSearches();
                  },
                ),
                EntityFilterDropdown<EmployeeLocationOption>(
                  isDense: true,
                  label: 'Working Location',
                  icon: Icons.location_on_outlined,
                  width: width,
                  defaultValue: 'All Locations',
                  enabled: hasCompany,
                  disabledHint: 'Select a company first',
                  items: provider.locations,
                  displayText: (location) => location.label,
                  idOf: (location) => location.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _locationSearchController,
                  hasMore: provider.locationsHasMore,
                  isLoadingMore: provider.locationsLoadingMore,
                  onLoadMore: provider.loadMoreLocations,
                  onChanged: (id) {
                    provider.selectLocation(id as int?);
                    _locationSearchController.clear();
                    _departmentSearchController.clear();
                  },
                ),
                EntityFilterDropdown<EmployeeDepartmentOption>(
                  isDense: true,
                  label: 'Department',
                  icon: Icons.account_tree_outlined,
                  width: width,
                  defaultValue: 'All Departments',
                  enabled: hasCompany,
                  disabledHint: 'Select a company first',
                  items: provider.departments,
                  displayText: (department) => department.label,
                  idOf: (department) => department.id,
                  selectedId: provider.selectedDepartmentId,
                  searchController: _departmentSearchController,
                  hasMore: provider.departmentsHasMore,
                  isLoadingMore: provider.departmentsLoadingMore,
                  onLoadMore: provider.loadMoreDepartments,
                  onChanged: (id) {
                    provider.selectDepartment(id as int?);
                    _departmentSearchController.clear();
                  },
                ),
                EntityFilterDropdown<EmployeeDesignationOption>(
                  isDense: true,
                  label: 'Designation',
                  icon: Icons.work_outline_rounded,
                  width: width,
                  defaultValue: 'All Designations',
                  enabled: hasCompany,
                  disabledHint: 'Select a company first',
                  items: provider.designations,
                  displayText: (designation) => designation.label,
                  idOf: (designation) => designation.id,
                  selectedId: provider.selectedDesignationId,
                  searchController: _designationSearchController,
                  hasMore: provider.designationsHasMore,
                  isLoadingMore: provider.designationsLoadingMore,
                  onLoadMore: provider.loadMoreDesignations,
                  onChanged: (id) {
                    provider.selectDesignation(id as int?);
                    _designationSearchController.clear();
                  },
                ),
                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  width: width,
                  defaultValue: 'All Statuses',
                  items: provider.statuses.entries.toList(),
                  displayText: (entry) => entry.value,
                  idOf: (entry) => entry.key,
                  selectedId: provider.selectedStatus,
                  onChanged: (id) => provider.selectStatus(id as String?),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// One line of the Bulk menu: an icon and what it does.
class _BulkMenuRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _BulkMenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Icon(icon, size: 20),
        Flexible(child: Text(label)),
      ],
    );
  }
}
