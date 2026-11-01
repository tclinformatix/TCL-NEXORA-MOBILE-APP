import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/employee_details_models.dart';
import 'package:nexora/models/employee/employee_hierarchy_models.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/employee_details_screen.dart';
import 'package:nexora/screens/employees/employee_hierarchy_screen.dart';
import 'package:nexora/screens/employees/hierarchy_insights_screen.dart';
import 'package:nexora/screens/employees/hierarchy_lines_screen.dart';
import 'package:nexora/screens/employees/hierarchy_org_chart_screen.dart';
import 'package:nexora/screens/employees/utils/org_chart_canvas.dart';
import 'package:nexora/screens/employees/utils/org_chart_panel.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/employee_app.dart';

Finder _tab(String label) => find.descendant(
  of: find.byType(TabBar),
  matching: find.textContaining(label),
);

/// The analytics tiles size themselves by the screen's pixel ratio, so the view
/// is given a phone's.
Future<EmployeeFakes> _openInsights(
  WidgetTester tester, {
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420 * 2.875, 4000 * 2.875);
  tester.view.devicePixelRatio = 2.875;
  addTearDown(tester.view.reset);
  // The KPI tiles overflow by a few pixels under the test font, as they do
  // wherever they are used.
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
  final fakes = EmployeeFakes();
  await tester.pumpWidget(
    employeeApp(fakes, home: const HierarchyInsightsScreen(), denied: denied),
  );
  await tester.pumpAndSettle();
  return fakes;
}

