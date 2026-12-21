import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';

import 'requisition_test_app.dart' show openTab;

/// On a short window, scrolls every tab of the details page on screen and
/// expects the app bar to fold away until only the tab headers are left, then
/// to come back.
Future<void> expectAppBarCollapsesOnEveryTab(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 640);
  await tester.pumpAndSettle();

  final bar = find.byType(TabBar);
  final titles = [
    for (final tab in tester.widget<TabBar>(bar).tabs) (tab as TabHeader).title,
  ];
  for (final title in titles) {
    await openTab(tester, title);
    // Reaching for a tab may itself scroll the header; start from the top.
    await tester.drag(find.byType(TabBarView), const Offset(0, 800));
    await tester.pumpAndSettle();
    final open = tester.getTopLeft(bar).dy;
    expect(
      open,
      greaterThanOrEqualTo(kToolbarHeight),
      reason: '$title: the title shows above the tabs at first',
    );

    await tester.drag(find.byType(TabBarView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(bar).dy,
      lessThan(1),
      reason: '$title: only the tab headers are left after scrolling down',
    );

    await tester.drag(find.byType(TabBarView), const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(bar).dy,
      open,
      reason: '$title: the title comes back',
    );
  }
}
