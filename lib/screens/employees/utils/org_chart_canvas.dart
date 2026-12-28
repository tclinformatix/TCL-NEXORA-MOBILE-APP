import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_hierarchy_models.dart';
import '../../../theme/app_theme.dart';
import 'employee_widgets.dart';
import 'org_chart_layout.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The zoom of a chart's transform. The chart is scaled in x and y only, so
/// `getMaxScaleOnAxis`, which also looks at z (always 1), would never read below 1.
double _scaleOf(Matrix4 matrix) => math.sqrt(
  matrix.storage[0] * matrix.storage[0] + matrix.storage[1] * matrix.storage[1],
);

/// Drives an [OrgChartView] from outside it: the buttons of the chart's own
/// overlay and of the full-screen page zoom and fit through one of these.
class OrgChartViewportController extends SafeChangeNotifier {
  final TransformationController transformation = TransformationController();

  _OrgChartViewState? _view;

  /// The current zoom, 1 being the cards at their natural size.
  double get zoom => _scaleOf(transformation.value);

  OrgChartViewportController() {
    transformation.addListener(notifyListeners);
  }

  void _attach(_OrgChartViewState view) => _view = view;

  void _detach(_OrgChartViewState view) {
    if (identical(_view, view)) _view = null;
  }

  void zoomIn() => _view?._zoomBy(1.4);
  void zoomOut() => _view?._zoomBy(1 / 1.4);

  /// Fits the whole chart on screen.
  void fit() => _view?._fit(animate: true);

  @override
  void dispose() {
    transformation.removeListener(notifyListeners);
    transformation.dispose();
    super.dispose();
  }
}

/// The org chart: a pan-and-zoom canvas of employee cards joined by their
/// reporting lines, drawn from the layout in `org_chart_layout.dart`.
///
/// It lays itself out again when the graph, the orientation or the collapsed
/// branches change, and fits the result on screen when it does. Tapping a card
/// calls [onNodeTap]; the button on a card that has reports collapses them.
class OrgChartView extends StatefulWidget {
  final HierarchyGraph graph;
  final HierarchyChartOrientation orientation;
  final Set<String> collapsed;
  final String? focusId;
  final ValueChanged<HierarchyGraphNode>? onNodeTap;
  final ValueChanged<String>? onToggleCollapse;
  final OrgChartViewportController? controller;

  /// Called with true while a finger is on the chart and false when it leaves,
  /// so a page that scrolls around it can stop scrolling while the chart is
  /// dragged.
  final ValueChanged<bool>? onTouchChanged;

  const OrgChartView({
    super.key,
    required this.graph,
    this.orientation = HierarchyChartOrientation.vertical,
    this.collapsed = const {},
    this.focusId,
    this.onNodeTap,
    this.onToggleCollapse,
    this.controller,
    this.onTouchChanged,
  });

  /// Zoom is the scale of the drawing itself, 1 being the cards at their natural
  /// size, so it means the same in either layout direction and on any screen.
  static const double minScale = 0.03;
  static const double maxScale = 4;

  /// The smallest scale the chart is shown at when it is placed automatically. A
  /// chart too big to fit at this scale opens at it, over its middle, rather than
  /// as a page of specks; the fit button still shows all of it.
  static const double readableScale = 0.55;

  @override
  State<OrgChartView> createState() => _OrgChartViewState();
}

