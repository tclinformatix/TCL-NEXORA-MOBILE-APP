import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/dashboardProviders/workspace_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/dashboards/utils/workspace_deep_links.dart';
import 'package:nexora/screens/dashboards/utils/workspace_header.dart';
import 'package:nexora/screens/dashboards/workspace_attendance_tab.dart';
import 'package:nexora/screens/dashboards/workspace_overview_tab.dart';
import 'package:nexora/screens/dashboards/workspace_pay_tab.dart';
import 'package:nexora/theme/app_status_colors.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/workspace_fixtures.dart';

Future<WorkspaceHarness> open(
  WidgetTester tester, {
  Set<String> denied = const {},
  FakeWorkspaceRepository? repository,
  Size size = const Size(420, 900),
}) async {
  usePhoneView(tester, size: size);
  final harness = WorkspaceHarness(denied: denied, repository: repository);
  await tester.pumpWidget(harness.app());
  await tester.pumpAndSettle();
  return harness;
}

Future<void> openTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(label),
  );
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

/// The vertical scroll view of the tab [type].
Finder scrollOf(Type type) => find.descendant(
  of: find.byType(type),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  ),
);

Future<void> reveal(WidgetTester tester, Finder finder, Type tab) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: scrollOf(tab).first);
  await tester.pumpAndSettle();
}

