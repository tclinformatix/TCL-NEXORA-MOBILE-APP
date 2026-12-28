import 'package:nexora/utils/unfocus_control.dart';
import 'dart:async';

import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoDialogAction;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_app_minimizer_plus/flutter_app_minimizer_plus.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/models/pageFinder/page_finder_models.dart';
import 'package:nexora/providers/notificationProviders/notifications_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/name_utils.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/loaders/skeleton/app_shell_drawer_skeleton_loader.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:nexora/utils/open_external.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';
import '../models/feature_models.dart';
import '../providers/authProviders/auth_provider.dart';
import '../routes/app_routes.dart';
import '../services/notification_service.dart';
import '../services/platform_capabilities.dart';
import '../utils/common_primitives.dart';
import 'nexoraAi/utils/nexora_ai_access.dart';
import '../widgets/loaders/image_spinner.dart';
import '../theme/breakpoints.dart';
import 'shell/app_nav_rail.dart';
import 'shell/app_shell_scope.dart';
import 'shell/nav_destinations.dart';
import 'shell/shell_nav_state.dart';
import '../utils/decode_size.dart';

/// Horizontal offset (from the drawer's left edge) at which a primary
/// item's leading icon is centered. Child items align their left guide
/// line to this same offset.
const double _kDrawerChildIndent = 29;

final selectedItemColor =  AppTheme.primaryColor.withAlpha(30);

class AppShell extends StatefulWidget {
  final String currentRoute;
  final Widget child;
  final Widget? endDrawer;
  final Widget? floatingActionButton;
  final Widget? bottomNavBar;

  /// Asked before back or the drawer leaves this destination, by a screen with
  /// changes that would be lost. False stays.
  final Future<bool> Function()? confirmLeave;

  /// Lets [child] reach the top edge of the screen, for a coloured header. It
  /// then pads for the status bar itself.
  final bool extendBehindStatusBar;

