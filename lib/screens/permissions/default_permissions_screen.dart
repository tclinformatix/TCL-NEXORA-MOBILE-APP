import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../providers/permissionProviders/default_matrix_provider.dart';
import '../../providers/permissionProviders/default_permissions_provider.dart';
import '../../repositories/permissionRepositories/default_permission_repository.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../app_shell.dart';
import 'default_coverage_tab.dart';
import 'default_overview_tab.dart';
import 'shared/access_summary_view.dart';
import 'shared/permission_details_scaffold.dart';
import 'shared/permission_grid_tab.dart';
import 'utils/role_utils.dart';

enum DefaultPermissionsTab {
  overview('Overview', Icons.info_outline_rounded),
  summary('Summary', Icons.assignment_outlined),
  permissions('Permissions', Icons.verified_user_outlined),
  coverage('Coverage', Icons.groups_2_outlined);

  final String label;
  final IconData icon;

  const DefaultPermissionsTab(this.label, this.icon);
}

/// What every employee can do from their first day: the default role's grid and
/// who lacks it. A sidebar destination laid out as the role page is, since there
/// is only the one record.
class DefaultPermissionsScreen extends StatelessWidget {
  const DefaultPermissionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = context.read<DefaultPermissionRepository>();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => DefaultPermissionsProvider(repository: repository),
        ),
        ChangeNotifierProvider(
          create: (_) => DefaultMatrixProvider(repository: repository),
        ),
      ],
      child: const _DefaultPermissionsView(),
    );
  }
}

class _DefaultPermissionsView extends StatefulWidget {
  const _DefaultPermissionsView();

  @override
  State<_DefaultPermissionsView> createState() =>
      _DefaultPermissionsViewState();
}

class _DefaultPermissionsViewState extends State<_DefaultPermissionsView>
    with SingleTickerProviderStateMixin {
  static const String _title = 'Default Permissions';

  late final TabController _tabController = TabController(
    length: DefaultPermissionsTab.values.length,
    vsync: this,
  );

  DefaultPermissionsProvider get _page =>
      context.read<DefaultPermissionsProvider>();
  DefaultMatrixProvider get _matrix => context.read<DefaultMatrixProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final controller = _tabController;
    final restored = AppNavigation.bindState(
      context,
      capture: () => {'tab': controller.index},
    );
    final tab = restored?['tab'];
    if (tab is int && tab >= 0 && tab < controller.length) {
      controller.index = tab;
    }

    final page = _page;
    await page.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !page.hasViewPermission) return;
    await _reload();
  }

  /// The grid belongs to the default role, so there is none to read until the
  /// server has one.
  Future<void> _reload() async {
    if (!mounted) return;
    final page = _page;
    final matrix = _matrix;
    await page.fetchCoverage();
    if (!mounted || page.coverage?.role == null) return;
    await matrix.load();
  }

  void _openTab(DefaultPermissionsTab tab) =>
      _tabController.animateTo(tab.index);

  Future<void> _openOperations() async {
    await Navigator.of(
      context,
    ).pushNamed(AppRoutes.defaultPermissionOperations);
    // An undo there changes the grid and the coverage.
    await _reload();
  }

  Future<void> _applyToMissing() async {
    final page = _page;
    final missing = page.coverage?.missing ?? 0;
    var reason = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Apply default permissions?'),
        titleTextStyle: Theme.of(dialogContext).textTheme.titleMedium,
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Text(
                'Give them to ${counted(missing, 'active employee')} who '
                '${missing == 1 ? 'does' : 'do'} not have them.',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              TextField(
                onChanged: (value) => reason = value,
                decoration: const InputDecoration(
                  labelText: 'Reason (optional)',
                  hintText: 'e.g. Onboarding back-fill',
                ),
              ),
              Text(
                'A restore point is saved, so this can be undone from '
                'Operations.',
                style: Theme.of(dialogContext).textTheme.labelLarge,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Apply defaults'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await page.applyToMissing(reason: reason);
  }

  Future<bool> _confirmLeave() async {
    if (_matrix.draft.isEmpty) return true;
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
    return leave == true;
  }

  AppShell _shell(Widget child) => AppShell(
    currentRoute: AppRoutes.defaultPermissions,
    confirmLeave: _confirmLeave,
    child: child,
  );

  /// The page before there is anything to put in tabs.
  Widget _plain(Widget child) => _shell(
    CustomScrollView(
      slivers: [
        const CustomSliverAppBar(title: _title),
        SliverFillRemaining(hasScrollBody: false, child: child),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final page = context.watch<DefaultPermissionsProvider>();
    final coverage = page.coverage;
    const spinner = Center(child: CircularProgressIndicator());

    if (page.permissionStatus == DataUiStatus.initial ||
        page.permissionStatus == DataUiStatus.loading) {
      // A refresh of the permissions keeps what is already on screen.
      if (coverage == null) return _plain(spinner);
    } else if (!page.hasViewPermission) {
      return _plain(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.defaultPermissions,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    if (coverage == null) {
      return _plain(
        page.status == DataUiStatus.error
            ? RoleMessageView(
                message: page.error ?? 'Failed to load default permissions',
                onAction: _reload,
              )
            : spinner,
      );
    }

    final role = coverage.role;
    const noRole = RoleMessageView(
      message: 'The default employee role has not been set up yet.',
    );

    return _shell(
      PermissionTabsView(
        title: _title,
        subtitle: role == null
            ? 'Not set up'
            : '${role.name}${role.isSystemRole ? ' · System role' : ''}',
        actions: buildDetailsAppBarActions(
          actions: [
            if (page.canApply)
              DetailsBarAction(
                label: 'Apply to missing',
                icon: Icons.person_add_alt_1_rounded,
                color: roleSuccessColor,
                loading: page.isApplying,
                onPressed: _applyToMissing,
              ),
            DetailsBarAction(
              label: 'Operations',
              icon: Icons.manage_history_rounded,
              onPressed: _openOperations,
            ),
          ],
        ),
        controller: _tabController,
        tabs: [
          for (final tab in DefaultPermissionsTab.values)
            TabHeader(title: tab.label, icon: tab.icon),
        ],
        children: [
          for (final tab in DefaultPermissionsTab.values)
            switch (tab) {
              DefaultPermissionsTab.overview => DefaultOverviewTab(
                onRefresh: _reload,
                onOpenTab: _openTab,
              ),
              DefaultPermissionsTab.summary =>
                role == null
                    ? noRole
                    : AccessSummaryView<DefaultMatrixProvider>(
                        onRefresh: _reload,
                        emptyMessage:
                            'The default role grants no permissions yet.',
                      ),
              DefaultPermissionsTab.permissions =>
                role == null
                    ? noRole
                    : PermissionGridTab<DefaultMatrixProvider>(
                        canEdit: page.canUpdate,
                        onChanged: page.fetchCoverage,
                      ),
              DefaultPermissionsTab.coverage => DefaultCoverageTab(
                onRefresh: _reload,
                onApply: _applyToMissing,
              ),
            },
        ],
      ),
    );
  }
}
