import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_relationship_models.dart';
import 'package:nexora/screens/businessAndCompany/utils/company_hierarchy_canvas.dart';

const _w = CompanyHierarchyLayout.cardWidth;
const _h = CompanyHierarchyLayout.cardHeight;
const _m = CompanyHierarchyLayout.margin;

List<CompanyHierarchyLink> _links(int count, {int from = 10}) => [
  for (var i = 0; i < count; i++)
    CompanyHierarchyLink(
      id: from + i,
      name: 'Company ${from + i}',
      ownershipPercentage: 10.0 + i,
    ),
];

CompanyHierarchy _hierarchy({int parents = 0, int subs = 0, int sisters = 0}) =>
    CompanyHierarchy(
      companyId: 1,
      companyName: 'Root',
      companyShortName: 'RT',
      parents: _links(parents, from: 100),
      subsidiaries: _links(subs, from: 200),
      sisters: _links(sisters, from: 300),
    );

CompanyHierarchyPlacedNode _root(CompanyHierarchyLayout layout) =>
    layout.nodes.singleWhere((n) => n.kind == CompanyHierarchyNodeKind.root);

Iterable<CompanyHierarchyPlacedNode> _of(
  CompanyHierarchyLayout layout,
  CompanyHierarchyNodeKind kind,
) => layout.nodes.where((n) => n.kind == kind);

/// The cards of one kind in the order the hierarchy listed them (by id).
List<CompanyHierarchyPlacedNode> _bySourceOrder(
  CompanyHierarchyLayout layout,
  CompanyHierarchyNodeKind kind,
) => _of(layout, kind).toList()..sort((a, b) => a.id.compareTo(b.id));

