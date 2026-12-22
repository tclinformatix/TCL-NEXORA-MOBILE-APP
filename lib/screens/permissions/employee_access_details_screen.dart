import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/permission_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../providers/permissionProviders/employee_access_details_provider.dart';
import '../../providers/permissionProviders/employee_overrides_provider.dart';
import '../../providers/permissionProviders/employee_roles_provider.dart';
import '../../providers/permissionProviders/employee_scope_provider.dart';
import '../../repositories/permissionRepositories/employee_permission_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import 'employee_overrides_tab.dart';
import 'employee_overview_tab.dart';
import 'employee_roles_tab.dart';
import 'employee_scope_tab.dart';
import 'employee_summary_tab.dart';
import 'modals/employee_bulk_modals.dart';
import 'shared/permission_details_scaffold.dart';
import 'utils/role_utils.dart';

enum EmployeeAccessTab {
  overview('Overview', Icons.info_outline_rounded),
  summary('Summary', Icons.assignment_outlined),
  roles('Roles', Icons.admin_panel_settings_outlined),
  overrides('Direct Overrides', Icons.verified_user_outlined),
  scope('Data Scope', Icons.location_on_outlined);

  final String label;
  final IconData icon;

  const EmployeeAccessTab(this.label, this.icon);
}

class EmployeeAccessArgs {
  /// The username, as the directory's row id gives it.
  final String userId;
  final EmployeeAccessTab tab;

  const EmployeeAccessArgs({
    required this.userId,
    this.tab = EmployeeAccessTab.overview,
  });
}

/// One person's access in one place: what they can do and why, their roles,
/// direct overrides and data scope; history opens from the summary tab. Its
/// providers live and die with the page.
class EmployeeAccessDetailsScreen extends StatelessWidget {
  final EmployeeAccessArgs args;

  const EmployeeAccessDetailsScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    final repository = context.read<EmployeePermissionRepository>();
    final id = args.userId;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) =>
              EmployeeAccessDetailsProvider(repository: repository, userId: id),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              EmployeeOverridesProvider(repository: repository, userId: id),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              EmployeeRolesProvider(repository: repository, userId: id),
        ),
        ChangeNotifierProvider(
          create: (context) {
            final details = context.read<EmployeeAccessDetailsProvider>();
            return EmployeeScopeProvider(
              repository: repository,
              userId: id,
              workingCompanyIds: () => details.workingCompanyIds,
              workingLocationIds: () => details.workingLocationIds,
            );
          },
        ),
      ],
      child: _EmployeeAccessView(args: args),
    );
  }
}

class _EmployeeAccessView extends StatefulWidget {
  final EmployeeAccessArgs args;

  const _EmployeeAccessView({required this.args});

  @override
  State<_EmployeeAccessView> createState() => _EmployeeAccessViewState();
}

