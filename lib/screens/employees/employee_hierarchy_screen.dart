import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../providers/employeeProviders/employee_hierarchy_home_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'utils/hierarchy_widgets.dart';

/// Employee Hierarchy: the landing page. Who reports to whom is looked at in
/// three ways, each a screen with room of its own — the org chart, the reporting
/// lines that make it up (with the actions that change them) and, for those who
/// may analyse it, the analytics and integrity check.
class EmployeeHierarchyScreen extends StatefulWidget {
  const EmployeeHierarchyScreen({super.key});

  @override
  State<EmployeeHierarchyScreen> createState() =>
      _EmployeeHierarchyScreenState();
}

class _EmployeeHierarchyScreenState extends State<EmployeeHierarchyScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<EmployeeHierarchyHomeProvider>();
      provider.resetDataAndState();
      provider.checkActionPermissions(context: context, forceRefresh: true);
    });
  }

  Future<void> _refresh() => context
      .read<EmployeeHierarchyHomeProvider>()
      .checkActionPermissions(context: context, forceRefresh: true);

  void _open(String route) =>
      AppRoutes.navigatorKey.currentState?.pushNamed(route);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeHierarchyHomeProvider>();

    return AppShell(
      currentRoute: AppRoutes.employeeHierarchy,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          key: const PageStorageKey('employee_hierarchy_home'),
          slivers: [
            const CustomSliverAppBar(
              floating: true,
              pinned: true,
              title: 'Employee Hierarchy',
              subtitle: 'Who reports to whom',
            ),
            if (provider.permissionStatus == DataUiStatus.initial ||
                provider.permissionStatus == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 110),
              )
            else if (!provider.hasViewPermission)
              SliverFillRemaining(
                hasScrollBody: false,
                child: NoPermissionDialog(
                  requiredPermission: PermissionCheckRequest(
                    PermissionFeature.employeeHierarchy,
                    PermissionAction.view,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(top: 6, bottom: 24),
                sliver: SliverList.list(
                  children: [
                    HierarchyHomeTile(
                      icon: Icons.account_tree_rounded,
                      title: 'Org Chart',
                      description:
                          'The company, a department or one employee\'s '
                          'managers and reports, drawn as a chart you can '
                          'zoom and open full screen.',
                      onTap: () => _open(AppRoutes.employeeHierarchyOrgChart),
                    ),
                    HierarchyHomeTile(
                      icon: Icons.format_list_bulleted_rounded,
                      title: 'Reporting Lines',
                      description:
                          'Every reporting line of the company. Add or edit '
                          'one, assign a manager to many employees, or move a '
                          'leaver\'s direct reports to someone else.',
                      onTap: () => _open(AppRoutes.employeeHierarchyLines),
                    ),
                    if (provider.hasAnalysisPermission)
                      HierarchyHomeTile(
                        icon: Icons.insights_rounded,
                        title: 'Analytics & Integrity',
                        description:
                            'Headline reporting figures, and the problems in '
                            'the structure that need fixing: people with no '
                            'manager, inactive managers and loops.',
                        onTap: () => _open(AppRoutes.employeeHierarchyInsights),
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
