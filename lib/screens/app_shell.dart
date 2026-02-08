
import 'package:flutter/material.dart';
import 'package:nexora/widgets/loaders/skeleton/app_shell_drawer_skeleton_loader.dart';
import 'package:provider/provider.dart';

import '../models/feature_models.dart';
import '../providers/authProviders/auth_provider.dart';
import '../providers/permissionsProviders/permissions_provider.dart';
import '../routes/app_routes.dart';
import '../theme/theme_provider.dart';

class AppShell extends StatelessWidget {
  final String currentRoute;
  final Widget child;
  final Widget? endDrawer;

  const AppShell({
    super.key,
    required this.currentRoute,
    required this.child,
    this.endDrawer,
  });

  void _navigate(BuildContext context, String route) {
    if (route == currentRoute) return;
    Navigator.pushReplacementNamed(context, route);
  }

  String _resolveRoute(String groupKey, SecondaryFeatureModel feature) {
    final name = feature.name;

    if (groupKey == 'dashboards') {
      if (name == 'analytics') return AppRoutes.dashboardsAnalytics;
    }
    if (groupKey == 'employees') {
      if (name == 'employee-list') return AppRoutes.employeesEmployeeList;
      if (name == 'add-employee') return AppRoutes.employeesAddEmployee;
    }
    if (groupKey == 'salary-advance') {
      if (name == 'salary-advance-settings') return AppRoutes.salaryAdvanceSettings;
      if (name == 'salary-advance-signatory-layer') return AppRoutes.salaryAdvanceSignatoryLayer;
      if (name == 'salary-advance-approval') return AppRoutes.salaryAdvanceApproval;
      if (name == 'salary-advance-management') return AppRoutes.salaryAdvanceManagement;
    }

    return AppRoutes.featureRoute(groupKey: groupKey, featureName: name);
  }

  IconData _resolveIcon(String groupKey) {
    if (groupKey == 'dashboards') return Icons.speed_rounded;
    if (groupKey == 'employees') return Icons.groups_rounded;
    if (groupKey == 'attendance') return Icons.access_time_rounded;
    if (groupKey == 'leave-management') return Icons.event_available_outlined;
    if (groupKey == 'loan') return Icons.handshake_outlined;
    if (groupKey == 'salary') return Icons.payments_outlined;
    if (groupKey == 'salary-appraisal') return Icons.money;
    if (groupKey == 'payroll') return Icons.payment_rounded;
    if (groupKey == 'core-hr') return Icons.badge_outlined;
    if (groupKey == 'business-company') return Icons.apartment_outlined;
    if (groupKey == 'permissions') return Icons.admin_panel_settings_outlined;
    if (groupKey == 'investment') return Icons.trending_up;
    return Icons.grid_view_outlined;
  }

