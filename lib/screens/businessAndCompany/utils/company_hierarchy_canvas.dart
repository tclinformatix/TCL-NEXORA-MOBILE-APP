import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DeviceGestureSettings;
import 'package:material_ui/material_ui.dart';

import '../../../models/businessCompany/company_relationship_models.dart';
import '../../../providers/businessCompanyProviders/company_relationship_provider.dart';
import '../../../routes/app_routes.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../employees/utils/org_chart_canvas.dart'
    show OrgChartGridPainter, OrgChartOverlayButtons;
import 'package:nexora/providers/safe_change_notifier.dart';

// ── Layout ──────────────────────────────────────────────────────────────────

/// Which place a company has in a [CompanyHierarchy] drawing.
enum CompanyHierarchyNodeKind { parent, root, sister, subsidiary }

/// One company placed on the canvas.
class CompanyHierarchyPlacedNode {
  final CompanyHierarchyNodeKind kind;
  final int id;
  final String name;
  final String shortName;

  /// The stake of a parent or a subsidiary; `null` for the others.
  final double? ownershipPercentage;
  final Rect rect;

  const CompanyHierarchyPlacedNode({
    required this.kind,
    required this.id,
    required this.name,
    this.shortName = '',
    this.ownershipPercentage,
    required this.rect,
  });
}

/// A line of the drawing: a polyline, solid with an arrowhead at its end
/// (ownership runs from the holder to the held company) or dashed and plain
/// (the lateral tie of sister concerns).
class CompanyHierarchyEdge {
  final List<Offset> points;
  final bool dashed;

  const CompanyHierarchyEdge({required this.points, this.dashed = false});
}

/// Where everything of one hierarchy sits, at the cards' natural size.
class CompanyHierarchyLayout {
  final Size size;
  final List<CompanyHierarchyPlacedNode> nodes;
  final List<CompanyHierarchyEdge> edges;

  /// The x of the root card's middle: the axis the rows are centred on.
  final double axisX;

  const CompanyHierarchyLayout({
    required this.size,
    required this.nodes,
    required this.edges,
    required this.axisX,
  });

  static const CompanyHierarchyLayout empty = CompanyHierarchyLayout(
    size: Size.zero,
    nodes: [],
    edges: [],
    axisX: 0,
  );

  // The cards' size, the gaps between them and the margin around the drawing.
  static const double cardWidth = 232;
  static const double cardHeight = 124;
  static const double gapX = 24;
  static const double gapY = 84;
  static const double margin = 40;
}

