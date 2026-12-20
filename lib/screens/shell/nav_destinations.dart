import 'package:material_ui/material_ui.dart';

import '../../models/feature_models.dart';
import '../../routes/app_routes.dart';

const _erpSectionKeys = {
  'accounting',
  'project-management',
  'requisition-management',
  'asset-management',
  'erp-signatory',
};

const _systemSectionKeys = {'permissions'};

/// The menu section a feature group is listed under; anything not ERP or
/// System is HRM.
String navSectionOf(String key) {
  if (_erpSectionKeys.contains(key)) return 'ERP';
  if (_systemSectionKeys.contains(key)) return 'System';
  return 'HRM';
}

/// One screen in a menu group.
class NavChild {
  final String route;
  final String label;

  /// What the route is opened with: an unrouted feature opens the not-found
  /// screen, which reads its title from these.
  final Object? args;

  const NavChild({required this.route, required this.label, this.args});
}

/// A menu group (Employees, Payroll…) and the screens the user may open in it.
class NavPrimary {
  final String key;
  final String label;
  final IconData icon;
  final String section;
  final List<NavChild> children;

  const NavPrimary({
    required this.key,
    required this.label,
    required this.icon,
    required this.section,
    required this.children,
  });

  bool contains(String route) => children.any((c) => c.route == route);
}

/// The menu the drawer, sidebar and rail all show: the groups the user has
/// permission for, each with only its permitted screens, in feature order.
/// A group left with no screen is dropped.
List<NavPrimary> buildNavDestinations(List<PrimaryFeatureModel> features) {
  final groups = <NavPrimary>[];
  for (final primary in features) {
    if (primary.hasPermission != true) continue;
    final key = primary.key ?? '';
    final children = <NavChild>[
      for (final child in primary.children ?? const <SecondaryFeatureModel>[])
        if (child.hasPermission == true)
          () {
            final route = AppRoutes.resolveRoute(key, child.name ?? '');
            return NavChild(
              route: route,
              label: child.label ?? (child.name ?? 'Feature'),
              args: AppRoutes.isUnknownRoute(route)
                  ? {'title': child.label}
                  : null,
            );
          }(),
    ];
    if (children.isEmpty) continue;
    groups.add(
      NavPrimary(
        key: key,
        label: primary.label ?? key,
        icon: primary.icon,
        section: navSectionOf(key),
        children: children,
      ),
    );
  }
  return groups;
}
