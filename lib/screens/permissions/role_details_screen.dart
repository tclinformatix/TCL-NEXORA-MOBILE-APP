import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
import 'role_history_tab.dart';
import 'role_members_tab.dart';
import 'role_permissions_tab.dart';
import 'role_scope_tab.dart';
import 'role_summary_tab.dart';
import 'utils/role_utils.dart';

enum RoleDetailsTab {
  summary('Summary', Icons.assignment_outlined),
  permissions('Permissions', Icons.verified_user_outlined),
  members('Members', Icons.groups_2_outlined),
  scope('Data Scope', Icons.location_on_outlined),
  history('History', Icons.history_rounded);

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

/// One role, with what it grants, who holds it, its data scope and its history
/// as tabs. Its providers live and die with the page.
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
    with TickerProviderStateMixin {
  TabController? _tabController;
  List<RoleDetailsTab> _tabs = const [];

  RoleDetailsProvider get _details => context.read<RoleDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final details = _details;
    final matrix = context.read<RoleMatrixProvider>();
    await details.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !details.hasViewPermission) return;
    _buildTabs(details);
    await Future.wait([details.fetchRole(), matrix.load()]);
  }

  void _buildTabs(RoleDetailsProvider details) {
    final tabs = [
      for (final tab in RoleDetailsTab.values)
        if (tab != RoleDetailsTab.history || details.canViewHistory) tab,
    ];
    final initial = tabs.indexOf(widget.args.tab);
    _tabController?.dispose();
    setState(() {
      _tabs = tabs;
      _tabController = TabController(
        length: tabs.length,
        initialIndex: initial < 0 ? 0 : initial,
        vsync: this,
      );
    });
  }

  /// After anything that changes the role: its counts and history are stale.
  Future<void> _onChanged() {
    _details.invalidateHistory();
    return _details.fetchRole();
  }

  Future<void> _refresh() async {
    final matrix = context.read<RoleMatrixProvider>();
    final members = context.read<RoleMembersProvider>();
    final scope = context.read<RoleScopeProvider>();
    await Future.wait([
      _onChanged(),
      matrix.load(),
      if (members.status != DataUiStatus.initial) members.load(),
      if (scope.status != DataUiStatus.initial) scope.load(),
    ]);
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
    final controller = _tabController;
    if (provider.status == DataUiStatus.empty) {
      return _plain(
        const RoleMessageView(
          message: 'This role no longer exists. It may have been deleted.',
        ),
      );
    }
    if (role == null || controller == null) {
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
        child: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            // The header never collapses: the tabs pin search fields and apply
            // bars of their own, which must not slide under it.
            CustomSliverAppBar(
              floating: false,
              snap: false,
              pinned: true,
              isTitleCollapsible: false,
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
                      onPressed: () => _bulkAccess(BulkAccessMode.grant, role),
                    ),
                  if (provider.hasRevokeAllPermission)
                    DetailsBarAction(
                      label: 'Revoke all',
                      icon: Icons.remove_moderator_outlined,
                      color: AppTheme.dangerColor,
                      onPressed: () => _bulkAccess(BulkAccessMode.revoke, role),
                    ),
                  DetailsBarAction(
                    label: 'Refresh',
                    icon: Icons.refresh_rounded,
                    onPressed: _refresh,
                  ),
                ],
              ),
              appBarBottomWidget: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  controller: controller,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    for (final tab in _tabs)
                      TabHeader(title: tab.label, icon: tab.icon),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            controller: controller,
            children: [
              for (final tab in _tabs)
                switch (tab) {
                  RoleDetailsTab.summary => RoleSummaryTab(
                    onEdit: _edit,
                    onDelete: _delete,
                    onEditPermissions: () => controller.animateTo(
                      _tabs.indexOf(RoleDetailsTab.permissions),
                    ),
                  ),
                  RoleDetailsTab.permissions => RolePermissionsTab(
                    onChanged: _onChanged,
                  ),
                  RoleDetailsTab.members => RoleMembersTab(onChanged: _onChanged),
                  RoleDetailsTab.scope => RoleScopeTab(onChanged: _onChanged),
                  RoleDetailsTab.history => const RoleHistoryTab(),
                },
            ],
          ),
        ),
      ),
    );
  }

  Widget _backButton() => IconButton(
    onPressed: () => AppRoutes.navigatorKey.currentState?.maybePop(),
    icon: const Icon(Icons.arrow_back_ios_new_rounded),
  );
}