  const AppShell({
    super.key,
    required this.currentRoute,
    required this.child,
    this.endDrawer,
    this.floatingActionButton,
    this.bottomNavBar,
    this.confirmLeave,
    this.extendBehindStatusBar = false,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

/// The frosted look behind a drawer.
///
/// The blur is drawn again on every frame the drawer moves. Linux and Windows
/// often draw without a graphics card, so they get a nearly solid fill.
class _DrawerBackdrop extends StatelessWidget {
  final Widget child;

  const _DrawerBackdrop({required this.child});

  @override
  Widget build(BuildContext context) => switch (defaultTargetPlatform) {
    TargetPlatform.linux || TargetPlatform.windows => ColoredBox(
      color: Theme.of(context).colorScheme.surface.withAlpha(235),
      child: child,
    ),
    _ => BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
      child: child,
    ),
  };
}

class _AppShellState extends State<AppShell> implements ShellKeyTarget {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  ModalRoute<Object?>? route;

  @override
  bool get isTopLevel => route?.isFirst ?? true;

  @override
  bool closeDrawers() {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold == null) return false;
    if (scaffold.isEndDrawerOpen) {
      scaffold.closeEndDrawer();
      return true;
    }
    if (scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
      return true;
    }
    return false;
  }

  /// Keyboard back on a top-level page: history only, never the exit prompt.
  @override
  void historyBack() {
    if (closeDrawers() || !AppNavigation.canGoBack) return;
    unawaited(_handleBack());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    AppShortcutTargets.unregisterShell(this);
    super.dispose();
  }

  Widget? _buildEndDrawer(BuildContext context) {
    return widget.endDrawer != null ? Drawer(
      child: _DrawerBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: widget.endDrawer!,
          ),
        ),
      ),
    ) : null;
  }

  Widget _buildDrawer() => AppDrawer(
    currentRoute: widget.currentRoute,
    confirmLeave: widget.confirmLeave,
  );

  /// Opens a destination picked in the sidebar or rail. Picking the current
  /// screen does nothing.
  Future<void> _navigateTo(NavChild destination) async {
    if (destination.route == widget.currentRoute) return;
    final confirmLeave = widget.confirmLeave;
    if (confirmLeave != null && !await confirmLeave()) return;
    AppNavigation.switchTo(destination.route, args: destination.args);
  }

  /// The whole menu, sliding over the page from the rail on a tablet.
  void _openMenuOverlay() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close navigation menu',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, _, _) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: _buildDrawer(),
      ),
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(-1, 0), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    );
  }

  /// The menu beside the page on a wide window: the sidebar on a large one
  /// unless folded, the rail otherwise.
  Widget _buildNavPanel(BuildContext context, WindowClass windowClass) {
    final shellState = ShellNavState.instance;
    final large = windowClass == WindowClass.large;
    if (large && !shellState.collapsed) {
      return AppDrawer(
        currentRoute: widget.currentRoute,
        confirmLeave: widget.confirmLeave,
        embedded: true,
        onCollapse: () => shellState.setCollapsed(true),
      );
    }
    return AppNavRail(
      currentRoute: widget.currentRoute,
      groups: buildNavDestinations(
        context.read<PermissionsProvider>().features,
      ),
      onNavigate: _navigateTo,
      onExpand: large
          ? () => shellState.setCollapsed(false)
          : _openMenuOverlay,
      expandTooltip: large ? 'Expand menu' : 'Open navigation menu',
    );
  }

  /// [body] beside the menu on a wide window, centred within
  /// [kContentMaxWidth] on a very wide one.
  Widget _withNavPanel(BuildContext context, Widget body) {
    final windowClass = context.windowClass;
    if (windowClass == WindowClass.compact) return body;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildNavPanel(context, windowClass),
        const VerticalDivider(width: 1),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final spare = constraints.maxWidth - kContentMaxWidth;
              if (spare <= 0) return body;
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: spare / 2),
                child: body,
              );
            },
          ),
        ),
      ],
    );
  }

  /// What system back does on a top-level screen: closes an open drawer,
  /// asks before leaving unsaved changes, retraces the navigation history,
  /// and only when that is used up offers to exit.
  Future<void> _handleBack() async {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold != null && scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
      return;
    }
    if (scaffold != null && scaffold.isEndDrawerOpen) {
      scaffold.closeEndDrawer();
      return;
    }
    final confirmLeave = widget.confirmLeave;
    if (confirmLeave != null && !await confirmLeave()) return;
    if (!mounted) return;
    if (AppNavigation.goBack()) return;
    if (!PlatformCapabilities.current.quits) return;
    unawaited(showAppDialog<void>(
      context: context,
      builder: (context) {
        final cupertino = switch (Theme.of(context).platform) {
          TargetPlatform.iOS || TargetPlatform.macOS => true,
          _ => false,
        };
        Widget action(String label, VoidCallback onPressed) => cupertino
            ? CupertinoDialogAction(onPressed: onPressed, child: Text(label))
            : TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onPressed: onPressed,
                child: Text(label),
              );
        return AlertDialog.adaptive(
          title: const Text('Are you sure you want to exit?'),
          actions: [
            action('No', () => Navigator.pop(context)),
            action('Yes', () {
              Navigator.pop(context);
              if (PlatformCapabilities.current.minimize) {
                FlutterAppMinimizerPlus.minimizeApp();
              } else {
                SystemNavigator.pop();
              }
            }),
          ],
        );
      },
    ));
  }

  @override
  void initState() {
    AppShortcutTargets.registerShell(this);
    unawaited(ShellNavState.instance.ensureLoaded());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      final permissionsProvider = context.read<PermissionsProvider>();

      final userId = authProvider.currentUser?.username;
      final isSuperUser = authProvider.currentUser?.isSuperUser ?? false;
      if (userId != null && userId.isNotEmpty) {
        Future.microtask(() => permissionsProvider.ensureLoaded(userId: userId, isSuperUser: isSuperUser, force: true));
        // Null where a test shows a page on its own.
        unawaited(context.read<NotificationService?>()?.requestPermissionsOnce());
      }
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    // final authProvider = context.read<AuthProvider>();
    // Every page sits in this shell: rebuild only for what it shows.
    context.select<PermissionsProvider, Object?>(
      (p) => (p.featureDataUiStatus, p.featurePermissionsErrorMessage),
    );
    final permissionsProvider = context.read<PermissionsProvider>();

    // final userId = authProvider.currentUser?.username;
    // final isSuperUser = authProvider.currentUser?.isSuperUser ?? false;

    // if (userId != null && userId.isNotEmpty) {
    //   Future.microtask(() => permissionsProvider.ensureLoaded(userId: userId, isSuperUser: isSuperUser));
    // }

    // A screen that is first on the Navigator stack is a top-level
    // destination (opened through AppNavigation): back retraces the
    // navigation history, and only when that is used up asks to exit. A
    // screen pushed on top of another (a sub-view of a hub) pops normally.
    final isTopLevel = ModalRoute.of(context)?.isFirst ?? true;

    return PopScope(
      canPop: !isTopLevel,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBack();
      },
      child: AppShellScope(
        showBack: isTopLevel &&
            !context.isCompact &&
            AppNavigation.canGoBack,
        onBack: _handleBack,
        child: ListenableBuilder(
        listenable: ShellNavState.instance,
        builder: (context, _) {
          // The drawer, and with it the implied menu button, is the phone's;
          // a wider window has the menu beside the page.
          final drawer = context.isCompact ? _buildDrawer() : null;
          if (permissionsProvider.featureDataUiStatus == DataUiStatus.error) {
            return Scaffold(
              key: _scaffoldKey,
              onDrawerChanged: (isOpened) {
                if (isOpened) {
                  unfocusControl();
                }
              },
              onEndDrawerChanged: (isOpened) {
                if (isOpened) {
                  unfocusControl();
                }
              },
              appBar: AppBar(),
              drawer: drawer,
              body: _withNavPanel(context, RefreshIndicator(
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
              )),
            );
          }
          else if (permissionsProvider.featureDataUiStatus == DataUiStatus.initial || permissionsProvider.featureDataUiStatus == DataUiStatus.loading) {
            return Scaffold(
              key: _scaffoldKey,
              onDrawerChanged: (isOpened) {
                if (isOpened) {
                  unfocusControl();
                }
              },
              onEndDrawerChanged: (isOpened) {
                if (isOpened) {
                  unfocusControl();
                }
              },
              body: _withNavPanel(context, Center(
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
                          width: 60,
                          height: 60,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Loading permissions...',
                      ),
                    ],
                  ),
                ),
              )),
            );
          }
          else if (permissionsProvider.featureDataUiStatus == DataUiStatus.loaded) {
            return Scaffold(
              key: _scaffoldKey,
              onDrawerChanged: (isOpened) {
                if (isOpened) {
                  unfocusControl();
                }
              },
              onEndDrawerChanged: (isOpened) {
                if (isOpened) {
                  unfocusControl();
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
              drawer: drawer,
              endDrawer: _buildEndDrawer(context),
              floatingActionButton: widget.floatingActionButton,
              body: _withNavPanel(
                context,
                SafeArea(
                  top: !widget.extendBehindStatusBar,
                  child: widget.child,
                ),
              ),
              bottomNavigationBar: widget.bottomNavBar != null ? Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom
                ),
                child: widget.bottomNavBar,
              ) : null,
            );
          }
          else {
            return Scaffold(
              key: _scaffoldKey,
              drawer: drawer,
              onDrawerChanged: (isOpened) {
                if (isOpened) {
                  unfocusControl();
                }
              },
              onEndDrawerChanged: (isOpened) {
                if (isOpened) {
                  unfocusControl();
                }
              },
              body: _withNavPanel(context, Center(
                child: Text(
                  permissionsProvider.featurePermissionsErrorMessage ?? 'Failed to load permissions',
                ),
              )),
            );
          }

        },
        ),
      ),
    );
  }
}

