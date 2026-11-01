import 'dart:math' as math;
import 'dart:ui';

import '../../../models/employee/employee_hierarchy_models.dart';

// The org chart's layout: where every employee sits and the path of every
// reporting line.
//
// The graph is a layered drawing (Sugiyama): managers above their reports, every
// line pointing down. What the web's chart gets wrong is the lines. It lets a
// library draw each as a "smooth step" whose horizontal run sits half way between
// the two cards, so two lines between the same pair of rows run along the same
// y and merge — an A→C line and a B→D line look like A→D and B→C. Here:
//
//  * the lines leaving one manager share a trunk (one "bus"), so a team reads as
//    a team;
//  * every other pair of lines gets its own lane in the gap between two rows
//    (interval colouring), so no two lines from different managers ever run along
//    each other;
//  * a card with several managers gets one entry point per line, so the lines
//    arrive side by side instead of on top of each other;
//  * lanes are ordered to cross as little as they can, and never put one line's
//    vertical stem on another's.
//
// The layout is computed on two abstract axes: `a`, along a row, and `r`, along
// the direction the lines run. A vertical chart is a=x, r=y; a horizontal chart
// swaps them.

/// The size of a card and the spacing around it.
class OrgChartMetrics {
  final double nodeWidth;
  final double nodeHeight;

  /// The margin around the whole drawing.
  final double margin;

  const OrgChartMetrics({
    this.nodeWidth = 224,
    this.nodeHeight = 100,
    this.margin = 32,
  });
}

/// One reporting line, ready to draw: [points] run from the manager's card to the
/// report's, ending on the report's border; the last segment is the arrow's
/// direction. Lines with the same [busId] share their first stretch and are drawn
/// as one path.
class OrgChartRoute {
  final HierarchyGraphEdge edge;
  final List<Offset> points;
  final String busId;

  const OrgChartRoute({
    required this.edge,
    required this.points,
    required this.busId,
  });
}

class OrgChartLayout {
  final Map<String, Rect> nodeRects;
  final List<OrgChartRoute> routes;
  final Size size;

  const OrgChartLayout({
    required this.nodeRects,
    required this.routes,
    required this.size,
  });

  static const empty = OrgChartLayout(
    nodeRects: {},
    routes: [],
    size: Size.zero,
  );
}

// ── Collapsing ──────────────────────────────────────────────────────────────

/// The part of a graph left after hiding the branches under [collapsed] people.
class OrgChartVisibleGraph {
  final List<HierarchyGraphNode> nodes;
  final List<HierarchyGraphEdge> edges;

  /// Collapsed person → how many people their branch hides.
  final Map<String, int> hiddenCounts;

  const OrgChartVisibleGraph({
    required this.nodes,
    required this.edges,
    required this.hiddenCounts,
  });
}

/// Hides everything under every collapsed person and counts what was hidden, so a
/// card can say "+12" rather than silently swallowing them.
///
/// A person who is still reachable from a manager that is on screen stays, even
/// if some other collapsed branch also reached them — otherwise collapsing one
/// manager would make a shared report vanish from under a manager who is still
/// expanded.
OrgChartVisibleGraph visibleOrgGraph(
  HierarchyGraph graph,
  Set<String> collapsed,
) {
  if (collapsed.isEmpty) {
    return OrgChartVisibleGraph(
      nodes: graph.nodes,
      edges: graph.edges,
      hiddenCounts: const {},
    );
  }

  final childrenOf = <String, List<String>>{};
  final hasParent = <String>{};
  for (final edge in graph.edges) {
    childrenOf.putIfAbsent(edge.source, () => []).add(edge.target);
    hasParent.add(edge.target);
  }

  final hidden = <String>{};
  final hiddenCounts = <String, int>{};
  for (final root in collapsed) {
    final seen = <String>{};
    final queue = [...?childrenOf[root]];
    while (queue.isNotEmpty) {
      final current = queue.removeAt(0);
      if (!seen.add(current)) continue;
      hidden.add(current);
      queue.addAll(childrenOf[current] ?? const []);
    }
    hiddenCounts[root] = seen.length;
  }

  final reachable = <String>{};
  final queue = [
    for (final node in graph.nodes)
      if (!hidden.contains(node.id) && !hasParent.contains(node.id)) node.id,
  ];
  while (queue.isNotEmpty) {
    final current = queue.removeAt(0);
    if (!reachable.add(current)) continue;
    if (collapsed.contains(current)) continue;
    queue.addAll(childrenOf[current] ?? const []);
  }

  final visible = {
    for (final node in graph.nodes)
      if (!hidden.contains(node.id) || reachable.contains(node.id)) node.id,
  };
  return OrgChartVisibleGraph(
    nodes: [
      for (final node in graph.nodes)
        if (visible.contains(node.id)) node,
    ],
    edges: [
      for (final edge in graph.edges)
        if (visible.contains(edge.source) && visible.contains(edge.target))
          edge,
    ],
    hiddenCounts: hiddenCounts,
  );
}