class _EmployeeAccessViewState extends State<_EmployeeAccessView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  EmployeeAccessDetailsProvider get _details =>
      context.read<EmployeeAccessDetailsProvider>();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: EmployeeAccessTab.values.length,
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
    final overrides = context.read<EmployeeOverridesProvider>();
    await details.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !details.hasViewPermission) return;
    await details.fetchEmployee();
    // Without a login there is no access to read.
    if (!mounted || details.employee?.hasLogin != true) return;
    await Future.wait([details.fetchEffective(), overrides.load()]);
  }

  /// After anything that changes what the person can do.
  Future<void> _onChanged() {
    final overrides = context.read<EmployeeOverridesProvider>();
    return Future.wait([_details.reload(), overrides.load()]);
  }

  Future<void> _bulkAccess(BulkAccessMode mode, String name) async {
    final details = _details;
    final roles = context.read<EmployeeRolesProvider>();
    final changed = await showEmployeeBulkAccessModal(
      context,
      repository: context.read<EmployeePermissionRepository>(),
      initialMode: mode,
      userIds: [widget.args.userId],
      names: [name],
      canGrant: details.hasGrantAllPermission,
      canRevoke: details.hasRevokeAllPermission,
    );
    if (!changed || !mounted) return;
    // A revoke can take roles away too.
    await Future.wait([
      _onChanged(),
      if (roles.status != DataUiStatus.initial) roles.load(),
    ]);
  }

  void _openHistory(String name) {
    final details = _details;
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => ListenableBuilder(
        listenable: details,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: details.fetchHistory,
          title: 'Access History',
          moduleHeaderWidget: Text(
            name,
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

  Future<void> _confirmLeave() async {
    final leave = await showAppDialog<bool>(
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
    final provider = context.watch<EmployeeAccessDetailsProvider>();
    final dirty = [
      context.select<EmployeeOverridesProvider, bool>(
        (p) => p.draft.isNotEmpty,
      ),
      context.select<EmployeeRolesProvider, bool>((p) => p.changeCount > 0),
      context.select<EmployeeScopeProvider, bool>((p) => p.changeCount > 0),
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

  Widget _content(EmployeeAccessDetailsProvider provider) {
    const spinner = Center(child: CircularProgressIndicator());
    final employee = provider.employee;
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      // A refresh of the permissions keeps what is already on screen.
      if (employee == null) return _plain(spinner);
    } else if (!provider.hasViewPermission) {
      return _plain(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.employeePermissions,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    if (provider.status == DataUiStatus.empty) {
      return _plain(
        const RoleMessageView(
          message: 'This employee does not exist or is outside your scope.',
        ),
      );
    }
    if (employee == null) {
      return _plain(
        provider.status == DataUiStatus.error
            ? RoleMessageView(
                message: provider.error ?? 'Failed to load the employee',
                onAction: _load,
              )
            : spinner,
      );
    }

    // A superuser holds everything already, and bulk access skips them.
    final bulk = employee.hasLogin && !employee.isSuperuser;

    return PermissionDetailsScaffold(
      leading: _backButton(),
      title: employee.name,
      subtitle: [
        employee.employeeId,
        employee.designation,
      ].where((s) => s.isNotEmpty).join(' · '),
      actions: buildDetailsAppBarActions(
        actions: [
          if (bulk && provider.hasGrantAllPermission)
            DetailsBarAction(
              label: 'Grant all',
              icon: Icons.verified_user_outlined,
              color: roleSuccessColor,
              onPressed: () => _bulkAccess(BulkAccessMode.grant, employee.name),
            ),
          if (bulk && provider.hasRevokeAllPermission)
            DetailsBarAction(
              label: 'Revoke all',
              icon: Icons.remove_moderator_outlined,
              color: AppTheme.dangerColor,
              onPressed: () =>
                  _bulkAccess(BulkAccessMode.revoke, employee.name),
            ),
        ],
      ),
      controller: _tabController,
      tabs: [
        for (final tab in EmployeeAccessTab.values)
          TabHeader(title: tab.label, icon: tab.icon),
      ],
      children: [
        for (final tab in EmployeeAccessTab.values)
          if (tab == EmployeeAccessTab.overview)
            EmployeeOverviewTab(
              onOpenTab: (target) => _tabController.animateTo(target.index),
            )
          else if (!employee.hasLogin)
            const RoleMessageView(
              icon: Icons.no_accounts_outlined,
              message:
                  'This person has no login, so there is no access to manage.',
            )
          else
            switch (tab) {
              EmployeeAccessTab.summary => EmployeeSummaryTab(
                onHistory: () => _openHistory(employee.name),
              ),
              EmployeeAccessTab.roles => EmployeeRolesTab(
                onChanged: _onChanged,
              ),
              EmployeeAccessTab.overrides => EmployeeOverridesTab(
                onChanged: _onChanged,
              ),
              _ => EmployeeScopeTab(onChanged: _onChanged),
            },
      ],
    );
  }

  Widget _backButton() => IconButton(
    tooltip: 'Back',
    onPressed: () => AppRoutes.navigatorKey.currentState?.maybePop(),
    icon: const Icon(Icons.arrow_back_ios_new_rounded),
  );
}
