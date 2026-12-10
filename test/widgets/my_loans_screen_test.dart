import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/loanProviders/my_loans_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/loanRepositories/my_loan_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/loan/my_loans_screen.dart';
import 'package:nexora/screens/loan/utils/loan_utils.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

/// Where tapping a loan lands, recording what it was opened with.
MyLoanDetailsArgs? _openedWith;

Future<FakeMyLoanRepository> _open(
  WidgetTester tester, {
  FakeMyLoanRepository? repository,
  Set<String> denied = const {},
  // `KpiGrid` sizes its tiles from the pixel ratio (2.875 is its baseline), so
  // the totals sheet is only laid out as on a phone at a phone's ratio.
  double pixelRatio = 1,
}) async {
  tester.view.physicalSize = Size(420 * pixelRatio, 2400 * pixelRatio);
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
  _openedWith = null;

  final repo = repository ?? FakeMyLoanRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<MyLoanRepository>.value(value: repo),
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => MyLoansProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: {
            AppRoutes.myLoanDetails: (context) {
              _openedWith =
                  ModalRoute.of(context)!.settings.arguments
                      as MyLoanDetailsArgs;
              return const Scaffold(body: Text('details page'));
            },
          },
          home: const MyLoansScreen(),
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

void main() {
  testWidgets('shows who it is for and a tab per section', (tester) async {
    await _open(tester);

    expect(find.text('My Loans'), findsOneWidget);
    expect(find.text('Ahsanul Amin Shanto (TCL10125)'), findsOneWidget);
    expect(find.text('Active (2)'), findsOneWidget);
    expect(find.text('Awaiting Approval (2)'), findsOneWidget);
    expect(find.text('History (1)'), findsOneWidget);
  });

  testWidgets('the summary action opens what is owed and what is next', (
    tester,
  ) async {
    // The test font is far wider than the real one, so the KPI tiles' text
    // overflows their fixed-ratio cells here; that layout is the tiles' own
    // concern (any other error still fails).
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      onError?.call(details);
    };
    addTearDown(() => FlutterError.onError = onError);

    await _open(tester, pixelRatio: 2.875);
    expect(find.text('Total Outstanding'), findsNothing);

    await tester.tap(find.byIcon(Icons.dashboard_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Total Outstanding'), findsOneWidget);
    expect(find.text('৳54,750.00'), findsWidgets);
    expect(find.text('2 open loans'), findsOneWidget);
    expect(find.text('Next Deduction'), findsOneWidget);
    expect(find.text('৳10,250.00'), findsOneWidget);
    expect(find.text('Total Borrowed'), findsOneWidget);
    expect(find.text('Total Repaid'), findsOneWidget);
  });

  testWidgets('the active tab is a card per loan with its next deduction', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Car Loan'), findsOneWidget);
    expect(find.text('Salary Loan'), findsOneWidget);
    expect(find.text('Disbursed'), findsNWidgets(2));
    expect(find.text('৳60,000.00'), findsOneWidget);
    expect(find.textContaining('Taken: Oct 01, 2026'), findsNWidgets(2));
    expect(find.textContaining('12 × ৳5,250.00'), findsNWidgets(2));
    expect(
      find.textContaining('Next deduction: November 2026  •  ৳5,250.00'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Next deduction: November 2026  •  ৳5,000.00'),
      findsOneWidget,
    );
    expect(
      find.textContaining('৳5,250.00 (9%)', findRichText: true),
      findsOneWidget,
    );
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    // Opening one is the card's tap; an active loan has no menu.
    expect(find.byType(PopupMenuButton<void>), findsNothing);
  });

  testWidgets('a loan whose deduction payroll skipped says so', (tester) async {
    await _open(
      tester,
      repository: FakeMyLoanRepository(
        portfolio: loanPortfolioJson(
          active: [
            loanEntryJson(
              id: 41,
              skipped: true,
              periodBreakdown: [
                {
                  'pay_period_name': 'November 2026',
                  'status': 'current',
                  'collected': '0',
                  'due': '0',
                },
              ],
            ),
          ],
        ),
      ),
    );

    expect(find.text('This period\'s deduction is skipped'), findsOneWidget);
    expect(find.textContaining('Next deduction'), findsNothing);
  });

  testWidgets('tapping a loan\'s card opens its page with the company', (
    tester,
  ) async {
    await _open(tester);

    await tester.tap(find.text('Salary Loan'));
    await tester.pumpAndSettle();

    expect(find.text('details page'), findsOneWidget);
    expect(_openedWith?.loanId, 42);
    expect(_openedWith?.companyId, 7);
  });

  testWidgets('a Draft\'s actions are in its card menu; a Pending request has '
      'none', (tester) async {
    await _open(tester);
    await _goToTab(tester, 'Awaiting Approval');

    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Pending Approval'), findsOneWidget);
    expect(find.byType(PopupMenuButton<void>), findsOneWidget);

    await _openCardMenu(tester);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Submit for Approval'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('a Draft can only be changed by someone allowed to', (
    tester,
  ) async {
    await _open(
      tester,
      denied: {
        PermissionAction.update,
        PermissionAction.delete,
        PermissionAction.submit,
      },
    );
    await _goToTab(tester, 'Awaiting Approval');

    // Nothing to put in a menu, so there isn't one.
    expect(find.byType(PopupMenuButton<void>), findsNothing);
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

    expect(repo.submitCalls, [55]);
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

    expect(repo.deleteCalls, [55]);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('a settled loan is in History and reads as cleared', (
    tester,
  ) async {
    await _open(tester);
    await _goToTab(tester, 'History');

    expect(find.text('Cleared'), findsOneWidget);
    expect(find.textContaining('Approved and awaiting payout'), findsOneWidget);

    await tester.tap(find.text('Salary Loan'));
    await tester.pumpAndSettle();

    expect(_openedWith?.loanId, 12);
  });

  testWidgets('applying saves a Draft and opens it', (tester) async {
    final repo = await _open(tester);

    await tester.tap(find.byTooltip('Apply for a Loan'));
    await tester.pumpAndSettle();
    expect(find.text('Apply for a Loan'), findsWidgets);

    await tester.tap(find.text('Select Loan Type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Car Loan (CAR)').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. 50000'),
      '8000',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Number of monthly installments'),
      '6',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Why do you need this loan?'),
      'School fees',
    );
    await tester.ensureVisible(find.text('Create Loan Request'));
    await tester.tap(find.text('Create Loan Request'));
    await tester.pumpAndSettle();

    expect(repo.createCalls.single['loan_type'], 3);
    expect(repo.createCalls.single['loan_amount'], '8000');
    expect(repo.createCalls.single['total_installments'], 6);
    expect(repo.createCalls.single['reason'], 'School fees');
    // It is a Draft the employee still has to submit, so it lands on its page.
    expect(find.text('details page'), findsOneWidget);
    expect(_openedWith?.loanId, repo.createdId);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('without create permission there is nothing to apply with', (
    tester,
  ) async {
    await _open(tester, denied: {PermissionAction.create});

    expect(find.byTooltip('Apply for a Loan'), findsNothing);
  });

  testWidgets('without the view permission it explains instead of loading', (
    tester,
  ) async {
    final repo = await _open(tester, denied: {PermissionAction.view});

    expect(find.text('Active (2)'), findsNothing);
    expect(repo.portfolioCalls, 0);
  });

  testWidgets('a failed load says why and can retry', (tester) async {
    final repo = FakeMyLoanRepository()..portfolioError = Exception('offline');
    await _open(tester, repository: repo);

    expect(find.text('Retry'), findsOneWidget);
    repo.portfolioError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Active (2)'), findsOneWidget);
  });

  testWidgets('entering starts from nothing, not from the last visit', (
    tester,
  ) async {
    final repo = FakeMyLoanRepository();
    final provider = MyLoansProvider(repository: repo);
    await provider.fetchPortfolio(); // what the previous visit left behind
    expect(provider.portfolio, isNotNull);

    final seen = <DataUiStatus>[];
    provider.addListener(() => seen.add(provider.portfolioStatus));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<MyLoanRepository>.value(value: repo),
          ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
          ChangeNotifierProvider<PermissionsProvider>.value(
            value: FakePermissionsProvider(),
          ),
          ChangeNotifierProvider<MyLoansProvider>.value(value: provider),
        ],
        child: const ToastificationWrapper(
          child: MaterialApp(home: MyLoansScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The first change the screen makes is the reset; without it the first
    // thing the user (or the next user) sees is the old portfolio.
    expect(seen.first, DataUiStatus.initial);
    expect(provider.portfolioStatus, DataUiStatus.loaded);
  });
}
