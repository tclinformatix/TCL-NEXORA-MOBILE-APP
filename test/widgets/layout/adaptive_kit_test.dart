import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/layout/adaptive_card_grid.dart';
import 'package:nexora/widgets/layout/horizontal_table_scroll.dart';
import 'package:nexora/widgets/layout/responsive_chart_row.dart';

import '../../helpers/form_factors.dart';

Future<void> _pump(WidgetTester tester, FormFactor size, Widget body) async {
  size.apply(tester);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: body)));
  await tester.pumpAndSettle();
}

Widget _card(int i, {double height = 80}) =>
    SizedBox(key: ValueKey('card$i'), height: height, child: Card(child: Text('Card $i')));

/// Columns as SliverGridDelegateWithMaxCrossAxisExtent counts them in [width]
/// (440 cards, 12 gap).
int _expectedColumns(double width) => ((width + 12) / 452).ceil();

void main() {
  group('AdaptiveCardGrid', () {
    test('counts columns like the max-extent grid delegate', () {
      expect(AdaptiveCardGrid.columnsFor(390), 1);
      expect(AdaptiveCardGrid.columnsFor(420), 1);
      expect(AdaptiveCardGrid.columnsFor(440), 1);
      expect(AdaptiveCardGrid.columnsFor(800), 2);
      expect(AdaptiveCardGrid.columnsFor(1280), 3);
    });

    for (final size in FormFactor.values) {
      testWidgets('${size.name}: as many columns as fit, every card built once', (tester) async {
        await _pump(
          tester,
          size,
          CustomScrollView(slivers: [
            AdaptiveCardGrid(itemCount: 7, itemBuilder: (_, i) => _card(i, height: 60.0 + i * 5)),
          ]),
        );
        final columns = _expectedColumns(size.size.width);
        final top = tester.getTopLeft(find.byKey(const ValueKey('card0'))).dy;
        var inFirstRow = 0;
        for (var i = 0; i < 7; i++) {
          final card = find.byKey(ValueKey('card$i'));
          if (card.evaluate().isEmpty) continue;
          expect(card, findsOneWidget);
          if (tester.getTopLeft(card).dy == top) inFirstRow++;
        }
        expect(inFirstRow, columns.clamp(1, 7));
        if (columns > 1) {
          expect(tester.getSize(find.byKey(const ValueKey('card0'))).width,
              lessThanOrEqualTo(kCardMaxWidth));
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a short last row keeps its cards their column width', (tester) async {
      await _pump(
        tester,
        FormFactor.desktop,
        CustomScrollView(slivers: [AdaptiveCardGrid(itemCount: 4, itemBuilder: (_, i) => _card(i))]),
      );
      expect(tester.getSize(find.byKey(const ValueKey('card3'))).width,
          tester.getSize(find.byKey(const ValueKey('card0'))).width);
    });
  });

  group('ResponsiveChartRow', () {
    test('columns by the width it gets', () {
      expect(ResponsiveChartRow.columnsFor(390), 1);
      expect(ResponsiveChartRow.columnsFor(736), 2);
      expect(ResponsiveChartRow.columnsFor(1400), 2);
      expect(ResponsiveChartRow.columnsFor(1400, maxColumns: 3), 3);
      expect(ResponsiveChartRow.columnsFor(100, maxColumns: 3), 1);
    });

    for (final size in FormFactor.values) {
      testWidgets('${size.name}: side by side when two fit, stacked when not', (tester) async {
        await _pump(
          tester,
          size,
          ResponsiveChartRow(children: [
            for (var i = 0; i < 2; i++)
              AdaptiveChartBox(child: ColoredBox(key: ValueKey('chart$i'), color: Colors.black)),
          ]),
        );
        final a = tester.getRect(find.byKey(const ValueKey('chart0')));
        final b = tester.getRect(find.byKey(const ValueKey('chart1')));
        final sideBySide = size.size.width >= 736;
        expect(a.top == b.top, sideBySide);
        expect(a.height, chartHeightFor(a.width));
        expect(a.height, inInclusiveRange(220, 380));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('HorizontalTableScroll', () {
    for (final size in FormFactor.values) {
      testWidgets('${size.name}: a wide table scrolls with its scrollbar showing', (tester) async {
        await _pump(
          tester,
          size,
          const Align(
            alignment: Alignment.topLeft,
            child: HorizontalTableScroll(child: SizedBox(width: 2400, height: 100, child: Text('table'))),
          ),
        );
        final scrollbar = tester.widget<Scrollbar>(find.byType(Scrollbar));
        expect(scrollbar.thumbVisibility, isTrue);
        expect(scrollbar.scrollbarOrientation, ScrollbarOrientation.bottom);
        final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
        expect(position.maxScrollExtent, 2400 - size.size.width);
        await tester.dragFrom(const Offset(100, 50), const Offset(-300, 0));
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(0));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('AppSheetScrollView', () {
    Widget form() => AppSheetScrollView(slivers: [
          ModalHeaderSliverAppBar(icon: Icons.edit, title: 'Short form', onClose: () {}),
          const SliverToBoxAdapter(child: SizedBox(height: 120, child: Text('fields'))),
        ]);

    for (final size in FormFactor.values) {
      testWidgets('${size.name}: a short form is as tall as its fields in a dialog', (tester) async {
        size.apply(tester);
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAppSheet<void>(context: context, builder: (_) => form()),
                child: const Text('open'),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final height = tester.getSize(find.byType(AppSheetScrollView)).height;
        if (size == FormFactor.phone) {
          // A sheet: scroll-controlled, it may take the height it is given.
          expect(height, greaterThan(0));
        } else {
          expect(height, lessThan(size.size.height * 0.5));
          expect(height, greaterThanOrEqualTo(120 + kToolbarHeight));
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
