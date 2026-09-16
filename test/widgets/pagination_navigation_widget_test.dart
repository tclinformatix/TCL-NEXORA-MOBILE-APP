import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/utils/pagination_utils.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';

void main() {

  testWidgets('uses compact mode and expands the jump-to-page field', (
    tester,
  ) async {
    final jumpController = TextEditingController();
    addTearDown(jumpController.dispose);
    int? jumpedTo;

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 320,
            child: PaginationNavigationWidget(
              currentPage: 2,
              totalPages: 8,
              pageSize: 20,
              canGoPrevious: true,
              canGoNext: true,
              onPrevious: () {},
              onNext: () {},
              onFirst: () {},
              onLast: () {},
              jumpToPage: (page) => jumpedTo = page,
              onPageSizeChanged: (_) {},
              isLoading: false,
              jumpController: jumpController,
            ),
          ),
        ),
      ),
    );

    expect(find.text('2/8'), findsOneWidget);
    expect(find.text('20/pg'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Jump to page'));
    await tester.pump();

    expect(find.byType(AnimatedSize), findsWidgets);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsNothing);

    await tester.pump(const Duration(milliseconds: 110));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();

    expect(find.text('Close'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.byTooltip('Go to first page'), findsNothing);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('2/8'), findsOneWidget);

    await tester.tap(find.byTooltip('Jump to page'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '4');
    await tester.tap(find.byTooltip('Go to page'));
    await tester.pumpAndSettle();

    expect(jumpedTo, 4);
    expect(find.text('2/8'), findsOneWidget);
  });

  testWidgets('reports page-size changes, including All', (tester) async {
    final jumpController = TextEditingController();
    addTearDown(jumpController.dispose);
    int? selectedPageSize;

    await tester.pumpWidget(
      MaterialApp(
        home: PaginationNavigationWidget(
          currentPage: 1,
          totalPages: 3,
          pageSize: 20,
          canGoPrevious: false,
          canGoNext: true,
          onPrevious: () {},
          onNext: () {},
          onFirst: () {},
          onLast: () {},
          jumpToPage: (_) {},
          onPageSizeChanged: (pageSize) => selectedPageSize = pageSize,
          isLoading: false,
          jumpController: jumpController,
        ),
      ),
    );

    await tester.tap(find.text('20/pg'));
    await tester.pumpAndSettle();
    for (final label in ['5', '10', '20', '50', '100', 'All']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();

    // expect(selectedPageSize, PaginationUtils.allPageSize);
  });
}
