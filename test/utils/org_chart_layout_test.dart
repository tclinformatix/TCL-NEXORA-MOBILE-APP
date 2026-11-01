import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/employee/employee_hierarchy_models.dart';
import 'package:nexora/screens/employees/utils/org_chart_layout.dart';

HierarchyGraphNode node(String id) =>
    HierarchyGraphNode(id: id, name: 'Person $id');

HierarchyGraphEdge edge(String from, String to, {bool primary = true}) =>
    HierarchyGraphEdge(
      id: '$from->$to',
      source: from,
      target: to,
      isPrimary: primary,
    );

/// A segment of a route.
typedef Segment = (Offset, Offset);

List<Segment> segmentsOf(OrgChartRoute route) => [
  for (var i = 0; i + 1 < route.points.length; i++)
    (route.points[i], route.points[i + 1]),
];

bool isHorizontal(Segment s) => (s.$1.dy - s.$2.dy).abs() < 0.01;
bool isVertical(Segment s) => (s.$1.dx - s.$2.dx).abs() < 0.01;

/// Whether [s] runs through the inside of [inner].
bool _passesThrough(Segment s, Rect inner) {
  if (isVertical(s)) {
    final x = s.$1.dx;
    if (x <= inner.left || x >= inner.right) return false;
    final lo = math.min(s.$1.dy, s.$2.dy);
    final hi = math.max(s.$1.dy, s.$2.dy);
    return lo < inner.bottom && hi > inner.top;
  }
  final y = s.$1.dy;
  if (y <= inner.top || y >= inner.bottom) return false;
  final lo = math.min(s.$1.dx, s.$2.dx);
  final hi = math.max(s.$1.dx, s.$2.dx);
  return lo < inner.right && hi > inner.left;
}

/// Length two collinear segments share.
double sharedLength(Segment x, Segment y) {
  if (isHorizontal(x) && isHorizontal(y)) {
    if ((x.$1.dy - y.$1.dy).abs() > 0.5) return 0;
    final lo = math.max(math.min(x.$1.dx, x.$2.dx), math.min(y.$1.dx, y.$2.dx));
    final hi = math.min(math.max(x.$1.dx, x.$2.dx), math.max(y.$1.dx, y.$2.dx));
    return math.max(0, hi - lo);
  }
  if (isVertical(x) && isVertical(y)) {
    if ((x.$1.dx - y.$1.dx).abs() > 0.5) return 0;
    final lo = math.max(math.min(x.$1.dy, x.$2.dy), math.min(y.$1.dy, y.$2.dy));
    final hi = math.min(math.max(x.$1.dy, x.$2.dy), math.max(y.$1.dy, y.$2.dy));
    return math.max(0, hi - lo);
  }
  return 0;
}

/// The checks every layout must pass, whatever the graph.
void expectCleanLayout(
  OrgChartLayout layout,
  List<HierarchyGraphNode> nodes,
  List<HierarchyGraphEdge> edges, {
  required bool horizontal,
}) {
  // Every card has a place and no two cards overlap.
  expect(layout.nodeRects.keys.toSet(), nodes.map((n) => n.id).toSet());
  final rects = layout.nodeRects.entries.toList();
  for (var i = 0; i < rects.length; i++) {
    for (var j = i + 1; j < rects.length; j++) {
      expect(
        rects[i].value.deflate(1).overlaps(rects[j].value.deflate(1)),
        isFalse,
        reason: '${rects[i].key} overlaps ${rects[j].key}',
      );
    }
    expect(rects[i].value.left, greaterThanOrEqualTo(0));
    expect(rects[i].value.top, greaterThanOrEqualTo(0));
    expect(rects[i].value.right, lessThanOrEqualTo(layout.size.width));
    expect(rects[i].value.bottom, lessThanOrEqualTo(layout.size.height));
  }

  expect(layout.routes.length, edges.length);
  for (final route in layout.routes) {
    final points = route.points;
    final reason = 'route ${route.edge.id}';
    expect(points.length, greaterThanOrEqualTo(2), reason: reason);

    // Straight, axis-aligned runs only.
    for (final segment in segmentsOf(route)) {
      expect(
        isHorizontal(segment) || isVertical(segment),
        isTrue,
        reason: reason,
      );
    }

    // From the manager's border to the report's border, in the flow direction.
    final from = layout.nodeRects[route.edge.source]!;
    final to = layout.nodeRects[route.edge.target]!;
    final start = points.first;
    final end = points.last;
    if (horizontal) {
      expect(start.dx, closeTo(from.right, 0.01), reason: reason);
      expect(end.dx, closeTo(to.left, 0.01), reason: reason);
      expect(start.dy, inInclusiveRange(from.top, from.bottom), reason: reason);
      expect(end.dy, inInclusiveRange(to.top, to.bottom), reason: reason);
    } else {
      expect(start.dy, closeTo(from.bottom, 0.01), reason: reason);
      expect(end.dy, closeTo(to.top, 0.01), reason: reason);
      expect(start.dx, inInclusiveRange(from.left, from.right), reason: reason);
      expect(end.dx, inInclusiveRange(to.left, to.right), reason: reason);
    }

    // Never through a card.
    for (final entry in layout.nodeRects.entries) {
      for (final segment in segmentsOf(route)) {
        expect(
          _passesThrough(segment, entry.value.deflate(1)),
          isFalse,
          reason: '$reason runs through ${entry.key}',
        );
      }
    }
  }

  // Lines of different managers never run along each other.
  final routes = layout.routes;
  for (var i = 0; i < routes.length; i++) {
    for (var j = i + 1; j < routes.length; j++) {
      if (routes[i].busId == routes[j].busId) continue;
      for (final x in segmentsOf(routes[i])) {
        for (final y in segmentsOf(routes[j])) {
          expect(
            sharedLength(x, y),
            lessThan(1),
            reason:
                '${routes[i].edge.id} and ${routes[j].edge.id} run along each other',
          );
        }
      }
    }
  }
}