class _OrgChartViewState extends State<OrgChartView>
    with SingleTickerProviderStateMixin {
  late OrgChartViewportController _controller;
  bool _ownsController = false;

  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  Animation<Matrix4>? _tween;

  OrgChartVisibleGraph? _visible;
  OrgChartLayout _layout = OrgChartLayout.empty;
  Size _viewport = Size.zero;
  bool _fitPending = true;

  @override
  void initState() {
    super.initState();
    _adoptController();
    _animation.addListener(_onTick);
    _relayout();
  }

  void _adoptController() {
    final given = widget.controller;
    _ownsController = given == null;
    _controller = given ?? OrgChartViewportController();
    _controller._attach(this);
  }

  @override
  void didUpdateWidget(OrgChartView old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      _controller._detach(this);
      if (_ownsController) _controller.dispose();
      _adoptController();
    }
    final graphChanged = !identical(old.graph, widget.graph);
    if (graphChanged ||
        old.orientation != widget.orientation ||
        old.collapsed != widget.collapsed) {
      _relayout();
      // A new graph or direction is a new picture; collapsing a branch keeps the
      // view where the user left it.
      if (graphChanged || old.orientation != widget.orientation) {
        _fitPending = true;
      }
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller._detach(this);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  void _relayout() {
    final visible = visibleOrgGraph(widget.graph, widget.collapsed);
    _visible = visible;
    _layout = layoutOrgChart(
      nodes: visible.nodes,
      edges: visible.edges,
      orientation: widget.orientation,
    );
  }

  // ── Viewport ──────────────────────────────────────────────────────────────

  void _onTick() {
    final tween = _tween;
    if (tween != null) _controller.transformation.value = tween.value;
  }

  void _animateTo(Matrix4 target) {
    _tween = Matrix4Tween(
      begin: _controller.transformation.value,
      end: target,
    ).animate(CurvedAnimation(parent: _animation, curve: Curves.easeOutCubic));
    _animation.forward(from: 0);
  }

  /// The transform that shows all of the chart, centred. With [readable], a
  /// chart that would need a smaller scale than [OrgChartView.readableScale] is
  /// shown at that scale instead, from the start of its first row or column and
  /// centred across it, which is where its top manager is.
  Matrix4 _fitMatrix({bool readable = false}) {
    final content = _layout.size;
    if (content.isEmpty || _viewport.isEmpty) return Matrix4.identity();
    final fit = math
        .min(_viewport.width / content.width, _viewport.height / content.height)
        .clamp(OrgChartView.minScale, 1.0);
    final scale = readable ? math.max(fit, OrgChartView.readableScale) : fit;
    var dx = (_viewport.width - content.width * scale) / 2;
    var dy = (_viewport.height - content.height * scale) / 2;
    if (dx < 0) {
      // Wider than the screen: keep the start (horizontal growth) in view, or the
      // middle of the first row (vertical growth).
      dx = widget.orientation == HierarchyChartOrientation.horizontal
          ? 0
          : (_viewport.width - content.width * scale) / 2;
    }
    if (dy < 0) {
      dy = widget.orientation == HierarchyChartOrientation.vertical
          ? 0
          : (_viewport.height - content.height * scale) / 2;
    }
    return Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  /// [readable] is the automatic placement of a new chart; the fit button asks
  /// for all of it.
  void _fit({bool animate = false, bool readable = false}) {
    final target = _fitMatrix(readable: readable);
    if (animate) {
      _animateTo(target);
    } else {
      _animation.stop();
      _controller.transformation.value = target;
    }
  }

  /// Zooms by [factor] about [focal], a point of the viewport (its middle when
  /// null), which stays where it is on screen.
  void _zoomBy(double factor, {Offset? focal}) {
    if (_viewport.isEmpty) return;
    final current = _controller.transformation.value;
    final scale = _scaleOf(current);
    final next = (scale * factor).clamp(
      OrgChartView.minScale,
      OrgChartView.maxScale,
    );
    final applied = next / scale;
    final centre = focal ?? Offset(_viewport.width / 2, _viewport.height / 2);
    final target = Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..scaleByDouble(applied, applied, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1)
      ..multiply(current);
    _animateTo(target);
  }

  Offset? _doubleTapAt;

  /// A double tap zooms in on the spot tapped; once zoomed all the way in, it
  /// goes back to the whole chart.
  void _onDoubleTap() {
    final scale = _scaleOf(_controller.transformation.value);
    if (scale >= OrgChartView.maxScale * 0.95) {
      _fit(animate: true);
    } else {
      _zoomBy(_doubleTapZoom, focal: _doubleTapAt);
    }
  }

  static const double _doubleTapZoom = 2;

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        if (viewport != _viewport) {
          _viewport = viewport;
          _fitPending = true;
        }
        if (_fitPending) {
          _fitPending = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _fit(readable: true);
          });
        }

        final scheme = Theme.of(context).colorScheme;
        final chart = ClipRect(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTapDown: (details) => _doubleTapAt = details.localPosition,
            onDoubleTap: _onDoubleTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The dots fill the whole view, whatever the size of the chart,
                // and move with it.
                IgnorePointer(
                  child: CustomPaint(
                    painter: OrgChartGridPainter(
                      transformation: _controller.transformation,
                      dot: scheme.onSurface.withAlpha(70),
                    ),
                  ),
                ),
                InteractiveViewer(
                  transformationController: _controller.transformation,
                  constrained: false,
                  minScale: OrgChartView.minScale,
                  maxScale: OrgChartView.maxScale,
                  boundaryMargin: const EdgeInsets.all(double.infinity),
                  child: _OrgChartCanvas(
                    layout: _layout,
                    nodes: _visible?.nodes ?? const [],
                    hiddenCounts: _visible?.hiddenCounts ?? const {},
                    focusId: widget.focusId,
                    onNodeTap: widget.onNodeTap,
                    onToggleCollapse: widget.onToggleCollapse,
                  ),
                ),
              ],
            ),
          ),
        );

        final touch = widget.onTouchChanged;
        if (touch == null) return chart;
        return Listener(
          onPointerDown: (_) => touch(true),
          onPointerUp: (_) => touch(false),
          onPointerCancel: (_) => touch(false),
          child: chart,
        );
      },
    );
  }
}

