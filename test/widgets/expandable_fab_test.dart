import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';

/// How far the first button, which fans out leftwards, sits from where it
/// started once [count] buttons are open.
Future<double> _travel(
  WidgetTester tester,
  int count, {
  double? distance,
}) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        floatingActionButton: ExpandableFab(
          distance: distance,
          children: [
            for (var i = 0; i < count; i++)
              ActionButton(onPressed: () {}, icon: Icons.add, tooltip: 'a$i'),
          ],
        ),
      ),
    ),
  );
  final closed = tester.getCenter(find.byTooltip('a0')).dx;
  await tester.tap(find.byTooltip('Open Actions'));
  await tester.pumpAndSettle();
  return closed - tester.getCenter(find.byTooltip('a0')).dx;
}

void main() {
  test('the distance grows with the buttons, from 50 up to 120', () {
    final distances = [
      for (var count = 1; count <= 8; count++) ExpandableFab.distanceFor(count),
    ];

    expect(distances.first, ExpandableFab.minDistance);
    expect(distances.last, ExpandableFab.maxDistance);
    for (var i = 1; i < distances.length; i++) {
      expect(distances[i], greaterThanOrEqualTo(distances[i - 1]));
    }
  });

  testWidgets('the buttons fan out as far as their number calls for', (
    tester,
  ) async {
    expect(await _travel(tester, 2), closeTo(55, 0.5));
    expect(await _travel(tester, 4), closeTo(95, 0.5));
  });

  testWidgets('up to five buttons stay clear of each other and of close', (
    tester,
  ) async {
    for (var count = 2; count <= 5; count++) {
      await _travel(tester, count);
      final buttons = [
        for (var i = 0; i < count; i++) tester.getRect(find.byTooltip('a$i')),
      ];
      final close = tester.getRect(
        find.descendant(
          of: find.byTooltip('Collapse Actions'),
          matching: find.byType(Material),
        ),
      );
      final circles = [...buttons, close];
      for (var i = 0; i < circles.length; i++) {
        for (var j = i + 1; j < circles.length; j++) {
          expect(
            (circles[i].center - circles[j].center).distance,
            greaterThan((circles[i].width + circles[j].width) / 2),
            reason: '$count buttons: circles $i and $j overlap',
          );
        }
      }
    }
  });

  testWidgets('a given distance wins', (tester) async {
    expect(await _travel(tester, 2, distance: 150), closeTo(150, 0.5));
  });
}
