
import 'package:flutter/material.dart';
import 'package:minimize_flutter_app/minimize_flutter_app.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/widgets/loaders/skeleton/app_shell_drawer_skeleton_loader.dart';
import 'package:provider/provider.dart';
import '../models/feature_models.dart';
import '../providers/authProviders/auth_provider.dart';
import '../routes/app_routes.dart';
import '../theme/theme_provider.dart';
import '../utils/common_primitives.dart';
import '../widgets/loaders/image_spinner.dart';

const _hrmSectionKeys = {
  'dashboards',
  'business-company',
  'core-hr',
  'employees',
  'attendance',
  'leave-management',
  'payroll',
  'salary',
  'salary-appraisal',
  'salary-advance',
  'investment',
  'loan'
};

const _erpSectionKeys = {
  'accounting',
  'project-management',
  'requisition-management',
  'asset-management',
  'erp-signatory',
};

const _systemSectionKeys = {
  'permissions',
};

class AppShell extends StatefulWidget {
  final String currentRoute;
  final Widget child;
  final Widget? endDrawer;
  final Widget? floatingActionButton;
  final Widget? bottomNavBar;

  const AppShell({
    super.key,
    required this.currentRoute,
    required this.child,
    this.endDrawer,
    this.floatingActionButton,
    this.bottomNavBar
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  

  // Widget _buildDrawer(BuildContext context) {
  //   final authProvider = context.read<AuthProvider>();
  //   final permissionsProvider = context.watch<PermissionsProvider>();
  //   final themeProvider = context.watch<ThemeProvider>();
  //
  //   final features = permissionsProvider.features;
  //
  //   return Drawer(
  //     child: SafeArea(
  //       child: ListView(
  //         padding: EdgeInsets.zero,
  //         children: [
  //           DrawerHeader(
  //             margin: EdgeInsets.zero,
  //             child: Row(
  //               children: [
  //                 Expanded(
  //                   child: Column(
  //                     crossAxisAlignment: CrossAxisAlignment.start,
  //                     mainAxisAlignment: MainAxisAlignment.center,
  //                     children: [
  //                       Text(
  //                         'Nexora',
  //                         style: Theme.of(context).textTheme.headlineSmall,
  //                       ),
  //                       const SizedBox(height: 6),
  //                       Text(
  //                         context.read<AuthProvider>().userName ?? 'User',
  //                         style: Theme.of(context).textTheme.bodySmall,
  //                       ),
  //                     ],
  //                   ),
  //                 ),
  //
  //                 IconButton(
  //                   icon: Icon(themeProvider.isDarkMode ? Icons.light_mode : Icons.dark_mode),
  //                   onPressed: () => themeProvider.toggleTheme(!themeProvider.isDarkMode),
  //                 ),
  //                 IconButton(
  //                   icon: const Icon(Icons.logout),
  //                   onPressed: () async {
  //                     await authProvider.signOut();
  //                   },
  //                 ),
  //               ],
  //             ),
  //           ),
  //
  //           if (permissionsProvider.featureDataUiStatus == DataUiStatus.loading)
  //             const Padding(
  //               padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  //               child: AppShellDrawerSkeletonLoader(),
  //             ),
  //           if (permissionsProvider.featureDataUiStatus == DataUiStatus.error)
  //             Padding(
  //               padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  //               child: Text(
  //                 permissionsProvider.featurePermissionsErrorMessage ?? 'Failed to load permissions',
  //                 style: Theme.of(context).textTheme.bodySmall,
  //               ),
  //             ),
  //
  //           ...features.map((primary) {
  //             if(primary.hasPermission != null && primary.hasPermission!) {
  //               final groupKey = primary.key ?? '';
  //               final children = primary.children ?? const <SecondaryFeatureModel>[];
  //               final routes = children.map((c) => AppRoutes.resolveRoute(groupKey, c.name ?? '')).toList();
  //
  //               return ExpansionTile(
  //                 dense: true,
  //                 key: ValueKey('${primary.key}_${features.length}'),
  //                 visualDensity: VisualDensity.compact,
  //                 initiallyExpanded: routes.contains(widget.currentRoute),
  //                 title: Text(
  //                   primary.label ?? groupKey,
  //                   style: Theme.of(context).textTheme.bodyMedium,
  //                 ),
  //                 leading: Icon(primary.icon, size: 20,),
  //                 children: children.map((childFeature) {
  //                   if (childFeature.hasPermission != null && childFeature.hasPermission!) {
  //                     final route = AppRoutes.resolveRoute(groupKey, childFeature.name ?? '');
  //                     return ListTile(
  //                       dense: true,
  //                       key: ValueKey(childFeature.id),
  //                       visualDensity: VisualDensity.compact,
  //                       titleTextStyle: Theme.of(context).textTheme.bodySmall,
  //                       title: Text(childFeature.label ?? (childFeature.name ?? 'Feature')),
  //                       leading: const SizedBox(width: 16),
  //                       onTap: () {
  //                         final args = {
  //                           'title': childFeature.label,
  //                         };
  //                         if (AppRoutes.isUnknownRoute(route)) {
  //                           Navigator.pushReplacementNamed(context, route, arguments: args);
  //                           return;
  //                         }
  //                         _navigate(context, route);
  //                       },
  //                       selected: widget.currentRoute == route,
  //                     );
  //                   }
  //                   return const SizedBox.shrink();
  //                 }).toList(),
  //               );
  //             }
  //             return const SizedBox.shrink();
  //           }),
  //           ListTile(
  //             dense: true,
  //             visualDensity: VisualDensity.compact,
  //             // titleTextStyle: Theme.of(context).textTheme.bodyMedium,
  //             title: Text('Settings', style: Theme.of(context).textTheme.bodyMedium,),
  //             leading: const Icon(Icons.settings_rounded, size: 20,),
  //             onTap: () {
  //               _navigate(context, AppRoutes.settings);
  //             },
  //           ),
  //         ],
  //       ),
  //     ),
  //   );
  // }

  Widget? _buildEndDrawer(BuildContext context) {
    return widget.endDrawer != null ? Drawer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: widget.endDrawer!,
        ),
      ),
    ) : null;
  }

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      final permissionsProvider = context.read<PermissionsProvider>();

      final userId = authProvider.currentUser?.username;
      final isSuperUser = authProvider.currentUser?.isSuperUser ?? false;
      if (userId != null && userId.isNotEmpty) {
        Future.microtask(() => permissionsProvider.ensureLoaded(userId: userId, isSuperUser: isSuperUser, force: true));
      }
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    // final authProvider = context.read<AuthProvider>();
    final permissionsProvider = context.watch<PermissionsProvider>();

    // final userId = authProvider.currentUser?.username;
    // final isSuperUser = authProvider.currentUser?.isSuperUser ?? false;

    // if (userId != null && userId.isNotEmpty) {
    //   Future.microtask(() => permissionsProvider.ensureLoaded(userId: userId, isSuperUser: isSuperUser));
    // }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        final textButtonStyle = TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        );
        showDialog(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Are you sure you want to exit?'),
              actions: [
                TextButton(
                  style: textButtonStyle,
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text('No'),
                ),
                TextButton(
                  style: textButtonStyle,
                  onPressed: () async {
                    Navigator.pop(context);
                    await MinimizeFlutterApp.minimizeApp();
                  },
                  child: const Text('Yes'),
                ),
              ],
            );
          },
        );

      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (permissionsProvider.featureDataUiStatus == DataUiStatus.error) {
            return Scaffold(
              onDrawerChanged: (isOpened) {
                if (isOpened) {
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              },
              onEndDrawerChanged: (isOpened) {
                if (isOpened) {
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              },
              appBar: AppBar(),
              drawer: AppDrawer(currentRoute: widget.currentRoute),
              body: RefreshIndicator(
                onRefresh: () async {
                  final authProvider = context.read<AuthProvider>();
                  final userId = authProvider.currentUser?.username;
                  final isSuperUser = authProvider.currentUser?.isSuperUser ?? false;
                  if (userId != null && userId.isNotEmpty) {
                    await permissionsProvider.ensureLoaded(userId: userId, isSuperUser: isSuperUser);
                  }
                },
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      spacing: 16,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          permissionsProvider.featurePermissionsErrorMessage ?? 'Failed to load permissions',
                          textAlign: TextAlign.center,
                        ),

                        ElevatedButton(
                          onPressed: () async {
                            final authProvider = context.read<AuthProvider>();
                            final userId = authProvider.currentUser?.username;
                            final isSuperUser = authProvider.currentUser?.isSuperUser ?? false;
                            if (userId != null && userId.isNotEmpty) {
                              await permissionsProvider.ensureLoaded(userId: userId, isSuperUser: isSuperUser);
                            }
                          },
                          child: const Text('Refresh')
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          else if (permissionsProvider.featureDataUiStatus == DataUiStatus.initial || permissionsProvider.featureDataUiStatus == DataUiStatus.loading) {
            return Scaffold(
              onDrawerChanged: (isOpened) {
                if (isOpened) {
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              },
              onEndDrawerChanged: (isOpened) {
                if (isOpened) {
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              },
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // CircularProgressIndicator(
                      //   color: Theme.of(context).colorScheme.primary,
                      // ),
                      ImageSpinner(
                        speed: 0.4,
                        child: Image.asset(
                          'assets/logos/nexora_logo_no_text.png',
                          width: 80,
                          height: 80,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Loading permissions...',
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          else if (permissionsProvider.featureDataUiStatus == DataUiStatus.loaded) {
            return Scaffold(
              onDrawerChanged: (isOpened) {
                if (isOpened) {
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              },
              onEndDrawerChanged: (isOpened) {
                if (isOpened) {
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              },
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
              drawer: AppDrawer(currentRoute: widget.currentRoute),
              endDrawer: _buildEndDrawer(context),
              floatingActionButton: widget.floatingActionButton,
              body: SafeArea(
                child: Row(
                  children: [
                    // if (isWide) _buildRail(context),
                    Expanded(
                        child: widget.child
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: widget.bottomNavBar != null ? Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom
                ),
                child: widget.bottomNavBar,
              ) : null,
            );
          }
          else {
            return Scaffold(
              drawer: AppDrawer(currentRoute: widget.currentRoute),
              onDrawerChanged: (isOpened) {
                if (isOpened) {
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              },
              onEndDrawerChanged: (isOpened) {
                if (isOpened) {
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              },
              body: Center(
                child: Text(
                  permissionsProvider.featurePermissionsErrorMessage ?? 'Failed to load permissions',
                ),
              ),
            );
          }

        },
      ),
    );
  }
}

class AppDrawer extends StatefulWidget {
  final String currentRoute;
  const AppDrawer({super.key, required this.currentRoute});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {

  void _navigate(BuildContext context, String route) {
    if (route == widget.currentRoute) return;
    Navigator.pushReplacementNamed(context, route);
  }

  final Map<String, GlobalKey> _childItemKeys = {};

  Widget _buildSectionHeader(BuildContext context, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical:  12),
      color: Colors.blueGrey.withAlpha(30),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.bold,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  List<Widget> _buildSectionedItems(
    BuildContext context,
    List<PrimaryFeatureModel> features,
    String currentRoute,
  ) {
    final items = <Widget>[];
    String? lastSection;

    String sectionOf(String key) {
      if (_hrmSectionKeys.contains(key)) return 'HRM';
      if (_systemSectionKeys.contains(key)) return 'System';
      if (_erpSectionKeys.contains(key)) return 'ERP';
      return 'HRM';
    }

    for (final primary in features) {
      if (primary.hasPermission != true) continue;

      final groupKey = primary.key ?? '';
      final section = sectionOf(groupKey);

      if (section != lastSection) {
        items.add(_buildSectionHeader(context, section));
        lastSection = section;
      }

      final children = primary.children ?? const <SecondaryFeatureModel>[];
      final routes = children.map((c) => AppRoutes.resolveRoute(groupKey, c.name ?? '')).toList();

      items.add(ExpansionTile(
        dense: true,
        key: ValueKey('${primary.key}_${features.length}'),
        visualDensity: VisualDensity.compact,
        shape: Border.symmetric(
          horizontal: BorderSide(
            color: Theme.of(context).dividerColor.withAlpha(80)
          ),
        ),
        initiallyExpanded: routes.contains(currentRoute),
        title: Text(
          primary.label ?? groupKey,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        leading: Icon(primary.icon, size: 20),
        children: children.map((childFeature) {
          if (childFeature.hasPermission != true) return const SizedBox.shrink();
          final route = AppRoutes.resolveRoute(groupKey, childFeature.name ?? '');
          final key = _childItemKeys.putIfAbsent(route, () => GlobalKey());
          return ListTile(
            dense: true,
            key: key,
            visualDensity: VisualDensity.compact,
            titleTextStyle: Theme.of(context).textTheme.bodySmall,
            title: Text(childFeature.label ?? (childFeature.name ?? 'Feature')),
            leading: const SizedBox(width: 16),
            onTap: () {
              final args = {'title': childFeature.label};
              if (AppRoutes.isUnknownRoute(route)) {
                Navigator.pushReplacementNamed(context, route, arguments: args);
                return;
              }
              _navigate(context, route);
            },
            selected: currentRoute == route,
          );
        }).toList(),
      ));
    }

    // Settings always appears under System
    if (lastSection != 'System') {
      items.add(_buildSectionHeader(context, 'System'));
    }
    items.add(ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      title: Text('Settings', style: Theme.of(context).textTheme.bodyMedium),
      leading: const Icon(Icons.settings_rounded, size: 20),
      onTap: () => _navigate(context, AppRoutes.settings),
    ));

    return items;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final key = _childItemKeys[widget.currentRoute];

      if (key?.currentContext != null) {
        Scrollable.ensureVisible(
          key!.currentContext!,
          alignment: 0.5,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final currentRoute = widget.currentRoute;

    return Consumer<PermissionsProvider>(
        builder: (context, permissionsProvider, _) {
          final features = permissionsProvider.features;
          return Drawer(
            width: MediaQuery.of(context).size.width * 0.7,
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
                                authProvider.userName ?? 'User',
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

                  if (permissionsProvider.featureDataUiStatus == DataUiStatus.loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: AppShellDrawerSkeletonLoader(),
                    ),
                  if (permissionsProvider.featureDataUiStatus == DataUiStatus.error)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Text(
                        permissionsProvider.featurePermissionsErrorMessage ?? 'Failed to load permissions',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),

                  ..._buildSectionedItems(context, features, currentRoute),
                ],
              ),
            ),
          );
        }
    );
  }
}



