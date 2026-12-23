import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show kBackMouseButton;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Esc. Closes the top dialog or sheet, else an open drawer, else an open
/// details pane, else a page pushed on top of another. Never leaves a top-level page.
class AppDismissIntent extends Intent {
  const AppDismissIntent();
}

/// Alt+← (Cmd+[ on Apple) and the mouse back button.
class BackIntent extends Intent {
  const BackIntent();
}

/// Primary+F.
class FocusSearchIntent extends Intent {
  const FocusSearchIntent();
}

/// Primary+R and F5.
class RefreshIntent extends Intent {
  const RefreshIntent();
}

/// Primary+N.
class NewItemIntent extends Intent {
  const NewItemIntent();
}

bool _isApple(TargetPlatform platform) =>
    platform == TargetPlatform.macOS || platform == TargetPlatform.iOS;

/// The app's keys on [platform]. "Primary" is Cmd on Apple, Ctrl elsewhere.
Map<ShortcutActivator, Intent> appShortcutsFor(TargetPlatform platform) {
  final apple = _isApple(platform);
  SingleActivator primary(LogicalKeyboardKey key) =>
      SingleActivator(key, control: !apple, meta: apple);
  return {
    const SingleActivator(LogicalKeyboardKey.escape): const AppDismissIntent(),
    primary(LogicalKeyboardKey.keyF): const FocusSearchIntent(),
    primary(LogicalKeyboardKey.keyR): const RefreshIntent(),
    const SingleActivator(LogicalKeyboardKey.f5): const RefreshIntent(),
    primary(LogicalKeyboardKey.keyN): const NewItemIntent(),
    if (apple)
      const SingleActivator(LogicalKeyboardKey.bracketLeft, meta: true): const BackIntent()
    else
      const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): const BackIntent(),
  };
}

/// What [AppShell] lets the keyboard do on the page it wraps.
abstract interface class ShellKeyTarget {
  /// The route the shell sits in.
  ModalRoute<Object?>? get route;

  /// Closes an open drawer or end drawer. False when none was open.
  bool closeDrawers();

  /// Whether the page is a top-level destination (first on the stack).
  bool get isTopLevel;

  /// The shell's own back: unsaved-changes check, then history.
  void historyBack();
}

/// A details pane beside a list (see `MasterDetailLayout`): Esc closes it
/// before it would leave the page.
abstract interface class PaneKeyTarget {
  /// The route the pane's list sits in.
  ModalRoute<Object?>? get route;

  /// Closes the pane, as its close button does.
  void closePane();
}

/// A screen's own keyboard handlers, from [ScreenActions].
class _ScreenTarget {
  final ModalRoute<Object?>? Function() route;
  final _ScreenActionsState state;
  _ScreenTarget(this.route, this.state);
}

/// The mounted shells and screens that keys can reach. A key goes to the
/// last one registered whose route is the current one, wherever focus is:
/// after a route change focus sits on the route's scope, above the page, so
/// Actions placed inside a page would never be found.
class AppShortcutTargets {
  AppShortcutTargets._();

  static final List<ShellKeyTarget> _shells = [];
  static final List<_ScreenTarget> _screens = [];
  static final List<PaneKeyTarget> _panes = [];

  static void registerShell(ShellKeyTarget shell) => _shells.add(shell);
  static void unregisterShell(ShellKeyTarget shell) => _shells.remove(shell);

  static void registerPane(PaneKeyTarget pane) => _panes.add(pane);
  static void unregisterPane(PaneKeyTarget pane) => _panes.remove(pane);

  /// The open details pane on the current route, the last one opened.
  static PaneKeyTarget? get currentPane {
    for (final pane in _panes.reversed) {
      if (pane.route?.isCurrent ?? false) return pane;
    }
    return null;
  }

  static ShellKeyTarget? get currentShell {
    for (final shell in _shells.reversed) {
      if (shell.route?.isCurrent ?? false) return shell;
    }
    return null;
  }

  static _ScreenActionsState? _currentScreen(bool Function(_ScreenActionsState) handles) {
    for (final screen in _screens.reversed) {
      if ((screen.route()?.isCurrent ?? false) && handles(screen.state)) {
        return screen.state;
      }
    }
    return null;
  }

  @visibleForTesting
  static void resetForTest() {
    _shells.clear();
    _screens.clear();
    _panes.clear();
  }
}

/// The route focus is in, or null when nothing in a route has focus.
ModalRoute<Object?>? _focusedRoute() {
  final context = FocusManager.instance.primaryFocus?.context;
  return context == null ? null : ModalRoute.of(context);
}

/// Pops the current page when it is a page pushed on top of another.
bool _popPushedPage() {
  final route = _focusedRoute();
  if (route is! PageRoute || !route.isCurrent || route.isFirst) return false;
  route.navigator?.maybePop();
  return true;
}