// ── Layout ──────────────────────────────────────────────────────────────────

/// Lays out [nodes] and routes [edges] for [orientation].
OrgChartLayout layoutOrgChart({
  required List<HierarchyGraphNode> nodes,
  required List<HierarchyGraphEdge> edges,
  HierarchyChartOrientation orientation = HierarchyChartOrientation.vertical,
  OrgChartMetrics metrics = const OrgChartMetrics(),
}) {
  if (nodes.isEmpty) return OrgChartLayout.empty;
  return _Layouter(nodes, edges, orientation, metrics).run();
}

/// A card or, between rows, the place a line that skips a row passes through.
class _LNode {
  final String id;
  final bool isDummy;

  /// Extent along the row.
  final double size;
  int rank = 0;
  int order = 0;

  /// Centre along the row.
  double a = 0;

  final List<_LNode> up = [];
  final List<_LNode> down = [];

  _LNode(this.id, this.isDummy, this.size);
}

/// One reporting line as a chain of cards and dummies from a card on one row to a
/// card on a lower row.
class _Chain {
  final HierarchyGraphEdge edge;
  final List<_LNode> nodes;

  /// The line points up in the drawing's own terms (a cycle's closing line):
  /// it is routed the other way and reversed for drawing.
  final bool reversed;

  /// Where the line leaves the first card and enters the last, along the row.
  double sourcePort = 0;
  double targetPort = 0;

  _Chain(this.edge, this.nodes, this.reversed);

  _LNode get first => nodes.first;
  _LNode get last => nodes.last;
  bool get isPrimary => edge.isPrimary;

  String get busId => '${first.id}|${isPrimary ? 'p' : 's'}';
}

/// The stretch of one or more lines across the gap between two rows: down from
/// [topX], along a lane, down to each of [bottomXs].
class _Item {
  final List<_Chain> chains;
  final int hop;
  final double topX;
  final List<double> bottomXs;
  final double lo;
  final double hi;
  int track = -1;
  double lane = 0;

  _Item(this.chains, this.hop, this.topX, this.bottomXs)
    : lo = math.min(topX, bottomXs.reduce(math.min)),
      hi = math.max(topX, bottomXs.reduce(math.max));

  /// A stretch that needs no lane: it goes straight down.
  bool get isStraight => (hi - lo) < 0.5;
}

class _Layouter {
  final List<HierarchyGraphNode> nodes;
  final List<HierarchyGraphEdge> edges;
  final HierarchyChartOrientation orientation;
  final OrgChartMetrics metrics;

  _Layouter(this.nodes, this.edges, this.orientation, this.metrics);

  bool get _horizontal => orientation == HierarchyChartOrientation.horizontal;

  /// Card extent along a row / along the lines.
  double get _nodeA => _horizontal ? metrics.nodeHeight : metrics.nodeWidth;
  double get _nodeR => _horizontal ? metrics.nodeWidth : metrics.nodeHeight;

  double get _nodeGap => _horizontal ? 18 : 32;
  double get _channelGap => _horizontal ? 104 : 64;
  static const double _dummySize = 16;
  static const double _dummyGap = 10;
  static const double _laneSpacing = 10;
  static const double _stemPad = 18;
  static const double _portSpacing = 14;
  static const double _portMargin = 22;

  /// Lines leave a card a little to one side of its centre and enter the next row
  /// a little to the other. A card straight under another then does not have its
  /// entry in line with the exit above it, which would put the end of one line on
  /// the start of another in the same gap.
  static const double _exitBias = -3;
  static const double _entryBias = 3;

  /// Two stems closer than this are drawn on top of each other.
  static const double _stemTolerance = 2.5;

  final Map<String, _LNode> _real = {};
  final List<_Chain> _chains = [];
  late List<List<_LNode>> _layers;

  OrgChartLayout run() {
    _buildChains();
    _initialOrder();
    _reduceCrossings();
    _placeAlongRows();
    return _routeAndPlace();
  }

  // ── Layering ──────────────────────────────────────────────────────────────

