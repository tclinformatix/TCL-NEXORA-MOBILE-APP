import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/permission_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../models/permissions/role_models.dart';
import '../../providers/permissionProviders/role_details_provider.dart';
import '../../providers/permissionProviders/role_management_provider.dart';
import '../../providers/permissionProviders/role_matrix_provider.dart';
import '../../providers/permissionProviders/role_members_provider.dart';
import '../../providers/permissionProviders/role_scope_provider.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import 'modals/role_bulk_modals.dart';
import 'modals/role_modals.dart';
import 'role_members_tab.dart';
import 'role_permissions_tab.dart';
import 'role_scope_tab.dart';
import 'role_summary_tab.dart';
import 'utils/role_utils.dart';

enum RoleDetailsTab {
  summary('Summary', Icons.assignment_outlined),
  permissions('Permissions', Icons.verified_user_outlined),
  members('Members', Icons.groups_2_outlined),
  scope('Data Scope', Icons.location_on_outlined);

  final String label;
  final IconData icon;

  const RoleDetailsTab(this.label, this.icon);
}

class RoleDetailsArgs {
  final int roleId;
  final RoleDetailsTab tab;

  const RoleDetailsArgs({
    required this.roleId,
    this.tab = RoleDetailsTab.summary,
  });
}

/// One role, with what it grants, who holds it and its data scope as tabs; its
/// history opens from the summary. Its providers live and die with the page.
class RoleDetailsScreen extends StatelessWidget {
  final RoleDetailsArgs args;

  const RoleDetailsScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    final repository = context.read<RoleManagementRepository>();
    final id = args.roleId;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) =>
              RoleDetailsProvider(repository: repository, roleId: id),
        ),
        ChangeNotifierProvider(
          create: (_) => RoleMatrixProvider(repository: repository, roleId: id),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              RoleMembersProvider(repository: repository, roleId: id),
        ),
        ChangeNotifierProvider(
          create: (_) => RoleScopeProvider(repository: repository, roleId: id),
        ),
      ],
      child: _RoleDetailsView(args: args),
    );
  }
}

class _RoleDetailsView extends StatefulWidget {
  final RoleDetailsArgs args;

  const _RoleDetailsView({required this.args});

  @override
  State<_RoleDetailsView> createState() => _RoleDetailsViewState();
}