  Widget _buildDrawer(BuildContext context) {
    final authProvider = context.read<AuthProvider>();
    final permissionsProvider = context.watch<PermissionsProvider>();
    final themeProvider = context.watch<ThemeProvider>();

    final userId = authProvider.currentUser?.username;
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => permissionsProvider.ensureLoaded(userId: userId));
    }

    final permitted = permissionsProvider.permittedFeatures;

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              margin: EdgeInsets.zero,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Nexora',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.read<AuthProvider>().userName ?? 'User',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),

                  IconButton(
                    icon: Icon(themeProvider.isDarkMode ? Icons.light_mode : Icons.dark_mode),
                    onPressed: () => themeProvider.toggleTheme(!themeProvider.isDarkMode),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout),
                    onPressed: () async {
                      await authProvider.signOut();
                    },
                  ),
                ],
              ),
            ),

            if (permissionsProvider.status == PermissionsStatus.loading)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: AppShellDrawerSkeletonLoader(),
              ),
            if (permissionsProvider.status == PermissionsStatus.error)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  permissionsProvider.errorMessage ?? 'Failed to load permissions',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),

            ...permitted.map((primary) {
              final groupKey = primary.key ?? '';
              final children = primary.children ?? const <SecondaryFeatureModel>[];
              final routes = children.map((c) => _resolveRoute(groupKey, c)).toList();

              return ExpansionTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                initiallyExpanded: routes.contains(currentRoute),
                title: Text(
                  primary.label ?? groupKey,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                leading: Icon(_resolveIcon(groupKey), size: 20,),
                children: children.map((childFeature) {
                  final route = _resolveRoute(groupKey, childFeature);
                  return ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    titleTextStyle: Theme.of(context).textTheme.bodySmall,
                    title: Text(childFeature.label ?? (childFeature.name ?? 'Feature')),
                    leading: const SizedBox(width: 16),
                    onTap: () {
                      final args = {
                        'title': childFeature.label,
                      };
                      if (AppRoutes.isUnknownRoute(route)) {
                        Navigator.pushReplacementNamed(context, route, arguments: args);
                        return;
                      }
                      _navigate(context, route);
                    },
                    selected: currentRoute == route,
                  );
                }).toList(),
              );
            }).toList(),
            Builder(
              builder: (context) {
                List<SecondaryFeatureModel> salaryAdvanceFeatures = [
                  SecondaryFeatureModel(
                    id: 1,
                    priority: 1,
                    label: 'Settings',
                    name: 'salary-advance-settings',
                    hasPermission: true,
                  ),
                  SecondaryFeatureModel(
                    id: 2,
                    priority: 2,
                    label: 'Signatory Layers',
                    name: 'salary-advance-signatory-layer',
                    hasPermission: true,
                  ),
                  SecondaryFeatureModel(
                    id: 3,
                    priority: 3,
                    label: 'Approval',
                    name: 'salary-advance-approval',
                    hasPermission: true,
                  ),
                  SecondaryFeatureModel(
                    id: 4,
                    priority: 4,
                    label: 'Advance Management',
                    name: 'salary-advance-management',
                    hasPermission: true,
                  ),
                ];
                return ExpansionTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  initiallyExpanded: currentRoute == AppRoutes.salaryAdvanceApproval || currentRoute == AppRoutes.salaryAdvanceSignatoryLayer || currentRoute == AppRoutes.salaryAdvanceManagement || currentRoute == AppRoutes.salaryAdvanceSettings,
                  title: Text('Salary Advance', style: Theme.of(context).textTheme.bodyMedium,),
                  leading: const Icon(Icons.attach_money_rounded, size: 20,),
                  children: salaryAdvanceFeatures.map((childFeature) {
                    final route = _resolveRoute('salary-advance', childFeature);
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      titleTextStyle: Theme.of(context).textTheme.bodySmall,
                      title: Text(childFeature.label!),
                      leading: const SizedBox(width: 16),
                      onTap: () {
                        final args = {
                          'title': childFeature.label,
                        };
                        if (AppRoutes.isUnknownRoute(route)) {
                          Navigator.pushReplacementNamed(
                              context, route, arguments: args);
                        }
                        _navigate(context, route);
                      },
                      selected: currentRoute == route,
                    );
                  }).toList(),
                );
              }
            ),
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              // titleTextStyle: Theme.of(context).textTheme.bodyMedium,
              title: Text('Settings', style: Theme.of(context).textTheme.bodyMedium,),
              leading: const Icon(Icons.settings_rounded, size: 20,),
              onTap: () {
                _navigate(context, AppRoutes.settings);
              },
            ),
          ],
        ),
      ),
    );
  }
  
  Widget? _buildEndDrawer(BuildContext context) {
    return endDrawer != null ? Drawer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: endDrawer!,
        ),
      ),
    ) : null;
  }

  @override
  Widget build(BuildContext context) {
    // final authProvider = context.read<AuthProvider>();
    // final themeProvider = context.watch<ThemeProvider>();

    return LayoutBuilder(
      builder: (context, constraints) {

        return Scaffold(
          // appBar: AppBar(
          //   title: Text(
          //     title,
          //     style: title.length > 15
          //         ? Theme.of(context).textTheme.titleSmall
          //         : title.length > 10 && title.length <= 15
          //         ? Theme.of(context).textTheme.titleMedium
          //         : Theme.of(context).textTheme.titleLarge,
          //   ),
          //   titleSpacing: 0,
          //   actionsIconTheme: Theme.of(context).iconTheme.copyWith(size: 24),
          //   actions: actions,
          // ),
          drawer: _buildDrawer(context),
          endDrawer: _buildEndDrawer(context),
          body: SafeArea(
            child: Row(
              children: [
                // if (isWide) _buildRail(context),
                Expanded(
                  child: child
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
