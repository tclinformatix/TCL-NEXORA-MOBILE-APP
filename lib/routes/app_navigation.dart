import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/theme/breakpoints.dart';
import 'package:nexora/routes/navigation_restorable.dart';
import 'package:nexora/routes/notification_link_router.dart';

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
  static const String devLaunchRoute = AppRoutes.dashboardsAnalytics;

  @visibleForTesting
  static NavigationHistory history = NavigationHistory(
    maxEntries: maxHistoryEntries,
  );

  /// Whether a session is on screen: [launch] has run and the user has not
  /// signed out since.
  static bool get isLaunched => history.current != null;

  /// Whether back has a previous destination to return to.
  static bool get canGoBack => history.canGoBack;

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
    // A notification tapped while the app was closed or signed out is waiting
    // for exactly this.
    NotificationLinkRouter.consumePendingAfterLaunch();
  }

  /// Forgets the trail, e.g. on sign-out. Does not touch the stack; the
  /// caller navigates away itself.
  static void reset() {
    history.reset();
    _clearStateBindings();
  }

  /// Told the route of every destination [switchTo] opens, for what keeps
  /// track of the pages the user goes to (the page finder's recents). Not told
  /// of a back, of [launch], or of [replaceCurrent]: none of them is the user
  /// choosing a page.
  static void Function(String route)? destinationObserver;

  /// Opens a top-level destination, recording it so back can return to the
  /// current one. A no-op when [route] with [args] is already the current
  /// destination.
  static void switchTo(String route, {Object? args}) {
    final entry = _entry(route, args);
    if (_navigator == null) return;
    _captureCurrentState();
    if (!history.push(entry)) return;
    _show(entry);
    destinationObserver?.call(entry.route);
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
    _show(previous, restore: previous.state);
    return true;
  }

  // ── Screen state (filters) ────────────────────────────────────────────────

  /// The route the registered sources belong to, and the sources by slot.
  static String? _stateRoute;
  static final Map<String, Map<String, Object?>? Function()> _stateSources = {};
  static ({String route, Map<String, Object?> state})? _pendingState;

  /// Key under which the snapshots of several slots are stored together.
  static const String _slotsKey = '__slots';

  static void _clearStateBindings() {
    _stateRoute = null;
    _stateSources.clear();
    _pendingState = null;
  }

  /// For a screen about to be rebuilt in place (its permissions changed):
  /// takes its filters now, so that its next [bindState] gets them back as it
  /// would on back navigation. Does nothing for a screen that bound none.
  static void keepStateForReload(String route) {
    if (_stateRoute != route) return;
    _captureCurrentState();
    final current = history.current;
    final state = current?.route == route ? current?.state : null;
    _stateRoute = null;
    _stateSources.clear();
    _pendingState = state == null ? null : (route: route, state: state);
  }

  /// Called by a list screen once it has run `resetDataAndState()` and before
  /// its first fetch. Registers [capture], which is asked for the screen's
  /// filters when the user navigates away, and returns the snapshot taken when
  /// the user left this destination if back navigation is returning to it
  /// (null on any other visit). Apply the result with
  /// `restoreNavigationState`.
  ///
  /// A screen with several independent list tabs under one route binds each
  /// with its own [slot] name; each gets back only its own snapshot.
  ///
  /// Holds only [capture] (normally a tear-off of a long-lived provider), not
  /// the screen, and drops it on the next navigation, so nothing keeps a
  /// disposed screen alive.
  static Map<String, Object?>? bindState(
    BuildContext context, {
    required Map<String, Object?>? Function() capture,
    String slot = '',
  }) {
    final route = ModalRoute.of(context)?.settings.name;
    if (route == null) return null;
    if (_stateRoute != route) {
      _stateSources.clear();
      _stateRoute = route;
    }
    _stateSources[slot] = capture;
    final pending = _pendingState;
    if (pending == null || pending.route != route) return null;
    final slots = pending.state[_slotsKey];
    if (slots is Map) {
      // Hand over this slot's snapshot and keep the others for their tabs,
      // without altering what the history entry holds.
      final rest = Map<String, Object?>.of(slots.cast<String, Object?>());
      final mine = rest.remove(slot);
      _pendingState = rest.isEmpty
          ? null
          : (route: route, state: {_slotsKey: rest});
      return mine is Map<String, Object?> ? mine : null;
    }
    if (slot != '') return null;
    _pendingState = null;
    return pending.state;
  }

  /// Convenience for the usual case: a screen whose filters live in [provider].
  static Map<String, Object?>? bindRestorable(
    BuildContext context,
    NavigationRestorable provider, {
    Map<String, Object?> Function()? extra,
    String slot = '',
  }) => bindState(
    context,
    slot: slot,
    capture: () {
      final state = provider.captureNavigationState();
      if (state == null) return null;
      return extra == null ? state : {...state, ...extra()};
    },
  );

  /// Asks the screen on show for its snapshot and stores it on the current
  /// history entry. A failing screen never blocks navigation.
  static void _captureCurrentState() {
    final route = _stateRoute;
    final current = history.current;
    if (route == null ||
        _stateSources.isEmpty ||
        current == null ||
        route != current.route) {
      return;
    }
    Map<String, Object?>? state;
    try {
      final named = {
        for (final entry in _stateSources.entries) entry.key: entry.value(),
      };
      if (named.length == 1 && named.containsKey('')) {
        state = named['']; // the usual case: one list, a flat snapshot
      } else {
        final slots = {
          for (final entry in named.entries)
            if (entry.value != null) entry.key: entry.value,
        };
        state = slots.isEmpty ? null : {_slotsKey: slots};
      }
      assert(_debugCheckState(state, route));
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'AppNavigation',
          context: ErrorDescription('while capturing $route state'),
        ),
      );
      state = null;
    }
    history.saveCurrentState(state);
  }

  /// Debug guard for the "values only" rule of [NavigationRestorable].
  static bool _debugCheckState(Object? value, String route, [int depth = 0]) {
    if (value is Widget ||
        value is State ||
        value is BuildContext ||
        value is Listenable) {
      throw FlutterError(
        'The navigation state of $route holds a ${value.runtimeType}. A '
        'snapshot must hold plain values only (ids, strings, dates, a few '
        'selected option objects): anything else keeps a screen alive for as '
        'long as the history entry.',
      );
    }
    if (value is Map) {
      _debugCheckSize(value.length, route);
      for (final v in value.values) {
        _debugCheckState(v, route, depth + 1);
      }
    } else if (value is Iterable) {
      final items = value.toList();
      _debugCheckSize(items.length, route);
      for (final v in items) {
        _debugCheckState(v, route, depth + 1);
      }
    }
    return true;
  }

  static void _debugCheckSize(int length, String route) {
    if (length > 100) {
      throw FlutterError(
        'The navigation state of $route holds a collection of $length items. '
        'Keep the choices the user made, not loaded data.',
      );
    }
  }

  static NavigatorState? get _navigator => AppRoutes.navigatorKey.currentState;

  /// `/home` and the analytics route are the same screen; keep one identity
  /// so the history never holds both.
  static HistoryEntry _entry(String route, Object? args) => HistoryEntry(
    route == AppRoutes.home ? AppRoutes.dashboardsAnalytics : route,
    args,
  );

  static void _show(HistoryEntry entry, {Map<String, Object?>? restore}) {
    // The screen being replaced registered its source; the new one registers
    // its own after it has built.
    _stateRoute = null;
    _stateSources.clear();
    _pendingState = restore == null
        ? null
        : (route: entry.route, state: restore);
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
    // Beside a permanent sidebar or rail the switch is instant: a fade would
    // take the menu, which is part of every page, with it.
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    final wide =
        view != null &&
        WindowClass.of(view.physicalSize.width / view.devicePixelRatio) !=
            WindowClass.compact;
    final duration = wide
        ? Duration.zero
        : const Duration(milliseconds: 200);
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );
  }
}
