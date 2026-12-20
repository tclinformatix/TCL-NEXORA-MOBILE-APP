import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/pay_period_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_run_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/payrollRepositories/pay_period_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_cost_center_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_run_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/screens/payroll/modals/pay_period_modals.dart';
import 'package:nexora/screens/payroll/modals/payroll_run_modals.dart';
import 'package:nexora/screens/payroll/pay_period_details_screen.dart';
import 'package:nexora/screens/payroll/pay_period_screen.dart';
import 'package:nexora/screens/payroll/utils/pay_period_utils.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bank_advice_fixtures.dart' show FeatureGatedPermissions;
import '../helpers/my_advance_fixtures.dart' show FakeAuthProvider;
import '../helpers/pay_period_fixtures.dart';
import '../helpers/payroll_run_fixtures.dart'
    show FakePayrollCostCenterRepository, FakePayrollRunRepository;

Future<void> _pump(
  WidgetTester tester, {
  required Widget home,
  required List<SingleChildWidget> providers,
  Set<String> denied = const {},
  Map<String, WidgetBuilder> routes = const {},
}) async {
  // A phone-width window, tall enough for a whole form. The test font is far
  // wider than the real one, so rows that fit on a phone overflow here (the
  // shared selection bar and chart legend among them); nothing else is excused.
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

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
        ...providers,
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: routes,
          home: home,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// A toast cannot be asserted after `pumpAndSettle` (its progress bar animates
/// until it closes), so step through its entrance by hand.
Future<void> _showToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

/// Opens the menu of the card that contains [text] and picks [entry].
Future<void> _pickFromMenu(
  WidgetTester tester, {
  required String text,
  required String entry,
}) async {
  final cardFinder = find.ancestor(
    of: find.text(text),
    matching: find.byType(PayPeriodListCard),
  );
  await tester.tap(find.descendant(of: cardFinder, matching: _menuButtons));
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

Finder _submitIn(Type form) => find.descendant(
  of: find.byType(form),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _expandFab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ExpandableFab),
      matching: find.byType(FloatingActionButton),
    ),
  );
  await tester.pumpAndSettle();
}

