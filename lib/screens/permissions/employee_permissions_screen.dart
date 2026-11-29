import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../models/permissions/employee_access_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../providers/permissionProviders/employee_permissions_provider.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'employee_access_details_screen.dart';
import 'modals/employee_bulk_modals.dart';
import 'shared/list_widgets.dart';
import 'utils/role_utils.dart';

/// Employee Permissions (`employee-permissions`): who can do what. Everyone
/// the user may see, with their roles and direct grants; totals that double as
/// filters, search, company / location / department filters, history, and
/// bulk role assignment and grant-all / revoke-all. A card opens the person.
class EmployeePermissionsScreen extends StatefulWidget {
  const EmployeePermissionsScreen({super.key});

  @override
  State<EmployeePermissionsScreen> createState() =>
      _EmployeePermissionsScreenState();
}

class _EmployeePermissionsScreenState extends State<EmployeePermissionsScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<EmployeePermissionsProvider>();
      provider.resetDataAndState();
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
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchDirectory();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeePermissionsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.refreshList();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      context.read<EmployeePermissionsProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<EmployeePermissionsProvider>().handleSearch('');
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<EmployeePermissionsProvider>().resetFilters();
  }

  // ── Navigation, sheets and dialogs ────────────────────────────────────────

  /// Roles and direct grants can change on the person's page, so the directory
  /// is re-read on the way back.
  Future<void> _openDetails(DirectoryEmployee employee) async {
    final provider = context.read<EmployeePermissionsProvider>();
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeePermissionDetails,
      arguments: EmployeeAccessArgs(userId: employee.id),
    );
    if (!mounted || provider.listStatus == DataUiStatus.initial) return;
    await provider.refreshList();
  }

  void _openHistory(DirectoryEmployee employee) {
    final provider = context.read<EmployeePermissionsProvider>();
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(employee.id),
          title: 'Access History',
          moduleHeaderWidget: Text(
            employee.name,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.history,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.userPermissionModelHistory,
        fallbackModelName: 'Employee Access',
        backend: BackendSource.hrm,
      ),
    );
  }

  /// [allEmployees], or the people picked in selection mode.
  Future<void> _bulkAccess(
    BulkAccessMode mode, {
    bool allEmployees = false,
  }) async {
    final provider = context.read<EmployeePermissionsProvider>();
    final picked = provider.selectedIds.toList();
    if (!allEmployees && picked.isEmpty) return;
    final changed = await showEmployeeBulkAccessModal(
      context,
      repository: provider.repository,
      initialMode: mode,
      allEmployees: allEmployees,
      userIds: allEmployees ? const [] : picked,
      names: allEmployees ? const [] : provider.namesOf(picked),
      canGrant: provider.hasGrantAllPermission,
      canRevoke: provider.hasRevokeAllPermission,
    );
    if (!changed || !mounted) return;
    if (provider.isSelectionMode) provider.exitSelectionMode();
    await provider.refreshList();
  }

  Future<void> _assignRoles() async {
    final provider = context.read<EmployeePermissionsProvider>();
    final picked = provider.selectedIds.toList();
    if (picked.isEmpty) return;
    final changed = await showEmployeeRoleAssignModal(
      context,
      userIds: picked,
      names: provider.namesOf(picked),
      loadRoles: provider.fetchRoles,
      submit: ({add = const [], remove = const []}) async =>
          await provider.changeRoles(picked, add: add, remove: remove) != null,
    );
    if (changed && mounted && provider.isSelectionMode) {
      provider.exitSelectionMode();
    }
  }

  /// An undo there changes what people can do, so the directory is re-read on
  /// the way back.
  Future<void> _openOperations() async {
    final provider = context.read<EmployeePermissionsProvider>();
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeeBulkOperations,
    );
    if (!mounted || provider.listStatus == DataUiStatus.initial) return;
    await provider.refreshList();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeePermissionsProvider>();
    final selecting = provider.isSelectionMode;
    final checking =
        provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading;

    return AppShell(
      currentRoute: AppRoutes.employeePermissions,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.employees.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage,
              totalPages: provider.totalPages,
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
      floatingActionButton: selecting
          ? _buildBulkBar(provider)
          : _buildFab(provider),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            key: const PageStorageKey('employee_permissions_list'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: selecting
                    ? '${provider.selectedCount} Selected'
                    : 'Employee Permissions',
                actions: selecting ? const [] : _appBarActions(provider),
                appBarBottomWidget: PreferredSize(
                  preferredSize: Size.fromHeight(
                    kToolbarHeight + 6 + (selecting ? 40 : 0),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                        child: CustomTextFormField(
                          controller: _searchController,
                          hint: 'Search name, ID, department or role...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isNotEmpty
                              ? IconButton(
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                          suffixIcon: IconButton(
                            tooltip: 'Employee Filters',
                            onPressed: () =>
                                Scaffold.of(context).openEndDrawer(),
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
                      if (selecting)
                        SizedBox(
                          height: 40,
                          child: SelectionModeBar(
                            selectedCount: provider.selectedCount,
                            selectableCount: provider.selectableIds.length,
                            onToggleSelectAll: () =>
                                provider.selectedCount >=
                                    provider.selectableIds.length
                                ? provider.deselectAll()
                                : provider.selectAll(provider.selectableIds),
                            onCancel: provider.exitSelectionMode,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (checking)
                const SliverFillRemaining(
                  child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                )
              else if (!provider.hasViewPermission)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: NoPermissionDialog(
                    requiredPermission: PermissionCheckRequest(
                      PermissionFeature.employeePermissions,
                      PermissionAction.view,
                    ),
                  ),
                )
              else ...[
                if (provider.hasDirectory)
                  SliverToBoxAdapter(child: _buildSummary(provider)),
                ..._listSlivers(provider),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _listSlivers(EmployeePermissionsProvider provider) {
    switch (provider.listStatus) {
      case DataUiStatus.initial:
        return const [];
      case DataUiStatus.loading:
        return const [
          SliverFillRemaining(
            child: GenericSkeletonLoader(itemCount: 5, itemHeight: 110),
          ),
        ];
      case DataUiStatus.error:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: RoleMessageView(
              icon: Icons.error_outline_rounded,
              message: provider.listError ?? 'Failed to load employees',
              onAction: provider.refreshList,
            ),
          ),
        ];
      case DataUiStatus.empty:
        final filtered = provider.hasActiveFilters;
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: RoleMessageView(
              icon: Icons.inbox_outlined,
              message: filtered
                  ? 'No employees match this search or filter.'
                  : 'No employees found.',
              actionLabel: 'Clear filters',
              onAction: filtered ? _resetFilters : null,
            ),
          ),
        ];
      case DataUiStatus.loaded:
        final selecting = provider.isSelectionMode;
        final employees = provider.employees;
        return [
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 80),
            sliver: SliverList.builder(
              itemCount: employees.length,
              itemBuilder: (context, index) {
                final employee = employees[index];
                return SelectableListItem(
                  key: ValueKey(employee.id),
                  isSelectionMode: selecting,
                  isSelected: provider.isSelected(employee.id),
                  onTap: () => _openDetails(employee),
                  onLongPress: provider.canSelect
                      ? () => provider.enterSelectionMode(employee.id)
                      : null,
                  onToggleSelected: () => provider.toggleSelection(employee.id),
                  child: EmployeeAccessCard(
                    employee: employee,
                    menu: selecting ? const [] : _cardMenu(provider, employee),
                  ),
                );
              },
            ),
          ),
        ];
    }
  }

  List<PopupMenuEntry<void>> _cardMenu(
    EmployeePermissionsProvider provider,
    DirectoryEmployee employee,
  ) => [
    if (provider.hasAuditViewPermission && employee.hasLogin)
      PopupMenuItem(
        onTap: () => _openHistory(employee),
        child: const PermissionMenuRow(
          icon: Icons.history_rounded,
          label: 'View History',
        ),
      ),
  ];

  /// Totals across everyone; the role ones narrow the list when tapped.
  Widget _buildSummary(EmployeePermissionsProvider provider) {
    final filter = provider.roleFilter;
    const withRole = EmployeePermissionsProvider.withRole;
    const withoutRole = EmployeePermissionsProvider.withoutRole;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              PermissionSummaryTile(
                label: 'Employees',
                value: provider.totalCount,
                icon: Icons.groups_rounded,
                color: AppTheme.primaryColor,
                selected: filter == null,
                onTap: () => provider.selectRoleFilter(null),
              ),
              PermissionSummaryTile(
                label: 'With a role',
                value: provider.withRoleCount,
                icon: Icons.how_to_reg_outlined,
                color: roleSuccessColor,
                selected: filter == withRole,
                onTap: () => provider.selectRoleFilter(
                  filter == withRole ? null : withRole,
                ),
              ),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              PermissionSummaryTile(
                label: 'No role',
                value: provider.withoutRoleCount,
                icon: Icons.person_off_outlined,
                color: roleWarningColor,
                selected: filter == withoutRole,
                onTap: () => provider.selectRoleFilter(
                  filter == withoutRole ? null : withoutRole,
                ),
              ),
              PermissionSummaryTile(
                label: 'Matching',
                value: provider.filtered.length,
                icon: Icons.filter_list_rounded,
                color: Colors.teal,
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _appBarActions(EmployeePermissionsProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return const [];
    }
    final entries = <PopupMenuEntry<void>>[
      if (provider.canSelect && provider.employees.isNotEmpty)
        PopupMenuItem(
          onTap: provider.enterSelectionMode,
          child: const PermissionMenuRow(
            icon: Icons.checklist_rounded,
            label: 'Select Employees',
          ),
        ),
      if (provider.hasGrantAllPermission)
        PopupMenuItem(
          onTap: () => _bulkAccess(BulkAccessMode.grant, allEmployees: true),
          child: const PermissionMenuRow(
            icon: Icons.verified_user_outlined,
            label: 'Grant All (everyone)',
          ),
        ),
      if (provider.hasRevokeAllPermission)
        PopupMenuItem(
          onTap: () => _bulkAccess(BulkAccessMode.revoke, allEmployees: true),
          child: const PermissionMenuRow(
            icon: Icons.remove_moderator_outlined,
            label: 'Revoke All (everyone)',
          ),
        ),
      if (provider.hasBulkAccessPermission)
        PopupMenuItem(
          onTap: _openOperations,
          child: const PermissionMenuRow(
            icon: Icons.manage_history_rounded,
            label: 'Bulk Operations',
          ),
        ),
    ];
    if (entries.isEmpty) return const [];
    return [
      PopupMenuButton<void>(
        tooltip: 'Access actions',
        position: PopupMenuPosition.under,
        itemBuilder: (_) => entries,
      ),
    ];
  }

  Widget? _buildBulkBar(EmployeePermissionsProvider provider) {
    final enabled = provider.hasSelection;
    // Up to three share the width, so they go without icons.
    Widget button(String label, Color color, VoidCallback onPressed) =>
        ElevatedButton(
          onPressed: enabled ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        );

    return BulkActionBar(
      actions: [
        if (provider.canAssignRoles)
          button('Roles', AppTheme.primaryColor, _assignRoles),
        if (provider.hasGrantAllPermission)
          button(
            'Grant all',
            roleSuccessColor,
            () => _bulkAccess(BulkAccessMode.grant),
          ),
        if (provider.hasRevokeAllPermission)
          button(
            'Revoke all',
            AppTheme.dangerColor,
            () => _bulkAccess(BulkAccessMode.revoke),
          ),
      ],
    );
  }

  Widget? _buildFab(EmployeePermissionsProvider provider) {
    if (!provider.hasViewPermission || !provider.hasAuditViewModelPermission) {
      return null;
    }
    if (provider.listStatus == DataUiStatus.loading) return null;
    return FloatingActionButton(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      onPressed: _openModelHistory,
      tooltip: 'View Employee Access History',
      child: const Icon(Icons.history_rounded),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<EmployeePermissionsProvider>(
          builder: (context, provider, _) {
            Widget dropdown(
              String label,
              IconData icon,
              String all,
              List<DirectoryOption> options,
              int? selected,
              void Function(int?) onChanged,
            ) => EntityFilterDropdown<DirectoryOption>(
              isDense: true,
              width: filterWidth,
              label: label,
              icon: icon,
              defaultValue: all,
              items: options,
              displayText: (o) => o.name,
              idOf: (o) => '${o.id}',
              selectedId: selected?.toString(),
              filterLocally: true,
              onChanged: (v) => onChanged(int.tryParse('${v ?? ''}')),
            );

            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: DataUiStatus.loaded,
              onReset: _resetFilters,
              children: [
                dropdown(
                  'Company',
                  Icons.business_outlined,
                  'All Companies',
                  provider.companies,
                  provider.companyFilter,
                  provider.selectCompany,
                ),
                dropdown(
                  'Location',
                  Icons.location_on_outlined,
                  'All Locations',
                  provider.locations,
                  provider.locationFilter,
                  provider.selectLocation,
                ),
                dropdown(
                  'Department',
                  Icons.account_tree_outlined,
                  'All Departments',
                  provider.departments,
                  provider.departmentFilter,
                  provider.selectDepartment,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// One person in the list, laid out like a role card. [menu] empty hides the
/// overflow button.
class EmployeeAccessCard extends StatelessWidget {
  /// How many role names a card spells out.
  static const int _shownRoles = 3;

  final DirectoryEmployee employee;
  final List<PopupMenuEntry<void>> menu;

  const EmployeeAccessCard({
    super.key,
    required this.employee,
    this.menu = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roles = employee.roleNames;
    String joined(List<String> parts) =>
        parts.where((p) => p.isNotEmpty).join(' · ');
    final job = joined([employee.designation, employee.department]);
    final place = joined([employee.company, employee.location]);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: EdgeInsets.only(
          left: 12,
          top: menu.isEmpty ? 10 : 0,
          right: menu.isEmpty ? 12 : 0,
          bottom: 10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: menu.isEmpty ? 0 : 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 24,
                            runSpacing: 2,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              GenericChip(
                                label: employee.employeeId,
                                color: Colors.blueGrey,
                              ),
                              _statusChip(context),
                            ],
                          ),
                        ),
                        Text(
                          employee.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (menu.isNotEmpty)
                  PopupMenuButton<void>(
                    tooltip: 'Employee actions',
                    itemBuilder: (_) => menu,
                  ),
              ],
            ),
            Padding(
              padding: EdgeInsets.only(right: menu.isEmpty ? 0 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  if (job.isNotEmpty)...[
                    Text(
                      job,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ],

                  if (place.isNotEmpty)...[
                    Text(
                      place,
                      style: theme.textTheme.labelLarge,
                    ),
                  ],

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (roles.isEmpty)
                          const GenericChip(
                            label: 'No roles',
                            color: roleWarningColor,
                          ),
                        for (final role in roles.take(_shownRoles))
                          GenericChip(
                            label: role,
                            color: AppTheme.primaryColor,
                          ),
                        if (roles.length > _shownRoles)
                          Text(
                            '+${roles.length - _shownRoles}',
                            style: theme.textTheme.labelLarge,
                          ),
                        if (employee.directGrants > 0)
                          GenericChip(
                            label: '+${employee.directGrants} direct',
                            color: roleSuccessColor,
                          ),
                        if (employee.directDenies > 0)
                          GenericChip(
                            label: '${employee.directDenies} denied',
                            color: AppTheme.dangerColor,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What matters most about the account.
  Widget _statusChip(BuildContext context) {
    final fontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    if (employee.isSuperuser) {
      return SolidColorChip(label: 'Superuser', color: roleWarningColor, fontSize: fontSize,);
    }
    if (!employee.hasLogin) {
      return SolidColorChip(label: 'No login', color: Colors.grey, fontSize: fontSize,);
    }
    final status = employee.status.isEmpty ? 'Active' : employee.status;
    return SolidColorChip(
      label: status,
      color: status == 'Active' ? roleSuccessColor : Colors.grey,
      fontSize: fontSize,
    );
  }
}
