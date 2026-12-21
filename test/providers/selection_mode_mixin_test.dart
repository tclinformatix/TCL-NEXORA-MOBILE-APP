import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/selection_mode_mixin.dart';

class _Selection extends ChangeNotifier with SelectionModeMixin<int> {}

typedef _Row = ({int id, bool ok});

void main() {
  final rows = <_Row>[for (var i = 1; i <= 6; i++) (id: i, ok: i != 4)];
  int idOf(_Row r) => r.id;

  late _Selection s;
  setUp(() => s = _Selection());

  test('ranges from the row that started selection mode', () {
    s.enterSelectionMode(2);
    s.selectRangeTo(rows, rows[4], idOf: idOf);
    expect(s.selectedIds, {2, 3, 4, 5});
  });

  test('ranges from the last row toggled, either direction', () {
    s.enterSelectionMode();
    s.toggleSelection(5);
    s.selectRangeTo(rows, rows[1], idOf: idOf);
    expect(s.selectedIds, {2, 3, 4, 5});
  });

  test('skips rows that cannot be selected and keeps ticked rows ticked', () {
    s.enterSelectionMode(1);
    s.toggleSelection(3);
    s.toggleSelection(1); // anchor is now 1, and it is unticked
    s.selectRangeTo(rows, rows[5], idOf: idOf, isSelectable: (r) => r.ok);
    expect(s.selectedIds, {1, 2, 3, 5, 6});
  });

  test('the anchor stays put, so a second Shift-click re-ranges from it', () {
    s.enterSelectionMode(3);
    s.selectRangeTo(rows, rows[5], idOf: idOf);
    expect(s.rangeAnchor, 3);
    s.selectRangeTo(rows, rows[0], idOf: idOf);
    expect(s.selectedIds, {1, 2, 3, 4, 5, 6});
    expect(s.rangeAnchor, 3);
  });

  test('uses the per-row select and the anchor survives it', () {
    final picked = <int>[];
    s.enterSelectionMode(1);
    s.selectRangeTo(
      rows,
      rows[2],
      idOf: idOf,
      select: (r) {
        picked.add(r.id);
        s.toggleSelection(r.id); // moves the anchor, as providers' methods do
      },
    );
    expect(picked, [2, 3]);
    expect(s.selectedIds, {1, 2, 3});
    expect(s.rangeAnchor, 1);
  });

  test('with no anchor in the list only the target is ticked and anchors', () {
    s.enterSelectionMode(99);
    s.deselectAll();
    s.selectRangeTo(rows, rows[3], idOf: idOf);
    expect(s.selectedIds, {4});
    expect(s.rangeAnchor, 4);
  });

  test('a target not in the list does nothing', () {
    s.enterSelectionMode(1);
    s.selectRangeTo(rows, (id: 42, ok: true), idOf: idOf);
    expect(s.selectedIds, {1});
  });

  test('leaving selection mode forgets the anchor', () {
    s.enterSelectionMode(2);
    s.exitSelectionMode();
    expect(s.rangeAnchor, isNull);
    s.enterSelectionMode(3);
    s.resetSelectionMode();
    expect(s.rangeAnchor, isNull);
  });
}
