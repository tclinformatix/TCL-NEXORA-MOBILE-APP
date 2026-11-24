import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/businessCompany/company_department_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/businessCompanyProviders/company_department_provider.dart';
import '../../repositories/employeeRepositories/employee_bulk_repository.dart';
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
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../employees/modals/employee_bulk_modals.dart';
import 'modals/company_department_assign_modals.dart';
import 'modals/company_department_modals.dart';
import 'utils/company_department_utils.dart';
import 'utils/company_group_utils.dart';
import '../../routes/app_navigation.dart';

/// Company Department (`company-department`): the departments of one company,
/// with search (name, code, ID prefix, location and type) and location and
/// department type filters. A card opens the details page, where a department
/// is edited or deleted and its employees are managed; the card's own menu
/// holds the record's history.
///
/// Everything that works on many records at once sits in one **Bulk** menu in
/// the app bar: create several departments, assign employees, upload a file,
/// and the upload history.
class CompanyDepartmentScreen extends StatefulWidget {
  const CompanyDepartmentScreen({super.key});

  @override
  State<CompanyDepartmentScreen> createState() =>
      _CompanyDepartmentScreenState();
}

class _CompanyDepartmentScreenState extends State<CompanyDepartmentScreen> {
  static const Duration _searchDelay = Duration(milliseconds: 500);

  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterLocationSearchController =
      TextEditingController();
  final TextEditingController _filterTypeSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _locationDebounce;
  Timer? _typeDebounce;
  String _lastLocationQuery = '';
  String _lastTypeQuery = '';

