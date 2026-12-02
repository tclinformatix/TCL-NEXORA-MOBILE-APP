import '../../../routes/app_links.dart';
import '../../../routes/app_routes.dart';

/// An app route and its arguments.
typedef WorkspaceLink = ({String route, Object? arguments});

/// The servers link a record by its **web** path
/// (`/loan/my-loans/12`, `salary/salary-advance-management/4?company_id=1`).
/// This is the app's page for it, or null where the app has none. The mapping
/// itself is [AppLinks], shared with push notifications.
WorkspaceLink? workspaceLink(String? deepLink) {
  final link = AppLinks.resolve(deepLink);
  if (link is! PageLink) return null;
  return (route: link.route, arguments: link.arguments);
}

/// Opens [deepLink] over the workspace. False when the app has no page for it.
bool openWorkspaceLink(String? deepLink) {
  final link = workspaceLink(deepLink);
  if (link == null) return false;
  AppRoutes.navigatorKey.currentState?.pushNamed(
    link.route,
    arguments: link.arguments,
  );
  return true;
}
