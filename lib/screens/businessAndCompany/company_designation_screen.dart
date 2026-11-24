import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/businessCompany/company_designation_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/businessCompanyProviders/company_designation_provider.dart';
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
import 'modals/company_designation_assign_modals.dart';
import 'modals/company_designation_modals.dart';
import 'utils/company_designation_utils.dart';
import 'utils/company_group_utils.dart';
import '../../routes/app_navigation.dart';

/// Company Designation (`designation`): the designations of one company, with
/// search (title, code and description) and department, management and
/// executive filters. A card opens the details page, where a designation is
/// edited or deleted and its employees are managed; the card's own menu holds
/// the record's history.
///
/// Everything that works on many records at once sits in one **Bulk** menu in
/// the app bar: create several designations, assign employees, upload a file,
/// and the upload history.
class CompanyDesignationScreen extends StatefulWidget {
  const CompanyDesignationScreen({super.key});

  @override
  State<CompanyDesignationScreen> createState() =>
      _CompanyDesignationScreenState();
}

class _CompanyDesignationScreenState extends State<CompanyDesignationScreen> {
  static const Duration _searchDelay = Duration(milliseconds: 500);

  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterDepartmentSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _departmentDebounce;
  String _lastDepartmentQuery = '';

  @override
  void initState() {
    super.initState();
    _filterDepartmentSearchController.addListener(_onDepartmentSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<CompanyDesignationProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'department': _filterDepartmentSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'department': _filterDepartmentSearchController,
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
    _filterDepartmentSearchController.dispose();
    _searchDebounce?.cancel();
    _departmentDebounce?.cancel();
    super.dispose();
  }

  /// The list is scoped to a company, so the utils (which choose the first one)
  /// load first; the first page and the company's department options (a
  /// best-effort extra) then load together.
  Future<void> _loadData(
    CompanyDesignationProvider provider, {
    bool force = false,
  }) async {
    await provider.fetchUtils(force: force);
    if (!mounted) return;
    _lastDepartmentQuery = '';
    await Future.wait([
      provider.fetchDesignations(),
      provider.loadFilterOptions(),
    ]);
  }

  Future<void> _refresh() async {
    final provider = context.read<CompanyDesignationProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await _loadData(provider, force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<CompanyDesignationProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<CompanyDesignationProvider>().clearSearch();
  }

  /// The department dropdown's search box hits the server (its list is paged).
  /// A query is sent only when it differs from the last one, so a pick (which
  /// clears the box) does not re-request the same page.
  void _onDepartmentSearchChanged() {
    _departmentDebounce?.cancel();
    _departmentDebounce = Timer(_searchDelay, () {
      if (!mounted) return;
      final query = _filterDepartmentSearchController.text.trim();
      if (query == _lastDepartmentQuery) return;
      _lastDepartmentQuery = query;
      context
          .read<CompanyDesignationProvider>()
          .filterOptions
          .searchDepartments(query);
    });
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetails(CompanyDesignationListItem designation) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.companyDesignationDetails,
      arguments: designation.id,
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.companyDesignationModelHistory,
        fallbackModelName: 'Company Designation',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    CompanyDesignationListItem designation,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<CompanyDesignationProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: designation.id, force: true),
            title: 'Company Designation History',
            moduleHeaderWidget: Text(
              designation.title,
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
    CompanyDesignationProvider provider,
  ) async {
    final result = await showModalBottomSheet<CompanyDesignationFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyDesignationFormModal(
        companies: provider.companies,
        preselectedCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createDesignation(result);
  }

  Future<void> _openBulkCreate(
    BuildContext context,
    CompanyDesignationProvider provider,
  ) async {
    final result = await showModalBottomSheet<List<CompanyDesignationFormData>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyDesignationBulkCreateModal(
        companies: provider.companies,
        preselectedCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.bulkCreateDesignations(result);
  }

  Future<void> _openAssign(
    BuildContext context,
    CompanyDesignationProvider provider,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final request = await showModalBottomSheet<DesignationAssignRequest>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyDesignationAssignModal(
        companyId: company.id,
        companyName: company.name,
      ),
    );

    if (request == null || !context.mounted) return;
    final result = await provider.assignEmployees(
      designationId: request.designationId,
      employeeIds: request.employeeIds,
    );
    if (result == null || !context.mounted) return;
    await showDesignationSkippedEmployees(
      context,
      title: 'Some employees were not assigned',
      outcome: result.skipped.length == 1
          ? 'was left alone'
          : 'were left alone',
      result: result,
    );
  }

  void _openBulkUpload(CompanyDesignationProvider provider) {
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
        repository: context.read<CompanyDesignationBulkRepository>(),
        formats: provider.bulkFormats,
        title: 'Bulk Upload Designations',
        intro: 'Create designations for ',
        rowNoun: 'designation',
        onCompleted: (_) {
          if (mounted) provider.refreshList();
        },
      ),
    );
  }

  void _openBulkHistory(CompanyDesignationProvider provider) {
    final company = provider.selectedCompany;
    if (company == null) return;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeBulkHistoryModal(
        companyId: company.id,
        repository: context.read<CompanyDesignationBulkRepository>(),
        title: 'Designation Bulk Upload History',
        onCompleted: (_) {
          if (mounted) provider.refreshList();
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyDesignationProvider>();

    return AppShell(
      currentRoute: AppRoutes.companyDesignation,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.designations.isNotEmpty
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
              key: const PageStorageKey('company_designation_list'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Company Designation',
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
                        hint: 'Search by title, code, description...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Company Designation Filters',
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
                        PermissionFeature.designation,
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
                        'Failed to load company designation filters',
                  ),
                ] else if (provider.selectedCompanyId == null) ...[
                  _messageView('No companies are available to you.'),
                ] else if (provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.listError ?? 'Failed to load company designations',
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
    CompanyDesignationProvider provider,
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

  Widget? _buildFab(BuildContext context, CompanyDesignationProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Company Designation History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      // A new designation needs a company to start in.
      if (provider.hasCreatePermission && provider.selectedCompanyId != null)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Company Designation',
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

  Widget _buildListView(CompanyDesignationProvider provider) {
    final designations = provider.designations;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: designations.length,
        itemBuilder: (context, index) {
          final designation = designations[index];
          return CompanyDesignationListCard(
            designation: designation,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(designation),
            onViewHistory: () => _openHistoryByIdModal(context, designation),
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
        return Consumer<CompanyDesignationProvider>(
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
                  _filterDepartmentSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<CompanyDesignationCompany>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.companies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    _lastDepartmentQuery = '';
                    provider.selectCompany(value as int?);
                    _filterCompanySearchController.clear();
                  },
                ),
                EntityFilterDropdown<DesignationDepartmentOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Department',
                  icon: Icons.account_tree_outlined,
                  defaultValue: 'All Departments',
                  items: options.departments.items,
                  displayText: (d) => d.labelWithLocation,
                  idOf: (d) => d.id,
                  selectedId: provider.selectedDepartmentId,
                  searchController: _filterDepartmentSearchController,
                  isLoading: optionsLoading,
                  hasMore: options.departments.hasMore,
                  isLoadingMore: options.departments.isLoadingMore,
                  onLoadMore: options.loadMoreDepartments,
                  onChanged: (value) {
                    provider.selectDepartment(value as int?);
                    _filterDepartmentSearchController.clear();
                  },
                ),
                EntityFilterDropdown<bool>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Management Role',
                  icon: Icons.supervisor_account_outlined,
                  defaultValue: 'All Roles',
                  items: const [true, false],
                  displayText: (v) => v ? 'Management' : 'Non-Management',
                  idOf: (v) => v,
                  selectedId: provider.isManagementFilter,
                  onChanged: (value) =>
                      provider.selectManagement(value as bool?),
                ),
                EntityFilterDropdown<bool>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Executive Role',
                  icon: Icons.workspace_premium_outlined,
                  defaultValue: 'All Roles',
                  items: const [true, false],
                  displayText: (v) => v ? 'Executive' : 'Non-Executive',
                  idOf: (v) => v,
                  selectedId: provider.isExecutiveFilter,
                  onChanged: (value) =>
                      provider.selectExecutive(value as bool?),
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

  Widget _noItemsView(CompanyDesignationProvider provider) {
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
                isFiltered ? Icons.search_off_rounded : Icons.badge_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered
                    ? 'No Results Found'
                    : 'No Company Designations Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'This company has no designations yet. Create the first '
                          'one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Company Designation'),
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

// ── Company Designation List Card ─────────────────────────────────────────────

/// One designation. Tapping opens the details page; the menu holds the
/// record's history, only when the user may view it (and is absent otherwise).
///
/// Header: the designation code (blue) chip, then the title and the
/// Management / Executive chips; the menu at the far right. The translucent
/// panel under it: the hierarchy weight, the employees holding it and when it
/// was created.
class CompanyDesignationListCard extends StatelessWidget {
  final CompanyDesignationListItem designation;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onViewHistory;

  const CompanyDesignationListCard({
    super.key,
    required this.designation,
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
                          // The code on the left, the roles on the right (by
                          // the menu), as a status chip sits on other cards.
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            spacing: 8,
                            children: [
                              if (designation.designationCode.isNotEmpty)
                                DesignationCodeChip(
                                  code: designation.designationCode,
                                ),
                              Expanded(
                                child: DesignationRoleChips(
                                  isManagement: designation.isManagement,
                                  isExecutive: designation.isExecutive,
                                ),
                              ),
                            ],
                          ),

                          Text(
                            designation.title,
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Wrap(
                      spacing: 30,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Weight:',
                          value: designation.designationWeight.toString(),
                          style: labelStyle,
                        ),

                        TitleValueText(
                          title: 'Employees:',
                          value: designation.employeeCount.toString(),
                          style: labelStyle,
                        ),

                        TitleValueText(
                          title: 'Created:',
                          value: formatCompanyGroupDate(designation.createdAt),
                          style: labelStyle,
                        ),
                      ],
                    ),

                    if (designation.description.trim().isNotEmpty)
                      TitleValueText(
                        title: 'Description:',
                        value: designation.description.trim(),
                        style: labelStyle,
                        maxLines: 2,
                        textOverflow: TextOverflow.ellipsis,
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
