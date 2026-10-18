import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_advances_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAdvance/my_advances_screen.dart';
import 'package:nexora/screens/salaryAdvance/utils/my_advance_widgets.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart';

/// Where tapping an advance lands, recording what it was opened with.
MyAdvanceDetailsArgs? _openedWith;

Future<FakeMyAdvanceRepository> _open(
  WidgetTester tester, {
  FakeMyAdvanceRepository? repository,
  Set<String> denied = const {},
  // `KpiGrid` sizes its tiles from the pixel ratio (2.875 is its baseline), so
  // the totals sheet is only laid out as on a phone at a phone's ratio.
  double pixelRatio = 1,
}) async {
  tester.view.physicalSize = Size(420 * pixelRatio, 2400 * pixelRatio);
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
  _openedWith = null;

  final repo = repository ?? FakeMyAdvanceRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<MyAdvanceRepository>.value(value: repo),
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => MyAdvancesProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: {
            AppRoutes.myAdvanceDetails: (context) {
              _openedWith =
                  ModalRoute.of(context)!.settings.arguments
                      as MyAdvanceDetailsArgs;
              return const Scaffold(body: Text('details page'));
            },
          },
          home: const MyAdvancesScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Opens the actions menu at the top right of the Draft's card. Only a Draft
/// has one, so on the Awaiting Approval tab there is exactly one.
Future<void> _openCardMenu(WidgetTester tester) async {
  await tester.tap(find.byType(PopupMenuButton<void>));
  await tester.pumpAndSettle();
}

/// The tab bar scrolls sideways; on a phone the later tabs start off-screen.
/// Only the bar is dragged — `ensureVisible` would also scroll the page under
/// its pinned app bar, which tapping a tab never does.
Future<void> _goToTab(WidgetTester tester, String label) async {
  final tab = find.textContaining(label);
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  if (tester.getCenter(tab).dx > width - 48) {
    await tester.drag(find.byType(TabBar), const Offset(-300, 0));
    await tester.pumpAndSettle();
  }
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

/// The totals live in a sheet behind the dashboard action in the app bar.
Future<void> _openSummary(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.dashboard_rounded));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows who it is for and a tab per section', (tester) async {
    await _open(tester);

    expect(find.text('My Advances'), findsOneWidget);
    expect(find.text('Ahsanul Amin Shanto (TCL10125)'), findsOneWidget);

    expect(find.text('Active (2)'), findsOneWidget);
    expect(find.text('Awaiting Approval (2)'), findsOneWidget);
    expect(find.text('History (1)'), findsOneWidget);
  });

  testWidgets('a single-period advance is not described as installments', (
    tester,
  ) async {
    await _open(
      tester,
      repository: FakeMyAdvanceRepository(
        portfolio: portfolioJson(
          active: [advanceEntryJson(id: 98, installments: 1)],
        ),
      ),
    );

    expect(
      find.textContaining(
        'Taken: Oct 08, 2026  •  Repaid in full from one salary',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Installment:'), findsNothing);
  });

  testWidgets('the dashboard action opens the lifetime totals', (tester) async {
    // The test font is far wider than the real one, so the KPI tiles' text
    // overflows their fixed-ratio cells here. That layout is the tiles' own
    // concern; this test is about what the sheet says, so overflow is ignored
    // (any other error still fails).
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      onError?.call(details);
    };
    addTearDown(() => FlutterError.onError = onError);

    await _open(tester, pixelRatio: 2.875);
    expect(find.text('Total Outstanding'), findsNothing);

    await _openSummary(tester);

    expect(find.text('Total Outstanding'), findsOneWidget);
    expect(find.text('৳27,500.00'), findsWidgets);
    expect(find.text('2 open advances'), findsOneWidget);
    expect(find.text('Next Recovery'), findsOneWidget);
    expect(find.text('November 2026'), findsWidgets);
    expect(find.text('2 awaiting approval'), findsOneWidget);
    expect(find.text('Total Advanced'), findsOneWidget);
    expect(find.text('Total Recovered'), findsOneWidget);
  });

  testWidgets('the active tab is a list of cards, each with its details', (
    tester,
  ) async {
    await _open(tester);

    // One card per active advance, nothing to select and no separate button.
    expect(find.text('Advance #98'), findsOneWidget);
    expect(find.text('Advance #99'), findsOneWidget);
    expect(find.text('View Advance Details'), findsNothing);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);

    // The details the employee needs without opening it.
    expect(find.text('Disbursed'), findsNWidgets(2));
    expect(find.text('৳25,000.00'), findsWidgets);
    expect(find.textContaining('Taken: Oct 08, 2026'), findsOneWidget);
    expect(find.textContaining('Taken: Sep 15, 2026'), findsOneWidget);
    expect(find.textContaining('Installment: ৳2,500.00 × 2'), findsWidgets);
    expect(
      find.textContaining('Next recovery: November 2026  •  ৳25,000.00'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Next recovery: November 2026  •  ৳2,500.00'),
      findsOneWidget,
    );
    expect(
      find.textContaining('৳2,500.00 (50%)', findRichText: true),
      findsOneWidget,
    );
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    // Opening one is the card's tap, so there is no menu either.
    expect(find.byType(PopupMenuButton<void>), findsNothing);
  });

  testWidgets('tapping an active advance\'s card opens its page', (
    tester,
  ) async {
    await _open(tester);

    await tester.tap(find.text('Advance #99'));
    await tester.pumpAndSettle();

    expect(find.text('details page'), findsOneWidget);
    expect(_openedWith?.advanceId, 99);
    expect(_openedWith?.companyId, 7);
  });

  testWidgets('a Draft\'s actions are in its card menu; a Pending request '
      'has none', (tester) async {
    await _open(tester);
    await _goToTab(tester, 'Awaiting Approval');

    expect(find.text('Advance #105'), findsOneWidget);
    expect(find.text('Advance #106'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Pending Approval'), findsOneWidget);

    // No footer buttons; one menu, on the Draft only.
    expect(find.text('Edit'), findsNothing);
    expect(find.byType(PopupMenuButton<void>), findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text('Advance #105'),
          matching: find.byType(Card),
        ),
        matching: find.byType(PopupMenuButton<void>),
      ),
      findsOneWidget,
    );

    await _openCardMenu(tester);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Submit for Approval'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('submitting asks first, then sends the request', (tester) async {
    final repo = await _open(tester);
    await _goToTab(tester, 'Awaiting Approval');

    await _openCardMenu(tester);
    await tester.tap(find.text('Submit for Approval'));
    await tester.pumpAndSettle();
    expect(find.byType(ActionConfirmationDialog), findsOneWidget);
    expect(repo.submitCalls, isEmpty);

    await tester.tap(
      find.descendant(
        of: find.byType(ActionConfirmationDialog),
        matching: find.text('Submit'),
      ),
    );
    await tester.pumpAndSettle();

    expect(repo.submitCalls, [105]);
    // Refetched so the Draft moves to Pending.
    expect(repo.portfolioCalls, 2);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('deleting asks first, and backing out deletes nothing', (
    tester,
  ) async {
    final repo = await _open(tester);
    await _goToTab(tester, 'Awaiting Approval');

    await _openCardMenu(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byType(DeleteDialog), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.deleteCalls, isEmpty);

    await _openCardMenu(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(DeleteDialog),
        matching: find.text('Delete'),
      ),
    );
    await tester.pumpAndSettle();

    expect(repo.deleteCalls, [105]);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('tapping an advance opens its page with the company', (
    tester,
  ) async {
    await _open(tester);
    await _goToTab(tester, 'History');

    expect(find.text('Advance #50'), findsOneWidget);
    expect(find.text('Cleared'), findsOneWidget);

    await tester.tap(find.text('Advance #50'));
    await tester.pumpAndSettle();

    expect(find.text('details page'), findsOneWidget);
    expect(_openedWith?.advanceId, 50);
    expect(_openedWith?.companyId, 7);
  });

  testWidgets('applying saves a Draft and opens it', (tester) async {
    final repo = await _open(tester);

    await tester.tap(find.byTooltip('Apply for an Advance'));
    await tester.pumpAndSettle();
    expect(find.text('Request Salary Advance'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. 40000'),
      '8000',
    );
    await tester.tap(find.text('Select Pay Period'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('July 2027').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(
        TextFormField,
        'Why are you requesting a salary advance?',
      ),
      'School fees',
    );
    await tester.ensureVisible(find.text('Submit Request'));
    await tester.tap(find.text('Submit Request'));
    await tester.pumpAndSettle();

    expect(repo.createCalls.single['advance_amount'], 8000);
    expect(repo.createCalls.single['recovery_start_period'], 37);
    expect(repo.createCalls.single['reason'], 'School fees');
    // It is a Draft the employee still has to submit, so it lands on its page.
    expect(find.text('details page'), findsOneWidget);
    expect(_openedWith?.advanceId, 205);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('editing a Draft opens its full record in the form', (
    tester,
  ) async {
    final repo = await _open(tester);
    await _goToTab(tester, 'Awaiting Approval');

    await _openCardMenu(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // The portfolio row is a summary; the form is filled from the record.
    expect(repo.detailsCalls, 1);
    expect(find.text('Edit Advance Request'), findsOneWidget);
    expect(find.text('Personal financial requirements'), findsOneWidget);

    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(repo.updateCalls.single.id, 105);
    expect(repo.updateCalls.single.data['recovery_start_period'], 26);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('says so when nothing is active, pending or closed', (
    tester,
  ) async {
    await _open(
      tester,
      repository: FakeMyAdvanceRepository(
        portfolio: portfolioJson(active: [], pending: [], history: []),
      ),
    );

    expect(find.textContaining('You have no active advances'), findsOneWidget);
    await _goToTab(tester, 'Awaiting Approval');
    expect(find.text('No requests awaiting approval.'), findsOneWidget);
    await _goToTab(tester, 'History');
    expect(find.text('No closed advances yet.'), findsOneWidget);
  });

  testWidgets('applying is offered with the create permission', (tester) async {
    await _open(tester);

    expect(find.byTooltip('Apply for an Advance'), findsOneWidget);
  });

  testWidgets('applying is not offered without it', (tester) async {
    await _open(tester, denied: {PermissionAction.create});

    expect(find.text('Active (2)'), findsOneWidget);
    expect(find.byTooltip('Apply for an Advance'), findsNothing);
  });

  testWidgets('without update, submit or delete a Draft has no menu', (
    tester,
  ) async {
    await _open(
      tester,
      denied: {
        PermissionAction.update,
        PermissionAction.submit,
        PermissionAction.delete,
      },
    );
    await _goToTab(tester, 'Awaiting Approval');

    expect(find.text('Advance #105'), findsOneWidget);
    expect(find.byType(PopupMenuButton<void>), findsNothing);
  });

  testWidgets('without the view permission nothing is loaded', (tester) async {
    final repo = await _open(tester, denied: {PermissionAction.view});

    expect(find.text('Active (2)'), findsNothing);
    expect(find.byTooltip('Apply for an Advance'), findsNothing);
    expect(repo.portfolioCalls, 0);
  });

  testWidgets('a failed load says why and can be retried', (tester) async {
    final repo = FakeMyAdvanceRepository()
      ..portfolioError = apiError('No employee found with the ID: TCL1');
    await _open(tester, repository: repo);

    expect(find.text('No employee found with the ID: TCL1'), findsOneWidget);
    expect(find.text('Active (2)'), findsNothing);

    repo.portfolioError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Active (2)'), findsOneWidget);
  });

  testWidgets('the menu offers only the actions the employee may take', (
    tester,
  ) async {
    await _open(
      tester,
      denied: {PermissionAction.update, PermissionAction.delete},
    );
    await _goToTab(tester, 'Awaiting Approval');
    await _openCardMenu(tester);

    expect(find.text('Submit for Approval'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
  });
}
