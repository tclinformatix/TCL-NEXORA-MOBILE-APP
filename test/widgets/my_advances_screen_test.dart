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
}) async {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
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

/// The tab bar scrolls; on a phone the later tabs start off-screen.
Future<void> _goToTab(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.textContaining(label));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows who it is for, the totals and a tab per section', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('My Advances'), findsOneWidget);
    expect(find.text('Ahsanul Amin Shanto (TCL10125)'), findsOneWidget);

    expect(find.text('Total Outstanding'), findsOneWidget);
    expect(find.text('৳27,500.00'), findsWidgets);
    expect(find.text('2 open advances'), findsOneWidget);
    expect(find.text('Next Recovery'), findsOneWidget);
    expect(find.text('November 2026'), findsWidgets);
    expect(find.text('1 awaiting approval'), findsNothing);
    expect(find.text('2 awaiting approval'), findsOneWidget);

    expect(find.text('Active (2)'), findsOneWidget);
    expect(find.text('Awaiting Approval (2)'), findsOneWidget);
    expect(find.text('History (1)'), findsOneWidget);
  });

  testWidgets('the active tab shows the recovery schedule of the first '
      'advance and lets the employee switch', (tester) async {
    await _open(tester);

    // Advance 98 (the first) is on show; its schedule is one current row.
    // One small tile per active advance, named by the date it was taken; the
    // selected one shows a check mark in place of the wallet icon.
    expect(find.text('Oct 08, 2026'), findsOneWidget);
    expect(find.text('Sep 15, 2026'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(find.byIcon(Icons.account_balance_wallet_outlined), findsWidgets);
    expect(find.text('Recovery Breakdown'), findsOneWidget);
    expect(find.textContaining('1.  November 2026'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('advance-tile-99')));
    await tester.pumpAndSettle();

    // The check mark moved with the selection.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('advance-tile-99')),
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsOneWidget,
    );

    expect(find.textContaining('1.  October 2026'), findsOneWidget);
    // The list is lazy and the tiles above push the second row below the fold.
    await tester.scrollUntilVisible(
      find.text('projected'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('projected'), findsOneWidget);
    // The voucher is named, but it can't be opened: an employee has no
    // business in Accounting.
    expect(find.text('JV-2026-000010'), findsOneWidget);
    expect(find.byIcon(Icons.open_in_new_rounded), findsNothing);
  });

  testWidgets('a Draft can be edited, submitted or deleted; a Pending '
      'request only viewed', (tester) async {
    await _open(tester);
    await _goToTab(tester, 'Awaiting Approval');

    expect(find.text('Salary Advance #105'), findsOneWidget);
    expect(find.text('Salary Advance #106'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Pending Approval'), findsOneWidget);

    // One set of actions: the Draft's.
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Submit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('submitting asks first, then sends the request', (tester) async {
    final repo = await _open(tester);
    await _goToTab(tester, 'Awaiting Approval');

    await tester.tap(find.text('Submit'));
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

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byType(DeleteDialog), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.deleteCalls, isEmpty);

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

    expect(find.text('Salary Advance #50'), findsOneWidget);
    expect(find.text('Cleared'), findsOneWidget);

    await tester.tap(find.text('Salary Advance #50'));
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
    await tester.ensureVisible(find.text('Save as Draft'));
    await tester.tap(find.text('Save as Draft'));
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

    expect(find.text('Total Outstanding'), findsOneWidget);
    expect(find.byTooltip('Apply for an Advance'), findsNothing);
  });

  testWidgets('without update, submit or delete a Draft has no actions', (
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

    expect(find.text('Salary Advance #105'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Submit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('without the view permission nothing is loaded', (tester) async {
    final repo = await _open(tester, denied: {PermissionAction.view});

    expect(find.text('Total Outstanding'), findsNothing);
    expect(find.byTooltip('Apply for an Advance'), findsNothing);
    expect(repo.portfolioCalls, 0);
  });

  testWidgets('a failed load says why and can be retried', (tester) async {
    final repo = FakeMyAdvanceRepository()
      ..portfolioError = apiError('No employee found with the ID: TCL1');
    await _open(tester, repository: repo);

    expect(find.text('No employee found with the ID: TCL1'), findsOneWidget);
    expect(find.text('Total Outstanding'), findsNothing);

    repo.portfolioError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Total Outstanding'), findsOneWidget);
  });
}