  void _buildChains() {
    for (final node in nodes) {
      _real.putIfAbsent(node.id, () => _LNode(node.id, false, _nodeA));
    }
    final ids = _real.keys.toList();
    final index = {for (var i = 0; i < ids.length; i++) ids[i]: i};

    // Lines that can be drawn: both ends on the chart, not a loop on one card,
    // and each pair once.
    final seen = <String>{};
    final usable = <HierarchyGraphEdge>[];
    for (final edge in edges) {
      if (edge.source == edge.target) continue;
      if (!index.containsKey(edge.source) || !index.containsKey(edge.target)) {
        continue;
      }
      if (seen.add('${edge.source}\u0000${edge.target}')) usable.add(edge);
    }

    final outEdges = List.generate(ids.length, (_) => <int>[]);
    for (var i = 0; i < usable.length; i++) {
      outEdges[index[usable[i].source]!].add(i);
    }

    // Lines that close a loop are routed backwards; without this a legacy loop
    // in the data would never settle on a row.
    final back = <int>{};
    final colour = List<int>.filled(ids.length, 0); // 0 new, 1 open, 2 done
    for (var start = 0; start < ids.length; start++) {
      if (colour[start] != 0) continue;
      final stack = <(int, int)>[(start, 0)];
      colour[start] = 1;
      while (stack.isNotEmpty) {
        final (node, next) = stack.removeLast();
        if (next >= outEdges[node].length) {
          colour[node] = 2;
          continue;
        }
        stack.add((node, next + 1));
        final edgeIndex = outEdges[node][next];
        final target = index[usable[edgeIndex].target]!;
        if (colour[target] == 1) {
          back.add(edgeIndex);
        } else if (colour[target] == 0) {
          colour[target] = 1;
          stack.add((target, 0));
        }
      }
    }

    // Each line as (from, to) in the drawing's direction.
    final layered = <(int, int, int)>[]; // (from, to, edge index)
    for (var i = 0; i < usable.length; i++) {
      final from = index[usable[i].source]!;
      final to = index[usable[i].target]!;
      layered.add(back.contains(i) ? (to, from, i) : (from, to, i));
    }

    // Rank = the longest path from a top card, so every line points down.
    final inDegree = List<int>.filled(ids.length, 0);
    final outLayered = List.generate(ids.length, (_) => <int>[]);
    for (var i = 0; i < layered.length; i++) {
      inDegree[layered[i].$2]++;
      outLayered[layered[i].$1].add(i);
    }
    final rank = List<int>.filled(ids.length, 0);
    final queue = [
      for (var i = 0; i < ids.length; i++)
        if (inDegree[i] == 0) i,
    ];
    final remaining = List.of(inDegree);
    for (var head = 0; head < queue.length; head++) {
      final node = queue[head];
      for (final lineIndex in outLayered[node]) {
        final to = layered[lineIndex].$2;
        rank[to] = math.max(rank[to], rank[node] + 1);
        if (--remaining[to] == 0) queue.add(to);
      }
    }
    // A top card sits just above its first report, not at the top of the page.
    for (var i = 0; i < ids.length; i++) {
      if (inDegree[i] == 0 && outLayered[i].isNotEmpty) {
        var lowest = rank[layered[outLayered[i].first].$2];
        for (final lineIndex in outLayered[i]) {
          lowest = math.min(lowest, rank[layered[lineIndex].$2]);
        }
        rank[i] = lowest - 1;
      }
    }
    for (var i = 0; i < ids.length; i++) {
      _real[ids[i]]!.rank = rank[i];
    }

    var dummyCount = 0;
    for (final (from, to, edgeIndex) in layered) {
      final top = _real[ids[from]]!;
      final bottom = _real[ids[to]]!;
      if (bottom.rank <= top.rank) continue;
      final chain = <_LNode>[top];
      for (var r = top.rank + 1; r < bottom.rank; r++) {
        chain.add(_LNode('#${dummyCount++}', true, _dummySize)..rank = r);
      }
      chain.add(bottom);
      for (var i = 0; i + 1 < chain.length; i++) {
        chain[i].down.add(chain[i + 1]);
        chain[i + 1].up.add(chain[i]);
      }
      _chains.add(_Chain(usable[edgeIndex], chain, back.contains(edgeIndex)));
    }

    final deepest = _real.values.fold<int>(0, (m, n) => math.max(m, n.rank));
    _layers = List.generate(deepest + 1, (_) => <_LNode>[]);
    for (final node in _real.values) {
      _layers[node.rank].add(node);
    }
    for (final chain in _chains) {
      for (final node in chain.nodes) {
        if (node.isDummy) _layers[node.rank].add(node);
      }
    }
  }

