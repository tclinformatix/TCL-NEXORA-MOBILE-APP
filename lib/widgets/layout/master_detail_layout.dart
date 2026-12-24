import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/theme/breakpoints.dart';
import 'package:nexora/widgets/general/details_selection_area.dart';

/// The narrowest and widest the list pane of a [MasterDetailLayout] gets.
const double kMasterPaneMinWidth = 360;
const double kMasterPaneMaxWidth = 420;

/// A list with the selected row's details beside it, on an expanded or large
/// window (840 and wider). Narrower, it is the list alone: the screen pushes
/// the details page on a tap, as it always did. Use [MasterDetailLayout.isSplit]
/// to choose between the two in the tap handler.
///
/// The screen owns the selection. It passes [selectedId], and clears it in
/// [onClosed], which also gets what the details page closed with (see
/// [closeDetails]), so it can refresh the list as it does after a push.
///
/// The details subtree is keyed by [selectedId]: picking another row starts
/// the details page afresh. It is wrapped in [DetailsSelectionArea], which the
/// details routes get from `AppRoutes`, and Esc closes it.
///
/// The selection outlives a resize: below 840 the pane is hidden, not closed,
/// and it comes back when the window widens.
class MasterDetailLayout<K extends Object> extends StatelessWidget {
  final Widget list;
  final K? selectedId;
  final Widget Function(BuildContext context, K id) detailBuilder;

  /// Shown in the pane while nothing is selected. Defaults to a short hint.
  final Widget? emptyDetail;

  /// The pane closed: its close button, Esc, or [closeDetails] in the page.
  final void Function(Object? result) onClosed;

  /// The list's own button (Add …). Split, it sits at the bottom right of the
  /// list pane, so it never covers the details page's own button, with heroes
  /// off (both would carry the default FAB hero tag). Not split,
  /// the layout draws nothing: the screen hands it to its Scaffold, through
  /// [shellFab].
  final Widget? listFloatingActionButton;

  const MasterDetailLayout({
    super.key,
    required this.list,
    required this.selectedId,
    required this.detailBuilder,
    required this.onClosed,
    this.emptyDetail,
    this.listFloatingActionButton,
  });

  /// Whether the window is wide enough for the list and its details side by
  /// side.
  static bool isSplit(BuildContext context) =>
      context.windowClass >= WindowClass.expanded;

  /// [fab] for the screen's Scaffold: itself when the list is alone, null
  /// when split, where the layout draws it in the list pane instead.
  static Widget? shellFab(BuildContext context, Widget? fab) =>
      isSplit(context) ? null : fab;

  /// The shape of a list card for the row shown in the pane: the card theme's
  /// shape with a primary outline. Null (the theme's shape) for other rows.
  static ShapeBorder? selectedCardShape(BuildContext context, bool selected) {
    if (!selected) return null;
    final theme = Theme.of(context);
    final side = BorderSide(color: theme.colorScheme.primary, width: 2);
    final shape = theme.cardTheme.shape;
    if (shape is OutlinedBorder) return shape.copyWith(side: side);
    return RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: side);
  }

  /// The list pane's width in a body [width] wide.
  static double listWidth(double width) =>
      (width * 0.36).clamp(kMasterPaneMinWidth, kMasterPaneMaxWidth);

  @override
  Widget build(BuildContext context) {
    if (!isSplit(context)) return list;
    final id = selectedId;
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: listWidth(constraints.maxWidth),
            child: listFloatingActionButton == null
                ? list
                : Stack(
                    children: [
                      Positioned.fill(child: list),
                      // Loose constraints the size of the pane, as a
                      // Scaffold gives its FAB: ExpandableFab fills them.
                      Positioned.fill(
                        child: SafeArea(
                          top: false,
                          left: false,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Align(
                              alignment: Alignment.bottomRight,
                              // The details page has its own FAB, with the
                              // same default hero tag: two in one route
                              // assert on the next push.
                              child: HeroMode(enabled: false, child: listFloatingActionButton!),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(
            child: id == null
                ? (emptyDetail ?? const _NothingSelected())
                : DetailsPaneScope(
                    key: ValueKey<K>(id),
                    onClose: onClosed,
                    child: DetailsSelectionArea(
                      child: Builder(builder: (context) => detailBuilder(context, id)),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _NothingSelected extends StatelessWidget {
  const _NothingSelected();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.touch_app_outlined, size: 40, color: color),
          const SizedBox(height: 12),
          Text('Select an item to see its details',
              style: theme.textTheme.bodyMedium?.copyWith(color: color)),
        ],
      ),
    );
  }
}

/// Marks a details page as shown in the pane of a [MasterDetailLayout], not
/// as a route of its own. [closeDetails] and the app bar's close button read
/// it; Esc closes it while its route is the current one.
class DetailsPaneScope extends StatefulWidget {
  final void Function(Object? result) onClose;
  final Widget child;

  const DetailsPaneScope({super.key, required this.onClose, required this.child});

  /// The pane [context] is in, or null on a page of its own.
  static DetailsPaneScopeState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PaneMarker>()?.pane;

  @override
  State<DetailsPaneScope> createState() => DetailsPaneScopeState();
}

class DetailsPaneScopeState extends State<DetailsPaneScope> implements PaneKeyTarget {
  ModalRoute<Object?>? _route;
  bool _closed = false;

  @override
  ModalRoute<Object?>? get route => _route;

  @override
  void initState() {
    super.initState();
    AppShortcutTargets.registerPane(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    AppShortcutTargets.unregisterPane(this);
    super.dispose();
  }

  /// Closes the pane with [result]. Only the first call counts.
  void close([Object? result]) {
    if (_closed || !mounted) return;
    _closed = true;
    widget.onClose(result);
  }

  @override
  void closePane() => close();

  @override
  Widget build(BuildContext context) => _PaneMarker(pane: this, child: widget.child);
}

class _PaneMarker extends InheritedWidget {
  final DetailsPaneScopeState pane;

  const _PaneMarker({required this.pane, required super.child});

  @override
  bool updateShouldNotify(_PaneMarker oldWidget) => pane != oldWidget.pane;
}

/// Leaves a details page with [result]: closes its pane when it is shown in
/// a [MasterDetailLayout], else pops it, as `navigatorKey.pop` did.
void closeDetails(BuildContext context, [Object? result]) {
  final pane = DetailsPaneScope.maybeOf(context);
  if (pane != null) {
    pane.close(result);
    return;
  }
  AppRoutes.navigatorKey.currentState?.pop(result);
}
