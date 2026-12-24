import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/employees/employee_reporting_tab.dart';
import 'package:nexora/screens/employees/hierarchy_insights_screen.dart';
import 'package:nexora/screens/offboarding/resignation_policy_screen.dart';
import 'package:nexora/screens/offboarding/utils/offboarding_policy_widgets.dart';

import '../helpers/employee_app.dart';
import '../helpers/form_factors.dart';
import '../helpers/offboarding_app.dart';

/// Card lists become grids, and charts take their height from the room they
/// get, on wide windows (3.4).
void _size(WidgetTester tester, FormFactor size, {bool tall = false}) {
  size.apply(tester);
  // Tall enough that nothing the test reads is lazily left unbuilt.
  if (tall) {
    tester.view.physicalSize = Size(size.size.width, 3000) * size.pixelRatio;
  }
}

double _top(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;

void main() {
  group('org chart height', () {
    test('a phone keeps 380', () {
      expect(orgChartHeightFor(FormFactor.phone.size), 380);
    });

    test(
      'a wider window gives it about half its height, within 380 to 720',
      () {
        expect(
          orgChartHeightFor(FormFactor.tablet.size),
          closeTo(1180 * 0.55, 0.01),
        );
        expect(
          orgChartHeightFor(FormFactor.desktop.size),
          closeTo(900 * 0.55, 0.01),
        );
        expect(orgChartHeightFor(FormFactor.narrowDesktop.size), 380);
        expect(orgChartHeightFor(const Size(1920, 1600)), 720);
      },
    );
  });

  group('offboarding policies', () {
    Future<void> open(WidgetTester tester, FormFactor size) async {
      _size(tester, size);
      await tester.pumpWidget(
        offboardingApp(
          OffboardingFakes(),
          home: const ResignationPolicyScreen(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('desktop sets the cards side by side', (tester) async {
      await open(tester, FormFactor.desktop);
      final cards = find.byType(OffboardingPolicyCard);
      expect(cards, findsNWidgets(2));
      expect(_top(tester, cards.at(0)), _top(tester, cards.at(1)));
      expect(tester.getSize(cards.at(0)).width, lessThanOrEqualTo(440));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a phone keeps one column', (tester) async {
      await open(tester, FormFactor.phone);
      final cards = find.byType(OffboardingPolicyCard);
      expect(_top(tester, cards.at(1)), greaterThan(_top(tester, cards.at(0))));
      expect(tester.takeException(), isNull);
    });
  });

  group('hierarchy insights charts', () {
    Future<void> open(WidgetTester tester, FormFactor size) async {
      _size(tester, size, tall: true);
      await tester.pumpWidget(
        employeeApp(EmployeeFakes(), home: const HierarchyInsightsScreen()),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('desktop sets the two charts side by side', (tester) async {
      await open(tester, FormFactor.desktop);
      expect(
        _top(tester, find.text('Reporting levels')),
        _top(tester, find.text('Largest teams')),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a phone stacks them', (tester) async {
      await open(tester, FormFactor.phone);
      expect(
        _top(tester, find.text('Largest teams')),
        greaterThan(_top(tester, find.text('Reporting levels'))),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
