import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/employees/hierarchy_insights_screen.dart';
import 'package:nexora/widgets/general/bullet_list.dart';

import '../helpers/employee_app.dart';

/// Sizes must not depend on the screen's pixel ratio: a Linux desktop runs at
/// 1, Windows at 1 to 1.5, phones at about 2.6 to 3.
void main() {
  void view(WidgetTester tester, double ratio, {double text = 1}) {
    tester.view.physicalSize = const Size(420, 900) * ratio;
    tester.view.devicePixelRatio = ratio;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  for (final ratio in [1.0, 1.5, 2.875]) {
    testWidgets('a bullet is smaller than its line at $ratio', (tester) async {
      view(tester, ratio);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BulletList(items: ['First', 'Second'])),
        ),
      );
      final bullet = tester.getSize(find.byIcon(Icons.circle).first);
      expect(bullet.height, inInclusiveRange(5, 8));
      expect(
        tester.getCenter(find.byIcon(Icons.circle).first).dy,
        closeTo(tester.getCenter(find.text('First')).dy, 3),
      );
    });

    for (final text in [1.0, 1.6]) {
      testWidgets('the insights bar fits its switch and tabs at $ratio, '
          'text x$text', (tester) async {
        view(tester, ratio, text: text);
        await tester.pumpWidget(
          employeeApp(EmployeeFakes(), home: const HierarchyInsightsScreen()),
        );
        await tester.pumpAndSettle();

        final control = find.byWidgetPredicate(
          (w) => w is CupertinoSlidingSegmentedControl,
        );
        double slack() {
          final preferred = tester
              .widgetList<PreferredSize>(
                find.ancestor(
                  of: control,
                  matching: find.byType(PreferredSize),
                ),
              )
              .first
              .preferredSize
              .height;
          final column = find
              .ancestor(of: control, matching: find.byType(Column))
              .first;
          final children = tester.widget<Column>(column).children;
          final bottom = children.length == 1
              ? tester.getBottomLeft(control).dy + 8
              : tester.getBottomLeft(find.byType(TabBar)).dy;
          final top = tester.getTopLeft(control).dy - 4;
          return preferred - (bottom - top);
        }

        expect(slack(), inInclusiveRange(-0.01, 4));
        await tester.tap(find.textContaining('Integrity').last);
        await tester.pumpAndSettle();
        expect(slack(), inInclusiveRange(-0.01, 4));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