/// Expandable primary drawer item, built on [Expansible] instead of
/// [ExpansionTile] so its expanded state can get a custom rounded,
/// tinted background instead of ExpansionTile's default top/bottom
/// border.
class _PrimaryDrawerExpansionTile extends StatefulWidget {
  const _PrimaryDrawerExpansionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.initiallyExpanded,
    required this.children,
    this.onExpansionChanged,
  });

  final IconData icon;
  final String label;
  final bool initiallyExpanded;
  final List<Widget> children;
  final ValueChanged<bool>? onExpansionChanged;

  @override
  State<_PrimaryDrawerExpansionTile> createState() =>
      _PrimaryDrawerExpansionTileState();
}

class _PrimaryDrawerExpansionTileState
    extends State<_PrimaryDrawerExpansionTile> {
  late final ExpansibleController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ExpansibleController();
    if (widget.initiallyExpanded) {
      _controller.expand();
    }
    _controller.addListener(_reportExpansion);
  }

  void _reportExpansion() =>
      widget.onExpansionChanged?.call(_controller.isExpanded);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildHeader(BuildContext context, Animation<double> animation) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: _controller.toggle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Color.lerp(
                Colors.transparent,
                selectedItemColor,
                animation.value,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: Icon(widget.icon, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    widget.label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold
                    ),
                  ),
                ),
                RotationTransition(
                  turns: Tween<double>(begin: 0, end: 0.5).animate(animation),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Expansible(
      controller: _controller,
      headerBuilder: _buildHeader,
      bodyBuilder: (context, animation) => SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: widget.children,
        ),
      ),
    );
  }
}