  // ── Order along rows ──────────────────────────────────────────────────────

  /// A depth-first walk down from the top cards gives each team a stretch of its
  /// own on the row — the start the sweeps improve on.
  void _initialOrder() {
    final visit = <_LNode, int>{};
    var counter = 0;
    void walk(_LNode root) {
      final stack = [root];
      while (stack.isNotEmpty) {
        final node = stack.removeLast();
        if (visit.containsKey(node)) continue;
        visit[node] = counter++;
        stack.addAll(node.down.reversed);
      }
    }

    for (final layer in _layers) {
      for (final node in layer) {
        if (node.up.isEmpty) walk(node);
      }
    }
    for (final layer in _layers) {
      for (final node in layer) {
        walk(node);
      }
    }
    for (final layer in _layers) {
      layer.sort((x, y) => visit[x]!.compareTo(visit[y]!));
      _renumber(layer);
    }
  }

  void _renumber(List<_LNode> layer) {
    for (var i = 0; i < layer.length; i++) {
      layer[i].order = i;
    }
  }

  /// Barycentre sweeps down and up the rows, keeping the order with the fewest
  /// crossings seen.
  void _reduceCrossings() {
    if (_layers.length < 2) return;
    var best = _countCrossings();
    var bestOrder = [for (final layer in _layers) List.of(layer)];
    var idle = 0;
    for (var pass = 0; pass < 28 && best > 0 && idle < 6; pass++) {
      if (pass.isEven) {
        for (var r = 1; r < _layers.length; r++) {
          _sortByNeighbours(_layers[r], (n) => n.up);
        }
      } else {
        for (var r = _layers.length - 2; r >= 0; r--) {
          _sortByNeighbours(_layers[r], (n) => n.down);
        }
      }
      final crossings = _countCrossings();
      if (crossings < best) {
        best = crossings;
        bestOrder = [for (final layer in _layers) List.of(layer)];
        idle = 0;
      } else {
        idle++;
      }
    }
    for (var r = 0; r < _layers.length; r++) {
      _layers[r] = bestOrder[r];
      _renumber(_layers[r]);
    }
  }

  void _sortByNeighbours(
    List<_LNode> layer,
    List<_LNode> Function(_LNode) neighbours,
  ) {
    final slots = <int>[];
    final attached = <(_LNode, double)>[];
    for (var i = 0; i < layer.length; i++) {
      final around = neighbours(layer[i]);
      if (around.isEmpty) continue;
      slots.add(i);
      attached.add((
        layer[i],
        around.fold<double>(0, (sum, n) => sum + n.order) / around.length,
      ));
    }
    // Stable: ties keep the order they had.
    final sorted = [for (var i = 0; i < attached.length; i++) (attached[i], i)]
      ..sort((x, y) {
        final byMean = x.$1.$2.compareTo(y.$1.$2);
        return byMean != 0 ? byMean : x.$2.compareTo(y.$2);
      });
    for (var i = 0; i < slots.length; i++) {
      layer[slots[i]] = sorted[i].$1.$1;
    }
    _renumber(layer);
  }

  int _countCrossings() {
    var total = 0;
    for (var r = 0; r + 1 < _layers.length; r++) {
      final pairs = <(int, int)>[];
      for (final node in _layers[r]) {
        for (final below in node.down) {
          pairs.add((node.order, below.order));
        }
      }
      pairs.sort((x, y) {
        final byTop = x.$1.compareTo(y.$1);
        return byTop != 0 ? byTop : x.$2.compareTo(y.$2);
      });
      final width = _layers[r + 1].length + 1;
      final tree = List<int>.filled(width + 1, 0);
      var seen = 0;
      for (final (_, bottom) in pairs) {
        // Lines already placed that end to the right of this one cross it.
        var onLeft = 0;
        for (var i = bottom + 1; i > 0; i -= i & -i) {
          onLeft += tree[i];
        }
        total += seen - onLeft;
        for (var i = bottom + 1; i <= width; i += i & -i) {
          tree[i]++;
        }
        seen++;
      }
    }
    return total;
  }

  // ── Position along rows ───────────────────────────────────────────────────

  double _separation(_LNode left, _LNode right) {
    final gap = left.isDummy || right.isDummy ? _dummyGap : _nodeGap;
    return (left.size + right.size) / 2 + gap;
  }

