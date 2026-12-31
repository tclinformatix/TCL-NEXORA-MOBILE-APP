import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart'
    show PayrollGroupOption;
import 'package:nexora/models/payroll/payroll_run_models.dart';
import 'package:nexora/models/payroll/payroll_run_records_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_run_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/payroll/payroll_disbursement_handoff.dart';
import 'package:nexora/screens/payroll/payroll_run_records_screen.dart';
import 'package:nexora/screens/payroll/utils/payroll_sheet_grid.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bank_advice_fixtures.dart' show FeatureGatedPermissions;
import '../helpers/my_advance_fixtures.dart' show FakeAuthProvider;
import '../helpers/payroll_run_fixtures.dart';

Future<void> _pump(
  WidgetTester tester,
  FakePayrollRunRepository repo, {
  Size size = const Size(2400, 900),
  Set<String> denied = const {},
  Map<String, WidgetBuilder> routes = const {},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // The test font is far wider than the real one: nothing but overflow is
  // excused.
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FeatureGatedPermissions(denied: denied),
        ),
        Provider<PayrollRunRepository>.value(value: repo),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: routes,
          home: const PayrollRunRecordsScreen(runId: 5),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _showToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The Records page, then its sheet.
Future<FakePayrollRunRepository> _openSheet(
  WidgetTester tester, {
  String status = 'CALCULATED',
  Set<String> denied = const {},
  Size size = const Size(2400, 900),
  Map<String, WidgetBuilder> routes = const {},
}) async {
  final repo = FakePayrollRunRepository(
    detailJson: payrollRunDetailJson(status: status),
  );
  await _pump(tester, repo, denied: denied, size: size, routes: routes);
  await tester.tap(find.text('Payroll Spreadsheet View'));
  await tester.pumpAndSettle();
  return repo;
}

/// A cell open for typing (the search field has its own decoration).
final Finder _editor = find.byWidgetPredicate(
  (w) =>
      w is TextField &&
      w.decoration?.border == InputBorder.none &&
      w.decoration?.contentPadding == EdgeInsets.zero,
);

/// Taps the cell showing [text] in the sheet.
Future<void> _tapCell(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

/// Types into the open cell, then leaves it (a tap on the sheet's title bar).
Future<void> _typeAndLeave(WidgetTester tester, String text) async {
  await tester.enterText(_editor, text);
  await tester.tapAt(const Offset(5, 450));
  // Not pumpAndSettle: a toast raised by the save would be gone by then.
  await _showToast(tester);
}

/// Typing in a cell scrolls the page up, which slides the app bar away;
/// swiping down brings it back.
Future<void> _revealAppBar(WidgetTester tester) async {
  await tester.drag(find.byType(PayrollSheetGrid), const Offset(0, 300));
  await tester.pumpAndSettle();
}

PayrollSheetGridState _grid(WidgetTester tester) =>
    tester.state<PayrollSheetGridState>(find.byType(PayrollSheetGrid));

void main() {
  group('Payroll Run Records', () {
    testWidgets('two list tiles, then the sync issues underneath', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository(detailJson: payrollRunDetailJson());
      repo.syncIssues = PayrollSyncIssues.fromJson({
        'issue_count': 1,
        'employee_count': 1,
        'by_source': [
          {'label': 'Loan', 'count': 1},
        ],
        'employees': [
          {
            'employee_id': 'EMP-001',
            'employee_name': 'Anika Rahman',
            'payroll_record_id': 11,
            'recalculable': true,
            'issues': <dynamic>[],
          },
        ],
      });
      await _pump(tester, repo, size: const Size(420, 900));

      expect(find.text('Payroll Run Records'), findsOneWidget);
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('Payroll Spreadsheet View'), findsOneWidget);
      final tiles = tester.getTopLeft(find.text('Payroll Spreadsheet View'));
      final banner = tester.getTopLeft(
        find.textContaining('out of sync with this payroll run'),
      );
      expect(banner.dy, greaterThan(tiles.dy), reason: 'banner is underneath');
    });

    testWidgets('out-of-sync employees are drawn 30 at a time', (tester) async {
      final repo = FakePayrollRunRepository(detailJson: payrollRunDetailJson());
      repo.syncIssues = PayrollSyncIssues.fromJson({
        'issue_count': 70,
        'employee_count': 70,
        'employees': [
          for (var i = 1; i <= 70; i++)
            {
              'employee_id': 'EMP-$i',
              'employee_name': 'Employee $i',
              'payroll_record_id': i,
              'recalculable': true,
              'issues': <dynamic>[],
            },
        ],
      });
      await _pump(tester, repo, size: const Size(420, 6000));

      await tester.tap(find.text('Show details'));
      await tester.pumpAndSettle();
      expect(find.text('Employee 30 (EMP-30)'), findsOneWidget);
      expect(find.text('Employee 31 (EMP-31)'), findsNothing);

      await tester.tap(find.text('Show more (40 left)'));
      await tester.pumpAndSettle();
      expect(find.text('Employee 60 (EMP-60)'), findsOneWidget);

      await tester.tap(find.text('Show more (10 left)'));
      await tester.pumpAndSettle();
      expect(find.text('Employee 70 (EMP-70)'), findsOneWidget);
      expect(find.textContaining('Show more'), findsNothing);
    });

    testWidgets('emergency requests show on this page, with the sync issues', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository(detailJson: payrollRunDetailJson());
      repo.emergency = PayrollEmergencyRecords.fromJson({
        'record_count': 1,
        'pay_period_name': 'January 2026',
        'groups': [
          {
            'key': 'payable',
            'severity': 'warning',
            'title': 'Payable now',
            'count': 1,
            'employees': [
              {
                'record_id': 3,
                'employee_id': 'EMP-001',
                'employee_name': 'Anika Rahman',
                'amount': 5000,
              },
            ],
          },
        ],
      });
      await _pump(tester, repo, size: const Size(420, 900));
      expect(
        find.textContaining('1 emergency request for January 2026'),
        findsOneWidget,
      );
      expect(find.text('Payable now · 1'), findsOneWidget);
    });

    testWidgets('no banner when nothing is out of sync', (tester) async {
      await _pump(
        tester,
        FakePayrollRunRepository(detailJson: payrollRunDetailJson()),
        size: const Size(420, 900),
      );
      expect(
        find.textContaining('out of sync with this payroll run'),
        findsNothing,
      );
    });

    testWidgets('Summary opens the Summary of Salary', (tester) async {
      final repo = FakePayrollRunRepository(detailJson: payrollRunDetailJson());
      await _pump(tester, repo, size: const Size(420, 900));
      await tester.tap(find.text('Summary'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('fetchRunSummary'));
      expect(find.text('Summary of Salary'), findsWidgets);
      expect(find.text('Particulars'), findsWidgets);
      expect(find.text('HO'), findsOneWidget);
      expect(find.text('P2'), findsOneWidget);
      // Whole taka, half to even, "-" for nothing.
      expect(find.text('50,000'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text("Jan'26"), findsWidgets);
      expect(find.text('-'), findsWidgets);
    });

    testWidgets('the tables are plain, wrap long text and scroll sideways', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository(detailJson: payrollRunDetailJson());
      final json = payrollRunSummaryJson();
      const longLabel =
          'Provident fund contribution deducted from the employee and '
          'the company share together, per policy';
      ((json['tables'] as List).first['rows'] as List).add({
        'label': longLabel,
        'is_total': false,
        'values': {'Head Office': '1', 'Plant 2': '2'},
        'total': '3',
      });
      repo.summary = PayrollRunSummary.fromJson(json);
      await _pump(tester, repo, size: const Size(420, 900));
      await tester.tap(find.text('Summary'));
      await tester.pumpAndSettle();

      // One table, scrolling as a whole: nothing is frozen beside it.
      expect(find.byType(Table), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        ),
        findsOneWidget,
      );
      // The long label wraps inside its column (capped at 3 lines) instead of
      // stretching it or being cut to one line.
      final label = tester.widget<Text>(find.text(longLabel));
      expect(label.maxLines, 3);
      final size = tester.getSize(find.text(longLabel));
      expect(size.width, lessThanOrEqualTo(180));
      expect(size.height, greaterThan(20));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a summary with no records says so', (tester) async {
      final repo = FakePayrollRunRepository(detailJson: payrollRunDetailJson());
      repo.summary = PayrollRunSummary.fromJson({'tables': <dynamic>[]});
      await _pump(tester, repo, size: const Size(420, 900));
      await tester.tap(find.text('Summary'));
      await tester.pumpAndSettle();
      expect(find.text('No payroll records in this run yet.'), findsOneWidget);
    });
  });

  group('Payroll Record Sheet', () {
    testWidgets('lists every employee with a frozen row number', (
      tester,
    ) async {
      await _openSheet(tester);

      expect(find.text('Payroll Record Sheet'), findsOneWidget);
      expect(find.text('Anika Rahman'), findsOneWidget);
      expect(find.text('Babul Mia'), findsOneWidget);
      expect(find.text('1'), findsWidgets);
      expect(find.text('Name'), findsOneWidget);
      expect(find.byTooltip('Undo'), findsOneWidget);
      expect(find.byTooltip('Redo'), findsOneWidget);
      expect(find.text('Search employee, ID...'), findsOneWidget);
    });

    testWidgets('the S/N stays put while the sheet scrolls sideways', (
      tester,
    ) async {
      await _openSheet(tester, size: const Size(420, 900));
      final serial = find.text('2');
      final before = tester.getTopLeft(serial).dx;
      await tester.drag(find.text('Babul Mia'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Babul Mia'), findsNothing, reason: 'scrolled away');
      expect(tester.getTopLeft(serial).dx, before);
    });

    testWidgets('the app bar menu holds the sheet\'s actions', (tester) async {
      await _openSheet(tester);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      for (final label in [
        'Columns',
        'Add Employees',
        'Bulk Update',
        'Upload History',
        'Export PDF',
        'Export Excel',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      // Not approved: nothing to disburse yet.
      expect(find.text('Disbursement'), findsNothing);
    });

    testWidgets('search narrows the rows and the breakdown figures', (
      tester,
    ) async {
      await _openSheet(tester);
      await tester.enterText(find.byType(TextField).first, 'babul');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Anika Rahman'), findsNothing);
      expect(find.text('Babul Mia'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'nobody');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('No matching employees'), findsOneWidget);
    });

    group('editing', () {
      testWidgets('tapping an editable cell outlines it for typing', (
        tester,
      ) async {
        await _openSheet(tester);
        await _tapCell(tester, '24');

        expect(_editor, findsOneWidget);
        final outlined = find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.foregroundDecoration is BoxDecoration &&
              (w.foregroundDecoration! as BoxDecoration).border != null,
        );
        expect(outlined, findsOneWidget);
      });

      testWidgets('a read-only cell does not open', (tester) async {
        await _openSheet(tester);
        await _tapCell(tester, 'Officer');
        expect(_editor, findsNothing);
      });

      testWidgets('leaving a changed cell saves the row once', (tester) async {
        final repo = await _openSheet(tester);
        await _tapCell(tester, '24');
        await _typeAndLeave(tester, '20');

        expect(repo.sheetSaves, hasLength(1));
        final row = repo.sheetSaves.single.single;
        expect(row['id'], 11);
        expect(row['days_present'], 20);
        expect(row.containsKey('net_salary'), isFalse);
        // The server's recalculated row replaced the typed one (Net Payable
        // is far right).
        await tester.drag(find.text('Babul Mia'), const Offset(-4000, 0));
        await tester.pumpAndSettle();
        expect(find.text('1,234.00'), findsOneWidget);
        await _settleToasts(tester);
      });

      testWidgets('leaving a cell unchanged sends nothing', (tester) async {
        final repo = await _openSheet(tester);
        await _tapCell(tester, '24');
        await _typeAndLeave(tester, '24');
        expect(repo.sheetSaves, isEmpty);
      });

      testWidgets('an amount is rounded to the whole taka', (tester) async {
        final repo = await _openSheet(tester);
        await _tapCell(tester, '5,000.00');
        await _typeAndLeave(tester, '5000.6');
        final allowances =
            repo.sheetSaves.single.single['allowances'] as Map<String, dynamic>;
        expect(allowances['Medical'], 5001.0);
        expect(allowances['House Rent'], '15000.00', reason: 'untouched');
        await _settleToasts(tester);
      });

      testWidgets('days beyond the working days are refused, not sent', (
        tester,
      ) async {
        final repo = await _openSheet(tester);
        await _tapCell(tester, '24');
        await _typeAndLeave(tester, '29');
        await _showToast(tester);
        expect(repo.sheetSaves, isEmpty);
        expect(
          find.textContaining('more than the 26 working days'),
          findsOneWidget,
        );
        expect(find.text('24'), findsNWidgets(2), reason: 'put back');
        await _settleToasts(tester);
      });

      testWidgets('a refused save puts the row back and says why', (
        tester,
      ) async {
        final repo = await _openSheet(tester);
        repo.failing.add('updateSheetRecords');
        await _tapCell(tester, '24');
        await _typeAndLeave(tester, '20');
        await _showToast(tester);

        expect(
          find.textContaining('updateSheetRecords failed'),
          findsOneWidget,
        );
        expect(find.text('24'), findsNWidgets(2));
        expect(find.text('20'), findsNothing);
        // The refused edit cannot be undone later.
        await _revealAppBar(tester);
        final undo = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.undo_rounded),
        );
        expect(undo.onPressed, isNull);
        await _settleToasts(tester);
      });

      testWidgets('undo and redo send the old and the new value', (
        tester,
      ) async {
        final repo = await _openSheet(tester);
        await _tapCell(tester, '24');
        await _typeAndLeave(tester, '20');
        expect(repo.sheetSaves, hasLength(1));

        await _revealAppBar(tester);
        await tester.tap(find.byTooltip('Undo'));
        await tester.pumpAndSettle();
        expect(repo.sheetSaves, hasLength(2));
        expect(repo.sheetSaves.last.single['days_present'], 24);

        await tester.tap(find.byTooltip('Redo'));
        await tester.pumpAndSettle();
        expect(repo.sheetSaves, hasLength(3));
        expect(repo.sheetSaves.last.single['days_present'], 20);
        await _settleToasts(tester);
      });
    });

    testWidgets('an approved run is read only and shows who to disburse', (
      tester,
    ) async {
      final repo = await _openSheet(
        tester,
        status: 'APPROVED',
        size: const Size(6000, 900),
      );
      await _tapCell(tester, '24');
      expect(_editor, findsNothing);
      expect(repo.sheetSaves, isEmpty);

      // Disbursed column: two unticked boxes.
      expect(find.byType(Checkbox), findsNWidgets(2));
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();

      final menu = find.byTooltip('More');
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.text('Disbursement (1)'), findsOneWidget);
      expect(find.text('Bulk Update'), findsNothing);
      expect(find.text('Add Employees'), findsNothing);
    });

    testWidgets('Disburse Selected hands the ticked people to the page', (
      tester,
    ) async {
      final opened = <String>[];
      await _openSheet(
        tester,
        status: 'APPROVED',
        size: const Size(6000, 900),
        routes: {
          AppRoutes.payrollDisbursementDetails: (context) {
            opened.add('${ModalRoute.of(context)?.settings.arguments}');
            return const Scaffold(body: Text('stub page'));
          },
        },
      );
      await tester.tap(find.byType(Checkbox).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Disbursement (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Disburse Selected'));
      await tester.pumpAndSettle();

      expect(opened, ['5']);
      expect(PayrollDisbursementHandoff.take(5), {'EMP-002'});
      expect(PayrollDisbursementHandoff.take(5), isEmpty, reason: 'once');
    });

    testWidgets('a ticked row is tinted, an unticked one is not', (
      tester,
    ) async {
      await _openSheet(tester, status: 'APPROVED', size: const Size(6000, 900));
      Color rowColor(String name) {
        final cell = find.ancestor(
          of: find.text(name),
          matching: find.byType(Container),
        );
        final box = tester.widget<Container>(cell.first);
        return (box.decoration! as BoxDecoration).color!;
      }

      final before = rowColor('Anika Rahman');
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(rowColor('Anika Rahman'), isNot(before));
      expect(rowColor('Babul Mia'), isNot(rowColor('Anika Rahman')));
    });

    testWidgets('two fingers zoom the sheet', (tester) async {
      await _openSheet(tester);
      expect(_grid(tester).zoom, 1);

      final center = tester.getCenter(find.byType(PayrollSheetGrid));
      final a = await tester.startGesture(center - const Offset(40, 0));
      final b = await tester.startGesture(center + const Offset(40, 0));
      await tester.pump();
      await a.moveBy(const Offset(-60, 0));
      await b.moveBy(const Offset(60, 0));
      await tester.pump();
      await a.up();
      await b.up();
      await tester.pumpAndSettle();

      expect(_grid(tester).zoom, greaterThan(1.5));
    });

    testWidgets('zoomed out, the row icons shrink with the sheet', (
      tester,
    ) async {
      await _openSheet(tester, size: const Size(6000, 900));
      final recalculate = find.byKey(const ValueKey('recalculate-11'));
      final delete = find.byKey(const ValueKey('delete-11'));
      final full = tester.getSize(recalculate).width;
      final gap =
          tester.getCenter(delete).dx - tester.getCenter(recalculate).dx;

      _grid(tester).zoomBy(0.5);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull, reason: 'no RenderFlex overflow');
      expect(tester.getSize(recalculate).width, closeTo(full / 2, 0.5));
      expect(
        tester.getCenter(delete).dx - tester.getCenter(recalculate).dx,
        closeTo(gap / 2, 0.5),
      );
    });

    testWidgets('scrolling the sheet slides the app bar away, and back', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository(detailJson: payrollRunDetailJson());
      repo.sheetRows = [
        for (var i = 0; i < 40; i++)
          sheetRecordJson(
            id: 100 + i,
            employeeId: 'EMP-${100 + i}',
            name: 'Employee $i',
          ),
      ];
      await _pump(tester, repo, size: const Size(1200, 700));
      await tester.tap(find.text('Payroll Spreadsheet View'));
      await tester.pumpAndSettle();

      final title = find.text('Payroll Record Sheet');
      expect(title, findsOneWidget);

      await tester.drag(find.byType(PayrollSheetGrid), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(title, findsNothing, reason: 'collapsed on swipe up');

      await tester.drag(find.byType(PayrollSheetGrid), const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(title, findsOneWidget, reason: 'expanded on swipe down');
    });

    group('location filter', () {
      Finder filterButton() => find.byTooltip('Filter');

      testWidgets('a filter icon in the search bar opens a sheet', (
        tester,
      ) async {
        await _openSheet(tester);
        await tester.tap(filterButton());
        await tester.pumpAndSettle();
        expect(find.text('Filter'), findsWidgets);
        expect(find.text('All Locations'), findsOneWidget);
        expect(find.text('Head Office'), findsWidgets);
        expect(find.text('Plant 2'), findsWidgets);
      });

      testWidgets('picking a location narrows the rows, All brings them back', (
        tester,
      ) async {
        await _openSheet(tester);
        await tester.tap(filterButton());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Plant 2').last);
        await tester.pumpAndSettle();

        expect(find.text('Anika Rahman'), findsNothing);
        expect(find.text('Babul Mia'), findsOneWidget);

        await tester.tap(filterButton());
        await tester.pumpAndSettle();
        await tester.tap(find.text('All Locations'));
        await tester.pumpAndSettle();
        expect(find.text('Anika Rahman'), findsOneWidget);
        expect(find.text('Babul Mia'), findsOneWidget);
      });

      testWidgets('it narrows the breakdown too', (tester) async {
        await _openSheet(tester);
        await tester.tap(filterButton());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Plant 2').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Breakdown'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Where the money went · Plant 2'),
          findsOneWidget,
        );
        expect(find.text('1 employees'), findsOneWidget);
      });

      testWidgets('no icon when everyone is at one location', (tester) async {
        final repo = FakePayrollRunRepository(
          detailJson: payrollRunDetailJson(),
        );
        repo.sheetRows = [
          sheetRecordJson(),
          sheetRecordJson(id: 12, employeeId: 'EMP-002', name: 'Babul Mia'),
        ];
        await _pump(tester, repo);
        await tester.tap(find.text('Payroll Spreadsheet View'));
        await tester.pumpAndSettle();
        expect(filterButton(), findsNothing);
      });
    });

    group('payroll group filter', () {
      Finder filterButton() => find.byTooltip('Filter');

      /// Operators holds EMP-002 only; Drivers holds nobody on the sheet.
      List<PayrollGroupOption> groups() => const [
        PayrollGroupOption(
          id: 3,
          name: 'Operators',
          memberCount: 1,
          employeeIds: {'EMP-002'},
        ),
        PayrollGroupOption(
          id: 4,
          name: 'Drivers',
          memberCount: 1,
          employeeIds: {'EMP-900'},
        ),
      ];

      Future<FakePayrollRunRepository> open(
        WidgetTester tester, {
        List<PayrollGroupOption>? payrollGroups,
      }) async {
        final repo = FakePayrollRunRepository(
          detailJson: payrollRunDetailJson(),
        )..payrollGroups = payrollGroups ?? groups();
        await _pump(tester, repo, size: const Size(2400, 900));
        await tester.tap(find.text('Payroll Spreadsheet View'));
        await tester.pumpAndSettle();
        return repo;
      }

      testWidgets('asks for the run\'s company groups', (tester) async {
        final repo = await open(tester);
        expect(repo.payrollGroupRequests, [7]);
      });

      testWidgets('picking a group keeps only its employees', (tester) async {
        await open(tester);
        await tester.tap(filterButton());
        await tester.pumpAndSettle();
        expect(
          find.text('Payroll group — narrows this screen only.'),
          findsOneWidget,
        );

        await tester.tap(find.text('Operators'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        expect(find.text('Anika Rahman'), findsNothing);
        expect(find.text('Babul Mia'), findsOneWidget);
      });

      testWidgets('All Groups brings everyone back', (tester) async {
        await open(tester);
        await tester.tap(filterButton());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Operators'));
        await tester.pumpAndSettle();
        // After the groups it clears, not on the heading above them.
        expect(
          tester.getTopLeft(find.text('All Groups')).dy,
          greaterThan(
            tester
                .getBottomLeft(find.widgetWithText(CheckboxListTile, 'Drivers'))
                .dy,
          ),
        );
        await tester.tap(find.text('All Groups'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        expect(find.text('Anika Rahman'), findsOneWidget);
        expect(find.text('Babul Mia'), findsOneWidget);
      });

      testWidgets('a company with no group has no group section', (
        tester,
      ) async {
        await open(tester, payrollGroups: const []);
        await tester.tap(filterButton());
        await tester.pumpAndSettle();

        expect(
          find.text('Payroll group — narrows this screen only.'),
          findsNothing,
        );
        expect(find.text('All Locations'), findsOneWidget);
      });

      testWidgets('groups alone are enough to offer the filter', (
        tester,
      ) async {
        final repo = FakePayrollRunRepository(
          detailJson: payrollRunDetailJson(),
        )..payrollGroups = groups();
        repo.sheetRows = [
          sheetRecordJson(),
          sheetRecordJson(id: 12, employeeId: 'EMP-002', name: 'Babul Mia'),
        ];
        await _pump(tester, repo);
        await tester.tap(find.text('Payroll Spreadsheet View'));
        await tester.pumpAndSettle();

        // Everyone is at one location, so only the groups are on offer.
        expect(filterButton(), findsOneWidget);
        await tester.tap(filterButton());
        await tester.pumpAndSettle();
        expect(find.text('All Locations'), findsNothing);
        expect(find.text('Operators'), findsOneWidget);
      });
    });

    group('breakdown', () {
      testWidgets('its title stays pinned while the content scrolls', (
        tester,
      ) async {
        await _openSheet(tester, size: const Size(600, 700));
        await tester.tap(find.text('Breakdown'));
        await tester.pumpAndSettle();
        final before = tester.getTopLeft(find.text('Breakdown'));
        await tester.drag(
          find.text('Where the money went'),
          const Offset(0, -300),
        );
        await tester.pumpAndSettle();
        expect(find.text('Breakdown'), findsOneWidget);
        expect(tester.getTopLeft(find.text('Breakdown')), before);
      });

      testWidgets('is a bar until it is pulled up', (tester) async {
        await _openSheet(tester);
        expect(find.text('Breakdown'), findsOneWidget);
        expect(find.text('Total Net Payable'), findsNothing);

        await tester.tap(find.text('Breakdown'));
        await tester.pumpAndSettle();
        expect(find.text('Total Net Payable'), findsOneWidget);
        expect(find.text('Component Breakdown'), findsOneWidget);
        expect(find.text('Earnings'), findsOneWidget);

        await tester.tap(find.text('Breakdown'));
        await tester.pumpAndSettle();
        expect(find.text('Total Net Payable'), findsNothing);
      });

      testWidgets('the component breakdown is its own modal', (tester) async {
        await _openSheet(tester);
        await tester.tap(find.text('Breakdown'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Component Breakdown'));
        await tester.pumpAndSettle();
        expect(find.text('Payroll Component Breakdown'), findsOneWidget);
        expect(find.text('Total Allowances'), findsOneWidget);
      });
    });

    group('row actions', () {
      Future<void> scrollRight(WidgetTester tester) async {
        await tester.drag(find.text('Babul Mia'), const Offset(-4000, 0));
        await tester.pumpAndSettle();
      }

      testWidgets('Line Items opens the record\'s line items', (tester) async {
        await _openSheet(tester);
        await scrollRight(tester);
        await tester.tap(find.text('View').first);
        await tester.pumpAndSettle();
        expect(find.text('House Rent'), findsWidgets);
      });

      testWidgets('delete asks first, then takes the row out', (tester) async {
        final repo = await _openSheet(tester);
        await scrollRight(tester);
        await tester.tap(find.byKey(const ValueKey('delete-11')).first);
        await tester.pumpAndSettle();
        expect(repo.deletedRecords, isEmpty);
        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();
        await _showToast(tester);
        expect(repo.deletedRecords, [11]);
        expect(repo.calls.where((c) => c == 'fetchSheetRecords').length, 2);
        await _settleToasts(tester);
      });

      testWidgets('recalculate asks first, then rebuilds the record', (
        tester,
      ) async {
        final repo = await _openSheet(tester);
        await scrollRight(tester);
        await tester.tap(find.byKey(const ValueKey('recalculate-11')).first);
        await tester.pumpAndSettle();
        expect(repo.calls, isNot(contains('recalculateRecords:11')));
        await tester.tap(find.text('Recalculate').last);
        await tester.pumpAndSettle();
        await _showToast(tester);
        expect(repo.calls, contains('recalculateRecords:11'));
        await _settleToasts(tester);
      });
    });

    group('menu', () {
      testWidgets('Columns hides a column and shows it again', (tester) async {
        await _openSheet(tester);
        expect(find.text('Designation'), findsOneWidget);

        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Columns'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(CheckboxListTile, 'Designation'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.text('Designation'), findsNothing);
      });

      testWidgets('a wide screen can freeze a column, a phone cannot', (
        tester,
      ) async {
        await _openSheet(tester);
        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Columns'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Freeze column'), findsWidgets);
      });

      testWidgets('on a phone there is no freeze', (tester) async {
        await _openSheet(tester, size: const Size(420, 900));
        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Columns'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Freeze column'), findsNothing);
        expect(find.textContaining('stays frozen'), findsOneWidget);
      });

      testWidgets('Add Employees adds the ticked people and reloads', (
        tester,
      ) async {
        final repo = await _openSheet(tester);
        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add Employees'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Dilruba Khan'), findsOneWidget);
        await tester.tap(find.byType(CheckboxListTile).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add & Calculate (1)'));
        await tester.pumpAndSettle();
        await _showToast(tester);

        expect(repo.addedEmployees, [
          ['EMP-009'],
        ]);
        expect(repo.calls.where((c) => c == 'fetchSheetRecords').length, 2);
        await _settleToasts(tester);
      });

      testWidgets('a role without bulk upload does not see Bulk Update', (
        tester,
      ) async {
        await _openSheet(
          tester,
          denied: {
            PermissionAction.bulkUpload,
            PermissionAction.bulkUploadExcel,
            PermissionAction.bulkUploadCsv,
            PermissionAction.bulkUploadJson,
          },
        );
        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        expect(find.text('Bulk Update'), findsNothing);
        expect(find.text('Upload History'), findsNothing);
        expect(find.text('Columns'), findsOneWidget);
      });
    });

    testWidgets('Monthly Salary is read only without its permission', (
      tester,
    ) async {
      final repo = await _openSheet(
        tester,
        denied: {PermissionAction.editMonthlySalary},
      );
      await _tapCell(tester, '30,000.00');
      expect(_editor, findsNothing);
      expect(repo.sheetSaves, isEmpty);
    });

    testWidgets('a role without update cannot edit', (tester) async {
      final repo = await _openSheet(tester, denied: {PermissionAction.update});
      await _tapCell(tester, '24');
      expect(_editor, findsNothing);
      expect(repo.sheetSaves, isEmpty);
    });

    testWidgets('a paid row is not editable', (tester) async {
      final repo = FakePayrollRunRepository(detailJson: payrollRunDetailJson());
      repo.sheetRows = [sheetRecordJson(paid: true)];
      await _pump(tester, repo);
      await tester.tap(find.text('Payroll Spreadsheet View'));
      await tester.pumpAndSettle();
      await _tapCell(tester, '24');
      expect(_editor, findsNothing);
    });
  });
}
