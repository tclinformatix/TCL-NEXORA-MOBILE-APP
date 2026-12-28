import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/cards/standard_list_card.dart';
import 'package:nexora/widgets/general/chips.dart';

Future<void> _pump(WidgetTester tester, StandardListCard card) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: card)));

void main() {
  group('StandardListCard', () {
    testWidgets('puts the title top left and the status top right', (
      tester,
    ) async {
      await _pump(
        tester,
        const StandardListCard(
          title: 'Delivery Truck',
          status: (label: 'Active', color: Colors.teal),
        ),
      );

      final title = tester.getTopLeft(find.text('Delivery Truck'));
      final status = tester.getTopRight(find.byType(SolidColorChip));
      expect(title.dx, lessThan(status.dx));
      expect((title.dy - status.dy).abs(), lessThan(12));
      expect(find.byType(GenericChip), findsNothing);
    });

    testWidgets('puts a tag top left with the title under it', (tester) async {
      await _pump(
        tester,
        const StandardListCard(
          tag: GenericChip(label: 'VEH-0001', color: Colors.indigo),
          title: 'Delivery Truck',
          subtitle: 'Vehicles · Trucks',
          status: (label: 'Active', color: Colors.teal),
        ),
      );

      final tag = tester.getTopLeft(find.text('VEH-0001'));
      final title = tester.getTopLeft(find.text('Delivery Truck'));
      final subtitle = tester.getTopLeft(find.text('Vehicles · Trucks'));
      expect(title.dy, greaterThan(tag.dy));
      expect(subtitle.dy, greaterThan(title.dy));
    });

    testWidgets('shows details and a footer only when it has them', (
      tester,
    ) async {
      await _pump(tester, const StandardListCard(title: 'Plain'));
      expect(find.byType(DecoratedBox), findsNothing);
      expect(find.textContaining('Created'), findsNothing);

      await _pump(
        tester,
        const StandardListCard(
          title: 'Full',
          details: [
            CardDetail('Qty', '2'),
            CardDetail('Due', '4,000', valueColor: Colors.red),
          ],
          footer: 'Created 10 Dec 2026',
          footerChips: [GenericChip(label: 'Flag', color: Colors.orange)],
        ),
      );
      expect(find.text('Qty: 2', findRichText: true), findsOneWidget);
      expect(find.text('Due: 4,000', findRichText: true), findsOneWidget);
      expect(find.text('Created 10 Dec 2026'), findsOneWidget);
      expect(find.text('Flag'), findsOneWidget);
    });

    testWidgets('does not overflow with a long date and several chips', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _pump(
        tester,
        const StandardListCard(
          title: 'Narrow',
          footer: 'Created 10 Dec 2026, 3:30 PM',
          footerChips: [
            GenericChip(label: 'Raised for PO', color: Colors.indigo),
            GenericChip(label: 'Partly Fulfilled', color: Colors.teal),
          ],
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('taps through', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        StandardListCard(title: 'Tap me', onTap: () => taps++),
      );
      await tester.tap(find.text('Tap me'));
      expect(taps, 1);
    });
  });
}