/// Lays a hierarchy out in three rows: the companies that hold the root above
/// it, the root in the middle with its sister concerns on either side of it
/// (alternating, nearest first), the companies it holds below. Every row is
/// centred on the root, so the drawing is as wide as its widest row.
///
/// Pure Dart, so it is tested without a widget.
CompanyHierarchyLayout layoutCompanyHierarchy(CompanyHierarchy hierarchy) {
  const w = CompanyHierarchyLayout.cardWidth;
  const h = CompanyHierarchyLayout.cardHeight;
  const gx = CompanyHierarchyLayout.gapX;
  const gy = CompanyHierarchyLayout.gapY;
  const pad = CompanyHierarchyLayout.margin;
  const step = w + gx;

  final parents = hierarchy.parents;
  final subsidiaries = hierarchy.subsidiaries;
  final left = <CompanyHierarchyLink>[];
  final right = <CompanyHierarchyLink>[];
  for (var i = 0; i < hierarchy.sisters.length; i++) {
    (i.isEven ? right : left).add(hierarchy.sisters[i]);
  }

  double halfRow(int count) =>
      count == 0 ? 0 : (count * w + (count - 1) * gx) / 2;
  final leftReach = [
    halfRow(parents.length),
    halfRow(subsidiaries.length),
    w / 2 + left.length * step,
  ].reduce(math.max);
  final rightReach = [
    halfRow(parents.length),
    halfRow(subsidiaries.length),
    w / 2 + right.length * step,
  ].reduce(math.max);

  final axisX = pad + leftReach;
  final width = leftReach + rightReach + 2 * pad;
  final rootTop = parents.isEmpty ? pad : pad + h + gy;
  final subsidiariesTop = rootTop + h + gy;
  final height =
      (subsidiaries.isEmpty ? rootTop + h : subsidiariesTop + h) + pad;

  final nodes = <CompanyHierarchyPlacedNode>[];
  final edges = <CompanyHierarchyEdge>[];

  List<Rect> row(int count, double top) {
    final total = count * w + (count - 1) * gx;
    final start = axisX - total / 2;
    return [
      for (var i = 0; i < count; i++)
        Rect.fromLTWH(start + i * step, top, w, h),
    ];
  }

  final rootRect = Rect.fromLTWH(axisX - w / 2, rootTop, w, h);
  nodes.add(
    CompanyHierarchyPlacedNode(
      kind: CompanyHierarchyNodeKind.root,
      id: hierarchy.companyId,
      name: hierarchy.companyName,
      shortName: hierarchy.companyShortName,
      rect: rootRect,
    ),
  );

  final parentRects = row(parents.length, pad);
  final parentBusY = rootTop - gy / 2;
  for (var i = 0; i < parents.length; i++) {
    final rect = parentRects[i];
    nodes.add(
      CompanyHierarchyPlacedNode(
        kind: CompanyHierarchyNodeKind.parent,
        id: parents[i].id,
        name: parents[i].name,
        ownershipPercentage: parents[i].ownershipPercentage,
        rect: rect,
      ),
    );
    edges.add(
      CompanyHierarchyEdge(
        points: [
          Offset(rect.center.dx, rect.bottom),
          Offset(rect.center.dx, parentBusY),
          Offset(axisX, parentBusY),
          Offset(axisX, rootRect.top),
        ],
      ),
    );
  }

  final subsidiaryRects = row(subsidiaries.length, subsidiariesTop);
  final subsidiaryBusY = rootRect.bottom + gy / 2;
  for (var i = 0; i < subsidiaries.length; i++) {
    final rect = subsidiaryRects[i];
    nodes.add(
      CompanyHierarchyPlacedNode(
        kind: CompanyHierarchyNodeKind.subsidiary,
        id: subsidiaries[i].id,
        name: subsidiaries[i].name,
        ownershipPercentage: subsidiaries[i].ownershipPercentage,
        rect: rect,
      ),
    );
    edges.add(
      CompanyHierarchyEdge(
        points: [
          Offset(axisX, rootRect.bottom),
          Offset(axisX, subsidiaryBusY),
          Offset(rect.center.dx, subsidiaryBusY),
          Offset(rect.center.dx, rect.top),
        ],
      ),
    );
  }

  var leftmost = axisX;
  var rightmost = axisX;
  for (var i = 0; i < right.length; i++) {
    final rect = Rect.fromLTWH(axisX + w / 2 + gx + i * step, rootTop, w, h);
    rightmost = math.max(rightmost, rect.center.dx);
    nodes.add(
      CompanyHierarchyPlacedNode(
        kind: CompanyHierarchyNodeKind.sister,
        id: right[i].id,
        name: right[i].name,
        rect: rect,
      ),
    );
  }
  for (var i = 0; i < left.length; i++) {
    final rect = Rect.fromLTWH(
      axisX - w / 2 - gx - w - i * step,
      rootTop,
      w,
      h,
    );
    leftmost = math.min(leftmost, rect.center.dx);
    nodes.add(
      CompanyHierarchyPlacedNode(
        kind: CompanyHierarchyNodeKind.sister,
        id: left[i].id,
        name: left[i].name,
        rect: rect,
      ),
    );
  }
  if (leftmost != rightmost) {
    final y = rootTop + h / 2;
    edges.add(
      CompanyHierarchyEdge(
        points: [Offset(leftmost, y), Offset(rightmost, y)],
        dashed: true,
      ),
    );
  }

  return CompanyHierarchyLayout(
    size: Size(width, height),
    nodes: nodes,
    edges: edges,
    axisX: axisX,
  );
}

// ── Viewport ────────────────────────────────────────────────────────────────

/// The zoom of a chart's transform (it is scaled in x and y only).
double _scaleOf(Matrix4 matrix) => math.sqrt(
  matrix.storage[0] * matrix.storage[0] + matrix.storage[1] * matrix.storage[1],
);

/// Drives a [CompanyHierarchyCanvas] from outside it: the buttons over the chart
/// and the full-screen page zoom and fit through one of these.
class CompanyHierarchyViewportController extends SafeChangeNotifier {
  final TransformationController transformation = TransformationController();

  _CompanyHierarchyCanvasState? _view;

  /// The current zoom, 1 being the cards at their natural size.
  double get zoom => _scaleOf(transformation.value);