class _DismissAction extends Action<AppDismissIntent> {
  @override
  Object? invoke(AppDismissIntent intent) {
    // A dialog or sheet closes itself, as Esc did before this layer. Only
    // there: on a page the nearest DismissIntent action is SelectableRegion's
    // (DetailsSelectionArea), which forwards to the page route's disabled one
    // and would swallow Esc once text has been clicked.
    final context = FocusManager.instance.primaryFocus?.context;
    if (context != null && ModalRoute.of(context) is! PageRoute) {
      final own = Actions.maybeFind<DismissIntent>(context);
      if (own != null && own.isEnabled(const DismissIntent())) {
        Actions.of(context).invokeAction(own, const DismissIntent(), context);
        return true;
      }
    }
    final shell = AppShortcutTargets.currentShell;
    if (shell?.closeDrawers() ?? false) return true;
    final pane = AppShortcutTargets.currentPane;
    if (pane != null) {
      pane.closePane();
      return true;
    }
    if (shell?.isTopLevel ?? false) return false;
    return _popPushedPage();
  }

  @override
  KeyEventResult toKeyEventResult(AppDismissIntent intent, Object? invokeResult) =>
      invokeResult == true ? KeyEventResult.handled : KeyEventResult.ignored;
}

/// Keyboard and mouse back: retraces history on a top-level page (the exit
/// prompt is for the system back button only), pops a pushed page.
bool _back() {
  final shell = AppShortcutTargets.currentShell;
  if (shell != null && shell.isTopLevel) {
    shell.historyBack();
    return true;
  }
  return _popPushedPage();
}

class _BackAction extends Action<BackIntent> {
  @override
  Object? invoke(BackIntent intent) => _back();

  @override
  KeyEventResult toKeyEventResult(BackIntent intent, Object? invokeResult) =>
      invokeResult == true ? KeyEventResult.handled : KeyEventResult.ignored;
}

/// Runs the current screen's handler for one intent; disabled (the key
/// passes through) when the screen has none.
class _ScreenAction<T extends Intent> extends Action<T> {
  final bool Function(_ScreenActionsState) handles;
  final void Function(_ScreenActionsState) run;
  _ScreenAction(this.handles, this.run);

  @override
  bool isEnabled(T intent) => AppShortcutTargets._currentScreen(handles) != null;

  @override
  Object? invoke(T intent) {
    final screen = AppShortcutTargets._currentScreen(handles);
    if (screen != null) run(screen);
    return null;
  }
}

/// The app's keyboard shortcuts, around the whole navigator.
class AppShortcuts extends StatelessWidget {
  final Widget child;

  /// Defaults to [defaultTargetPlatform].
  final TargetPlatform? platform;

  const AppShortcuts({super.key, required this.child, this.platform});

  static final Map<Type, Action<Intent>> _actions = {
    AppDismissIntent: _DismissAction(),
    BackIntent: _BackAction(),
    FocusSearchIntent: _ScreenAction<FocusSearchIntent>(
      (s) => s.widget.searchFocusNode != null,
      (s) => s._focusSearch(),
    ),
    RefreshIntent: _ScreenAction<RefreshIntent>(
      (s) => s.widget.onRefresh != null,
      (s) => s.widget.onRefresh!(),
    ),
    NewItemIntent: _ScreenAction<NewItemIntent>(
      (s) => s.widget.onNew != null,
      (s) => s.widget.onNew!(),
    ),
  };

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (event) {
        if (event.buttons & kBackMouseButton != 0) {
          _back();
        }
      },
      child: Shortcuts(
        shortcuts: appShortcutsFor(platform ?? defaultTargetPlatform),
        child: Actions(actions: _actions, child: child),
      ),
    );
  }
}

/// Gives a screen its keyboard shortcuts: Primary+F focuses [searchFocusNode],
/// Primary+R / F5 run [onRefresh], Primary+N runs [onNew]. A handler left
/// null leaves its key alone. Active only while the screen's route is the
/// current one (not under a dialog or sheet).
class ScreenActions extends StatefulWidget {
  final VoidCallback? onRefresh;
  final VoidCallback? onNew;
  final FocusNode? searchFocusNode;

  /// Its text is selected when Primary+F focuses the search.
  final TextEditingController? searchController;

  final Widget child;

  const ScreenActions({
    super.key,
    this.onRefresh,
    this.onNew,
    this.searchFocusNode,
    this.searchController,
    required this.child,
  });

  @override
  State<ScreenActions> createState() => _ScreenActionsState();
}

class _ScreenActionsState extends State<ScreenActions> {
  ModalRoute<Object?>? _route;
  late final _ScreenTarget _target = _ScreenTarget(() => _route, this);

  @override
  void initState() {
    super.initState();
    AppShortcutTargets._screens.add(_target);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    AppShortcutTargets._screens.remove(_target);
    super.dispose();
  }

  void _focusSearch() {
    widget.searchFocusNode!.requestFocus();
    final controller = widget.searchController;
    if (controller != null) {
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: controller.text.length,
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
