import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_scroll_behavior.dart';

Widget _app(Widget home) => MaterialApp(
  scrollBehavior: const AppScrollBehavior(),
  home: Scaffold(body: home),
);

Widget _list({Axis axis = Axis.vertical, ScrollController? controller}) =>
    ListView.builder(
      controller: controller,
      scrollDirection: axis,
      itemCount: 60,
      itemExtent: 80,
      itemBuilder: (_, i) => Text('item $i'),
    );

void main() {
  testWidgets('a mouse drag scrolls a horizontal strip', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SizedBox(
          height: 80,
          child: _list(axis: Axis.horizontal, controller: controller),
        ),
      ),
    );
    await tester.drag(
      find.byType(ListView),
      const Offset(-300, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
  });

  testWidgets(
    'desktop lists keep a draggable scrollbar on screen',
    (tester) async {
      await tester.pumpWidget(_app(_list()));
      final bar = tester.widget<Scrollbar>(find.byType(Scrollbar));
      expect(bar.thumbVisibility, isTrue);
      expect(bar.interactive, isTrue);
      expect(bar.thickness, 8);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.linux,
      TargetPlatform.windows,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'phones get no added scrollbar',
    (tester) async {
      await tester.pumpWidget(_app(_list()));
      expect(find.byType(Scrollbar), findsNothing);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'tabs sharing a NestedScrollView controller switch without the '
    'multiple-positions assert',
    (tester) async {
      await tester.pumpWidget(
        _app(
          DefaultTabController(
            length: 3,
            child: NestedScrollView(
              headerSliverBuilder: (_, _) => const [
                SliverToBoxAdapter(child: SizedBox(height: 200)),
                SliverToBoxAdapter(
                  child: TabBar(
                    tabs: [Tab(text: 'A'), Tab(text: 'B'), Tab(text: 'C')],
                  ),
                ),
              ],
              body: TabBarView(children: [_list(), _list(), _list()]),
            ),
          ),
        ),
      );
      // The drag scrolls the tab bar away, so switch through the controller.
      final tabs = DefaultTabController.of(
        tester.element(find.byType(TabBarView)),
      );
      for (final index in [1, 2, 0]) {
        tabs.animateTo(index);
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(TabBarView),
          const Offset(0, -400),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      for (final bar in tester.widgetList<Scrollbar>(find.byType(Scrollbar))) {
        expect(bar.interactive, isFalse);
      }
    },
    variant: const TargetPlatformVariant({TargetPlatform.linux}),
  );
}