  CompanyHierarchyViewportController() {
    transformation.addListener(notifyListeners);
  }

  void _attach(_CompanyHierarchyCanvasState view) => _view = view;

  void _detach(_CompanyHierarchyCanvasState view) {
    if (identical(_view, view)) _view = null;
  }

  void zoomIn() => _view?._zoomBy(1.4);
  void zoomOut() => _view?._zoomBy(1 / 1.4);

  /// Fits the whole drawing on screen.
  void fit() => _view?._fit(animate: true);

  @override
  void dispose() {
    transformation.removeListener(notifyListeners);
    transformation.dispose();
    super.dispose();
  }
}

/// The pan-and-zoom canvas of a company's hierarchy: its cards joined by
/// ownership lines, drawn from [layoutCompanyHierarchy]. It lays itself out
/// again, and fits the drawing on screen, when [hierarchy] changes. Tapping a
/// card calls [onSelectCompany] (the root card is inert).
class CompanyHierarchyCanvas extends StatefulWidget {
  final CompanyHierarchy hierarchy;
  final ValueChanged<int>? onSelectCompany;
  final CompanyHierarchyViewportController? controller;

  /// Called with true while a finger is on the canvas and false when it leaves,
  /// so a page that scrolls or swipes around it can stop while the canvas is
  /// dragged.
  final ValueChanged<bool>? onTouchChanged;

  const CompanyHierarchyCanvas({
    super.key,
    required this.hierarchy,
    this.onSelectCompany,
    this.controller,
    this.onTouchChanged,
  });

  static const double minScale = 0.1;
  static const double maxScale = 3;

  /// The smallest scale a drawing is placed at automatically; one too big to fit
  /// at it opens at it, over its top and middle, rather than as a page of specks.
  /// The fit button still shows all of it.
  static const double readableScale = 0.5;

  @override
  State<CompanyHierarchyCanvas> createState() => _CompanyHierarchyCanvasState();
}