  /// Gives every card a place on its row: each row is pulled towards the mean of
  /// the neighbours on the row it is being matched to, then pushed apart just far
  /// enough that nothing overlaps, without changing the order. Sweeping down puts
  /// reports under their managers; sweeping up puts managers over their reports.
  void _placeAlongRows() {
    for (final layer in _layers) {
      var cursor = 0.0;
      for (var i = 0; i < layer.length; i++) {
        if (i > 0) cursor += _separation(layer[i - 1], layer[i]);
        layer[i].a = cursor;
      }
      final middle = layer.isEmpty ? 0 : layer.last.a / 2;
      for (final node in layer) {
        node.a -= middle;
      }
    }

    for (var round = 0; round < 12; round++) {
      for (var r = 1; r < _layers.length; r++) {
        _pullTowards(_layers[r], (n) => n.up);
      }
      for (var r = _layers.length - 2; r >= 0; r--) {
        _pullTowards(_layers[r], (n) => n.down);
      }
    }
  }

  void _pullTowards(
    List<_LNode> layer,
    List<_LNode> Function(_LNode) neighbours,
  ) {
    if (layer.isEmpty) return;
    final wanted = <double>[];
    for (final node in layer) {
      final around = neighbours(node);
      if (around.isEmpty) {
        wanted.add(node.a);
        continue;
      }
      var weight = 0.0;
      var sum = 0.0;
      for (final other in around) {
        // A line that skips rows is kept straight.
        final w = node.isDummy && other.isDummy ? 4.0 : 1.0;
        weight += w;
        sum += w * other.a;
      }
      wanted.add(sum / weight);
    }

    // Closest placement to [wanted] that keeps the order and the gaps: shift each
    // by what the gaps before it already take, then make the shifted targets
    // non-decreasing by pooling adjacent violators.
    final offsets = List<double>.filled(layer.length, 0);
    for (var i = 1; i < layer.length; i++) {
      offsets[i] = offsets[i - 1] + _separation(layer[i - 1], layer[i]);
    }
    final blocks = <_Block>[];
    for (var i = 0; i < layer.length; i++) {
      blocks.add(_Block(1, wanted[i] - offsets[i], 1));
      while (blocks.length > 1 &&
          blocks[blocks.length - 2].mean > blocks.last.mean) {
        final top = blocks.removeLast();
        final below = blocks.removeLast();
        blocks.add(
          _Block(
            below.weight + top.weight,
            (below.weight * below.mean + top.weight * top.mean) /
                (below.weight + top.weight),
            below.count + top.count,
          ),
        );
      }
    }
    var i = 0;
    for (final block in blocks) {
      for (var k = 0; k < block.count; k++, i++) {
        layer[i].a = block.mean + offsets[i];
      }
    }
  }

  // ── Routing ───────────────────────────────────────────────────────────────