/// The drawing at its natural size: the reporting lines behind, the cards on top.
class _OrgChartCanvas extends StatelessWidget {
  final OrgChartLayout layout;
  final List<HierarchyGraphNode> nodes;
  final Map<String, int> hiddenCounts;
  final String? focusId;
  final ValueChanged<HierarchyGraphNode>? onNodeTap;
  final ValueChanged<String>? onToggleCollapse;

  const _OrgChartCanvas({
    required this.layout,
    required this.nodes,
    required this.hiddenCounts,
    required this.focusId,
    required this.onNodeTap,
    required this.onToggleCollapse,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: layout.size.width,
      height: layout.size.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: OrgChartEdgePainter(
                  layout: layout,
                  surface: theme.scaffoldBackgroundColor,
                  primaryLine: AppTheme.primaryColor,
                  secondaryLine: context.statusColors.readableGraphic(
                    AppStatusColors.base(StatusTone.neutral),
                  ),
                ),
              ),
            ),
          ),
          for (final node in nodes)
            if (layout.nodeRects[node.id] case final rect?)
              Positioned.fromRect(
                rect: rect,
                child: OrgChartNodeCard(
                  node: node,
                  isFocus: node.isFocus || node.id == focusId,
                  isCollapsed: hiddenCounts.containsKey(node.id),
                  hiddenCount: hiddenCounts[node.id] ?? 0,
                  onTap: onNodeTap == null ? null : () => onNodeTap!(node),
                  onToggleCollapse: onToggleCollapse == null
                      ? null
                      : () => onToggleCollapse!(node.id),
                ),
              ),
        ],
      ),
    );
  }
}

// ── Grid ────────────────────────────────────────────────────────────────────

/// The dotted ground behind the chart, filling the whole view. It is drawn in
/// screen space and shifted and spaced to follow the chart's pan and zoom, so
/// the number of dots is set by the size of the view, not of the chart: the
/// dots keep their size on screen, and thin out (their spacing doubling) rather
/// than crowd as the chart is zoomed out.
class OrgChartGridPainter extends CustomPainter {
  final TransformationController transformation;
  final Color dot;

  OrgChartGridPainter({required this.transformation, required this.dot})
    : super(repaint: transformation);

  /// The gap between dots at a zoom of 1, and the least gap on screen.
  static const double _spacing = 24;
  static const double _minScreenGap = 14;
  static const double _dotDiameter = 2.4;

  @override
  void paint(Canvas canvas, Size size) {
    final matrix = transformation.value;
    final scale = _scaleOf(matrix);
    if (scale <= 0 || size.isEmpty) return;

    var gap = _spacing * scale;
    while (gap < _minScreenGap) {
      gap *= 2;
    }

    // Dots sit on a lattice fixed to the chart: the screen position of the
    // chart's origin, plus whole gaps.
    final originX = matrix.storage[12];
    final originY = matrix.storage[13];
    final firstX = originX + ((-originX) / gap).ceil() * gap;
    final firstY = originY + ((-originY) / gap).ceil() * gap;

    final columns = ((size.width - firstX) / gap).ceil().clamp(0, 4000);
    final rows = ((size.height - firstY) / gap).ceil().clamp(0, 4000);
    if (columns == 0 || rows == 0) return;

    final points = Float32List(columns * rows * 2);
    var i = 0;
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        points[i++] = firstX + column * gap;
        points[i++] = firstY + row * gap;
      }
    }
    canvas.drawRawPoints(
      PointMode.points,
      points,
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = _dotDiameter
        ..color = dot,
    );
  }

  @override
  bool shouldRepaint(OrgChartGridPainter old) =>
      !identical(old.transformation, transformation) || old.dot != dot;
}

// ── Lines ───────────────────────────────────────────────────────────────────

/// Draws the reporting lines of a layout. The lines leaving one manager are one
/// path, so where they share a trunk they are one stroke; each path is drawn on a
/// halo of the page colour, which leaves a small gap where it crosses a line
/// drawn before it. A secondary line is dashed.
class OrgChartEdgePainter extends CustomPainter {
  final OrgChartLayout layout;
  final Color surface;
  final Color primaryLine;
  final Color secondaryLine;

