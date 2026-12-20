import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/common/paged_list.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/general/infinite_scroll.dart';

class _Numbers extends ChangeNotifier {
  _Numbers(this.total);

  final int total;
  Object? nextError;
  final pages = <int>[];

  late final list = PagedList<int>(
    fetch: (page, size, _) async {
      pages.add(page);
      final error = nextError;
      nextError = null;
      if (error != null) throw error;
      return (
        items: [
          for (var i = (page - 1) * size; i < page * size && i < total; i++) i,
        ],
        count: total,
        totalPages: (total / size).ceil(),
      );
    },
    idOf: (i) => i,
    notify: notifyListeners,
    pageSize: 10,
  );
}

void main() {
  Future<_Numbers> show(
    WidgetTester tester, {
    required int total,
    double rowHeight = 100,
  }) async {
    final numbers = _Numbers(total);
    addTearDown(numbers.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: numbers,
            builder: (context, _) => InfiniteScroll(
              list: numbers.list,
              child: CustomScrollView(
                slivers: [
                  SliverList.builder(
                    itemCount: numbers.list.items.length,
                    itemBuilder: (_, i) => SizedBox(
                      height: rowHeight,
                      child: Text('row ${numbers.list.items[i]}'),
                    ),
                  ),
                  PagedListFooter(list: numbers.list),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await numbers.list.refresh();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    return numbers;
  }

  testWidgets(
    'short rows fill the screen by themselves, without reading it all',
    (tester) async {
      final numbers = await show(tester, total: 1000, rowHeight: 20);
      // The screen is 30 rows high.
      expect(numbers.list.items.length, inInclusiveRange(40, 90));
      final before = numbers.list.items.length;
      await tester.pump(const Duration(seconds: 1));
      expect(numbers.list.items.length, before);
    },
  );

  testWidgets('nothing is drawn while more pages wait below', (tester) async {
    final numbers = await show(tester, total: 1000);
    await tester.pumpAndSettle();
    expect(numbers.list.hasMore, isTrue);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('scrolling brings the rest, then says so', (tester) async {
    final numbers = await show(tester, total: 45);
    final before = numbers.pages.length;
    expect(numbers.list.hasMore, isTrue);

    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(numbers.pages.length, greaterThan(before));
    expect(numbers.pages, [1, 2, 3, 4, 5]);
    expect(find.text('All 45 loaded'), findsOneWidget);
  });

  testWidgets('an empty list has no end note', (tester) async {
    final numbers = await show(tester, total: 0);
    expect(numbers.list.hasMore, isFalse);
    expect(find.textContaining('loaded'), findsNothing);
  });

  testWidgets('a failed page offers a retry', (tester) async {
    final numbers = _Numbers(30);
    addTearDown(numbers.dispose);
    await numbers.list.refresh();
    numbers.nextError = ApiException(statusCode: 500, message: 'Busy');
    await numbers.list.loadMore();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: numbers,
            builder: (_, _) => CustomScrollView(
              slivers: [PagedListFooter(list: numbers.list)],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Busy'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();
    expect(numbers.list.items, hasLength(20));
    expect(find.text('Busy'), findsNothing);
  });
}