class _CompanyHierarchyCanvasState extends State<CompanyHierarchyCanvas>
    with SingleTickerProviderStateMixin {
  late CompanyHierarchyViewportController _controller;
  bool _ownsController = false;

  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  Animation<Matrix4>? _tween;

  CompanyHierarchyLayout _layout = CompanyHierarchyLayout.empty;
  Size _viewport = Size.zero;
  bool _fitPending = true;

  @override
  void initState() {
    super.initState();
    _adoptController();
    _animation.addListener(_onTick);
    _layout = layoutCompanyHierarchy(widget.hierarchy);
  }

  void _adoptController() {
    final given = widget.controller;
    _ownsController = given == null;
    _controller = given ?? CompanyHierarchyViewportController();
    _controller._attach(this);
  }

  @override
  void didUpdateWidget(CompanyHierarchyCanvas old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      _controller._detach(this);
      if (_ownsController) _controller.dispose();
      _adoptController();
    }
    if (!identical(old.hierarchy, widget.hierarchy)) {
      _layout = layoutCompanyHierarchy(widget.hierarchy);
      _fitPending = true;
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller._detach(this);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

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

  /// The transform that shows all of the drawing, centred. With [readable], a
  /// drawing needing a smaller scale than [CompanyHierarchyCanvas.readableScale]
  /// is shown at that scale instead, centred on the root across and from the top
  /// down.
  Matrix4 _fitMatrix({bool readable = false}) {
    final content = _layout.size;
    if (content.isEmpty || _viewport.isEmpty) return Matrix4.identity();
    final fit = math
        .min(_viewport.width / content.width, _viewport.height / content.height)
        .clamp(CompanyHierarchyCanvas.minScale, 1.0);
    final scale = readable
        ? math.max(fit, CompanyHierarchyCanvas.readableScale)
        : fit;
    var dx = (_viewport.width - content.width * scale) / 2;
    var dy = (_viewport.height - content.height * scale) / 2;
    if (dx < 0) dx = _viewport.width / 2 - _layout.axisX * scale;
    if (dy < 0) dy = 0;
    return Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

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
      CompanyHierarchyCanvas.minScale,
      CompanyHierarchyCanvas.maxScale,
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
  /// goes back to the whole drawing.
  void _onDoubleTap() {
    final scale = _scaleOf(_controller.transformation.value);
    if (scale >= CompanyHierarchyCanvas.maxScale * 0.95) {
      _fit(animate: true);
    } else {
      _zoomBy(2, focal: _doubleTapAt);
    }
  }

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
                IgnorePointer(
                  child: CustomPaint(
                    painter: OrgChartGridPainter(
                      transformation: _controller.transformation,
                      dot: scheme.onSurface.withAlpha(70),
                    ),
                  ),
                ),
                // The pan recogniser of the viewer claims a drag after 8 px, not the
                // usual 36: the scroller around the canvas (18 px) and the swipe
                // between tabs (18 px) would otherwise win every drag first, and a
                // vertical swipe on the canvas would scroll the page instead of
                // panning it.
                MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    gestureSettings: const DeviceGestureSettings(touchSlop: 4),
                  ),
                  child: InteractiveViewer(
                    transformationController: _controller.transformation,
                    constrained: false,
                    minScale: CompanyHierarchyCanvas.minScale,
                    maxScale: CompanyHierarchyCanvas.maxScale,
                    boundaryMargin: const EdgeInsets.all(double.infinity),
                    child: _Drawing(
                      layout: _layout,
                      onSelectCompany: widget.onSelectCompany,
                    ),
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

/// The drawing at its natural size: the lines behind, the cards on top. Cards
/// ignore the phone's text scale, so they keep the size the layout gave them.
class _Drawing extends StatelessWidget {
  final CompanyHierarchyLayout layout;
  final ValueChanged<int>? onSelectCompany;

  const _Drawing({required this.layout, required this.onSelectCompany});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The layout fixes every node's box before it is drawn, so text must not
    // grow with the system text size or it would overflow its node. The
    // canvas zooms instead (pinch, or the zoom controls).
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SizedBox(
        width: layout.size.width,
        height: layout.size.height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _EdgePainter(
                    edges: layout.edges,
                    solid: AppTheme.primaryColor,
                    dashed: theme.brightness == Brightness.dark
                        ? Colors.cyan.shade200
                        : Colors.cyan.shade700,
                  ),
                ),
              ),
            ),
            for (final node in layout.nodes)
              Positioned.fromRect(
                rect: node.rect,
                child: CompanyHierarchyNodeCard(
                  key: ValueKey(
                    node.kind == CompanyHierarchyNodeKind.root
                        ? 'hierarchy-root'
                        : '${node.kind.name}-${node.id}',
                  ),
                  node: node,
                  onTap:
                      node.kind == CompanyHierarchyNodeKind.root ||
                          onSelectCompany == null
                      ? null
                      : () => onSelectCompany!(node.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Lines ───────────────────────────────────────────────────────────────────

class _EdgePainter extends CustomPainter {
  final List<CompanyHierarchyEdge> edges;
  final Color solid;
  final Color dashed;

  const _EdgePainter({
    required this.edges,
    required this.solid,
    required this.dashed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // The solid lines are one path, so where they share a trunk they are one
    // stroke, with an arrowhead at the end of each.
    final solidPath = Path();
    final heads = Path();
    for (final edge in edges.where((e) => !e.dashed)) {
      final points = edge.points;
      solidPath.moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        solidPath.lineTo(point.dx, point.dy);
      }
      final tip = points.last;
      final from = points[points.length - 2];
      final angle = math.atan2(tip.dy - from.dy, tip.dx - from.dx);
      const size = 8.0;
      heads
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(
          tip.dx - size * math.cos(angle - 0.45),
          tip.dy - size * math.sin(angle - 0.45),
        )
        ..lineTo(
          tip.dx - size * math.cos(angle + 0.45),
          tip.dy - size * math.sin(angle + 0.45),
        )
        ..close();
    }
    canvas.drawPath(
      solidPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = solid,
    );
    canvas.drawPath(
      heads,
      Paint()
        ..style = PaintingStyle.fill
        ..color = solid,
    );

    final dashedPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = dashed;
    for (final edge in edges.where((e) => e.dashed)) {
      final path = Path()..moveTo(edge.points.first.dx, edge.points.first.dy);
      for (final point in edge.points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(dashPath(path, 8, 5), dashedPaint);
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      !identical(old.edges, edges) ||
      old.solid != solid ||
      old.dashed != dashed;
}

/// [source] cut into dashes [on] long with [off] between.
Path dashPath(Path source, double on, double off) {
  final result = Path();
  for (final metric in source.computeMetrics()) {
    var distance = 0.0;
    while (distance < metric.length) {
      result.addPath(
        metric.extractPath(distance, math.min(distance + on, metric.length)),
        Offset.zero,
      );
      distance += on + off;
    }
  }
  return result;
}

// ── Cards ───────────────────────────────────────────────────────────────────

/// One company on the canvas: what it is to the root, its name and, for a
/// holder or a held company, the stake (with a bar). The root is highlighted.
class CompanyHierarchyNodeCard extends StatelessWidget {
  final CompanyHierarchyPlacedNode node;
  final VoidCallback? onTap;

  const CompanyHierarchyNodeCard({super.key, required this.node, this.onTap});

  static Color colorOf(CompanyHierarchyNodeKind kind) => switch (kind) {
    CompanyHierarchyNodeKind.parent => Colors.blueGrey,
    CompanyHierarchyNodeKind.root => AppTheme.primaryColor,
    CompanyHierarchyNodeKind.sister => Colors.cyan,
    CompanyHierarchyNodeKind.subsidiary => Colors.blue,
  };

  static String captionOf(CompanyHierarchyNodeKind kind) => switch (kind) {
    CompanyHierarchyNodeKind.parent => 'Parent holding',
    CompanyHierarchyNodeKind.root => 'Current focus',
    CompanyHierarchyNodeKind.sister => 'Sister concern',
    CompanyHierarchyNodeKind.subsidiary => 'Subsidiary',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRoot = node.kind == CompanyHierarchyNodeKind.root;
    final color = colorOf(node.kind);
    final stake = node.ownershipPercentage;
    final hasStake = stake != null && stake > 0;
    final labelSize = theme.textTheme.labelLarge?.fontSize;
    final stakeText = hasStake
        ? '${formatOwnershipPercentage(stake)} '
              '${node.kind == CompanyHierarchyNodeKind.parent ? 'controlling stake' : 'equity stake'}'
        : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: ShapeDecoration(
            color: theme.cardColor,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: isRoot ? color : color.withAlpha(110),
                width: isRoot ? 2 : 1,
              ),
            ),
            shadows: [
              BoxShadow(
                color: color.withAlpha(isRoot ? 60 : 30),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 6,
                children: [
                  Flexible(
                    // One line whatever the font: a long caption shrinks.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: OutlinedChip(
                        label: captionOf(node.kind),
                        color: color,
                        fontSize: labelSize,
                      ),
                    ),
                  ),
                  if (node.kind == CompanyHierarchyNodeKind.subsidiary &&
                      (stake ?? 0) > 50)
                    GenericChip(
                      label: 'Majority',
                      color: Colors.green,
                      fontSize: labelSize,
                    ),
                ],
              ),
              NameWithShortName(
                name: node.name.isEmpty ? 'Company' : node.name,
                shortName: node.shortName,
              ),
              if (stakeText != null)
                Text(
                  stakeText,
                  style: theme.textTheme.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (hasStake)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (stake / 100).clamp(0.0, 1.0),
                    minHeight: 6,
                    color: color,
                    backgroundColor: color.withAlpha(40),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Panel ───────────────────────────────────────────────────────────────────

/// The hierarchy with its states — building, failed (with a retry) and the
/// canvas itself — over which float the zoom, fit and full-screen buttons and
/// the legend.
class CompanyHierarchyPanel extends StatelessWidget {
  final DataUiStatus status;
  final CompanyHierarchy? hierarchy;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<int> onSelectCompany;
  final CompanyHierarchyViewportController controller;

  /// Shown as a button over the canvas; null when this already is the full
  /// screen.
  final VoidCallback? onOpenFullScreen;

  /// A zoom readout and the buttons at the bottom corner, as the full-screen
  /// page has room for them; the embedded canvas has them at the top.
  final bool fullScreen;
  final ValueChanged<bool>? onTouchChanged;

  const CompanyHierarchyPanel({
    super.key,
    required this.status,
    required this.hierarchy,
    required this.error,
    required this.onRetry,
    required this.onSelectCompany,
    required this.controller,
    this.onOpenFullScreen,
    this.fullScreen = false,
    this.onTouchChanged,
  });

  @override
  Widget build(BuildContext context) {
    final data = hierarchy;
    if (status == DataUiStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text(
                error ?? 'Failed to load the corporate hierarchy',
                textAlign: TextAlign.center,
              ),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (data == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            CircularProgressIndicator(),
            Text('Building the corporate hierarchy…'),
          ],
        ),
      );
    }

    final zoomButtons = <Widget>[
      IconButton(
        tooltip: 'Zoom in',
        onPressed: controller.zoomIn,
        icon: const Icon(Icons.add_rounded),
      ),
      IconButton(
        tooltip: 'Zoom out',
        onPressed: controller.zoomOut,
        icon: const Icon(Icons.remove_rounded),
      ),
      IconButton(
        tooltip: 'Fit the hierarchy on screen',
        onPressed: controller.fit,
        icon: const Icon(Icons.center_focus_strong_outlined),
      ),
      if (onOpenFullScreen != null)
        IconButton(
          tooltip: 'Open full screen',
          onPressed: onOpenFullScreen,
          icon: const Icon(Icons.fullscreen_rounded),
        ),
    ];

    return Stack(
      children: [
        Positioned.fill(
          child: CompanyHierarchyCanvas(
            hierarchy: data,
            controller: controller,
            onSelectCompany: onSelectCompany,
            onTouchChanged: onTouchChanged,
          ),
        ),
        const Positioned(
          left: 8,
          bottom: 8,
          child: SafeArea(
            top: false,
            right: false,
            child: _CompanyHierarchyLegend(),
          ),
        ),
        if (data.isEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: 64,
            child: Text(
              'No associated corporate relationships recorded for this '
              'company.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (status == DataUiStatus.loading)
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: LinearProgressIndicator(minHeight: 3),
          ),
        Positioned(
          right: 8,
          top: fullScreen ? null : 8,
          bottom: fullScreen ? 8 : null,
          child: SafeArea(
            top: false,
            left: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 8,
              children: [
                if (fullScreen) _ZoomLabel(controller: controller),
                OrgChartOverlayButtons(
                  direction: Axis.vertical,
                  children: zoomButtons,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ZoomLabel extends StatelessWidget {
  final CompanyHierarchyViewportController controller;

  const _ZoomLabel({required this.controller});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Material(
        color: scheme.surface.withAlpha(235),
        elevation: 1,
        shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text(
            '${(controller.zoom * 100).round()}%',
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ),
    );
  }
}

/// What the two kinds of line mean.
class _CompanyHierarchyLegend extends StatelessWidget {
  const _CompanyHierarchyLegend();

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            _LegendSample(
              label: 'Holds (ownership)',
              dashed: false,
              color: AppTheme.primaryColor,
              style: style,
            ),
            _LegendSample(
              label: 'Sister concerns',
              dashed: true,
              color: Colors.cyan.shade700,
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
      ..strokeWidth = 2
      ..color = color;
    final path = Path()
      ..moveTo(0, size.height / 2)
      ..lineTo(size.width, size.height / 2);
    canvas.drawPath(dashed ? dashPath(path, 5, 3) : path, paint);
  }

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.color != color || old.dashed != dashed;
}

// ── Full screen ─────────────────────────────────────────────────────────────

/// The hierarchy on a page of its own, with the zoom readout and every button.
/// It keeps listening to [provider], so tapping a company re-roots the drawing in
/// place.
class CompanyHierarchyFullScreenPage extends StatefulWidget {
  final CompanyRelationshipProvider provider;

  const CompanyHierarchyFullScreenPage({super.key, required this.provider});

  /// Pushes the page over whatever is showing.
  static Future<void> open(CompanyRelationshipProvider provider) async {
    await AppRoutes.navigatorKey.currentState?.push<void>(
      MaterialPageRoute(
        builder: (_) => CompanyHierarchyFullScreenPage(provider: provider),
      ),
    );
  }

  @override
  State<CompanyHierarchyFullScreenPage> createState() =>
      _CompanyHierarchyFullScreenPageState();
}

class _CompanyHierarchyFullScreenPageState
    extends State<CompanyHierarchyFullScreenPage> {
  final _controller = CompanyHierarchyViewportController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.provider,
      builder: (context, _) {
        final provider = widget.provider;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Corporate Hierarchy & Network',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (provider.selectedCompany != null)
                  Text(
                    provider.selectedCompany!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: provider.fetchHierarchy,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          // Below the gesture line and clear of a notch in landscape.
          body: SafeArea(
            top: false,
            child: CompanyHierarchyPanel(
              status: provider.hierarchyStatus,
              hierarchy: provider.hierarchy,
              error: provider.hierarchyError,
              onRetry: provider.fetchHierarchy,
              onSelectCompany: provider.selectCompany,
              controller: _controller,
              fullScreen: true,
            ),
          ),
        );
      },
    );
  }
}