  OrgChartLayout _routeAndPlace() {
    _assignPorts();

    final channels = math.max(_layers.length - 1, 0);
    var items = <List<_Item>>[];
    var trackCounts = <int>[];
    // Plan the lanes; where two stems of different lines lie on one another (in
    // line within a stroke's width) whichever way the lanes are ordered, move one
    // of them aside and plan again.
    for (var attempt = 0; attempt < 8; attempt++) {
      items = List.generate(channels, (_) => <_Item>[]);
      for (final item in _buildItems()) {
        items[item.chains.first.nodes[item.hop].rank].add(item);
      }
      trackCounts = [for (final channel in items) _assignTracks(channel)];
      if (!_nudgeOverlappingStems(items)) break;
    }

    // Rows and the gaps between them, top to bottom.
    final hasCards = [
      for (final layer in _layers) layer.any((n) => !n.isDummy),
    ];
    final layerTop = List<double>.filled(_layers.length, 0);
    final channelTop = List<double>.filled(channels, 0);
    final channelHeight = List<double>.filled(channels, 0);
    var cursor = 0.0;
    for (var r = 0; r < _layers.length; r++) {
      layerTop[r] = cursor;
      cursor += hasCards[r] ? _nodeR : 0;
      if (r < channels) {
        channelTop[r] = cursor;
        final tracks = trackCounts[r];
        if (tracks == 0) {
          channelHeight[r] = hasCards[r] && hasCards[r + 1] ? _channelGap : 12;
        } else {
          channelHeight[r] = math.max(
            _channelGap,
            2 * _stemPad + (tracks - 1) * _laneSpacing,
          );
        }
        cursor += channelHeight[r];
      }
    }
    double layerBottom(int r) => layerTop[r] + (hasCards[r] ? _nodeR : 0);

    for (var c = 0; c < channels; c++) {
      final tracks = trackCounts[c];
      final block = (tracks - 1) * _laneSpacing;
      final start = channelTop[c] + (channelHeight[c] - block) / 2;
      for (final item in items[c]) {
        if (item.track >= 0) item.lane = start + item.track * _laneSpacing;
      }
    }
    final itemOf = <(_Chain, int), _Item>{};
    for (final channel in items) {
      for (final item in channel) {
        for (final chain in item.chains) {
          itemOf[(chain, item.hop)] = item;
        }
      }
    }

    // Polylines on the abstract axes.
    final paths = <_Chain, List<(double, double)>>{};
    for (final chain in _chains) {
      final path = <(double, double)>[
        (chain.sourcePort, layerBottom(chain.first.rank)),
      ];
      for (var hop = 0; hop + 1 < chain.nodes.length; hop++) {
        final to = chain.nodes[hop + 1];
        final topX = _topX(chain, hop);
        final bottomX = _bottomX(chain, hop);
        final item = itemOf[(chain, hop)]!;
        if (!item.isStraight) {
          path.add((topX, item.lane));
          path.add((bottomX, item.lane));
        }
        path.add((bottomX, layerTop[to.rank]));
        if (to.isDummy) path.add((to.a, layerBottom(to.rank)));
      }
      paths[chain] = path;
    }

    // To canvas coordinates, with the whole drawing moved inside the margin.
    Offset toCanvas(double a, double r) =>
        _horizontal ? Offset(r, a) : Offset(a, r);

    var minA = double.infinity;
    var maxA = double.negativeInfinity;
    // A line that skips rows can pass outside every card, so the lines' own
    // places count towards the width.
    for (final layer in _layers) {
      for (final node in layer) {
        minA = math.min(minA, node.a - node.size / 2);
        maxA = math.max(maxA, node.a + node.size / 2);
      }
    }
    final shiftA = metrics.margin - minA;
    final shiftR = metrics.margin;

    final rects = <String, Rect>{};
    for (final node in _real.values) {
      final a = node.a + shiftA - _nodeA / 2;
      final r = layerTop[node.rank] + shiftR;
      rects[node.id] = _horizontal
          ? Rect.fromLTWH(r, a, _nodeR, _nodeA)
          : Rect.fromLTWH(a, r, _nodeA, _nodeR);
    }

    final routes = <OrgChartRoute>[];
    for (final chain in _chains) {
      var points = <Offset>[];
      for (final (a, r) in _simplify(paths[chain]!)) {
        points.add(toCanvas(a + shiftA, r + shiftR));
      }
      if (chain.reversed) points = points.reversed.toList();
      routes.add(
        OrgChartRoute(edge: chain.edge, points: points, busId: chain.busId),
      );
    }

    final extentA = maxA - minA;
    final extentR = cursor;
    final size = _horizontal
        ? Size(extentR + 2 * metrics.margin, extentA + 2 * metrics.margin)
        : Size(extentA + 2 * metrics.margin, extentR + 2 * metrics.margin);
    return OrgChartLayout(nodeRects: rects, routes: routes, size: size);
  }

  /// Along the row where hop [hop] of [chain] leaves the row above its gap.
  double _topX(_Chain chain, int hop) =>
      hop == 0 ? chain.sourcePort : chain.nodes[hop].a;

  /// Along the row where hop [hop] arrives on the row below its gap.
  double _bottomX(_Chain chain, int hop) =>
      hop == chain.nodes.length - 2 ? chain.targetPort : chain.nodes[hop + 1].a;

  /// Where each line leaves its manager and enters its report. A manager's
  /// primary and secondary lines leave from separate points, and a card that
  /// several lines enter gets a point for each, in the order the lines come from,
  /// so none of them lands on another.
  void _assignPorts() {
    final leaving = <String, List<_Chain>>{};
    for (final chain in _chains) {
      leaving.putIfAbsent(chain.first.id, () => []).add(chain);
    }
    for (final group in leaving.values) {
      final primary = group.any((c) => c.isPrimary);
      final secondary = group.any((c) => !c.isPrimary);
      final shift = primary && secondary ? _portSpacing / 2 : 0.0;
      for (final chain in group) {
        chain.sourcePort =
            chain.first.a + _exitBias + (chain.isPrimary ? -shift : shift);
      }
    }

    final entering = <String, List<_Chain>>{};
    for (final chain in _chains) {
      entering.putIfAbsent(chain.last.id, () => []).add(chain);
    }
    for (final group in entering.values) {
      // The point each line arrives from, on the row above.
      double from(_Chain chain) => chain.nodes.length == 2
          ? chain.sourcePort
          : chain.nodes[chain.nodes.length - 2].a;
      group.sort((x, y) => from(x).compareTo(from(y)));
      final count = group.length;
      final room = _nodeA - 2 * _portMargin;
      final step = count > 1 ? math.min(_portSpacing, room / (count - 1)) : 0.0;
      for (var i = 0; i < count; i++) {
        group[i].targetPort =
            group[i].last.a + _entryBias + (i - (count - 1) / 2) * step;
      }
    }
  }

