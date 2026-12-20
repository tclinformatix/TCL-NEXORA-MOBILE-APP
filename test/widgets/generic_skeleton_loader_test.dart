import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:shimmer/shimmer.dart';

void main() {
  testWidgets('one shimmer runs over all the cards', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GenericSkeletonLoader(itemCount: 4, itemHeight: 80),
        ),
      ),
    );
    expect(find.byType(Shimmer), findsOneWidget);
    final cards = find.descendant(
      of: find.byType(GenericSkeletonLoader),
      matching: find.byType(Container),
    );
    expect(cards, findsNWidgets(4));
    expect(tester.getSize(cards.first).width, 800);
  });
}