  OrgChartEdgePainter({
    required this.layout,
    required this.surface,
    required this.primaryLine,
    required this.secondaryLine,
  });

  static const double _corner = 7;
  static const double _arrowLength = 8;
  static const double _arrowHalfWidth = 4;

  late final List<_Bus> _buses = _group();

  List<_Bus> _group() {
    final byId = <String, List<OrgChartRoute>>{};
    for (final route in layout.routes) {
      byId.putIfAbsent(route.busId, () => []).add(route);
    }
    // Secondary lines first, so the primary lines the eye follows are on top.
    final buses = [
      for (final routes in byId.values)
        _Bus(routes.first.edge.isPrimary, routes),
    ]..sort((a, b) => (a.isPrimary ? 1 : 0).compareTo(b.isPrimary ? 1 : 0));
    return buses;
  }

  /// [points] as a path with rounded corners.
  static Path roundedPath(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final before = points[i - 1];
      final corner = points[i];
      final after = points[i + 1];
      final inLength = (corner - before).distance;
      final outLength = (after - corner).distance;
      final radius = math.min(_corner, math.min(inLength, outLength) / 2);
      final start = corner + (before - corner) / inLength * radius;
      final end = corner + (after - corner) / outLength * radius;
      path
        ..lineTo(start.dx, start.dy)
        ..quadraticBezierTo(corner.dx, corner.dy, end.dx, end.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  static Path _dashed(Path source, double dash, double gap) {
    final result = Path();
    for (final metric in source.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        result.addPath(metric.extractPath(distance, end), Offset.zero);
        distance += dash + gap;
      }
    }
    return result;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final halo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = surface;

    for (final bus in _buses) {
      final color = bus.isPrimary ? primaryLine : secondaryLine;
      final width = bus.isPrimary ? 2.0 : 1.6;
      final line = Path();
      final arrows = Path();
      for (final route in bus.routes) {
        if (route.points.length < 2) continue;
        line.addPath(roundedPath(route.points), Offset.zero);
        _addArrow(arrows, route.points);
      }

      canvas.drawPath(line, halo..strokeWidth = width + 5);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = width
        ..color = color;
      canvas.drawPath(bus.isPrimary ? line : _dashed(line, 6, 4), stroke);
      canvas.drawPath(
        arrows,
        Paint()
          ..style = PaintingStyle.fill
          ..color = color,
      );
    }
  }

  void _addArrow(Path path, List<Offset> points) {
    final tip = points.last;
    final from = points[points.length - 2];
    final length = (tip - from).distance;
    if (length < 1) return;
    final direction = (tip - from) / length;
    final normal = Offset(-direction.dy, direction.dx);
    final base = tip - direction * _arrowLength;
    path
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        base.dx + normal.dx * _arrowHalfWidth,
        base.dy + normal.dy * _arrowHalfWidth,
      )
      ..lineTo(
        base.dx - normal.dx * _arrowHalfWidth,
        base.dy - normal.dy * _arrowHalfWidth,
      )
      ..close();
  }

  @override
  bool shouldRepaint(OrgChartEdgePainter old) =>
      !identical(old.layout, layout) ||
      old.surface != surface ||
      old.primaryLine != primaryLine ||
      old.secondaryLine != secondaryLine;
}

class _Bus {
  final bool isPrimary;
  final List<OrgChartRoute> routes;

  const _Bus(this.isPrimary, this.routes);
}

// ── Card ────────────────────────────────────────────────────────────────────

/// How much smaller the text on a card is than the app's own.
const double _textFactor = 0.9;

/// One employee on the chart: photo, name, designation, ID and department, how
/// many people report to them, and a button that hides those reports.
class OrgChartNodeCard extends StatelessWidget {
  final HierarchyGraphNode node;
  final bool isFocus;
  final bool isCollapsed;
  final int hiddenCount;
  final VoidCallback? onTap;
  final VoidCallback? onToggleCollapse;