/// A secondary (child) drawer item, indented under its parent with a
/// left guide line that aligns to the parent's icon center. The line and
/// label are highlighted in [AppTheme.primaryColor] when [selected].
class _DrawerChildTile extends StatelessWidget {
  const _DrawerChildTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lineColor = selected
        ? AppTheme.primaryColor
        : Theme.of(context).dividerColor.withAlpha(100);

    return Container(
      margin: const EdgeInsets.only(left: _kDrawerChildIndent, right: 8),
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: lineColor, width: 2)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 16, 10),
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: selected ? AppTheme.primaryColor : null,
                    fontWeight: selected ? FontWeight.w600 : null,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating account menu shown above the drawer's user tile, positioned
/// and sized like a dropdown/popup menu via [CompositedTransformFollower].
class _AccountMenuOverlay extends StatefulWidget {
  const _AccountMenuOverlay({
    required this.link,
    required this.width,
    required this.onDismiss,
    required this.child,
  });

  final LayerLink link;
  final double width;
  final VoidCallback onDismiss;
  final Widget child;

  @override
  State<_AccountMenuOverlay> createState() => _AccountMenuOverlayState();
}

class _AccountMenuOverlayState extends State<_AccountMenuOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: widget.onDismiss,
          ),
        ),
        CompositedTransformFollower(
          link: widget.link,
          targetAnchor: Alignment.topCenter,
          followerAnchor: Alignment.bottomCenter,
          offset: const Offset(0, -8),
          showWhenUnlinked: false,
          child: FadeTransition(
            opacity: _controller,
            child: ScaleTransition(
              alignment: Alignment.bottomCenter,
              scale: Tween<double>(begin: 0.9, end: 1).animate(
                CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
              ),
              child: SizedBox(width: widget.width, child: widget.child),
            ),
          ),
        ),
      ],
    );
  }
}

class AppDrawer extends StatefulWidget {
  /// Width of the permanent sidebar on a large window.
  static const double sidebarWidth = 280;

  final String currentRoute;

  /// See [AppShell.confirmLeave].
  final Future<bool> Function()? confirmLeave;

  /// Shown as the permanent sidebar beside the page instead of in a drawer:
  /// it keeps its scroll and open groups across screens ([ShellNavState]),
  /// and picking the current screen does nothing.
  final bool embedded;

  /// Folds the sidebar to a rail; offered only when [embedded].
  final VoidCallback? onCollapse;

  const AppDrawer({
    super.key,
    required this.currentRoute,
    this.confirmLeave,
    this.embedded = false,
    this.onCollapse,
  });

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  final LayerLink _accountMenuLink = LayerLink();
  final GlobalKey _accountTileKey = GlobalKey();
  OverlayEntry? _accountMenuEntry;
  bool _isAccountMenuOpen = false;

  /// Opens a top-level destination through [AppNavigation], which swaps the
  /// stack and records the move in the navigation history. Picking the screen
  /// already shown just closes the drawer.
  Future<void> _navigate(
    BuildContext context,
    String route, {
    Object? args,
  }) async {
    if (route == widget.currentRoute) {
      // The sidebar is no route: there is nothing to close.
      if (!widget.embedded) Navigator.pop(context);
      return;
    }
    final confirmLeave = widget.confirmLeave;
    if (confirmLeave != null && !await confirmLeave()) return;
    AppNavigation.switchTo(route, args: args);
  }

  void _toggleAccountMenu() {
    if (_accountMenuEntry != null) {
      _closeAccountMenu();
    } else {
      _openAccountMenu();
    }
  }

  void _openAccountMenu() {
    final renderBox = _accountTileKey.currentContext?.findRenderObject();
    if (renderBox is! RenderBox) return;
    final width = renderBox.size.width;

    final entry = OverlayEntry(
      builder: (_) => _AccountMenuOverlay(
        link: _accountMenuLink,
        width: width,
        onDismiss: _closeAccountMenu,
        child: _buildAccountMenuContent(context),
      ),
    );
    _accountMenuEntry = entry;
    Overlay.of(context).insert(entry);
    setState(() => _isAccountMenuOpen = true);
  }

