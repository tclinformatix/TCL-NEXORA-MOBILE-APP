import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../models/permissions/role_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/permissionProviders/role_management_provider.dart';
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
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/role_bulk_modals.dart';
import 'modals/role_modals.dart';
import 'role_details_screen.dart';
import 'utils/role_utils.dart';

/// Role Management (`role-management`): every role, switched-off ones
/// included, with totals that double as filters, search by name or
/// description, status and type filters, create / edit / delete, history, and
/// grant-all / revoke-all on roles picked in selection mode or on all of them.
/// A card opens the role's page.
class RoleManagementScreen extends StatefulWidget {
  const RoleManagementScreen({super.key});

  @override
  State<RoleManagementScreen> createState() => _RoleManagementScreenState();
}

class _RoleManagementScreenState extends State<RoleManagementScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<RoleManagementProvider>();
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
      await provider.fetchRoles();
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
    final provider = context.read<RoleManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.refreshList();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<RoleManagementProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<RoleManagementProvider>().clearSearch();
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<RoleManagementProvider>().resetFilters();
  }

  // ── Navigation, sheets and dialogs ────────────────────────────────────────

  /// Permission and member counts can change on the role's page, so the list is
  /// re-read on the way back.
  Future<void> _openDetails(
    int roleId, {
    RoleDetailsTab tab = RoleDetailsTab.summary,
  }) async {
    final provider = context.read<RoleManagementProvider>();
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.roleDetails,
      arguments: RoleDetailsArgs(roleId: roleId, tab: tab),
    );
    if (!mounted || provider.listStatus == DataUiStatus.initial) return;
    await provider.refreshList();
  }

  /// A new role grants nothing, so the next thing anyone does is open it and
  /// tick permissions.
  Future<void> _create() async {
    final provider = context.read<RoleManagementProvider>();
    final data = await showRoleFormModal(context);
    if (data == null || !mounted) return;
    final role = await provider.createRole(data);
    if (role == null || !mounted) return;
    await _openDetails(role.id, tab: RoleDetailsTab.permissions);
  }

  Future<void> _edit(RoleModel role) async {
    final provider = context.read<RoleManagementProvider>();
    final data = await showRoleFormModal(context, initial: role);
    if (data == null) return;
    await provider.updateRole(role.id, data);
  }

  Future<void> _delete(RoleModel role) async {
    final provider = context.read<RoleManagementProvider>();
    final confirmed = await showRoleDeleteModal(
      context,
      role: role,
      loadImpact: () => provider.repository.fetchDeleteImpact(role.id),
    );
    if (!confirmed) return;
    await provider.deleteRole(role.id, role.name);
  }

  void _openHistory(RoleModel role) {
    final provider = context.read<RoleManagementProvider>();
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(role.id),
          title: 'Role History',
          moduleHeaderWidget: Text(
            role.name,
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
        baseEndpoint: ApiEndpoints.roleModelHistory,
        fallbackModelName: 'Role',
        backend: BackendSource.hrm,
      ),
    );
  }

  /// [allRoles], or the roles picked in selection mode.
  Future<void> _bulkAccess(BulkAccessMode mode, {bool allRoles = false}) async {
    final provider = context.read<RoleManagementProvider>();
    final picked = provider.roles
        .where((r) => provider.isSelected(r.id))
        .toList();
    if (!allRoles && picked.isEmpty) return;
    final changed = await showRoleBulkAccessModal(
      context,
      repository: provider.repository,
      initialMode: mode,
      allRoles: allRoles,
      roleIds: allRoles ? const [] : [for (final r in picked) r.id],
      roleNames: allRoles ? const [] : [for (final r in picked) r.name],
      canGrant: provider.hasGrantAllPermission,
      canRevoke: provider.hasRevokeAllPermission,
    );
    if (!changed || !mounted) return;
    if (provider.isSelectionMode) provider.exitSelectionMode();
    await provider.refreshList();
  }

  /// An undo there changes what roles grant, so the list is re-read on the way
  /// back.
  Future<void> _openOperations() async {
    final provider = context.read<RoleManagementProvider>();
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.roleBulkOperations,
    );
    if (!mounted || provider.listStatus == DataUiStatus.initial) return;
    await provider.refreshList();
  }

  void _openAccessLog() {
    AppRoutes.navigatorKey.currentState?.pushNamed(AppRoutes.roleAccessLog);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoleManagementProvider>();
    final selecting = provider.isSelectionMode;
    final checking =
        provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading;

    return AppShell(
      currentRoute: AppRoutes.roleManagement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.roles.isNotEmpty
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
      floatingActionButton: selecting
          ? _buildBulkBar(provider)
          : _buildFab(provider),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            key: const PageStorageKey('role_management_list'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: selecting
                    ? '${provider.selectedCount} Selected'
                    : 'Role Management',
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
                          hint: 'Search by name or description...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isNotEmpty
                              ? IconButton(
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                          suffixIcon: IconButton(
                            tooltip: 'Role Filters',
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
                      PermissionFeature.roleManagement,
                      PermissionAction.view,
                    ),
                  ),
                )
              else ...[
                if (provider.summary != null)
                  SliverToBoxAdapter(child: _buildSummary(provider)),
                ..._listSlivers(provider),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _listSlivers(RoleManagementProvider provider) {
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
              message: provider.listError ?? 'Failed to load roles',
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
                  ? 'No roles match this search or filter.'
                  : 'No roles yet. Create one to start granting access.',
              actionLabel: filtered ? 'Clear filters' : 'Create Role',
              onAction: filtered
                  ? _resetFilters
                  : provider.hasCreatePermission
                  ? _create
                  : null,
            ),
          ),
        ];
      case DataUiStatus.loaded:
        final selecting = provider.isSelectionMode;
        final bulk = provider.hasBulkAccessPermission;
        return [
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 80),
            sliver: SliverList.builder(
              itemCount: provider.roles.length,
              itemBuilder: (context, index) {
                final role = provider.roles[index];
                return SelectableListItem(
                  isSelectionMode: selecting,
                  isSelected: provider.isSelected(role.id),
                  onTap: () => _openDetails(role.id),
                  onLongPress: bulk
                      ? () => provider.enterSelectionMode(role.id)
                      : null,
                  onToggleSelected: () => provider.toggleSelection(role.id),
                  child: RoleListCard(
                    role: role,
                    menu: selecting ? const [] : _cardMenu(provider, role),
                    onMembers: selecting || role.usersCount == 0
                        ? null
                        : () => _openDetails(
                            role.id,
                            tab: RoleDetailsTab.members,
                          ),
                  ),
                );
              },
            ),
          ),
        ];
    }
  }

  /// System roles are protected by the server; they get no Edit or Delete.
  List<PopupMenuEntry<void>> _cardMenu(
    RoleManagementProvider provider,
    RoleModel role,
  ) => [
    if (!role.isSystemRole && provider.hasUpdatePermission)
      PopupMenuItem(
        onTap: () => _edit(role),
        child: const _MenuRow(icon: Icons.edit_outlined, label: 'Edit'),
      ),
    if (provider.hasAuditViewPermission)
      PopupMenuItem(
        onTap: () => _openHistory(role),
        child: const _MenuRow(
          icon: Icons.history_rounded,
          label: 'View History',
        ),
      ),
    if (!role.isSystemRole && provider.hasDeletePermission)
      PopupMenuItem(
        onTap: () => _delete(role),
        child: const _MenuRow(
          icon: Icons.delete_outline_rounded,
          label: 'Delete',
          color: AppTheme.dangerColor,
        ),
      ),
  ];

  /// Totals across every role; tapping one narrows the list to it.
  Widget _buildSummary(RoleManagementProvider provider) {
    final summary = provider.summary!;
    final status = provider.statusFilter;
    final type = provider.typeFilter;
    const active = RoleManagementProvider.activeStatus;
    const system = RoleManagementProvider.systemType;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              _SummaryTile(
                label: 'All roles',
                value: summary.total,
                icon: Icons.groups_rounded,
                color: AppTheme.primaryColor,
                selected: status == null && type == null,
                onTap: () => provider.setFilters(null, null),
              ),
              _SummaryTile(
                label: summary.inactive > 0
                    ? 'Active · ${summary.inactive} inactive'
                    : 'Active',
                value: summary.active,
                icon: Icons.check_circle_outline_rounded,
                color: roleSuccessColor,
                selected: status == active,
                onTap: () =>
                    provider.selectStatus(status == active ? null : active),
              ),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              _SummaryTile(
                label: 'System',
                value: summary.system,
                icon: Icons.lock_outline_rounded,
                color: roleWarningColor,
                selected: type == system,
                onTap: () =>
                    provider.selectType(type == system ? null : system),
              ),
              _SummaryTile(
                label: 'Members',
                value: summary.membersAssigned,
                icon: Icons.how_to_reg_outlined,
                color: Colors.teal,
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _appBarActions(RoleManagementProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return const [];
    }
    final entries = <PopupMenuEntry<void>>[
      if (provider.hasBulkAccessPermission && provider.roles.isNotEmpty)
        PopupMenuItem(
          onTap: provider.enterSelectionMode,
          child: const _MenuRow(
            icon: Icons.checklist_rounded,
            label: 'Select Roles',
          ),
        ),
      if (provider.hasGrantAllPermission)
        PopupMenuItem(
          onTap: () => _bulkAccess(BulkAccessMode.grant, allRoles: true),
          child: const _MenuRow(
            icon: Icons.verified_user_outlined,
            label: 'Grant All (every role)',
          ),
        ),
      if (provider.hasRevokeAllPermission)
        PopupMenuItem(
          onTap: () => _bulkAccess(BulkAccessMode.revoke, allRoles: true),
          child: const _MenuRow(
            icon: Icons.remove_moderator_outlined,
            label: 'Revoke All (every role)',
          ),
        ),
      if (provider.hasBulkAccessPermission)
        PopupMenuItem(
          onTap: _openOperations,
          child: const _MenuRow(
            icon: Icons.manage_history_rounded,
            label: 'Bulk Operations',
          ),
        ),
      if (provider.hasAccessLogPermission)
        PopupMenuItem(
          onTap: _openAccessLog,
          child: const _MenuRow(
            icon: Icons.fact_check_outlined,
            label: 'Access Change Log',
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

  Widget? _buildBulkBar(RoleManagementProvider provider) {
    final enabled = provider.hasSelection;
    return BulkActionBar(
      actions: [
        if (provider.hasGrantAllPermission)
          ElevatedButton.icon(
            onPressed: enabled ? () => _bulkAccess(BulkAccessMode.grant) : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: roleSuccessColor,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.verified_user_outlined),
            label: const Text('Grant all'),
          ),
        if (provider.hasRevokeAllPermission)
          ElevatedButton.icon(
            onPressed: enabled
                ? () => _bulkAccess(BulkAccessMode.revoke)
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerColor,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.remove_moderator_outlined),
            label: const Text('Revoke all'),
          ),
      ],
    );
  }

  Widget? _buildFab(RoleManagementProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Role History',
          onPressed: _openModelHistory,
        ),
      if (provider.hasCreatePermission)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Role',
          onPressed: _create,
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

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<RoleManagementProvider>(
          builder: (context, provider, _) => FeatureFilterDrawer(
            width: filterWidth,
            maxHeight: constraints.maxHeight,
            utilsStatus: DataUiStatus.loaded,
            onReset: _resetFilters,
            children: [
              EntityFilterDropdown<String>(
                isDense: true,
                width: filterWidth,
                label: 'Status',
                icon: Icons.toggle_on_outlined,
                defaultValue: 'Any Status',
                items: const [
                  RoleManagementProvider.activeStatus,
                  RoleManagementProvider.inactiveStatus,
                ],
                displayText: (v) => v == RoleManagementProvider.activeStatus
                    ? 'Active'
                    : 'Inactive',
                idOf: (v) => v,
                selectedId: provider.statusFilter,
                onChanged: (v) => provider.selectStatus(v as String?),
              ),
              EntityFilterDropdown<String>(
                isDense: true,
                width: filterWidth,
                label: 'Type',
                icon: Icons.category_outlined,
                defaultValue: 'Any Type',
                items: const [
                  RoleManagementProvider.customType,
                  RoleManagementProvider.systemType,
                ],
                displayText: (v) => v == RoleManagementProvider.systemType
                    ? 'System'
                    : 'Custom',
                idOf: (v) => v,
                selectedId: provider.typeFilter,
                onChanged: (v) => provider.selectType(v as String?),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One role in the list. [menu] empty hides the overflow button.
class RoleListCard extends StatelessWidget {
  final RoleModel role;
  final List<PopupMenuEntry<void>> menu;
  final VoidCallback? onMembers;

  const RoleListCard({
    super.key,
    required this.role,
    this.menu = const [],
    this.onMembers,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: EdgeInsets.only(
          left: 12,
          top: menu.isEmpty ? 10 : 0,
          right: menu.isEmpty ? 12 : 0,
          bottom: 10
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
                    padding: EdgeInsets.only(
                      top: menu.isEmpty ? 0 : 10,
                    ),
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
                              RoleTypeChip(isSystem: role.isSystemRole),
                              RoleStatusChip(isActive: role.isActive),
                            ],
                          ),
                        ),
                        Text(
                          role.name,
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
                if (menu.isNotEmpty)...[
                  PopupMenuButton<void>(
                    tooltip: 'Role actions',
                    itemBuilder: (_) => menu,
                  )
                ],
              ],
            ),

            Padding(
              padding: EdgeInsets.only(right: menu.isEmpty ? 0 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    role.description.trim().isEmpty
                        ? 'No description'
                        : role.description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        GenericChip(
                          label: counted(role.permissionsCount, 'permission'),
                          color: AppTheme.primaryColor,
                        ),
                        Material(
                          color: Colors.transparent,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: Colors.teal, width: 0.7),
                          ),
                          child: InkWell(
                            onTap: onMembers,
                            customBorder: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            focusColor: Colors.teal.withAlpha(50),
                            hoverColor: Colors.teal.withAlpha(50),
                            splashColor: Colors.teal.withAlpha(50),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              child: Row(
                                spacing: 8,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    counted(role.usersCount, 'member'),
                                    style: TextStyle(
                                        fontSize: Theme.of(
                                          context,
                                        ).textTheme.labelLarge?.fontSize,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.teal
                                    ),
                                  ),
                                  Icon(
                                    Icons.open_in_new_rounded,
                                    color: Colors.teal,
                                    size: Theme.of(context).textTheme.bodySmall?.fontSize,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'Updated ${roleDate(role.updatedAt)}',
                      style: theme.textTheme.labelMedium,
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
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  const _SummaryTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Material(
        color: selected ? color.withAlpha(30) : Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withAlpha(selected ? 160 : 60)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              spacing: 8,
              children: [
                Icon(icon, size: 20, color: color),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge,
                  ),
                ),
                Text(
                  '$value',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _MenuRow({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Icon(icon, size: 20, color: color),
      Flexible(
        child: Text(label, style: TextStyle(color: color)),
      ),
    ],
  );
}