  /// The stretches of line between two rows. The lines leaving a manager share
  /// the first one; every later stretch of a line that skips rows is its own.
  List<_Item> _buildItems() {
    final result = <_Item>[];
    final buses = <String, List<_Chain>>{};
    for (final chain in _chains) {
      buses.putIfAbsent(chain.busId, () => []).add(chain);
      for (var hop = 1; hop + 1 < chain.nodes.length; hop++) {
        result.add(
          _Item([chain], hop, _topX(chain, hop), [_bottomX(chain, hop)]),
        );
      }
    }
    for (final group in buses.values) {
      result.add(
        _Item(group, 0, _topX(group.first, 0), [
          for (final chain in group) _bottomX(chain, 0),
        ]),
      );
    }
    return result;
  }

  /// Gives each stretch of a gap a lane. Stretches that overlap along the row get
  /// different lanes (interval colouring); lanes are then ordered so the stretches
  /// cross as little as they can. Returns how many lanes the gap needs.
  int _assignTracks(List<_Item> channel) {
    final lanes = channel.where((item) => !item.isStraight).toList()
      ..sort((x, y) => x.lo.compareTo(y.lo));
    final trackEnds = <double>[];
    final tracks = <List<_Item>>[];
    for (final item in lanes) {
      var track = trackEnds.indexWhere((end) => end + 6 < item.lo);
      if (track < 0) {
        track = trackEnds.length;
        trackEnds.add(item.hi);
        tracks.add([]);
      } else {
        trackEnds[track] = item.hi;
      }
      tracks[track].add(item);
    }

    // Swap neighbouring lanes while that lowers the cost.
    double cost(List<_Item> above, List<_Item> below) {
      var total = 0.0;
      for (final i in above) {
        for (final j in below) {
          total += _costAbove(i, j);
        }
      }
      return total;
    }

    for (var pass = 0; pass < tracks.length * 3; pass++) {
      var swapped = false;
      for (var t = 0; t + 1 < tracks.length; t++) {
        if (cost(tracks[t + 1], tracks[t]) < cost(tracks[t], tracks[t + 1])) {
          final held = tracks[t];
          tracks[t] = tracks[t + 1];
          tracks[t + 1] = held;
          swapped = true;
        }
      }
      if (!swapped) break;
    }

    for (var t = 0; t < tracks.length; t++) {
      for (final item in tracks[t]) {
        item.track = t;
      }
    }
    return tracks.length;
  }

  static bool _inside(double x, _Item item) =>
      x > item.lo + _stemTolerance && x < item.hi - _stemTolerance;

  /// What putting [upper]'s lane above [lower]'s costs: a crossing for each stem
  /// that has to run through the other's lane, and a heavy penalty for a stem that
  /// would lie on top of another stem.
  static double _costAbove(_Item upper, _Item lower) {
    var cost = 0.0;
    if (_inside(lower.topX, upper)) cost += 1;
    for (final x in upper.bottomXs) {
      if (_inside(x, lower)) cost += 1;
      if ((x - lower.topX).abs() < _stemTolerance) cost += 50;
    }
    return cost;
  }

  /// Finds the stems that lie on one another in the lane order chosen and moves
  /// one of each pair aside: a line's entry point on its report's card, or the
  /// place a line passes through a row. True when something moved, so the lanes
  /// should be planned again.
  bool _nudgeOverlappingStems(List<List<_Item>> channels) {
    var moved = false;
    for (final channel in channels) {
      final stems = <_Stem>[];
      for (final item in channel) {
        stems.add(_Stem(item.topX, false, item, null));
        for (final chain in item.chains) {
          stems.add(_Stem(_bottomX(chain, item.hop), true, item, chain));
        }
      }
      stems.sort((x, y) => x.x.compareTo(y.x));
      for (var i = 0; i < stems.length; i++) {
        for (
          var j = i + 1;
          j < stems.length && stems[j].x - stems[i].x < _stemTolerance;
          j++
        ) {
          final first = stems[i];
          final second = stems[j];
          if (identical(first.item, second.item) ||
              !_stemsOverlap(first, second)) {
            continue;
          }
          if (_nudge(second, first.x) || _nudge(first, second.x)) moved = true;
        }
      }
    }
    return moved;
  }