void main() {
  test('a company with nothing around it is one card in a margin', () {
    final layout = layoutCompanyHierarchy(_hierarchy());

    expect(layout.nodes, hasLength(1));
    expect(layout.edges, isEmpty);
    expect(layout.size, const Size(_w + 2 * _m, _h + 2 * _m));
    final root = _root(layout);
    expect(root.name, 'Root');
    expect(root.shortName, 'RT');
    expect(root.rect, const Rect.fromLTWH(_m, _m, _w, _h));
    expect(layout.axisX, root.rect.center.dx);
  });

  test('parents sit above the root and subsidiaries below it', () {
    final layout = layoutCompanyHierarchy(_hierarchy(parents: 2, subs: 3));
    final root = _root(layout);

    for (final parent in _of(layout, CompanyHierarchyNodeKind.parent)) {
      expect(parent.rect.bottom, lessThan(root.rect.top));
    }
    for (final sub in _of(layout, CompanyHierarchyNodeKind.subsidiary)) {
      expect(sub.rect.top, greaterThan(root.rect.bottom));
    }
    expect(_of(layout, CompanyHierarchyNodeKind.parent), hasLength(2));
    expect(_of(layout, CompanyHierarchyNodeKind.subsidiary), hasLength(3));
  });

  test('every row is centred on the root', () {
    final layout = layoutCompanyHierarchy(_hierarchy(parents: 2, subs: 3));

    double middle(Iterable<CompanyHierarchyPlacedNode> nodes) =>
        (nodes.map((n) => n.rect.left).reduce((a, b) => a < b ? a : b) +
            nodes.map((n) => n.rect.right).reduce((a, b) => a > b ? a : b)) /
        2;

    expect(
      middle(_of(layout, CompanyHierarchyNodeKind.parent)),
      closeTo(layout.axisX, 0.001),
    );
    expect(
      middle(_of(layout, CompanyHierarchyNodeKind.subsidiary)),
      closeTo(layout.axisX, 0.001),
    );
  });

  test('sister concerns alternate to the right and the left of the root', () {
    final layout = layoutCompanyHierarchy(_hierarchy(sisters: 3));
    final root = _root(layout);
    final sisters = _bySourceOrder(layout, CompanyHierarchyNodeKind.sister);

    expect(sisters, hasLength(3));
    // In the root's row.
    for (final sister in sisters) {
      expect(sister.rect.top, root.rect.top);
    }
    // The first is to the right, the second to the left, the third beyond the
    // first.
    expect(sisters[0].rect.left, greaterThan(root.rect.right));
    expect(sisters[1].rect.right, lessThan(root.rect.left));
    expect(sisters[2].rect.left, greaterThan(sisters[0].rect.right));
  });

  test('a dashed line ties the sister row together, behind the cards', () {
    final layout = layoutCompanyHierarchy(_hierarchy(sisters: 2));
    final root = _root(layout);
    final dashed = layout.edges.where((e) => e.dashed).single;

    expect(dashed.points, hasLength(2));
    expect(dashed.points.first.dy, root.rect.center.dy);
    expect(dashed.points.last.dy, root.rect.center.dy);
    final sisters = _bySourceOrder(layout, CompanyHierarchyNodeKind.sister);
    expect(dashed.points.first.dx, sisters[1].rect.center.dx);
    expect(dashed.points.last.dx, sisters[0].rect.center.dx);
  });

  test('without sister concerns there is no dashed line', () {
    final layout = layoutCompanyHierarchy(_hierarchy(parents: 1, subs: 1));
    expect(layout.edges.where((e) => e.dashed), isEmpty);
  });

  test('a line joins each holder to the root and the root to each held '
      'company, border to border', () {
    final layout = layoutCompanyHierarchy(_hierarchy(parents: 2, subs: 2));
    final root = _root(layout);
    final solid = layout.edges.where((e) => !e.dashed).toList();
    expect(solid, hasLength(4));

    for (final parent in _of(layout, CompanyHierarchyNodeKind.parent)) {
      final edge = solid.singleWhere(
        (e) =>
            e.points.first.dx == parent.rect.center.dx &&
            e.points.first.dy == parent.rect.bottom,
      );
      expect(edge.points.last, Offset(layout.axisX, root.rect.top));
    }
    for (final sub in _of(layout, CompanyHierarchyNodeKind.subsidiary)) {
      final edge = solid.singleWhere(
        (e) => e.points.last == Offset(sub.rect.center.dx, sub.rect.top),
      );
      expect(edge.points.first, Offset(layout.axisX, root.rect.bottom));
    }
  });

  test('stakes and names are carried to the cards', () {
    final layout = layoutCompanyHierarchy(_hierarchy(parents: 1, subs: 1));

    final parent = _of(layout, CompanyHierarchyNodeKind.parent).single;
    expect(parent.id, 100);
    expect(parent.name, 'Company 100');
    expect(parent.ownershipPercentage, 10);
    final sub = _of(layout, CompanyHierarchyNodeKind.subsidiary).single;
    expect(sub.id, 200);
    expect(_root(layout).ownershipPercentage, isNull);
  });

  test('no two cards overlap and all of them lie inside the drawing', () {
    for (var parents = 0; parents <= 4; parents++) {
      for (var subs = 0; subs <= 5; subs++) {
        for (var sisters = 0; sisters <= 4; sisters++) {
          final layout = layoutCompanyHierarchy(
            _hierarchy(parents: parents, subs: subs, sisters: sisters),
          );
          final bounds = Offset.zero & layout.size;
          final nodes = layout.nodes;
          expect(nodes, hasLength(1 + parents + subs + sisters));
          for (var i = 0; i < nodes.length; i++) {
            expect(
              bounds.contains(nodes[i].rect.topLeft) &&
                  bounds.contains(nodes[i].rect.bottomRight),
              isTrue,
              reason: '$parents/$subs/$sisters: card $i outside $bounds',
            );
            for (var j = i + 1; j < nodes.length; j++) {
              expect(
                nodes[i].rect.overlaps(nodes[j].rect),
                isFalse,
                reason: '$parents/$subs/$sisters: cards $i and $j overlap',
              );
            }
          }
        }
      }
    }
  });

  test('the drawing is as wide as its widest row', () {
    final wide = layoutCompanyHierarchy(_hierarchy(subs: 5));
    final narrow = layoutCompanyHierarchy(_hierarchy(subs: 1));
    expect(wide.size.width, greaterThan(narrow.size.width));
    expect(
      wide.size.width,
      closeTo(5 * _w + 4 * CompanyHierarchyLayout.gapX + 2 * _m, 0.001),
    );
  });

  test('without parents the root is at the top; without subsidiaries the '
      'drawing ends at it', () {
    final bare = layoutCompanyHierarchy(_hierarchy());
    expect(_root(bare).rect.top, _m);

    final withSubs = layoutCompanyHierarchy(_hierarchy(subs: 1));
    expect(withSubs.size.height, greaterThan(bare.size.height));
    final withParents = layoutCompanyHierarchy(_hierarchy(parents: 1));
    expect(_root(withParents).rect.top, greaterThan(_m));
  });

  test('a dash path is shorter than its source and has gaps', () {
    final source = Path()
      ..moveTo(0, 0)
      ..lineTo(100, 0);
    final dashed = dashPath(source, 8, 5);

    final length = dashed.computeMetrics().fold<double>(
      0,
      (sum, m) => sum + m.length,
    );
    expect(length, lessThan(100));
    expect(length, greaterThan(40));
    expect(dashed.computeMetrics().length, greaterThan(5));
  });
}