class _RoleDetailsViewState extends State<_RoleDetailsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  RoleDetailsProvider get _details => context.read<RoleDetailsProvider>();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: RoleDetailsTab.values.length,
      initialIndex: widget.args.tab.index,
      vsync: this,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final details = _details;
    final matrix = context.read<RoleMatrixProvider>();
    await details.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !details.hasViewPermission) return;
    await Future.wait([details.fetchRole(), matrix.load()]);
  }

  /// After anything that changes the role: its counts are stale.
  Future<void> _onChanged() => _details.fetchRole();

  void _openHistory(RoleModel role) {
    final details = _details;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => ListenableBuilder(
        listenable: details,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: details.fetchHistory,
          title: 'Role History',
          moduleHeaderWidget: Text(
            role.name,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: details.history,
          status: details.historyStatus,
          error: details.historyError,
        ),
      ),
    );
  }

  Future<void> _bulkAccess(BulkAccessMode mode, RoleModel role) async {
    final details = _details;
    final matrix = context.read<RoleMatrixProvider>();
    final changed = await showRoleBulkAccessModal(
      context,
      repository: context.read<RoleManagementRepository>(),
      initialMode: mode,
      roleIds: [role.id],
      roleNames: [role.name],
      canGrant: details.hasGrantAllPermission,
      canRevoke: details.hasRevokeAllPermission,
    );
    if (!changed || !mounted) return;
    await Future.wait([_onChanged(), matrix.load()]);
  }

  Future<void> _edit(RoleModel role) async {
    final list = context.read<RoleManagementProvider>();
    final data = await showRoleFormModal(context, initial: role);
    if (data == null || !mounted) return;
    final saved = await list.updateRole(role.id, data);
    if (!saved || !mounted) return;
    await _onChanged();
  }

  Future<void> _delete(RoleModel role) async {
    final list = context.read<RoleManagementProvider>();
    final confirmed = await showRoleDeleteModal(
      context,
      role: role,
      loadImpact: () => list.repository.fetchDeleteImpact(role.id),
    );
    if (!confirmed || !mounted) return;
    final deleted = await list.deleteRole(role.id, role.name);
    if (!deleted || !mounted) return;
    AppRoutes.navigatorKey.currentState?.pop();
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard unsaved changes?'),
        content: const Text('The changes you have not applied will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoleDetailsProvider>();
    final dirty = [
      context.select<RoleMatrixProvider, bool>((p) => p.draft.isNotEmpty),
      context.select<RoleMembersProvider, bool>((p) => p.changeCount > 0),
      context.select<RoleScopeProvider, bool>((p) => p.changeCount > 0),
    ].contains(true);

    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: _content(provider),
    );
  }

  Widget _plain(Widget child) => Scaffold(
    appBar: AppBar(leading: _backButton()),
    body: child,
  );

  Widget _content(RoleDetailsProvider provider) {
    const spinner = Center(child: CircularProgressIndicator());
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      // A refresh of the permissions keeps what is already on screen.
      if (provider.role == null) return _plain(spinner);
    } else if (!provider.hasViewPermission) {
      return _plain(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.rolePermissions,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final role = provider.role;
    if (provider.status == DataUiStatus.empty) {
      return _plain(
        const RoleMessageView(
          message: 'This role no longer exists. It may have been deleted.',
        ),
      );
    }
    if (role == null) {
      return _plain(
        provider.status == DataUiStatus.error
            ? RoleMessageView(
                message: provider.error ?? 'Failed to load the role',
                onAction: provider.fetchRole,
              )
            : spinner,
      );
    }

    return Scaffold(
      body: SafeArea(
        // The header never moves and the tabs get exactly the room left under
        // it, so only a tab's own list scrolls: its search field, switches and
        // apply bar stay where they are.
        child: CustomScrollView(
          // Left to the tabs' lists.
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            CustomSliverAppBar(
              floating: false,
              snap: false,
              pinned: true,
              leading: _backButton(),
              title: role.name,
              subtitle:
                  '${role.isSystemRole ? 'System role' : 'Custom role'} · '
                  '${role.isActive ? 'Active' : 'Inactive'}',
              actions: buildDetailsAppBarActions(
                actions: [
                  if (provider.hasGrantAllPermission)
                    DetailsBarAction(
                      label: 'Grant all',
                      icon: Icons.verified_user_outlined,
                      color: roleSuccessColor,
                      onPressed: () => _bulkAccess(BulkAccessMode.grant, role),
                    ),
                  if (provider.hasRevokeAllPermission)
                    DetailsBarAction(
                      label: 'Revoke all',
                      icon: Icons.remove_moderator_outlined,
                      color: AppTheme.dangerColor,
                      onPressed: () => _bulkAccess(BulkAccessMode.revoke, role),
                    ),
                ],
              ),
              appBarBottomWidget: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    for (final tab in RoleDetailsTab.values)
                      TabHeader(title: tab.label, icon: tab.icon),
                  ],
                ),
              ),
            ),
            // Exactly the height left, not `SliverFillRemaining`: that keeps a
            // scroll range which focusing a field could still move.
            SliverLayoutBuilder(
              builder: (context, constraints) => SliverToBoxAdapter(
                child: SizedBox(
                  height: math.max(
                    0,
                    constraints.viewportMainAxisExtent -
                        constraints.precedingScrollExtent,
                  ),
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      for (final tab in RoleDetailsTab.values)
                        switch (tab) {
                          RoleDetailsTab.summary => RoleSummaryTab(
                            onEdit: _edit,
                            onDelete: _delete,
                            onHistory: _openHistory,
                            onEditPermissions: () => _tabController.animateTo(
                              RoleDetailsTab.permissions.index,
                            ),
                          ),
                          RoleDetailsTab.permissions => RolePermissionsTab(
                            onChanged: _onChanged,
                          ),
                          RoleDetailsTab.members => RoleMembersTab(
                            onChanged: _onChanged,
                          ),
                          RoleDetailsTab.scope => RoleScopeTab(
                            onChanged: _onChanged,
                          ),
                        },
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _backButton() => IconButton(
    onPressed: () => AppRoutes.navigatorKey.currentState?.maybePop(),
    icon: const Icon(Icons.arrow_back_ios_new_rounded),
  );
}
