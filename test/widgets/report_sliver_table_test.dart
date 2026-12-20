import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/reports/report_models.dart';
import 'package:nexora/providers/common/paged_list.dart';
import 'package:nexora/widgets/general/infinite_scroll.dart';
import 'package:nexora/widgets/reports/report_sliver_table.dart';

const _columns = ['name', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'amount'];

ReportSection _section({bool serverTotals = true}) => ReportSection.fromJson({
  'kind': 'table',
  'header': 'Detail',
  'serial': true,
  'columns': [
    for (final key in _columns)
      {
        'key': key,
        'label': 'Col $key',
        'fmt': key == 'amount' ? 'int' : 'text',
      },
  ],
  'totals': {'amount': 'sum'},
  if (serverTotals) 'resolved_totals': {'amount': '7777'},
});

void main() {
  late PagedList<Map<String, dynamic>> list;

  Future<void> pump(
    WidgetTester tester, {
    int total = 90,
    bool serverTotals = true,
    bool pinTotals = true,
    Size size = const Size(400, 700),
    List<Map<String, dynamic>>? rows,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late StateSetter rebuild;
    final all =
        rows ??
        [
          for (var i = 0; i < total; i++) {'name': 'Row $i', 'amount': 1},
        ];
    list = PagedList(
      pageSize: 30,
      idOf: (row) => row,
      notify: () => rebuild(() {}),
      fetch: (page, size, _) async => (
        items: all.skip((page - 1) * size).take(size).toList(),
        count: all.length,
        totalPages: (all.length / size).ceil(),
      ),
    );
    final section = _section(serverTotals: serverTotals);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return InfiniteScroll(
                list: list,
                child: CustomScrollView(
                  slivers: [
                    const SliverAppBar(pinned: true, title: Text('Report')),
                    const SliverToBoxAdapter(child: SizedBox(height: 200)),
                    ReportSliverTable(
                      section: section,
                      list: list,
                      pinTotals: pinTotals,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await list.refresh();
    await tester.pumpAndSettle();
  }

  final page = find.byType(CustomScrollView);

  testWidgets('only the rows on screen are built, under a fixed header', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Row 0'), findsOneWidget);
    expect(find.text('Row 29'), findsNothing);
    expect(find.text('7,777', skipOffstage: false), findsOneWidget);

    await tester.drag(page, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Row 0'), findsNothing);
    final header = tester.getRect(find.text('Col name'));
    expect(header.top, inInclusiveRange(56, 80)); // right under the app bar
    expect(tester.getTopLeft(find.text('Total')).dy, lessThan(130));

    for (var i = 0; i < 8; i++) {
      await tester.drag(page, const Offset(0, -900));
      await tester.pumpAndSettle();
    }
    expect(list.hasMore, isFalse);
    expect(find.text('Row 89'), findsOneWidget);
    expect(find.text('All 90 loaded'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging a row sideways moves the header and every row', (
    tester,
  ) async {
    await pump(tester);
    final apart =
        tester.getTopLeft(find.text('Row 3')).dx -
        tester.getTopLeft(find.text('Col name')).dx;
    final before = tester.getTopLeft(find.text('Row 5')).dx;

    await tester.drag(find.text('Row 3'), const Offset(-120, 0));
    await tester.pumpAndSettle();
    final moved = before - tester.getTopLeft(find.text('Row 5')).dx;
    expect(moved, greaterThan(80));
    expect(
      tester.getTopLeft(find.text('Row 3')).dx -
          tester.getTopLeft(find.text('Col name')).dx,
      closeTo(apart, 0.01),
    );

    // A flick goes on by itself after the finger is up.
    final y = tester.getCenter(find.text('Row 4')).dy;
    final start = tester.getTopLeft(find.text('Col name')).dx;
    await tester.flingFrom(Offset(350, y), const Offset(-150, 0), 2000);
    await tester.pumpAndSettle();
    expect(
      start - tester.getTopLeft(find.text('Col name')).dx,
      greaterThan(250),
    );
    for (var i = 0; i < 3; i++) {
      await tester.dragFrom(Offset(350, y), const Offset(-300, 0));
      await tester.pumpAndSettle();
    }
    expect(find.text('Col amount').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a sideways wheel over a row moves the table', (tester) async {
    await pump(tester);
    final before = tester.getTopLeft(find.text('Col name')).dx;
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(tester.getCenter(find.text('Row 2')));
    await tester.sendEventToBinding(mouse.scroll(const Offset(60, 0)));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Col name')).dx, before - 60);
  });

  testWidgets('a server that sends no totals gets no false "Total"', (
    tester,
  ) async {
    await pump(tester, serverTotals: false, size: const Size(400, 400));
    expect(find.text('Loaded rows', skipOffstage: false), findsOneWidget);
    expect(find.text('Total', skipOffstage: false), findsNothing);

    await list.loadMore();
    await list.loadMore();
    await tester.pumpAndSettle();
    expect(find.text('Total', skipOffstage: false), findsOneWidget);
    expect(find.text('90', skipOffstage: false), findsOneWidget);
  });

  testWidgets('group bands restart the numbers and are not counted', (
    tester,
  ) async {
    await pump(
      tester,
      pinTotals: false,
      size: const Size(1800, 900),
      rows: [
        for (final group in ['A', 'B']) ...[
          {'__kind__': '__group__', '__label__': 'Group $group'},
          {'name': '$group one', 'amount': 5},
          {'name': '$group two', 'amount': 6},
          {
            '__kind__': '__subtotal__',
            '__label__': 'Subtotal $group',
            'amount': 11,
          },
        ],
      ],
    );
    expect(find.text('1'), findsNWidgets(2));
    expect(find.text('2'), findsNWidgets(2));
    expect(find.text('3'), findsNothing);
    expect(find.text('All 4 loaded'), findsOneWidget);
    // The total comes last in a report of one page.
    expect(
      tester.getTopLeft(find.text('Total')).dy,
      greaterThan(tester.getTopLeft(find.text('Subtotal B')).dy),
    );
    // Centred at its widest on a very wide screen.
    expect(tester.getTopLeft(find.text('Detail')).dx, greaterThan(200));
  });

  testWidgets('a report without rows says so', (tester) async {
    await pump(tester, total: 0);
    expect(find.text('No records match the selected filters.'), findsOneWidget);
  });
}