  /// Whether the drawn stems [a] and [b], on one x, share some length: a stem
  /// from the row above runs down to its lane, one to the row below from its
  /// lane; a line with no lane runs the whole gap.
  static bool _stemsOverlap(_Stem a, _Stem b) {
    if (a.isBottom == b.isBottom) return true;
    final top = a.isBottom ? b : a;
    final bottom = a.isBottom ? a : b;
    if (top.item.isStraight || bottom.item.isStraight) return true;
    return bottom.item.track < top.item.track;
  }

  /// Moves the end of [stem] a few pixels away from [other], if that can be done
  /// without leaving its card or crowding a neighbour.
  bool _nudge(_Stem stem, double other) {
    const step = 6.0;
    final chain = stem.chain;
    _LNode? dummy;
    if (stem.isBottom && chain != null) {
      final next = chain.nodes[stem.item.hop + 1];
      if (next.isDummy) dummy = next;
    } else if (!stem.isBottom) {
      final from = stem.item.chains.first.nodes[stem.item.hop];
      if (from.isDummy) dummy = from;
    }

    for (final direction
        in stem.x >= other ? const [1.0, -1.0] : const [-1.0, 1.0]) {
      final delta = direction * step;
      if (dummy != null) {
        if (_dummyCanMove(dummy, delta)) {
          dummy.a += delta;
          return true;
        }
      } else if (stem.isBottom && chain != null) {
        final card = chain.last;
        final moved = chain.targetPort + delta;
        final reach = _nodeA / 2 - 8;
        if ((moved - card.a).abs() <= reach &&
            !_chains.any(
              (c) =>
                  !identical(c, chain) &&
                  identical(c.last, card) &&
                  (c.targetPort - moved).abs() < 5,
            )) {
          chain.targetPort = moved;
          return true;
        }
      }
    }
    return false;
  }

  bool _dummyCanMove(_LNode dummy, double delta) {
    final layer = _layers[dummy.rank];
    final index = layer.indexOf(dummy);
    final moved = dummy.a + delta;
    if (index > 0) {
      final left = layer[index - 1];
      if (moved - left.a < _separation(left, dummy)) return false;
    }
    if (index + 1 < layer.length) {
      final right = layer[index + 1];
      if (right.a - moved < _separation(dummy, right)) return false;
    }
    return true;
  }

  /// Drops repeated points and the middle point of a straight run. A run that
  /// is straight but for a fraction of a pixel (a card placed half a pixel off
  /// the line above it) is made exactly straight rather than drawn with a kink.
  List<(double, double)> _simplify(List<(double, double)> points) {
    final result = <(double, double)>[];
    for (var point in points) {
      if (result.isNotEmpty) {
        final previous = result.last;
        final across = (previous.$1 - point.$1).abs();
        if (across > 0.01 &&
            across < 0.5 &&
            (previous.$2 - point.$2).abs() > 0.5) {
          point = (previous.$1, point.$2);
        }
      }
      if (result.isNotEmpty &&
          (result.last.$1 - point.$1).abs() < 0.01 &&
          (result.last.$2 - point.$2).abs() < 0.01) {
        continue;
      }
      while (result.length >= 2) {
        final a = result[result.length - 2];
        final b = result.last;
        final sameX =
            (a.$1 - b.$1).abs() < 0.01 && (b.$1 - point.$1).abs() < 0.01;
        final sameY =
            (a.$2 - b.$2).abs() < 0.01 && (b.$2 - point.$2).abs() < 0.01;
        if (!sameX && !sameY) break;
        result.removeLast();
      }
      result.add(point);
    }
    return result;
  }
}

/// The end of a stretch of line where it meets a row: where it comes down from
/// the row above ([isBottom] false) or goes down to the row below.
class _Stem {
  final double x;
  final bool isBottom;
  final _Item item;
  final _Chain? chain;

  const _Stem(this.x, this.isBottom, this.item, this.chain);
}

/// A run of cards moved together while pooling adjacent violators.
class _Block {
  final double weight;
  final double mean;
  final int count;

  const _Block(this.weight, this.mean, this.count);
}
