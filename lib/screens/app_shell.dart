import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/authProviders/auth_provider.dart';
import '../routes/app_routes.dart';
import '../theme/theme_provider.dart';

class AppShell extends StatelessWidget {
  final String currentRoute;
  final Widget child;
  final Widget? endDrawer;

  AppShell({
    super.key,
    required this.currentRoute,
    required this.child,
    this.endDrawer,
  });

  final List<Map<String, dynamic>> drawerItems = [
    {
      "parent": "Dashboards",
      "children": [
        {
          'title': 'Analytics',
          'icon': Icons.analytics_outlined,
          'route': AppRoutes.dashboardsAnalytics
        }
      ],
    },
    {
      "parent": "Employees",
      "children": [
        {
          'title': 'Employee List',
          'icon': Icons.groups_outlined,
          'route': AppRoutes.employeesEmployeeList
        },
        {
          'title': 'Add Employee',
          'icon': Icons.groups_outlined,
          'route': AppRoutes.employeesAddEmployee
        },
      ],
    }
  ];

  void _navigate(BuildContext context, String route) {
    if (route == currentRoute) return;
    Navigator.pushReplacementNamed(context, route);
  }

  Widget _buildDrawer(BuildContext context) {
    final authProvider = context.read<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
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


            ...drawerItems.map((item) {
              return ExpansionTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                initiallyExpanded: item['children'].where((child) => child['route'] == currentRoute).isNotEmpty,
                title: Text(
                  item['parent'] as String,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                children: (item['children'] as List)
                  .map<Widget>((child) {
                    final childMap = child as Map<String, dynamic>;
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      titleTextStyle: Theme.of(context).textTheme.bodySmall,
                      leading: Icon(childMap['icon'] as IconData,),
                      title: Text(childMap['title'] as String),
                      onTap: () {
                        _navigate(context, childMap['route'] as String);
                      },
                      selected: currentRoute == childMap['route'],
                    );
                  })
                  .toList(),
              );
            }).toList(),

            // ExpansionTile(
            //   initiallyExpanded: selected == 0,
            //   title: const Text('Dashboards'),
            //   children: [
            //     ListTile(
            //       selected: selected == 0,
            //       leading: const Icon(Icons.analytics_outlined),
            //       title: const Text('Analytics'),
            //       onTap: () => _navigate(context, AppRoutes.dashboardsAnalytics),
            //     ),
            //   ],
            // ),
            // ExpansionTile(
            //   visualDensity: VisualDensity.compact,
            //   initiallyExpanded: selected == 1,
            //   title: const Text('Employees'),
            //   children: [
            //     ListTile(
            //       titleTextStyle: Theme.of(context).textTheme.bodySmall,
            //       selected: selected == 1,
            //       leading: const Icon(Icons.groups_outlined),
            //       title: const Text('Employee List'),
            //       onTap: () => _navigate(context, AppRoutes.employeesEmployeeList),
            //     ),
            //     ListTile(
            //       titleTextStyle: Theme.of(context).textTheme.bodySmall,
            //       // selected: selected == 1,
            //       leading: const Icon(Icons.groups_outlined),
            //       title: const Text('Manager List'),
            //       onTap: () {},
            //     ),
            //
            //   ],
            // ),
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