/// Picks [day] of the month the date picker opens on, in the open picker.
Future<void> _pickDay(WidgetTester tester, String label, int day) async {
  await tester.tap(_field(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text('$day'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

String _thisMonth(int day) =>
    payPeriodApiDate(DateTime(DateTime.now().year, DateTime.now().month, day));

void main() {
  // ── List ───────────────────────────────────────────────────────────────────

  group('Pay Periods', () {
    Future<FakePayPeriodRepository> open(
      WidgetTester tester, {
      FakePayPeriodRepository? repository,
      Set<String> denied = const {},
      Map<String, WidgetBuilder> routes = const {},
    }) async {
      final repo = repository ?? FakePayPeriodRepository();
      await _pump(
        tester,
        home: const PayPeriodScreen(),
        denied: denied,
        routes: routes,
        providers: [
          ChangeNotifierProvider(
            create: (_) => PayPeriodProvider(repository: repo),
          ),
        ],
      );
      return repo;
    }

    testWidgets('lists the company\'s periods as cards', (tester) async {
      final repo = await open(tester);

      expect(find.text('Pay Periods'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('March 2026'), findsOneWidget);
      expect(find.text('February 2026'), findsOneWidget);
      expect(find.text('January 2026'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Processing'), findsOneWidget);
      expect(find.text('Finalized'), findsOneWidget);
      expect(find.text('31 days'), findsNWidgets(2));
      expect(find.text('28 days'), findsOneWidget);
      expect(
        find.text('Period: 01 Mar 2026 – 31 Mar 2026', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Payment: 05 Apr 2026', findRichText: true),
        findsOneWidget,
      );
      expect(repo.listQueries.single['company_id'], 7);
    });

    testWidgets('says so when there are none, and offers both ways in', (
      tester,
    ) async {
      await open(tester, repository: FakePayPeriodRepository(periods: []));

      expect(find.text('No Pay Periods Found'), findsOneWidget);
      expect(find.text('Create Pay Period'), findsOneWidget);
      expect(find.text('Generate Periods'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await open(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a failed list says why', (tester) async {
      await open(
        tester,
        repository: FakePayPeriodRepository()
          ..listError = apiError('Company ID is required'),
      );

      expect(find.text('Company ID is required'), findsOneWidget);
    });

    testWidgets('a tap on a card opens that period\'s page', (tester) async {
      Object? received;
      await open(
        tester,
        routes: {
          AppRoutes.payPeriodDetails: (context) {
            received = ModalRoute.of(context)?.settings.arguments;
            return const Scaffold(body: Text('period page'));
          },
        },
      );

      await tester.tap(find.text('February 2026'));
      await tester.pumpAndSettle();

      expect(find.text('period page'), findsOneWidget);
      expect(received, 2);
    });

    testWidgets('the menu keeps only the permitted actions', (tester) async {
      await open(tester, denied: const {'update', 'audit-view'});

      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('March 2026'),
            matching: find.byType(PayPeriodListCard),
          ),
          matching: _menuButtons,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('View'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('View History'), findsNothing);
    });

    testWidgets('a period the server will not delete has no Delete', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('February 2026'),
            matching: find.byType(PayPeriodListCard),
          ),
          matching: _menuButtons,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('View shows the period\'s own fields, payroll dates included', (
      tester,
    ) async {
      final repo = await open(tester);

      await _pickFromMenu(tester, text: 'January 2026', entry: 'View');

      expect(repo.detailRequests, [1]);
      expect(find.byType(PayPeriodDetailsSheet), findsOneWidget);
      expect(find.text('Pay Period Details'), findsOneWidget);
      expect(find.text('ID: #1'), findsOneWidget);
      expect(find.text('31 days'), findsWidgets);
      expect(find.text('01 Feb 2026'), findsOneWidget);
      expect(find.text('03 Feb 2026'), findsOneWidget);
      expect(find.text('Tanvir Constructions (TCL)'), findsOneWidget);
    });

    testWidgets('a failed View offers a retry', (tester) async {
      final repo = await open(tester);
      repo.detailError = apiError('Pay period does not exist', statusCode: 404);

      await _pickFromMenu(tester, text: 'January 2026', entry: 'View');
      expect(find.text('Pay period does not exist'), findsOneWidget);

      repo.detailError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Pay period does not exist'), findsNothing);
      expect(find.text('ID: #1'), findsOneWidget);
    });

    testWidgets('delete asks first, then removes the period', (tester) async {
      final repo = await open(tester);

      await _pickFromMenu(tester, text: 'March 2026', entry: 'Delete');
      expect(find.text('Delete Pay Period'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [3]);
      expect(find.text('March 2026'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the period', (tester) async {
      final repo = await open(tester);
      repo.mutationError = apiError('Cannot delete pay period');

      await _pickFromMenu(tester, text: 'March 2026', entry: 'Delete');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.text('March 2026'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('edit starts from the row and sends the whole record', (
      tester,
    ) async {
      final repo = await open(tester);

      await _pickFromMenu(tester, text: 'March 2026', entry: 'Edit');
      expect(find.byType(PayPeriodFormModal), findsOneWidget);
      expect(find.text('Edit Pay Period'), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Period Name')).controller?.text,
        'March 2026',
      );
      expect(
        tester.widget<TextField>(_field('Start Date')).controller?.text,
        '01-03-2026',
      );
      expect(
        tester.widget<TextField>(_field('End Date')).controller?.text,
        '31-03-2026',
      );
      expect(
        tester.widget<TextField>(_field('Payment Date')).controller?.text,
        '05-04-2026',
      );

      await tester.enterText(_field('Period Name'), 'Mar 2026');
      await tester.tap(_submitIn(PayPeriodFormModal));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data, {
        'company': 7,
        'period_name': 'Mar 2026',
        'start_date': '2026-03-01',
        'end_date': '2026-03-31',
        'payment_date': '2026-04-05',
        'status': 'OPEN',
      });
      await _settleToasts(tester);
    });

    testWidgets('a finalized period\'s status is locked, and says why', (
      tester,
    ) async {
      await open(tester);

      await _pickFromMenu(tester, text: 'January 2026', entry: 'Edit');

      expect(
        find.text(
          'This pay period is finalized, so its status can no longer be '
          'changed.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a payment date before the end date stays in the form', (
      tester,
    ) async {
      final repo = await open(tester);

      await _pickFromMenu(tester, text: 'March 2026', entry: 'Edit');
      // The payment date opens on April; go back to March 15th, before the
      // period ends on the 31st.
      await tester.tap(_field('Payment Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.tap(_submitIn(PayPeriodFormModal));
      await _showToast(tester);

      expect(
        find.text('Payment date should be on or after the end date'),
        findsOneWidget,
      );
      expect(find.byType(PayPeriodFormModal), findsOneWidget);
      expect(repo.updated, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('create locks the company and asks for a name first', (
      tester,
    ) async {
      final repo = await open(tester, denied: const {'audit-view-model'});

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Create Pay Period'));
      await tester.pumpAndSettle();
      expect(find.byType(PayPeriodFormModal), findsOneWidget);
      expect(find.text('Create Pay Period'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(PayPeriodFormModal),
          matching: find.text('Tanvir Constructions'),
        ),
        findsOneWidget,
      );

      await tester.tap(_submitIn(PayPeriodFormModal));
      await _showToast(tester);

      expect(find.text('Please enter a period name'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('create sends the new period, open by default', (tester) async {
      final repo = await open(tester, denied: const {'audit-view-model'});

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Create Pay Period'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('Period Name'), 'April 2026');
      await _pickDay(tester, 'Start Date', 3);
      await _pickDay(tester, 'End Date', 20);
      await _pickDay(tester, 'Payment Date', 25);
      await tester.tap(_submitIn(PayPeriodFormModal));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single, {
        'company': 7,
        'period_name': 'April 2026',
        'start_date': _thisMonth(3),
        'end_date': _thisMonth(20),
        'payment_date': _thisMonth(25),
        'status': 'OPEN',
      });
      await _settleToasts(tester);
    });

    testWidgets('an end date before the start stays in the form', (
      tester,
    ) async {
      final repo = await open(tester, denied: const {'audit-view-model'});

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Create Pay Period'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('Period Name'), 'Backwards');
      await _pickDay(tester, 'Start Date', 20);
      await _pickDay(tester, 'End Date', 3);
      await _pickDay(tester, 'Payment Date', 25);
      await tester.tap(_submitIn(PayPeriodFormModal));
      await _showToast(tester);

      expect(
        find.text('End date cannot be before the start date'),
        findsOneWidget,
      );
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('create is not offered without the permission', (tester) async {
      await open(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byTooltip('Create Pay Period'), findsNothing);
      expect(find.byTooltip('Generate Pay Periods'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('generate asks for a start date, then sends the run', (
      tester,
    ) async {
      final repo = await open(tester, denied: const {'audit-view-model'});

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Generate Pay Periods'));
      await tester.pumpAndSettle();
      expect(find.byType(PayPeriodGenerateModal), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Periods Count')).controller?.text,
        '12',
      );

      await tester.tap(_submitIn(PayPeriodGenerateModal));
      await _showToast(tester);
      expect(
        find.text('Please choose the date the first period starts'),
        findsOneWidget,
      );
      await _settleToasts(tester);

      await _pickDay(tester, 'Start Date', 1);
      await tester.enterText(_field('Periods Count'), '6');
      await tester.tap(_submitIn(PayPeriodGenerateModal));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.generated.single, {
        'company_id': 7,
        'start_date': _thisMonth(1),
        'periods_count': 6,
      });
      await _settleToasts(tester);
    });

    testWidgets('generate refuses a count outside 1 – 60', (tester) async {
      final repo = await open(tester, denied: const {'audit-view-model'});

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Generate Pay Periods'));
      await tester.pumpAndSettle();
      await _pickDay(tester, 'Start Date', 1);
      await tester.enterText(_field('Periods Count'), '61');
      await tester.tap(_submitIn(PayPeriodGenerateModal));
      await _showToast(tester);

      expect(
        find.text('Periods count must be between 1 and 60'),
        findsOneWidget,
      );
      expect(repo.generated, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('searching asks the backend, once typing settles', (
      tester,
    ) async {
      final repo = await open(tester);

      await tester.enterText(find.byType(TextField).first, 'feb');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'feb');
    });

    testWidgets('the status filter narrows the list', (tester) async {
      final repo = await open(tester);

      await tester.tap(find.byTooltip('Pay Period Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All Statuses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Closed').last);
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['status'], 'CLOSED');
    });

    // ── Selection mode ───────────────────────────────────────────────────────

    testWidgets('a long press starts selection mode with that row ticked', (
      tester,
    ) async {
      await open(tester);

      await tester.longPress(find.text('March 2026'));
      await tester.pumpAndSettle();

      expect(find.text('1 Selected'), findsOneWidget);
      expect(find.text('Select All'), findsOneWidget);
      expect(find.text('Update Status'), findsOneWidget);
      // The cards' own menus step aside while selecting.
      expect(_menuButtons, findsNothing);
    });

    testWidgets('the app bar menu starts it with nothing ticked', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bulk Status Update'));
      await tester.pumpAndSettle();

      expect(find.text('0 Selected'), findsOneWidget);
      final button = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Update Status'),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('without update there is no selection mode', (tester) async {
      await open(tester, denied: const {'update'});

      expect(find.byTooltip('More'), findsNothing);
      await tester.longPress(find.text('March 2026'));
      await tester.pumpAndSettle();
      expect(find.text('1 Selected'), findsNothing);
    });

    testWidgets('select all ticks the page, again clears it, cancel leaves', (
      tester,
    ) async {
      await open(tester);
      await tester.longPress(find.text('March 2026'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();
      expect(find.text('3 Selected'), findsOneWidget);
      expect(find.text('Deselect All'), findsOneWidget);

      await tester.tap(find.text('Deselect All'));
      await tester.pumpAndSettle();
      expect(find.text('0 Selected'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Pay Periods'), findsOneWidget);
      expect(find.text('Select All'), findsNothing);
    });

    testWidgets('bulk status update sends the ticked periods', (tester) async {
      final repo = await open(tester);

      await tester.longPress(find.text('March 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('February 2026'));
      await tester.pumpAndSettle();
      expect(find.text('2 Selected'), findsOneWidget);

      await tester.tap(find.text('Update Status'));
      await tester.pumpAndSettle();
      expect(find.byType(PayPeriodBulkStatusModal), findsOneWidget);
      expect(
        find.text('You have selected 2 pay periods to update.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Select Status'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Closed').last);
      await tester.pumpAndSettle();
      await tester.tap(_submitIn(PayPeriodBulkStatusModal));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.bulkUpdates.single.status, 'CLOSED');
      expect(repo.bulkUpdates.single.ids.toSet(), {3, 2});
      expect(find.text('2 Selected'), findsNothing);
      expect(find.text('Pay Periods'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a status must be chosen first', (tester) async {
      final repo = await open(tester);
      await tester.longPress(find.text('March 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update Status'));
      await tester.pumpAndSettle();

      await tester.tap(_submitIn(PayPeriodBulkStatusModal));
      await _showToast(tester);

      expect(find.text('Please select the new status'), findsOneWidget);
      expect(repo.bulkUpdates, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a refused bulk update keeps the selection', (tester) async {
      final repo = await open(tester);
      repo.mutationError = apiError(
        'Cannot change status of a finalized pay period.',
      );
      await tester.longPress(find.text('March 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update Status'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select Status'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open').last);
      await tester.pumpAndSettle();
      await tester.tap(_submitIn(PayPeriodBulkStatusModal));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.bulkUpdates, isEmpty);
      expect(find.text('1 Selected'), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  // ── Details ────────────────────────────────────────────────────────────────

  group('Pay Period details', () {
    Future<FakePayPeriodRepository> open(
      WidgetTester tester, {
      FakePayPeriodRepository? repository,
      Set<String> denied = const {},
      Map<String, WidgetBuilder> routes = const {},
    }) async {
      final repo = repository ?? FakePayPeriodRepository();
      final runRepo = FakePayrollRunRepository();
      final centres = FakePayrollCostCenterRepository();
      await _pump(
        tester,
        home: const PayPeriodDetailsScreen(periodId: 3),
        denied: denied,
        routes: routes,
        providers: [
          Provider<PayPeriodRepository>.value(value: repo),
          Provider<PayrollRunRepository>.value(value: runRepo),
          Provider<PayrollCostCenterRepository>.value(value: centres),
          ChangeNotifierProvider(
            create: (_) => PayrollRunProvider(
              repository: runRepo,
              costCenterRepository: centres,
            ),
          ),
        ],
      );
      return repo;
    }

    Future<void> openTab(WidgetTester tester, String title) async {
      await tester.tap(
        find.descendant(of: find.byType(TabBar), matching: find.text(title)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the three tabs, named as the brief says', (
      tester,
    ) async {
      final repo = await open(tester);

      // The app bar's title, and the period card's caption.
      expect(find.text('Pay Period'), findsWidgets);
      expect(find.text('March 2026'), findsWidgets);
      for (final title in const ['Overview', 'Runs', 'Disbursements']) {
        expect(
          find.descendant(of: find.byType(TabBar), matching: find.text(title)),
          findsOneWidget,
        );
      }
      expect(repo.dashboardRequests, [3]);
    });

    testWidgets('the Overview opens with the period, then the KPI tiles', (
      tester,
    ) async {
      await open(tester);

      expect(find.text('Processing'), findsOneWidget);
      expect(find.text('01 Mar 2026 – 31 Mar 2026'), findsOneWidget);
      expect(find.text('05 Apr 2026'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('01 Apr 2026'), findsOneWidget);

      // The six tiles, with the figures of the dashboard.
      for (final label in const [
        'Employees',
        'Gross Pay',
        'Net Pay',
        'Disbursed',
        'Arrears Raised',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      expect(find.text('60'), findsOneWidget);
      expect(find.text('3 payroll runs'), findsOneWidget);
      expect(find.text('750,000.00'), findsOneWidget);
      expect(find.text('90,000.00'), findsWidgets);
      expect(find.text('660,000.00'), findsOneWidget);
      expect(find.text('37.9%'), findsOneWidget);
      expect(find.text('25 of 60'), findsOneWidget);
      expect(find.text('12,000.00'), findsOneWidget);
      expect(find.text('3,500.00 recovered'), findsOneWidget);
    });

    testWidgets('the KPI tiles sit above every chart and list', (tester) async {
      await open(tester);

      double top(String text) => tester.getTopLeft(find.text(text).first).dy;

      final tiles = [
        top('Employees'),
        top('Gross Pay'),
        top('Net Pay'),
        top('Disbursed'),
        top('Arrears Raised'),
      ];
      final below = [
        top('Net Pay by Run Status'),
        top('Needs Attention'),
        top('Net Pay by Location'),
        top('Net Pay by Department'),
        top('Earnings'),
      ];
      for (final t in tiles) {
        for (final b in below) {
          expect(t, lessThan(b));
        }
      }
    });

    testWidgets('then the charts, what needs attention and the lists', (
      tester,
    ) async {
      await open(tester);

      expect(find.text('Net Pay by Run Status'), findsOneWidget);
      expect(find.text('Needs Attention'), findsOneWidget);
      expect(find.text('Awaiting Disbursement'), findsOneWidget);
      expect(find.text('Payroll Runs'), findsOneWidget);
      expect(
        find.text(
          '1 run(s) in this period have not been calculated: March Draft.',
        ),
        findsOneWidget,
      );
      expect(find.text('Review'), findsOneWidget);
      expect(find.text('Action needed'), findsOneWidget);
      expect(find.text('Net Pay by Location'), findsOneWidget);
      expect(find.text('Net Pay by Department'), findsOneWidget);
    });

    testWidgets('earnings, deductions and recovery come last', (tester) async {
      await open(tester);

      await tester.dragUntilVisible(
        find.text('Loan Recovery Due This Period'),
        find.byType(ListView).first,
        const Offset(0, -300),
      );

      expect(find.text('Base Salary'), findsOneWidget);
      expect(find.text('600,000.00'), findsOneWidget);
      expect(find.text('In the order payroll applies them'), findsOneWidget);
      expect(find.text('Loan Recovery'), findsOneWidget);
      expect(find.text('Tax'), findsOneWidget);
      expect(find.text('18,000.00'), findsOneWidget);
      expect(find.text('4 loan(s)'), findsOneWidget);
      expect(find.text('Advance Recovery Due This Period'), findsOneWidget);
      expect(find.text('2 advance(s)'), findsOneWidget);
    });

    testWidgets('the recovery tiles open the loan and advance reports', (
      tester,
    ) async {
      await open(
        tester,
        routes: {
          AppRoutes.loanReports: (_) =>
              const Scaffold(body: Text('loan reports')),
          AppRoutes.salaryAdvanceReports: (_) =>
              const Scaffold(body: Text('advance reports')),
        },
      );

      // The tiles sit at the foot of a long page, which builds them only when
      // they come near. Then press them through their own callback.
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
      await tester.pumpAndSettle();
      AnalyticsKpiTile tile(String label) => tester.widget(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(AnalyticsKpiTile),
        ),
      );

      tile('Loan Recovery Due This Period').onTap!();
      await tester.pumpAndSettle();
      expect(find.text('loan reports'), findsOneWidget);

      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      tile('Advance Recovery Due This Period').onTap!();
      await tester.pumpAndSettle();
      expect(find.text('advance reports'), findsOneWidget);
    });

    testWidgets('nothing needing attention says so', (tester) async {
      await open(
        tester,
        repository: FakePayPeriodRepository(
          dashboardJson: payPeriodDashboardJson(alerts: const []),
        ),
      );

      expect(
        find.text('Nothing needs attention in this period.'),
        findsOneWidget,
      );
    });

    testWidgets('the Runs tab lists each run with its totals', (tester) async {
      await open(tester);

      await openTab(tester, 'Runs');

      expect(find.text('March HO Run'), findsOneWidget);
      expect(find.text('March Plant Run'), findsOneWidget);
      expect(find.text('March Draft'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Calculated'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('HO'), findsOneWidget);
      expect(find.text('Plant Two'), findsOneWidget);
      expect(find.text('Net: 440,000.00', findRichText: true), findsOneWidget);
      expect(find.text('Employees: 40', findRichText: true), findsOneWidget);
    });

    testWidgets('opening a run goes to its page', (tester) async {
      await open(
        tester,
        routes: {
          AppRoutes.payrollRunDetails: (context) => Scaffold(
            body: Text(
              'Run page ${ModalRoute.of(context)?.settings.arguments}',
            ),
          ),
        },
      );
      await openTab(tester, 'Runs');

      await tester.tap(find.text('March HO Run'));
      await tester.pumpAndSettle();

      expect(find.text('Run page 10'), findsOneWidget);
    });

    testWidgets('a period without runs says so on the Runs tab', (
      tester,
    ) async {
      await open(
        tester,
        repository: FakePayPeriodRepository(
          dashboardJson: payPeriodDashboardJson(
            runs: const [],
            disbursement: const [],
          ),
        ),
      );

      await openTab(tester, 'Runs');
      expect(
        find.text('No payroll run has been created for this pay period yet.'),
        findsOneWidget,
      );

      await openTab(tester, 'Disbursements');
      expect(
        find.text('Nothing has been calculated for this period yet.'),
        findsOneWidget,
      );
    });

    testWidgets('the Disbursements tab shows paid and unpaid per location', (
      tester,
    ) async {
      await open(tester);

      await openTab(tester, 'Disbursements');

      expect(find.text('HO'), findsOneWidget);
      expect(find.text('Plant Two'), findsOneWidget);
      expect(find.text('Paid · 25'), findsOneWidget);
      expect(find.text('Unpaid · 15'), findsOneWidget);
      expect(find.text('Unpaid · 20'), findsOneWidget);
      expect(find.text('250,000.00'), findsOneWidget);
      expect(find.text('190,000.00'), findsOneWidget);
      expect(find.text('220,000.00'), findsOneWidget);
    });

    testWidgets('Create Payroll Run opens the form, shown to creators', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.byTooltip('Create Payroll Run'));
      await tester.pumpAndSettle();

      expect(find.byType(PayrollRunFormModal), findsOneWidget);
      expect(find.text('Create Payroll Run'), findsWidgets);
    });

    testWidgets('Create Payroll Run is hidden without create', (tester) async {
      await open(tester, denied: const {'create'});

      expect(find.byTooltip('Create Payroll Run'), findsNothing);
      expect(find.text('Overview'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await open(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.dashboardRequests, isEmpty);
    });

    testWidgets('a failed load says why, and Retry loads it', (tester) async {
      final repo = FakePayPeriodRepository()
        ..dashboardError = apiError(
          "Pay period '3' does not exist.",
          statusCode: 404,
        );
      await open(tester, repository: repo);

      expect(find.text('Could not load the pay period'), findsOneWidget);
      expect(find.text("Pay period '3' does not exist."), findsOneWidget);

      repo.dashboardError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Net Pay by Run Status'), findsOneWidget);
      expect(repo.dashboardRequests, [3, 3]);
    });
  });
}