  const OrgChartNodeCard({
    super.key,
    required this.node,
    this.isFocus = false,
    this.isCollapsed = false,
    this.hiddenCount = 0,
    this.onTap,
    this.onToggleCollapse,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = isFocus
        ? AppTheme.primaryColor
        : node.relation == HierarchyRelation.manager
        ? AppTheme.secondaryColor
        : scheme.outlineVariant;
    // A little smaller than the app's text, so that a card holds more of a long
    // name or designation.
    final textTheme = theme.textTheme.apply(fontSizeFactor: _textFactor);
    final inactive = node.isInactive;
    final idLine = inactive
        ? '${node.status} · ${node.id}'
        : [
            node.id,
            node.department,
          ].whereType<String>().where((part) => part.isNotEmpty).join(' · ');

    // The chart is a drawing that zooms: its text does not follow the phone's
    // text size, or a card would overflow its fixed box.
    return MediaQuery.withNoTextScaling(
      child: Opacity(
        opacity: inactive ? 0.6 : 1,
        child: Material(
          color: isFocus
              ? Color.alphaBlend(
                  AppTheme.primaryColor.withAlpha(22),
                  scheme.surface,
                )
              : scheme.surface,
          elevation: isFocus ? 3 : 1,
          shadowColor: Colors.black45,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: accent, width: isFocus ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 6, 4),
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      spacing: 8,
                      children: [
                        EmployeeAvatar(
                          photoUrl: node.photo,
                          initials: node.initials,
                          radius: 19,
                        ),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                node.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                node.designation ?? 'No designation',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelLarge,
                              ),
                              Text(
                                idLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelMedium?.copyWith(
                                  color: inactive
                                      ? AppTheme.dangerColor
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 24,
                    child: Row(
                      children: [
                        Icon(
                          Icons.groups_2_outlined,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Tooltip(
                          message:
                              '${node.directReports} direct, '
                              '${node.totalReports} in total',
                          child: Text(
                            node.totalReports > node.directReports
                                ? '${node.directReports} / ${node.totalReports}'
                                : '${node.directReports}',
                            style: textTheme.labelMedium,
                          ),
                        ),
                        const Spacer(),
                        if (node.directReports > 0 && onToggleCollapse != null)
                          _CollapseButton(
                            collapsed: isCollapsed,
                            hidden: hiddenCount,
                            onPressed: onToggleCollapse!,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CollapseButton extends StatelessWidget {
  final bool collapsed;
  final int hidden;
  final VoidCallback onPressed;

  const _CollapseButton({
    required this.collapsed,
    required this.hidden,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkResponse(
      onTap: onPressed,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            if (collapsed && hidden > 0)
              Text(
                '+$hidden',
                style: Theme.of(context).textTheme.labelMedium
                    ?.apply(fontSizeFactor: _textFactor)
                    .copyWith(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            Icon(
              collapsed
                  ? Icons.add_circle_outline_rounded
                  : Icons.remove_circle_outline_rounded,
              size: 18,
              color: collapsed
                  ? AppTheme.primaryColor
                  : scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Overlay ─────────────────────────────────────────────────────────────────

/// A small floating strip of icon buttons over a corner of the chart.
class OrgChartOverlayButtons extends StatelessWidget {
  final List<Widget> children;
  final Axis direction;

  const OrgChartOverlayButtons({
    super.key,
    required this.children,
    this.direction = Axis.horizontal,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface.withAlpha(235),
      elevation: 2,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Flex(
        direction: direction,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

/// What the two kinds of line look like.
class OrgChartLegend extends StatelessWidget {
  const OrgChartLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelMedium;
    return Material(
      color: scheme.surface.withAlpha(235),
      elevation: 1,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Wrap(
          spacing: 14,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _LegendSample(
              label: 'Primary line manager',
              dashed: false,
              color: AppTheme.primaryColor,
              style: style,
            ),
            _LegendSample(
              label: 'Secondary line',
              dashed: true,
              color: context.statusColors.readableGraphic(
                AppStatusColors.base(StatusTone.neutral),
              ),
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendSample extends StatelessWidget {
  final String label;
  final bool dashed;
  final Color color;
  final TextStyle? style;

  const _LegendSample({
    required this.label,
    required this.dashed,
    required this.color,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        CustomPaint(
          size: const Size(24, 4),
          painter: _SamplePainter(color: color, dashed: dashed),
        ),
        Text(label, style: style),
      ],
    );
  }
}

class _SamplePainter extends CustomPainter {
  final Color color;
  final bool dashed;

  const _SamplePainter({required this.color, required this.dashed});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = dashed ? 1.6 : 2
      ..color = color;
    final path = Path()
      ..moveTo(0, size.height / 2)
      ..lineTo(size.width, size.height / 2);
    canvas.drawPath(
      dashed ? OrgChartEdgePainter._dashed(path, 5, 3) : path,
      paint,
    );
  }

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.color != color || old.dashed != dashed;
}
