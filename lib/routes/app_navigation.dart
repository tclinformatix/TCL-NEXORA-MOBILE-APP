import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';

/// Navigation between the app's top-level destinations (everything reachable
/// from the drawer, plus the account-menu pages).
///
/// Instead of keeping every visited screen alive on the Navigator stack, a
/// switch *replaces* the whole stack with the new destination and records
/// `(route, arguments)` in a bounded [NavigationHistory]. Back from a
/// top-level screen rebuilds the previous destination from that record; when
/// no earlier destination is left, the caller shows the exit confirmation.
///
/// Pushes inside a feature (list → details → edit) are NOT done here: they
/// stay plain `pushNamed` calls on the real stack and pop normally.
///
/// Everything goes through [AppRoutes.navigatorKey], not a `BuildContext`, so
/// it can also be driven from places that have no context, such as a push
/// notification tap handler.
class AppNavigation {
  AppNavigation._();

  /// How many top-level destinations back navigation can retrace.
  static const int maxHistoryEntries = 50;

  /// Debug builds only: the route [launch] opens on app start when asked to
  /// honour it, with the dashboard seeded beneath so back behaves as in
  /// production. Point it at the feature being worked on to reach it faster.
  /// Release builds ignore it and always start on the dashboard; set it to
  /// the dashboard route to start there in debug builds too.
  static const String devLaunchRoute = AppRoutes.payrollRun;

  @visibleForTesting
  static NavigationHistory history = NavigationHistory(
    maxEntries: maxHistoryEntries,
  );

  /// Lets a test supply light screens instead of `AppRoutes.routes`.
  @visibleForTesting
  static Map<String, WidgetBuilder>? routeTableOverride;

  static const HistoryEntry _dashboard = HistoryEntry(
    AppRoutes.dashboardsAnalytics,
  );

  /// Starts a session: the history becomes just the dashboard (plus
  /// [devLaunchRoute] in debug builds when [useDevLaunchRoute]) and that
  /// screen replaces whatever is on the stack. Use after sign-in and on app
  /// start.
  static void launch({bool useDevLaunchRoute = false}) {
    final dev = kDebugMode && useDevLaunchRoute ? devLaunchRoute : null;
    final target = dev == null ? _dashboard : _entry(dev, null);
    history.reset(
      target.isSameAs(_dashboard) ? [_dashboard] : [_dashboard, target],
    );
    _show(target);
  }

  /// Forgets the trail, e.g. on sign-out. Does not touch the stack; the
  /// caller navigates away itself.
  static void reset() => history.reset();

  /// Opens a top-level destination, recording it so back can return to the
  /// current one. A no-op when [route] with [args] is already the current
  /// destination.
  static void switchTo(String route, {Object? args}) {
    final entry = _entry(route, args);
    if (_navigator == null || !history.push(entry)) return;
    _show(entry);
  }

  /// Like [switchTo], but the current destination is swapped out of the
  /// history instead of kept, for a screen that finishes by handing over to
  /// another (a completed add form → the list).
  static void replaceCurrent(String route, {Object? args}) {
    if (_navigator == null) return;
    final entry = _entry(route, args);
    history.replaceCurrent(entry);
    _show(entry);
  }

  /// Rebuilds the previous destination. Returns false, doing nothing, when
  /// there is none; the caller then offers to exit the app.
  static bool goBack() {
    if (_navigator == null || !history.canGoBack) return false;
    final previous = history.popBack();
    if (previous == null) return false;
    _show(previous);
    return true;
  }

  static NavigatorState? get _navigator => AppRoutes.navigatorKey.currentState;

  /// `/home` and the analytics route are the same screen; keep one identity
  /// so the history never holds both.
  static HistoryEntry _entry(String route, Object? args) => HistoryEntry(
    route == AppRoutes.home ? AppRoutes.dashboardsAnalytics : route,
    args,
  );

  static void _show(HistoryEntry entry) {
    _navigator?.pushAndRemoveUntil(_routeFor(entry), (_) => false);
  }

  /// The route the Navigator would build for [entry] by name, but with a
  /// short fade, which reads the same going forward or back (the default
  /// platform slide would look wrong on a back).
  static Route<dynamic> _routeFor(HistoryEntry entry) {
    final settings = RouteSettings(
      name: entry.route,
      arguments: entry.arguments,
    );
    final builder = (routeTableOverride ?? AppRoutes.routes)[entry.route];
    if (builder == null) {
      return AppRoutes.onGenerateRoute(settings) ??
          MaterialPageRoute<dynamic>(
            settings: settings,
            builder: (_) => const SizedBox.shrink(),
          );
    }
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );
  }
}
