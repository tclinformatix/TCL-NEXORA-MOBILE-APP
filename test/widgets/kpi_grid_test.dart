import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/widgets/general/kpi_grid.dart';

const _labels = ['Net Payroll', 'Paid', 'Ready to Pay', 'On Hold', 'Extra'];

Future<void> _pump(
  WidgetTester tester, {
  required double pixelRatio,
  double width = 420,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 2400) * pixelRatio;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 2400),
          devicePixelRatio: pixelRatio,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: SingleChildScrollView(
            child: KpiGrid(
              tiles: [
                for (final label in _labels)
                  AnalyticsKpiTile(
                    icon: Icons.payments_outlined,
                    label: label,
                    value: '৳1,250,000.00',
                    detail: '25 in full · 3 in part',
                    color: Colors.blue,
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  for (final pixelRatio in [1.0, 1.5, 2.875]) {
    for (final width in [420.0, 1100.0]) {
      for (final textScale in [1.0, 1.6]) {
        testWidgets('every figure is inside its tile at ${pixelRatio}x, '
            '$width wide, text ${textScale}x', (tester) async {
          await _pump(
            tester,
            pixelRatio: pixelRatio,
            width: width,
            textScale: textScale,
          );

          // An overflow would be reported here.
          expect(tester.takeException(), isNull);
          for (final tile in find.byType(AnalyticsKpiTile).evaluate()) {
            final finder = find.byWidget(tile.widget);
            final box = tester.getRect(finder);
            expect(box.width, lessThan(210));
            final texts = find.descendant(
              of: finder,
              matching: find.byType(Text),
            );
            expect(texts, findsNWidgets(3));
            for (var i = 0; i < 3; i++) {
              final text = tester.getRect(texts.at(i));
              expect(text.bottom, lessThanOrEqualTo(box.bottom));
              expect(text.top, greaterThanOrEqualTo(box.top));
            }
          }
        });
      }
    }
  }

  testWidgets('the pixel ratio does not change the layout', (tester) async {
    await _pump(tester, pixelRatio: 1);
    final desktop = tester.getSize(find.byType(KpiGrid));
    await _pump(tester, pixelRatio: 2.875);
    expect(tester.getSize(find.byType(KpiGrid)).height, desktop.height);
  });

  testWidgets(
    'tiles in a row are equal, and a short last row keeps its width',
    (tester) async {
      await _pump(tester, pixelRatio: 1);
      final sizes = [
        for (var i = 0; i < _labels.length; i++)
          tester.getSize(find.byType(AnalyticsKpiTile).at(i)),
      ];
      expect(sizes[0], sizes[1]);
      expect(sizes.last.width, closeTo(sizes.first.width, 0.01));
    },
  );
}