/// Taps the decision button of the first approval row.
Future<void> tapDecision(WidgetTester tester, String label) async {
  final button = find.text(label).first;
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> expireToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets(
    'on a desktop every tab opens and scrolls with its scrollbar',
    (tester) async {
      await open(tester, size: const Size(1440, 900));
      for (final tab in ['Attendance', 'Pay', 'Leave', 'Team', 'Overview']) {
        await openTab(tester, tab);
        await tester.drag(
          find.byType(TabBarView),
          const Offset(0, -300),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(TabBarView),
          const Offset(0, 300),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      expect(find.byType(Scrollbar), findsWidgets);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.linux,
      TargetPlatform.windows,
      TargetPlatform.macOS,
    }),
  );

  group('landing', () {
    testWidgets('greets, shows today and loads only the overview', (
      tester,
    ) async {
      final harness = await open(tester);

      expect(find.text('Good morning,'), findsOneWidget);
      expect(find.text('Tanvir Ahmed Chowdhury'), findsOneWidget);
      expect(find.text('TCL10001'), findsOneWidget);
      expect(find.text('11:30 AM'), findsOneWidget);
      // 10:00–18:00 at 11:30.
      expect(find.text('6h 30m to go'), findsOneWidget);
      expect(find.text('Awaiting your approval'), findsOneWidget);

      final calls = harness.repository.calls;
      expect(calls['summary'], 1);
      expect(calls['calendar'], 1);
      expect(calls['requests'], 1);
      expect(calls['approvals-hrm'], 1);
      expect(calls['approvals-erp'], 1);
      for (final lazy in ['attendance', 'leave', 'pay', 'orgGraph']) {
        expect(calls[lazy], isNull, reason: '$lazy waits for its tab');
      }
    });

    testWidgets('each tab asks for its own data when first opened', (
      tester,
    ) async {
      final harness = await open(tester);

      await openTab(tester, 'Attendance');
      expect(harness.repository.calls['attendance'], 1);
      expect(harness.repository.rangesAsked.single, (
        from: DateTime(2026, 12),
        to: DateTime(2026, 12, 15),
      ));

      await openTab(tester, 'Leave');
      expect(harness.repository.calls['leave'], 1);
      expect(find.text('Casual Leave'), findsWidgets);

      await openTab(tester, 'Team');
      expect(harness.repository.calls['orgGraph'], 1);
      expect(find.text('You report to'), findsOneWidget);

      await openTab(tester, 'Overview');
      await openTab(tester, 'Attendance');
      expect(harness.repository.calls['attendance'], 1);
    });

    testWidgets('without analytics:view nothing is read', (tester) async {
      final harness = await open(tester, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(harness.repository.calls, isEmpty);
    });

    testWidgets('the bar takes the name over once the hero scrolls away', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Employee Workspace'), findsOneWidget);

      await tester.drag(
        scrollOf(WorkspaceOverviewTab).first,
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();

      expect(find.text('Employee Workspace'), findsNothing);
      // The tabs stay.
      expect(find.byType(TabBar).hitTestable(), findsOneWidget);
    });

    testWidgets('the header reaches the top edge, clear of the status bar', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(top: 47);
      await open(tester);

      expect(tester.getTopLeft(find.byType(WorkspaceTopBar)).dy, 0);
      expect(
        tester.getTopLeft(find.byTooltip('Open navigation menu')).dy,
        greaterThanOrEqualTo(47),
      );
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.light,
      );

      // The drawer is the theme's surface, so its icons turn back.
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.dark,
      );
    });

    testWidgets('pulling down reads the tab again', (tester) async {
      final harness = await open(tester);

      await tester.fling(
        scrollOf(WorkspaceOverviewTab).first,
        const Offset(0, 400),
        1200,
      );
      await tester.pumpAndSettle();

      expect(harness.repository.calls['summary'], 2);
      expect(harness.repository.calls['approvals-hrm'], 2);
    });
  });

  group('floating button', () {
    testWidgets('waits at the top of the overview, steps aside while scrolling '
        'down, and stays for the whole way back up', (tester) async {
      await open(tester);
      final fab = find.byType(FloatingActionButton);
      final scroll = scrollOf(WorkspaceOverviewTab).first;
      expect(fab.hitTestable(), findsNothing);

      await tester.drag(scroll, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(fab.hitTestable(), findsNothing);

      // A short scroll up brings it, and scrolling on up past where the quick
      // actions sit does not take it away again.
      await tester.drag(scroll, const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(fab.hitTestable(), findsOneWidget);

      for (var i = 0; i < 4; i++) {
        await tester.drag(scroll, const Offset(0, 120));
        await tester.pumpAndSettle();
        expect(fab.hitTestable(), findsOneWidget);
      }
    });

    testWidgets('fans out buttons in their own colors', (tester) async {
      await open(tester);
      final scroll = scrollOf(WorkspaceOverviewTab).first;
      await tester.drag(scroll, const Offset(0, -900));
      await tester.drag(scroll, const Offset(0, 120));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Open Actions'));
      await tester.pumpAndSettle();

      Color colorOf(String tooltip) => tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byTooltip(tooltip),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color!;
      final leave = colorOf('Apply for leave');
      final regularize = colorOf('Regularize attendance');
      expect(leave, isNot(regularize));
      // White icons on them stay readable.
      expect(contrastRatio(Colors.white, leave), greaterThanOrEqualTo(4.5));
      expect(
        contrastRatio(Colors.white, regularize),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets("is there at once on another tab, with that tab's action", (
      tester,
    ) async {
      await open(tester);
      await openTab(tester, 'Leave');

      expect(find.byTooltip('Apply for leave').hitTestable(), findsOneWidget);

      await openTab(tester, 'Team');
      expect(find.byType(FloatingActionButton), findsNothing);
    });
  });

  group('approvals', () {
    testWidgets('approving posts to the row\'s endpoint and drops the row', (
      tester,
    ) async {
      final harness = await open(tester);
      expect(find.text('Nusrat Jahan - Casual Leave'), findsOneWidget);

      await tapDecision(tester, 'Approve');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Approve'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await expireToasts(tester);
      await tester.pumpAndSettle();

      final sent = harness.repository.decisions.single;
      expect(sent.path, '/service_leave_management/leave/1/approve/');
      expect(sent.approve, isTrue);
      expect(find.text('Nusrat Jahan - Casual Leave'), findsNothing);
      expect(harness.approvals.total, 2);
    });

    testWidgets('rejecting asks for a reason and shows a refusal in place', (
      tester,
    ) async {
      final harness = await open(tester);

      await tapDecision(tester, 'Reject');
      final confirm = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, 'Reject'),
      );
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('A reason is required to reject this.'), findsOneWidget);
      expect(harness.repository.decisions, isEmpty);

      harness.repository.refusal = 'It is no longer your turn.';
      await tester.enterText(find.byType(TextField), 'Short staffed');
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(harness.repository.decisions.single.comments, 'Short staffed');
      expect(find.text('It is no longer your turn.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('a failed ERP says the count is short and keeps HR', (
      tester,
    ) async {
      final repository = FakeWorkspaceRepository()..fail.add('approvals-erp');
      final harness = await open(tester, repository: repository);

      expect(harness.approvals.total, 2);
      expect(
        find.textContaining('ERP approvals could not be loaded'),
        findsOneWidget,
      );
    });
  });

  group('wide layout', () {
    Offset at(WidgetTester tester, String text) =>
        tester.getTopLeft(find.text(text).first);

    testWidgets('a phone stacks the cards in their order', (tester) async {
      await open(tester);
      await openTab(tester, 'Attendance');
      await reveal(
        tester,
        find.text('How the days were spent'),
        WorkspaceAttendanceTab,
      );

      final time = at(tester, 'How the time was spent');
      final days = at(tester, 'How the days were spent');
      expect(days.dx, time.dx);
      expect(days.dy, greaterThan(time.dy));
    });

    testWidgets('a wide window sets paired cards side by side', (tester) async {
      await open(tester, size: const Size(1440, 900));
      await openTab(tester, 'Attendance');
      await reveal(
        tester,
        find.text('How the days were spent'),
        WorkspaceAttendanceTab,
      );

      final time = at(tester, 'How the time was spent');
      final days = at(tester, 'How the days were spent');
      expect(days.dy, time.dy);
      expect(days.dx, greaterThan(time.dx + 300));
    });

    testWidgets('attendance tiles take 3 columns on a phone', (tester) async {
      await open(tester);
      await openTab(tester, 'Attendance');
      await reveal(tester, find.text('Hours').first, WorkspaceAttendanceTab);
      expect(at(tester, 'On leave').dy, at(tester, 'Present').dy);
      expect(at(tester, 'Hours').dy, greaterThan(at(tester, 'Present').dy));
    });

    testWidgets('attendance tiles take one row when wide', (tester) async {
      await open(tester, size: const Size(1440, 900));
      await openTab(tester, 'Attendance');
      await reveal(tester, find.text('Late').first, WorkspaceAttendanceTab);
      expect(at(tester, 'Late').dy, at(tester, 'Present').dy);
    });

    testWidgets('with no menu button the title lines up with the avatar', (
      tester,
    ) async {
      await open(tester, size: const Size(1440, 900));
      expect(find.byTooltip('Open navigation menu'), findsNothing);

      final title = tester.getTopLeft(find.text('Employee Workspace')).dx;
      final avatar = tester
          .getTopLeft(
            find.descendant(
              of: find.byType(WorkspaceHero),
              matching: find.byType(WorkspaceAvatar),
            ),
          )
          .dx;
      expect(title, avatar);
    });
  });

  group('attendance', () {
    testWidgets('a tile narrows the day list and the chip clears it', (
      tester,
    ) async {
      final harness = await open(tester);
      await openTab(tester, 'Attendance');

      final tile = find.text('Absent').first;
      await reveal(tester, tile, WorkspaceAttendanceTab);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(harness.workspace.statusFilter, 'absent');
      expect(find.text('Absent only'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(harness.workspace.statusFilter, isNull);
    });

    testWidgets('choosing a period reads that window', (tester) async {
      final harness = await open(tester);
      await openTab(tester, 'Attendance');

      await tester.tap(find.widgetWithText(ChoiceChip, 'This week'));
      await tester.pumpAndSettle();

      // The 15th of December 2026 is a Tuesday.
      expect(harness.repository.rangesAsked.last, (
        from: DateTime(2026, 12, 14),
        to: DateTime(2026, 12, 15),
      ));
    });

    testWidgets(
      'the day list is headed by month and year, held while it passes',
      (tester) async {
        final harness = await open(tester);
        await openTab(tester, 'Attendance');
        await harness.workspace.setRange(
          WorkspaceRange.custom,
          from: DateTime(2025, 11),
          to: DateTime(2025, 12, 15),
        );
        await tester.pumpAndSettle();

        final december = find.text('December 2025');
        final november = find.text('November 2025');
        await reveal(tester, december, WorkspaceAttendanceTab);
        final list = scrollOf(WorkspaceAttendanceTab).first;
        double below(Finder header) =>
            tester.getTopLeft(header).dy - tester.getTopLeft(list).dy;
        Future<void> scroll() async {
          await tester.drag(list, const Offset(0, -150));
          await tester.pumpAndSettle();
        }

        for (var i = 0; i < 20 && below(december) > 30; i++) {
          await scroll();
        }
        // Part way into December its header stays at the top of the list.
        await scroll();
        await scroll();
        expect(below(december), inInclusiveRange(0, 30));

        // November's takes its place.
        await reveal(tester, november, WorkspaceAttendanceTab);
        for (var i = 0; i < 20 && below(november) > 30; i++) {
          await scroll();
        }
        await scroll();
        expect(below(november), inInclusiveRange(0, 30));
        expect(december.hitTestable(), findsNothing);
      },
    );

    test('presets resolve against today', () {
      final now = DateTime(2026, 3, 4, 23, 59);
      expect(WorkspaceRange.lastMonth.resolve(now), (
        from: DateTime(2026, 2),
        to: DateTime(2026, 2, 28),
      ));
      expect(WorkspaceRange.quarter.resolve(now), (
        from: DateTime(2025, 12, 5),
        to: DateTime(2026, 3, 4),
      ));
    });
  });

  group('pay', () {
    testWidgets('another period swaps the forecast for its payslip', (
      tester,
    ) async {
      final harness = await open(tester);
      await openTab(tester, 'Pay');
      expect(find.text('Projected net pay'), findsOneWidget);
      // The pinned strip covers the page edge to edge.
      final pinned = find.ancestor(
        of: find.text("Nov '26"),
        matching: find.byType(Material),
      );
      expect(tester.getSize(pinned.first).width, 420);

      await tester.tap(find.text("Nov '26"));
      await tester.pumpAndSettle();

      expect(harness.repository.payPeriodsAsked, [null, 11]);
      expect(find.text('PAID'), findsOneWidget);
      expect(find.text('Projected net pay'), findsNothing);
      await reveal(tester, find.text('Payslip'), WorkspacePayTab);
      expect(find.text('Payslip'), findsOneWidget);
    });
  });

  group('requests and forms', () {
    testWidgets('the calendar offers no regularization for a future day', (
      tester,
    ) async {
      final harness = await open(tester);
      final regularize = find.widgetWithText(OutlinedButton, 'Regularize');
      final apply = find.widgetWithText(OutlinedButton, 'Apply leave');
      await reveal(tester, apply, WorkspaceOverviewTab);
      expect(regularize, findsOneWidget);

      harness.workspace.selectDay(DateTime(2026, 12, 24));
      await tester.pumpAndSettle();

      expect(regularize, findsNothing);
      expect(apply, findsOneWidget);
    });

    testWidgets('actions need their own permission', (tester) async {
      await open(tester, denied: {'create'});

      expect(find.text('Apply leave'), findsNothing);
      expect(find.text('Regularize'), findsNothing);
      expect(find.text('Payslips'), findsOneWidget);
    });
  });

  group('failures', () {
    testWidgets('one section failing leaves the others and can be retried', (
      tester,
    ) async {
      final repository = FakeWorkspaceRepository()..fail.add('requests');
      final harness = await open(tester, repository: repository);

      expect(find.text('Tanvir Ahmed Chowdhury'), findsOneWidget);
      await reveal(tester, find.text('requests failed'), WorkspaceOverviewTab);

      repository.fail.clear();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(harness.workspace.requests.data, hasLength(2));
    });

    test('a failed refresh keeps what was on screen', () async {
      final harness = WorkspaceHarness();
      await harness.workspace.loadSummary();
      harness.repository.fail.add('summary');

      await harness.workspace.loadSummary();

      expect(harness.workspace.summary.data, isNotNull);
      expect(harness.workspace.summary.error, 'summary failed');
    });
  });

  group('deep links', () {
    test('the server\'s web paths map to app pages', () {
      expect(workspaceLink('/loan/my-loans/7')?.route, AppRoutes.myLoanDetails);
      expect(workspaceLink('/leave-management/employee-leave-management/9'), (
        route: AppRoutes.employeeLeaveManagementDetails,
        arguments: 9,
      ));
      expect(
        workspaceLink(
          '/requisition-management/requisition-details/ab-1',
        )?.arguments,
        'ab-1',
      );
      expect(
        workspaceLink('/salary/my-early-payouts?early_payout_run=3')?.route,
        AppRoutes.myEarlyPayouts,
      );
    });

    test('a page the app does not have is not guessed at', () {
      expect(workspaceLink('/procurement-management/purchase-order/5'), isNull);
      expect(workspaceLink(null), isNull);
    });
  });
}