OrgChartLayout run(
  List<HierarchyGraphNode> nodes,
  List<HierarchyGraphEdge> edges, {
  bool horizontal = false,
}) {
  final layout = layoutOrgChart(
    nodes: nodes,
    edges: edges,
    orientation: horizontal
        ? HierarchyChartOrientation.horizontal
        : HierarchyChartOrientation.vertical,
  );
  expectCleanLayout(layout, nodes, edges, horizontal: horizontal);
  return layout;
}

void main() {
  group('layoutOrgChart', () {
    test('an empty graph lays out nothing', () {
      final layout = layoutOrgChart(nodes: const [], edges: const []);
      expect(layout.nodeRects, isEmpty);
      expect(layout.routes, isEmpty);
    });

    test('a lone employee is a single card', () {
      final nodes = [node('A')];
      final layout = run(nodes, const []);
      expect(layout.nodeRects['A'], isNotNull);
    });

    test('managers sit above their reports and a team shares one trunk', () {
      final nodes = [
        for (final id in ['A', 'B', 'C', 'D']) node(id),
      ];
      final edges = [edge('A', 'B'), edge('A', 'C'), edge('A', 'D')];
      final layout = run(nodes, edges);
      final a = layout.nodeRects['A']!;
      for (final id in ['B', 'C', 'D']) {
        expect(layout.nodeRects[id]!.top, greaterThan(a.bottom));
      }
      // One manager, one style: one bus, so the lines can overlap on the trunk.
      expect(layout.routes.map((r) => r.busId).toSet().length, 1);
      // The manager is centred over the team.
      final reports = [
        'B',
        'C',
        'D',
      ].map((id) => layout.nodeRects[id]!).toList();
      final middle = (reports.first.center.dx + reports.last.center.dx) / 2;
      expect(a.center.dx, closeTo(middle, 1));
    });

    test('a horizontal chart grows to the right', () {
      final nodes = [
        for (final id in ['A', 'B', 'C']) node(id),
      ];
      final edges = [edge('A', 'B'), edge('A', 'C')];
      final layout = run(nodes, edges, horizontal: true);
      expect(
        layout.nodeRects['B']!.left,
        greaterThan(layout.nodeRects['A']!.right),
      );
    });

    test('the web\'s overlap: a line from one top manager no longer lies on '
        'another top manager\'s line', () {
      // Two top managers; D reports to both. On the web the A→C line and the
      // B→D line share one horizontal run.
      final nodes = [
        for (final id in ['A', 'B', 'C', 'D', 'E']) node(id),
      ];
      final edges = [
        edge('A', 'C'),
        edge('A', 'D'),
        edge('B', 'D', primary: false),
        edge('B', 'E'),
      ];
      final layout = run(nodes, edges);

      // The two buses that cross the same gap use different lanes.
      double? laneOf(String edgeId) {
        final route = layout.routes.firstWhere((r) => r.edge.id == edgeId);
        for (final s in segmentsOf(route)) {
          if (isHorizontal(s) && (s.$1.dx - s.$2.dx).abs() > 1) return s.$1.dy;
        }
        return null;
      }

      final ac = laneOf('A->C');
      final be = laneOf('B->E');
      if (ac != null && be != null) {
        final acRoute = layout.routes.firstWhere((r) => r.edge.id == 'A->C');
        final beRoute = layout.routes.firstWhere((r) => r.edge.id == 'B->E');
        final acSpan = [
          for (final s in segmentsOf(acRoute))
            if (isHorizontal(s)) (s.$1.dx, s.$2.dx),
        ];
        final beSpan = [
          for (final s in segmentsOf(beRoute))
            if (isHorizontal(s)) (s.$1.dx, s.$2.dx),
        ];
        final overlapInX = acSpan.any(
          (x) => beSpan.any(
            (y) =>
                math.min(x.$1, x.$2) < math.max(y.$1, y.$2) &&
                math.min(y.$1, y.$2) < math.max(x.$1, x.$2),
          ),
        );
        if (overlapInX) expect((ac - be).abs(), greaterThan(5));
      }
    });

    test(
      'an employee with several managers gets a separate entry for each',
      () {
        final nodes = [
          for (final id in ['M1', 'M2', 'M3', 'E']) node(id),
        ];
        final edges = [
          edge('M1', 'E'),
          edge('M2', 'E', primary: false),
          edge('M3', 'E', primary: false),
        ];
        final layout = run(nodes, edges);
        final entries = layout.routes.map((r) => r.points.last.dx).toList();
        expect(entries.toSet().length, 3);
      },
    );

    test('a line that skips a row goes around the cards in between', () {
      final nodes = [
        for (final id in ['A', 'B', 'C', 'D']) node(id),
      ];
      final edges = [
        edge('A', 'B'),
        edge('B', 'C'),
        edge('C', 'D'),
        edge('A', 'D', primary: false),
      ];
      final layout = run(nodes, edges);
      expect(
        layout.nodeRects['D']!.top,
        greaterThan(layout.nodeRects['C']!.bottom),
      );
    });

    test('a manager with both kinds of line leaves from two points', () {
      final nodes = [
        for (final id in ['A', 'B', 'C']) node(id),
      ];
      final edges = [edge('A', 'B'), edge('A', 'C', primary: false)];
      final layout = run(nodes, edges);
      final starts = layout.routes.map((r) => r.points.first.dx).toSet();
      expect(starts.length, 2);
    });

    test('a loop in the data still lays out', () {
      final nodes = [node('A'), node('B'), node('C')];
      final edges = [edge('A', 'B'), edge('B', 'C'), edge('C', 'A')];
      for (final horizontal in [false, true]) {
        final layout = layoutOrgChart(
          nodes: nodes,
          edges: edges,
          orientation: horizontal
              ? HierarchyChartOrientation.horizontal
              : HierarchyChartOrientation.vertical,
        );
        expect(layout.nodeRects.length, 3);
        expect(layout.routes.length, 3);
      }
    });

    test('lines to people who are not on the chart are ignored', () {
      final nodes = [node('A'), node('B')];
      final layout = layoutOrgChart(
        nodes: nodes,
        edges: [edge('A', 'B'), edge('A', 'GONE'), edge('A', 'A')],
      );
      expect(layout.routes.length, 1);
    });

    for (final horizontal in [false, true]) {
      test('random reporting structures lay out cleanly '
          '(${horizontal ? 'horizontal' : 'vertical'})', () {
        for (var seed = 1; seed <= 150; seed++) {
          final random = math.Random(seed);
          final count = 4 + random.nextInt(36);
          final ids = [for (var i = 0; i < count; i++) 'N$i'];
          final edges = <HierarchyGraphEdge>[];
          final seen = <String>{};
          for (var i = 1; i < count; i++) {
            // Everyone has a manager earlier in the list; some have more.
            final managers =
                1 + (random.nextInt(5) == 0 ? random.nextInt(3) : 0);
            for (var k = 0; k < managers; k++) {
              final from = random.nextInt(i);
              if (seen.add('$from>$i')) {
                edges.add(edge(ids[from], ids[i], primary: k == 0));
              }
            }
          }
          run([for (final id in ids) node(id)], edges, horizontal: horizontal);
        }
      });
    }

    test('a large company lays out quickly', () {
      final random = math.Random(7);
      final ids = [for (var i = 0; i < 600; i++) 'E$i'];
      final edges = [
        for (var i = 1; i < ids.length; i++)
          edge(ids[random.nextInt(math.min(i, 1 + i ~/ 6))], ids[i]),
      ];
      final stopwatch = Stopwatch()..start();
      final layout = layoutOrgChart(
        nodes: [for (final id in ids) node(id)],
        edges: edges,
      );
      stopwatch.stop();
      expect(layout.nodeRects.length, 600);
      expect(stopwatch.elapsedMilliseconds, lessThan(5000));
    });
  });

  group('visibleOrgGraph', () {
    final graph = HierarchyGraph(
      nodes: [
        for (final id in ['A', 'B', 'C', 'D', 'X']) node(id),
      ],
      edges: [edge('A', 'B'), edge('B', 'C'), edge('B', 'D'), edge('A', 'X')],
    );

    test('nothing collapsed shows everything', () {
      final visible = visibleOrgGraph(graph, const {});
      expect(visible.nodes.length, 5);
      expect(visible.edges.length, 4);
    });

    test('collapsing a manager hides their branch and counts it', () {
      final visible = visibleOrgGraph(graph, {'B'});
      expect(visible.nodes.map((n) => n.id), ['A', 'B', 'X']);
      expect(visible.edges.map((e) => e.id), ['A->B', 'A->X']);
      expect(visible.hiddenCounts['B'], 2);
    });

    test('a report shared with an expanded manager stays', () {
      final shared = HierarchyGraph(
        nodes: [
          for (final id in ['A', 'B', 'C']) node(id),
        ],
        edges: [edge('A', 'B'), edge('A', 'C'), edge('B', 'C')],
      );
      final visible = visibleOrgGraph(shared, {'B'});
      expect(visible.nodes.map((n) => n.id), containsAll(['A', 'B', 'C']));
    });
  });
}