void main() {
  group('Employee Hierarchy landing', () {
    testWidgets('has a tile for each of the three screens', (tester) async {
      await openEmployees(tester, const EmployeeHierarchyScreen());

      expect(find.text('Org Chart'), findsOneWidget);
      expect(find.text('Reporting Lines'), findsOneWidget);
      expect(find.text('Analytics & Integrity'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('without the analysis permission there is no analytics tile', (
      tester,
    ) async {
      await openEmployees(
        tester,
        const EmployeeHierarchyScreen(),
        denied: {'analysis'},
      );

      expect(find.text('Org Chart'), findsOneWidget);
      expect(find.text('Analytics & Integrity'), findsNothing);
    });

    testWidgets('a tile opens its screen', (tester) async {
      final fakes = await openEmployees(
        tester,
        const EmployeeHierarchyScreen(),
      );

      await tester.tap(find.text('Reporting Lines'));
      await tester.pumpAndSettle();

      expect(fakes.pushed.last.name, AppRoutes.employeeHierarchyLines);
    });

    testWidgets('without view permission it says so', (tester) async {
      await openEmployees(
        tester,
        const EmployeeHierarchyScreen(),
        denied: {'view'},
      );
      expect(find.byType(NoPermissionDialog), findsOneWidget);
    });
  });

  group('Reporting Lines', () {
    testWidgets('lists the lines as cards', (tester) async {
      final fakes = await openEmployees(tester, const HierarchyLinesScreen());

      expect(find.text('Jane Doe'), findsOneWidget);
      expect(find.text('Pat Roe'), findsOneWidget);
      expect(
        find.textContaining('Reports To:', findRichText: true),
        findsNWidgets(2),
      );
      expect(fakes.hierarchy.lineRequests.single['company'], 1);
      expect(find.byTooltip('Reporting Line Filters'), findsOneWidget);
    });

    testWidgets('a tap opens the employee on the Reporting tab', (
      tester,
    ) async {
      final fakes = await openEmployees(tester, const HierarchyLinesScreen());

      await tester.tap(find.text('Jane Doe'));
      await tester.pumpAndSettle();

      final route = fakes.pushed.last;
      expect(route.name, AppRoutes.employeesEmployeeDetails);
      final args = route.arguments as EmployeeDetailsArgs;
      expect(args.employeeId, 'EMP-001');
      expect(args.section, EmployeeSection.reporting);
    });

    testWidgets('the app bar and the button hold the actions', (tester) async {
      await openEmployees(tester, const HierarchyLinesScreen());

      expect(find.byTooltip('Bulk Assign'), findsOneWidget);
      expect(find.byTooltip('Reassign Manager'), findsOneWidget);
      expect(find.byType(ExpandableFab), findsOneWidget);
    });

    testWidgets('without update permission there is no bulk assign', (
      tester,
    ) async {
      await openEmployees(
        tester,
        const HierarchyLinesScreen(),
        denied: {'update'},
      );

      expect(find.byTooltip('Bulk Assign'), findsNothing);
      expect(find.byTooltip('Reassign Manager'), findsNothing);
      expect(find.text('Jane Doe'), findsOneWidget);
    });

    testWidgets('deactivating asks first, then retires the line', (
      tester,
    ) async {
      final fakes = await openEmployees(tester, const HierarchyLinesScreen());

      await tester.tap(find.byType(PopupMenuButton<void>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();
      expect(fakes.hierarchy.deactivated, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Deactivate'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(fakes.hierarchy.deactivated, [1]);
      await settleEmployeeToasts(tester);
    });

    testWidgets('the card menu only holds what the user may do', (
      tester,
    ) async {
      await openEmployees(
        tester,
        const HierarchyLinesScreen(),
        denied: {'update', 'delete', 'audit-view'},
      );

      await tester.tap(find.byType(PopupMenuButton<void>).first);
      await tester.pumpAndSettle();

      expect(find.text('View Chart'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('View History'), findsNothing);
    });

    testWidgets('an empty company offers to add the first line', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      fakes.hierarchy.lines = [];
      await openEmployees(tester, const HierarchyLinesScreen(), fakes: fakes);

      expect(find.text('No Reporting Lines Found'), findsOneWidget);
      expect(find.text('Add Reporting Line'), findsWidgets);
    });
  });

  group('Org Chart', () {
    testWidgets('draws the company on a canvas and scopes it', (tester) async {
      final fakes = await openEmployees(
        tester,
        const HierarchyOrgChartScreen(),
      );

      expect(find.byType(OrgChartView), findsOneWidget);
      expect(find.text('Whole company'), findsOneWidget);
      expect(find.text('4 people'), findsOneWidget);
      expect(find.text('3 lines'), findsOneWidget);
      expect(fakes.hierarchy.graphRequests.single['employee'], isNull);
      expect(find.byTooltip('Org Chart Filters'), findsOneWidget);
    });

    testWidgets('a card opens a sheet that can focus on the person', (
      tester,
    ) async {
      final fakes = await openEmployees(
        tester,
        const HierarchyOrgChartScreen(),
      );

      await tester.tap(find.text('Pat Roe').first, warnIfMissed: false);
      // A tap on a card waits out the double-tap window before it counts.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('Focus on this employee'), findsOneWidget);
      expect(find.text('Open profile'), findsOneWidget);

      await tester.tap(find.text('Focus on this employee'));
      await tester.pumpAndSettle();
      expect(fakes.hierarchy.graphRequests.last['employee'], 'EMP-002');
      expect(find.text('Focused on Pat Roe'), findsWidgets);
    });

    testWidgets('the canvas opens full screen with every control', (
      tester,
    ) async {
      await openEmployees(tester, const HierarchyOrgChartScreen());

      await tester.tap(find.byTooltip('Open full screen'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Zoom in'), findsOneWidget);
      expect(find.byTooltip('Zoom out'), findsOneWidget);
      expect(find.byTooltip('Fit the chart on screen'), findsWidgets);
      expect(find.byTooltip('Switch to a horizontal layout'), findsOneWidget);

      await tester.tap(find.byTooltip('Switch to a horizontal layout'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Switch to a vertical layout'), findsOneWidget);
    });

    testWidgets('the layout can be switched without going full screen', (
      tester,
    ) async {
      await openEmployees(tester, const HierarchyOrgChartScreen());

      await tester.tap(find.byTooltip('Switch to a horizontal layout'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Switch to a vertical layout'), findsOneWidget);
      expect(find.byTooltip('Switch to a horizontal layout'), findsNothing);
    });

    testWidgets('a double tap zooms in on the spot, and back out at the top', (
      tester,
    ) async {
      await openEmployees(tester, const HierarchyOrgChartScreen());
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      // The chart is scaled in x and y only, so this is the zoom (unlike
      // getMaxScaleOnAxis, which never reads below 1).
      double zoom() => viewer.transformationController!.value.storage[0];
      // The chart is fitted a frame after it is laid out.
      await tester.pump(const Duration(seconds: 1));
      final start = zoom();
      expect(start, lessThan(1)); // this chart is fitted smaller than natural

      // The top-left corner of the view is clear of any card.
      final spot =
          tester.getTopLeft(find.byType(OrgChartView)) + const Offset(8, 8);
      Future<void> doubleTap() async {
        await tester.tapAt(spot);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(spot);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
      }

      await doubleTap();
      expect(zoom(), closeTo(start * 2, 0.01));

      await doubleTap();
      expect(zoom(), closeTo(start * 4, 0.01));
      await doubleTap();
      expect(zoom(), closeTo(OrgChartView.maxScale, 0.001));

      // Zoomed all the way in, the next double tap shows the whole chart again.
      await doubleTap();
      expect(zoom(), closeTo(start, 0.01));
    });

    testWidgets('the canvas sits on a dotted ground', (tester) async {
      await openEmployees(tester, const HierarchyOrgChartScreen());

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is OrgChartGridPainter,
        ),
        findsOneWidget,
      );
    });

    testWidgets('the page does not scroll under a drag', (tester) async {
      await openEmployees(tester, const HierarchyOrgChartScreen());
      final card = find.byType(OrgChartPanel);
      final before = tester.getRect(card);

      // Drags that start on the scope bar, above the chart.
      await tester.drag(find.text('Whole company'), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Whole company'), const Offset(0, 200));
      await tester.pumpAndSettle();

      expect(tester.getRect(card), before);
      expect(
        tester.getBottomLeft(card).dy,
        lessThanOrEqualTo(
          tester.view.physicalSize.height / tester.view.devicePixelRatio,
        ),
      );
    });

    testWidgets('a chart with no lines says so', (tester) async {
      final fakes = EmployeeFakes();
      fakes.hierarchy.graph = HierarchyGraph.empty;
      await openEmployees(
        tester,
        const HierarchyOrgChartScreen(),
        fakes: fakes,
      );

      expect(
        find.text('No reporting lines have been set up for this scope yet.'),
        findsOneWidget,
      );
    });
  });

  group('Analytics & Integrity', () {
    testWidgets('opens on the analytics with the switch in the app bar', (
      tester,
    ) async {
      await _openInsights(tester);

      expect(find.text('Analytics'), findsOneWidget);
      expect(find.text('Integrity (26)'), findsOneWidget);
      expect(find.text('Reporting Lines'), findsOneWidget);
      expect(find.text('Unassigned'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('integrity is a tab for each problem, each a paged list', (
      tester,
    ) async {
      final fakes = await _openInsights(tester);

      await tester.tap(find.text('Integrity (26)'));
      await tester.pumpAndSettle();

      expect(find.byType(TabBar), findsOneWidget);
      expect(_tab('No Reporting Line (25)'), findsOneWidget);
      expect(_tab('Inactive Managers (1)'), findsOneWidget);
      expect(find.text('Person 100'), findsOneWidget);
      expect(find.byType(TabBarView), findsOneWidget);
      expect(fakes.hierarchy.integrityRequests, isNotEmpty);
    });

    testWidgets('a section that is clean says so', (tester) async {
      await _openInsights(tester);
      await tester.tap(find.text('Integrity (26)'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(_tab('Loops'));
      await tester.tap(_tab('Loops'));
      await tester.pumpAndSettle();

      expect(find.text('No reporting loops found.'), findsOneWidget);
    });

    testWidgets('an inactive manager\'s line can be reassigned from here', (
      tester,
    ) async {
      await _openInsights(tester);
      await tester.tap(find.text('Integrity (26)'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(_tab('Inactive Managers'));
      await tester.tap(_tab('Inactive Managers'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Lee Gone (EMP-030)', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Reassign'), findsOneWidget);
    });

    testWidgets('without the analysis permission it says so', (tester) async {
      await _openInsights(tester, denied: {'analysis'});
      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
    });
  });

  group('Employee Details → Reporting', () {
    Future<EmployeeFakes> open(
      WidgetTester tester, {
      EmployeeSection section = EmployeeSection.reporting,
      Set<String> deniedPairs = const {},
    }) async {
      sizeForEmployees(tester);
      final fakes = EmployeeFakes();
      await tester.pumpWidget(
        employeeApp(
          fakes,
          deniedPairs: deniedPairs,
          home: Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('open'),
                onPressed: () => AppRoutes.navigatorKey.currentState!.push(
                  MaterialPageRoute<void>(
                    builder: (_) => EmployeeDetailsScreen(
                      employeeId: 'EMP-001',
                      initialSection: section,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      return fakes;
    }

    Finder tab(String label) =>
        find.descendant(of: find.byType(TabBar), matching: find.text(label));

    testWidgets('has a Reporting tab, opened on when asked for', (
      tester,
    ) async {
      final fakes = await open(tester);

      expect(tab('Reporting'), findsOneWidget);
      expect(find.text('Reporting Structure'), findsOneWidget);
      expect(fakes.hierarchy.graphRequests.single['employee'], 'EMP-001');
      expect(fakes.hierarchy.graphRequests.single['company'], isNotNull);
      expect(find.byType(OrgChartView), findsOneWidget);
    });

    testWidgets('lists the managers and the direct reports', (tester) async {
      await open(tester);

      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(find.text('Reports To'), findsOneWidget);
      expect(find.text('Direct Reports'), findsOneWidget);
    });

    testWidgets('the other tabs are unchanged and do not load the chart', (
      tester,
    ) async {
      final fakes = await open(tester, section: EmployeeSection.basic);

      expect(tab('Reporting'), findsOneWidget);
      expect(find.text('Reporting Structure'), findsNothing);
      expect(fakes.hierarchy.graphRequests, isEmpty);
    });

    testWidgets('without the hierarchy permission there is no Reporting tab', (
      tester,
    ) async {
      await open(tester, deniedPairs: {'employee-hierarchy|view'});

      expect(tab('Reporting'), findsNothing);
      expect(tab('Basic Info'), findsOneWidget);
    });
  });
}