  void _closeAccountMenu() {
    _accountMenuEntry?.remove();
    _accountMenuEntry = null;
    if (mounted) {
      setState(() => _isAccountMenuOpen = false);
    }
  }

  void _runAccountAction(VoidCallback action) {
    _closeAccountMenu();
    action();
  }

  final Map<String, GlobalKey> _routeItemKeys = {};

  GlobalKey _keyForRoute(String route) =>
      _routeItemKeys.putIfAbsent(route, () => GlobalKey());

  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: widget.embedded
        ? ShellNavState.instance.sidebarOffset
        : 0,
  );

  void _scrollToCurrentItem() {
    if (!mounted) return;
    final itemContext = _routeItemKeys[widget.currentRoute]?.currentContext;
    if (itemContext == null) return;
    if (!widget.embedded) {
      Scrollable.ensureVisible(itemContext, alignment: 0.5);
      return;
    }
    // The sidebar stays where it was left, moving only if the current item
    // is out of view.
    for (final policy in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(itemContext, alignmentPolicy: policy);
    }
  }

  Widget _buildSectionHeader(BuildContext context, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical:  12),
      color: Colors.blueGrey.withAlpha(20),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          letterSpacing: 2,
        ),
      ),
    );
  }

  Widget _buildGeneralItems({
    required IconData icon,
    String? route,
    required String label,
    required VoidCallback onTap,
  }) {
    return Padding(
      key: route == null ? null : _keyForRoute(route),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onTap(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: route != null && route == widget.currentRoute ? selectedItemColor : null,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: Icon(icon, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold
                    ),
                  ),
                ),
              ],
            ),
          ),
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
    final shellState = ShellNavState.instance;

    for (final group in buildNavDestinations(features)) {
      if (group.section != lastSection) {
        items.add(_buildSectionHeader(context, group.section));
        lastSection = group.section;
      }

      items.add(_PrimaryDrawerExpansionTile(
        key: ValueKey('${group.key}_${features.length}'),
        icon: group.icon,
        label: group.label,
        initiallyExpanded: group.contains(currentRoute) ||
            (widget.embedded && shellState.expandedGroups.contains(group.key)),
        onExpansionChanged: widget.embedded
            ? (open) => open
                ? shellState.expandedGroups.add(group.key)
                : shellState.expandedGroups.remove(group.key)
            : null,
        children: [
          for (final child in group.children)
            _DrawerChildTile(
              key: _keyForRoute(child.route),
              label: child.label,
              selected: currentRoute == child.route,
              onTap: () => _navigate(context, child.route, args: child.args),
            ),
        ],
      ));
    }

    // Settings and About App are System entries everyone has, so the header is
    // theirs when no System feature has put it there already.
    if (lastSection != 'System') {
      items.add(_buildSectionHeader(context, 'System'));
    }

    items.addAll([
      _buildGeneralItems(
        icon: Icons.settings,
        route: AppRoutes.settings,
        label: 'Settings',
        onTap: () => _navigate(context, AppRoutes.settings)
      ),
      _buildGeneralItems(
        icon: Icons.info_outline_rounded,
        label: 'About App',
        onTap: () {

          showAppDialog(
            context: context,
            builder: (context) {
              return const AboutAppDialog();
            }
          );
        }
      ),
    ]);

    return items;
  }

  Widget _buildCompanyMark(
    BuildContext context,
    CommonPropertiesProvider commonProperties,
  ) {
    final company = commonProperties.company;
    final shortName = company?.shortName;

    Widget fallback() {
      if (shortName != null && shortName.isNotEmpty) {
        return Center(
          child: Text(
            shortName,
            maxLines: 1,
            overflow: TextOverflow.fade,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppTheme.primaryColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        );
      }

      return Image.asset(
        'assets/logos/nexora_logo_no_text.png',
        fit: BoxFit.contain,
      );
    }

    Widget networkLogo(String imageUrl, {String? fallbackUrl}) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        memCacheWidth: DecodeSize.of(context, 40),
        fit: BoxFit.contain,
        placeholder: (_, _) => fallback(),
        errorWidget: (_, _, _) => fallbackUrl != null
            ? CachedNetworkImage(
                imageUrl: fallbackUrl,
                memCacheWidth: DecodeSize.of(context, 40),
                fit: BoxFit.contain,
                errorWidget: (_, _, _) => fallback(),
              )
            : fallback(),
      );
    }

    final logo = company?.logo;
    final smallLogo = company?.smallLogo;

    return SizedBox.square(
      dimension: 48,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: logo != null && logo.isNotEmpty
            ? networkLogo(logo, fallbackUrl: smallLogo)
            : smallLogo != null && smallLogo.isNotEmpty
                ? networkLogo(smallLogo)
                : fallback(),
      ),
    );
  }

  Widget _buildBrandingHeader(
    BuildContext context,
    CommonPropertiesProvider commonProperties,
  ) {
    final companyName = commonProperties.company?.name;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: _buildCompanyMark(context, commonProperties),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              companyName != null && companyName.isNotEmpty
                  ? companyName
                  : 'N E X O R A',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          if (widget.onCollapse != null)
            IconButton(
              tooltip: 'Collapse menu',
              onPressed: widget.onCollapse,
              icon: const Icon(Icons.menu_open_rounded),
            ),
        ],
      ),
    );
  }

  /// Theme, settings and notifications, a thumb's reach from the top of the
  /// drawer. Each reads its provider if there is one, so the row works wherever
  /// the drawer does.
  Widget _buildQuickActions(BuildContext context) {
    final theme = context.watch<ThemeProvider?>();
    final unread = context.select<NotificationsProvider?, int>(
      (p) => p?.unreadCount ?? 0,
    );
    final dark = theme?.isDarkMode ?? false;
    final onNotifications = widget.currentRoute == AppRoutes.notifications;
    final onSettings = widget.currentRoute == AppRoutes.settings;

    // Flexible: at a large display size the drawer is too narrow for five
    // full-width buttons, so they give up a little width each.
    Widget action({
      required String tooltip,
      required Widget icon,
      Color? color,
      required VoidCallback onPressed,
      bool selected = false,
    }) => Flexible(
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        isSelected: selected,
        icon: icon,
        color: color,
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (theme != null)
            action(
              tooltip: dark ? 'Switch to light theme' : 'Switch to dark theme',
              icon: Icon(
                dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              ),
              color: dark ? Colors.amber : AppTheme.primaryColor,
              onPressed: () => theme.toggleTheme(!dark),
            ),
          action(
            tooltip: 'Find a page',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => _openPageFinder(context),
          ),
          if (_showNexoraAi)
            action(
              tooltip: 'Nexora AI',
              icon: const Icon(Icons.auto_awesome_rounded),
              color: AppTheme.secondaryColor,
              onPressed: () => _openNexoraAi(context),
            ),
          action(
            tooltip: 'Settings',
            selected: onSettings,
            icon: const Icon(Icons.settings_rounded),
            onPressed: () => _navigate(context, AppRoutes.settings),
          ),
          action(
            tooltip: unread > 0
                ? 'Notifications, $unread unread'
                : 'Notifications',
            selected: onNotifications,
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: const Icon(Icons.notifications_rounded),
            ),
            onPressed: () => _navigate(context, AppRoutes.notifications),
          ),
        ],
      ),
    );
  }

  Widget _buildUserAvatar(BuildContext context, String name, String? photoUrl) {
    final initials = getInitials(name);

    Widget initialsAvatar() => Center(
          child: Text(
            initials.isEmpty ? 'U' : initials,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.w700,
                ),
          ),
        );

    return CircleAvatar(
      radius: 23,
      backgroundColor: AppTheme.primaryColor.withAlpha(30),
      child: ClipOval(
        child: SizedBox.expand(
          child: photoUrl == null
              ? initialsAvatar()
              : CachedNetworkImage(
                  imageUrl: photoUrl,
                  memCacheWidth: DecodeSize.coverWidth(context, 46),
                  fit: BoxFit.cover,
                  placeholder: (_, _) => initialsAvatar(),
                  errorWidget: (_, _, _) => initialsAvatar(),
                ),
        ),
      ),
    );
  }

  Widget _buildAccountAction({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    return ListTile(
      visualDensity: VisualDensity.compact,
      leading: Icon(icon, size: 20, color: color),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
      ),
      onTap: onTap,
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.logout_rounded,
        primaryColor: AppTheme.dangerColor,
        title: 'Log out?',
        subtitle: 'Are you sure you want to log out of your account?',
        isIrreversible: false,
        confirmLabel: 'Logout',
        confirmIcon: Icons.logout_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );

    if (confirmed != true || !context.mounted) return;
    context.read<CommonPropertiesProvider>().clear();
    await context.read<AuthProvider>().signOut();
  }

  Widget _buildAccountMenuContent(BuildContext context) {
    return Material(
      elevation: 12,
      color: Theme.of(context).cardTheme.color,
      borderRadius: BorderRadius.circular(12),
      surfaceTintColor: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          elevation: 0,
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildAccountAction(
                context: context,
                icon: Icons.person_outline_rounded,
                label: 'My Profile',
                onTap: () => _runAccountAction(
                  () => _navigate(context, AppRoutes.myProfile),
                ),
              ),
              _buildAccountAction(
                context: context,
                icon: Icons.settings_outlined,
                label: 'Settings',
                onTap: () => _runAccountAction(
                  () => _navigate(context, AppRoutes.settings),
                ),
              ),
              _buildAccountAction(
                context: context,
                icon: Icons.password_rounded,
                label: 'Change Password',
                onTap: () => _runAccountAction(
                  () => _navigate(context, AppRoutes.changePassword),
                ),
              ),
              _buildAccountAction(
                context: context,
                icon: Icons.logout_rounded,
                label: 'Logout',
                color: AppTheme.dangerColor,
                onTap: () => _runAccountAction(() => _confirmLogout(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserTile(
    BuildContext context,
    AuthProvider authProvider,
    CommonPropertiesProvider commonProperties,
  ) {
    final user = commonProperties.user;
    final name = user?.fullName.isNotEmpty == true
        ? user!.fullName
        : (authProvider.userName ?? 'User');
    final employeeId = user?.employeeId.isNotEmpty == true
        ? user!.employeeId
        : 'Employee ID unavailable';
    final designation = user?.designation.isNotEmpty == true
        ? user!.designation
        : 'Designation unavailable';

    return CompositedTransformTarget(
      link: _accountMenuLink,
      child: DecoratedBox(
        key: _accountTileKey,
        decoration: BoxDecoration(
          color: Colors.blueGrey.withAlpha(40),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blueGrey.withAlpha(100)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: _toggleAccountMenu,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 12, 6, 12),
                child: Row(
                  children: [
                    _buildUserAvatar(context, name, user?.profilePhotoUrl),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            employeeId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          Text(
                            designation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: _isAccountMenuOpen ? 0 : 0.5,
                      duration: const Duration(milliseconds: 160),
                      child: const Icon(Icons.keyboard_arrow_down_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Whether the Nexora AI button shows. A cached answer shows at once; it is
  /// still asked again (served from the cache while the live permission
  /// channel vouches for it), so a grant made since appears.
  bool _nexoraAiAllowed = false;

  /// Read on every build: the drawer watches [PermissionsProvider], whose
  /// cache a live permission push rewrites, so a grant or revoke shows while
  /// the drawer is open.
  bool get _showNexoraAi => cachedNexoraAiAccess(context) ?? _nexoraAiAllowed;

  Future<void> _checkNexoraAi() async {
    _nexoraAiAllowed = cachedNexoraAiAccess(context) ?? false;
    final allowed = await checkNexoraAiAccess(context, forceRefresh: true);
    if (mounted && allowed != _nexoraAiAllowed) {
      setState(() => _nexoraAiAllowed = allowed);
    }
  }

  /// The finder goes over the current page like the chat, so backing out of it
  /// returns here. A page picked in it is opened as a drawer tap would open it,
  /// including the "discard unsaved changes?" question; both are taken from the
  /// widget first, as the drawer is gone by the time the finder answers.
  Future<void> _openPageFinder(BuildContext context) async {
    final current = widget.currentRoute;
    final confirmLeave = widget.confirmLeave;
    final navigator = AppRoutes.navigatorKey.currentState;
    if (!widget.embedded) Navigator.pop(context);
    final page = await navigator?.pushNamed<FinderPage>(AppRoutes.pageFinder);
    if (page == null || page.route == current) return;
    if (confirmLeave != null && !await confirmLeave()) return;
    AppNavigation.switchTo(page.route);
  }

  /// The chat goes over the current page, so closing it returns here.
  void _openNexoraAi(BuildContext context) {
    if (!widget.embedded) Navigator.pop(context);
    AppRoutes.navigatorKey.currentState?.pushNamed(AppRoutes.nexoraAi);
  }

  @override
  void initState() {
    super.initState();
    _checkNexoraAi();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentItem());
  }

  @override
  void dispose() {
    _accountMenuEntry?.remove();
    _accountMenuEntry = null;
    if (widget.embedded && _scroll.hasClients) {
      ShellNavState.instance.sidebarOffset = _scroll.offset;
    }
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final commonProperties = context.watch<CommonPropertiesProvider>();
    final permissionsProvider = context.watch<PermissionsProvider>();
    final currentRoute = widget.currentRoute;
    final features = permissionsProvider.features;

    final content = SafeArea(
            right: !widget.embedded,
            child: Column(
              children: [
                _buildBrandingHeader(context, commonProperties),
                _buildQuickActions(context),
                const Divider(height: 1),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scroll,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (permissionsProvider.featureDataUiStatus ==
                            DataUiStatus.loading)
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: AppShellDrawerSkeletonLoader(),
                          ),
                        if (permissionsProvider.featureDataUiStatus ==
                            DataUiStatus.error)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Text(
                              permissionsProvider
                                      .featurePermissionsErrorMessage ??
                                  'Failed to load permissions',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ..._buildSectionedItems(context, features, currentRoute),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4,),
                  child: _buildUserTile(context, authProvider, commonProperties),
                ),
              ],
            ),
          );

    if (widget.embedded) {
      final theme = Theme.of(context);
      return Material(
        color: theme.drawerTheme.backgroundColor ?? theme.colorScheme.surface,
        child: SizedBox(width: AppDrawer.sidebarWidth, child: content),
      );
    }
    return Drawer(
      width: (MediaQuery.sizeOf(context).width * 0.75)
          .clamp(250.0, 380.0)
          .toDouble(),
      child: _DrawerBackdrop(
        // The drawer lies over whatever the screen did to the status bar.
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.statusBarStyle(Theme.of(context).brightness),
          child: content,
        ),
      ),
    );
  }
}

class AboutAppDialog extends StatefulWidget {
  const AboutAppDialog({super.key});

  @override
  State<AboutAppDialog> createState() => _AboutAppDialogState();
}

class _AboutAppDialogState extends State<AboutAppDialog> {

  String? appName;
  String? version;
  String? buildNumber;

  bool isLoading = false;

  final animationDuration = const Duration(milliseconds: 150);

  Future<void> getAppInfo() async {
    setState(() {
      isLoading = true;
    });
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    if (!mounted) return;
    appName = packageInfo.appName;
    version = packageInfo.version;
    buildNumber = packageInfo.buildNumber;

    setState(() {
      isLoading = false;
    });
  }

  Future<void> _launchUrl(Uri url) =>
      openExternal(url, mode: LaunchMode.platformDefault);

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await getAppInfo();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: Image.asset(
        'assets/logos/nexora_logo_no_text.png',
        width: 60,
        height: 60,
        fit: BoxFit.contain,
      ),
      title: AnimatedSize(
        duration: animationDuration,
        child: appName != null ? Text(appName!) : const SizedBox.shrink()
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          AnimatedSize(
            duration: animationDuration,
            child: !isLoading ?
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: ShapeDecoration(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                color: Colors.blueGrey.withAlpha(40),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  TitleValueEquitablySpaced(
                    title: 'Version',
                    value: version,
                  ),
                  TitleValueEquitablySpaced(
                    title: 'Build',
                    value: buildNumber,
                  ),


                ],
              ),
            ) :
            const SizedBox.shrink(),
          ),

          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: '2026 © All rights reserved by TCL Informatix  ',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.blue
                    ),
                  ),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: InkWell(
                      onTap: () {
                        _launchUrl(Uri.parse('https://site.tclinformatix.com/'));
                      },
                      child: Image.asset(
                        'assets/logos/tcl_informatix_logo_no_padding.png',
                        width: 24,
                        height: 24,
                      ),
                    ),
                  )
                ]
              ),
            ),
          )
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            // The standard licence page: lists the app's packages and the
            // bundled data's (registered by `registerGeoDataLicenses`).
            showLicensePage(
              context: context,
              applicationName: appName,
              applicationVersion: version,
            );
          },
          child: const Text('Licences'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text('Close'),
        )
      ],
    );
  }
}