  @override
  void initState() {
    super.initState();
    _filterLocationSearchController.addListener(_onLocationSearchChanged);
    _filterTypeSearchController.addListener(_onTypeSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<CompanyDepartmentProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'location': _filterLocationSearchController,
            'type': _filterTypeSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'location': _filterLocationSearchController,
          'type': _filterTypeSearchController,
        });
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await _loadData(provider);
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterLocationSearchController.dispose();
    _filterTypeSearchController.dispose();
    _searchDebounce?.cancel();
    _locationDebounce?.cancel();
    _typeDebounce?.cancel();
    super.dispose();
  }

  /// The list is scoped to a company, so the utils (which choose the first one)
  /// load first; the first page and the company's filter options (a
  /// best-effort extra) then load together.
  Future<void> _loadData(
    CompanyDepartmentProvider provider, {
    bool force = false,
  }) async {
    await provider.fetchUtils(force: force);
    if (!mounted) return;
    _lastLocationQuery = '';
    _lastTypeQuery = '';
    await Future.wait([
      provider.fetchDepartments(),
      provider.loadFilterOptions(),
    ]);
  }

  Future<void> _refresh() async {
    final provider = context.read<CompanyDepartmentProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await _loadData(provider, force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<CompanyDepartmentProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<CompanyDepartmentProvider>().clearSearch();
  }

  /// The filter dropdowns' search boxes hit the server (their lists are paged).
  /// A query is sent only when it differs from the last one, so a pick (which
  /// clears the box) does not re-request the same page.
  void _onLocationSearchChanged() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(_searchDelay, () {
      if (!mounted) return;
      final query = _filterLocationSearchController.text.trim();
      if (query == _lastLocationQuery) return;
      _lastLocationQuery = query;
      context.read<CompanyDepartmentProvider>().filterOptions.searchLocations(
        query,
      );
    });
  }

  void _onTypeSearchChanged() {
    _typeDebounce?.cancel();
    _typeDebounce = Timer(_searchDelay, () {
      if (!mounted) return;
      final query = _filterTypeSearchController.text.trim();
      if (query == _lastTypeQuery) return;
      _lastTypeQuery = query;
      context
          .read<CompanyDepartmentProvider>()
          .filterOptions
          .searchDepartmentTypes(query);
    });
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetails(CompanyDepartmentListItem department) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.companyDepartmentDetails,
      arguments: department.id,
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.companyDepartmentModelHistory,
        fallbackModelName: 'Company Department',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    CompanyDepartmentListItem department,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<CompanyDepartmentProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: department.id, force: true),
            title: 'Company Department History',
            moduleHeaderWidget: Text(
              department.name,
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
    CompanyDepartmentProvider provider,
  ) async {
    final result = await showModalBottomSheet<CompanyDepartmentFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyDepartmentFormModal(
        companies: provider.companies,
        preselectedCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createDepartment(result);
  }

  Future<void> _openBulkCreate(
    BuildContext context,
    CompanyDepartmentProvider provider,
  ) async {
    final result = await showModalBottomSheet<List<CompanyDepartmentFormData>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyDepartmentBulkCreateModal(
        companies: provider.companies,
        preselectedCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.bulkCreateDepartments(result);
  }

  Future<void> _openAssign(
    BuildContext context,
    CompanyDepartmentProvider provider,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final request = await showModalBottomSheet<DepartmentAssignRequest>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyDepartmentAssignModal(
        companyId: company.id,
        companyName: company.name,
      ),
    );

    if (request == null || !context.mounted) return;
    final result = await provider.assignEmployees(
      departmentId: request.departmentId,
      employeeIds: request.employeeIds,
      designationId: request.designationId,
    );
    if (result == null || !context.mounted) return;
    await showDepartmentSkippedEmployees(
      context,
      title: 'Some employees were not assigned',
      result: result,
    );
  }

  void _openBulkUpload(CompanyDepartmentProvider provider) {
    final company = provider.selectedCompany;
    if (company == null) return;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeBulkUploadModal(
        companyId: company.id,
        companyName: company.name,
        repository: context.read<CompanyDepartmentBulkRepository>(),
        formats: provider.bulkFormats,
        title: 'Bulk Upload Departments',
        intro: 'Create departments for ',
        rowNoun: 'department',
        onCompleted: (_) {
          if (mounted) provider.refreshList();
        },
      ),
    );
  }

  void _openBulkHistory(CompanyDepartmentProvider provider) {
    final company = provider.selectedCompany;
    if (company == null) return;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeBulkHistoryModal(
        companyId: company.id,
        repository: context.read<CompanyDepartmentBulkRepository>(),
        title: 'Department Bulk Upload History',
        onCompleted: (_) {
          if (mounted) provider.refreshList();
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyDepartmentProvider>();

    return AppShell(
      currentRoute: AppRoutes.companyDepartment,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.departments.isNotEmpty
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
              key: const PageStorageKey('company_department_list'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Company Department',
                  subtitle: provider.selectedCompany?.name,
                  actions: _buildAppBarActions(context, provider),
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
                        hint: 'Search by name, code, location, type...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Company Department Filters',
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
                        PermissionFeature.companyDepartment,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.initial ||
                    provider.utilsStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.utilsError ??
                        'Failed to load company department filters',
                  ),
                ] else if (provider.selectedCompanyId == null) ...[
                  _messageView('No companies are available to you.'),
                ] else if (provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.listError ?? 'Failed to load company departments',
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

  /// The one **Bulk** menu: every action that works on many records at once,
  /// each only for those who may use it, and only once there is a company to
  /// act on.
  List<Widget> _buildAppBarActions(
    BuildContext context,
    CompanyDepartmentProvider provider,
  ) {
    final ready =
        provider.permissionStatus == DataUiStatus.loaded &&
        provider.hasViewPermission &&
        provider.selectedCompany != null;
    if (!ready) return const [];

    final canCreate = provider.hasCreatePermission;
    final canAssign = provider.hasAssignPermission;
    final canUpload = provider.hasBulkUploadPermission;
    if (!canCreate && !canAssign && !canUpload) return const [];

    return [
      PopupMenuButton<void>(
        tooltip: 'Bulk',
        icon: const Icon(Icons.layers_outlined),
        position: PopupMenuPosition.under,
        itemBuilder: (menuContext) => [
          if (canCreate)
            PopupMenuItem(
              onTap: () => _openBulkCreate(context, provider),
              child: const _BulkMenuRow(
                icon: Icons.library_add_outlined,
                label: 'Bulk Create',
              ),
            ),
          if (canAssign)
            PopupMenuItem(
              onTap: () => _openAssign(context, provider),
              child: const _BulkMenuRow(
                icon: Icons.group_add_rounded,
                label: 'Bulk Assign Employees',
              ),
            ),
          if (canUpload) ...[
            PopupMenuItem(
              onTap: () => _openBulkUpload(provider),
              child: const _BulkMenuRow(
                icon: Icons.upload_file_rounded,
                label: 'Bulk Upload',
              ),
            ),
            PopupMenuItem(
              onTap: () => _openBulkHistory(provider),
              child: const _BulkMenuRow(
                icon: Icons.manage_history_rounded,
                label: 'Upload History',
              ),
            ),
          ],
        ],
      ),
    ];
  }

  Widget? _buildFab(BuildContext context, CompanyDepartmentProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Company Department History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      // A new department needs a company to start in.
      if (provider.hasCreatePermission && provider.selectedCompanyId != null)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Company Department',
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

  Widget _buildListView(CompanyDepartmentProvider provider) {
    final departments = provider.departments;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: departments.length,
        itemBuilder: (context, index) {
          final department = departments[index];
          return CompanyDepartmentListCard(
            department: department,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(department),
            onViewHistory: () => _openHistoryByIdModal(context, department),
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
        return Consumer<CompanyDepartmentProvider>(
          builder: (context, provider, _) {
            final options = provider.filterOptions;
            final optionsLoading = options.status == DataUiStatus.loading;
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 3,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _filterLocationSearchController.clear();
                  _filterTypeSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<CompanyDepartmentCompany>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.companies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    _lastLocationQuery = '';
                    _lastTypeQuery = '';
                    provider.selectCompany(value as int?);
                    _filterCompanySearchController.clear();
                  },
                ),
                EntityFilterDropdown<DepartmentLocationOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                  defaultValue: 'All Locations',
                  items: options.locations.items,
                  displayText: (l) => l.label,
                  idOf: (l) => l.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _filterLocationSearchController,
                  isLoading: optionsLoading,
                  hasMore: options.locations.hasMore,
                  isLoadingMore: options.locations.isLoadingMore,
                  onLoadMore: options.loadMoreLocations,
                  onChanged: (value) {
                    provider.selectLocation(value as int?);
                    _filterLocationSearchController.clear();
                  },
                ),
                EntityFilterDropdown<DepartmentTypeChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Department Type',
                  icon: Icons.folder_copy_outlined,
                  defaultValue: 'All Department Types',
                  items: options.departmentTypes.items,
                  displayText: (t) => t.name,
                  idOf: (t) => t.id,
                  selectedId: provider.selectedDepartmentTypeId,
                  searchController: _filterTypeSearchController,
                  isLoading: optionsLoading,
                  hasMore: options.departmentTypes.hasMore,
                  isLoadingMore: options.departmentTypes.isLoadingMore,
                  onLoadMore: options.loadMoreDepartmentTypes,
                  onChanged: (value) {
                    provider.selectDepartmentType(value as int?);
                    _filterTypeSearchController.clear();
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

  Widget _noItemsView(CompanyDepartmentProvider provider) {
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
                    : Icons.account_tree_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered
                    ? 'No Results Found'
                    : 'No Company Departments Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'This company has no departments yet. Create the first '
                          'one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Company Department'),
                ),
              ],
            ],
          ),
        ),
      ),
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

// ── Company Department List Card ──────────────────────────────────────────────

/// One department. Tapping opens the details page; the menu holds the record's
/// history, only when the user may view it (and is absent otherwise).
///
/// Header: the department code (blue) chip, then the name and the department
/// types as chips; the menu at the far right. The translucent panel under it:
/// where it sits, its parent, the employee ID prefix and when it was created.
class CompanyDepartmentListCard extends StatelessWidget {
  final CompanyDepartmentListItem department;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onViewHistory;

  const CompanyDepartmentListCard({
    super.key,
    required this.department,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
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
                spacing: 8,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: hasMenu ? 8 : 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          if (department.departmentCode.isNotEmpty)
                            DepartmentCodeChip(code: department.departmentCode),

                          Text(
                            department.name,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),

                          DepartmentTypeChips(
                            names: department.departmentTypeNames,
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (hasMenu)
                    PopupMenuButton(
                      padding: EdgeInsets.zero,
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                      ],
                    ),
                ],
              ),

              Container(
                width: double.infinity,
                margin: EdgeInsets.only(right: hasMenu ? 8 : 0, top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                    if (department.locationName.isNotEmpty)
                      TitleValueText(
                        title: 'Location:',
                        value: department.locationName,
                        style: labelStyle,
                      ),

                    if (department.parentDepartmentName.isNotEmpty)
                      TitleValueText(
                        title: 'Parent:',
                        value: department.parentDepartmentName,
                        style: labelStyle,
                      ),

                    if (department.departmentIdPrefix.isNotEmpty)
                      TitleValueText(
                        title: 'ID Prefix:',
                        value: department.departmentIdPrefix,
                        style: labelStyle,
                      ),

                    TitleValueText(
                      title: 'Created:',
                      value: formatCompanyGroupDate(department.createdAt),
                      style: labelStyle,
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
