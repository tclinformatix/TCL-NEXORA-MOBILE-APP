import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/loanProviders/loan_management_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/loanRepositories/loan_management_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/loan/loan_management_screen.dart';
import 'package:nexora/screens/loan/utils/loan_utils.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

/// Where tapping a loan lands, recording what it was opened with.
LoanDetailsArgs? _openedWith;

Future<FakeLoanManagementRepository> _open(
  WidgetTester tester, {
  FakeLoanManagementRepository? repository,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _openedWith = null;

  final repo = repository ?? FakeLoanManagementRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<LoanManagementRepository>.value(value: repo),
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => LoanManagementProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: {
            AppRoutes.loanManagementDetails: (context) {
              _openedWith =
                  ModalRoute.of(context)!.settings.arguments as LoanDetailsArgs;
              return const Scaffold(body: Text('details page'));
            },
          },
          home: const LoanManagementScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The test font is far wider than the real one, so the selection bar's text
/// overflows its row here. That layout is the shared bar's own concern; these
/// tests are about what selecting does, so overflow is ignored (any other error
/// still fails).
void _ignoreOverflow() {
  final onError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    onError?.call(details);
  };
  addTearDown(() => FlutterError.onError = onError);
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('lists the company\'s loans as cards', (tester) async {
    await _open(tester);

    expect(find.text('Loan Management'), findsOneWidget);
    expect(find.text('Tanvir Constructions'), findsOneWidget);
    expect(find.text('Ahsanul Amin Shanto'), findsOneWidget);
    expect(find.text('Rafiq Hasan'), findsOneWidget);
    expect(find.text('Nadia Karim'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Pending Approval'), findsOneWidget);
    expect(
      find.textContaining('Loan: ৳60,000.00  •  12 × ৳5,250.00'),
      findsWidgets,
    );
    expect(find.textContaining('Car Loan  •  Interest: 5%'), findsWidgets);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(3));
  });

  testWidgets('asks for the list of the first company with no filters', (
    tester,
  ) async {
    final repo = await _open(tester);

    expect(repo.listQueries.single['company_id'], 7);
    expect(repo.listQueries.single['status'], isNull);
    expect(repo.listQueries.single['pay_period_id'], isNull);
  });

  testWidgets('searching asks the backend, once typing settles', (
    tester,
  ) async {
    final repo = await _open(tester);

    await tester.enterText(find.byType(TextField).first, 'rafiq');
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(repo.listQueries.last['search'], 'rafiq');
    expect(repo.listQueries.last['page'], 1);
  });

  testWidgets('tapping a card opens the loan\'s page with the company', (
    tester,
  ) async {
    await _open(tester);

    await tester.tap(find.text('Nadia Karim'));
    await tester.pumpAndSettle();

    expect(find.text('details page'), findsOneWidget);
    expect(_openedWith?.loanId, 43);
    expect(_openedWith?.companyId, 7);
  });

  testWidgets('only a Draft has a delete action, and it asks first', (
    tester,
  ) async {
    final repo = await _open(tester);

    // History needs `audit-view`, which the fake grants, so every card has a
    // menu; only the Draft's lists Delete.
    final menus = find.descendant(
      of: find.byType(LoanListCard),
      matching: find.byType(PopupMenuButton<dynamic>),
    );
    expect(menus, findsNWidgets(3));

    await tester.tap(menus.at(1));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('View History'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byType(DeleteDialog), findsOneWidget);
    expect(repo.deleteCalls, isEmpty);

    await tester.tap(
      find.descendant(
        of: find.byType(DeleteDialog),
        matching: find.text('Delete'),
      ),
    );
    await tester.pumpAndSettle();

    expect(repo.deleteCalls, [42]);
    await _settleToasts(tester);
  });

  testWidgets('without delete permission no card offers it', (tester) async {
    await _open(tester, denied: {PermissionAction.delete});

    final menus = find.descendant(
      of: find.byType(LoanListCard),
      matching: find.byType(PopupMenuButton<dynamic>),
    );
    await tester.tap(menus.at(1));
    await tester.pumpAndSettle();

    expect(find.text('Delete'), findsNothing);
    expect(find.text('View History'), findsOneWidget);
  });

  testWidgets('a long press on an approved loan starts selecting to '
      'disburse', (tester) async {
    _ignoreOverflow();
    await _open(tester);

    await tester.longPress(find.text('Ahsanul Amin Shanto'));
    await tester.pumpAndSettle();

    expect(find.text('1 Selected'), findsOneWidget);
    expect(find.text('Disburse Selected (1)'), findsOneWidget);
  });

  testWidgets('the selection bar fits once the title has scrolled away', (
    tester,
  ) async {
    final overflows = <String>[];
    await _open(tester);
    tester.view.physicalSize = const Size(420, 420);
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString();
      // Sideways ones come from the test font, which is far wider.
      if (text.contains('on the bottom')) overflows.add(text);
      if (!text.contains('overflowed')) onError?.call(details);
    };
    addTearDown(() => FlutterError.onError = onError);
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Ahsanul Amin Shanto'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();

    // Put back before asserting, or a failure has nowhere to be reported.
    FlutterError.onError = onError;
    expect(overflows, isEmpty);
  });

  testWidgets('a loan that cannot be paid out cannot be selected', (
    tester,
  ) async {
    await _open(tester);

    await tester.longPress(find.text('Rafiq Hasan'));
    // The toast's progress bar animates until it closes, so it is read on the
    // way, not after settling.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.textContaining('Selected'), findsNothing);
    expect(
      find.text(
        'Only an approved loan with money still to pay out can be disbursed',
      ),
      findsOneWidget,
    );
    await _settleToasts(tester);
  });

  testWidgets('without the disburse permission a long press does nothing', (
    tester,
  ) async {
    await _open(tester, denied: {PermissionAction.disburse});

    await tester.longPress(find.text('Ahsanul Amin Shanto'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Selected'), findsNothing);
    expect(find.text('Loan Management'), findsOneWidget);
  });

  testWidgets('the more menu offers bulk disburse and the reports', (
    tester,
  ) async {
    _ignoreOverflow();
    await _open(tester);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();

    expect(find.text('Bulk Disburse'), findsOneWidget);
    expect(find.text('Export Reports'), findsOneWidget);

    await tester.tap(find.text('Bulk Disburse'));
    await tester.pumpAndSettle();
    expect(find.text('0 Selected'), findsOneWidget);
  });

  testWidgets('with neither disburse nor export there is no more menu', (
    tester,
  ) async {
    await _open(
      tester,
      denied: {PermissionAction.disburse, PermissionAction.export},
    );

    expect(find.byTooltip('More'), findsNothing);
  });

  testWidgets('the overview action is there once a company is chosen', (
    tester,
  ) async {
    await _open(tester);

    expect(find.byTooltip('Loan Overview'), findsOneWidget);
    // No pay period chosen, so no pay period detail.
    expect(find.byTooltip('Pay Period Detail'), findsNothing);
  });

  testWidgets('the create action opens the loan form', (tester) async {
    final repo = await _open(tester);

    await tester.tap(find.byType(FloatingActionButton).first);
    await tester.pumpAndSettle();
    // Several actions: open the expandable menu, then its create button.
    final create = find.byTooltip('Create Loan Request');
    if (create.evaluate().isEmpty) {
      await tester.tap(find.byTooltip('Open'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('Create Loan Request'));
    await tester.pumpAndSettle();

    expect(find.text('Create Loan Request'), findsWidgets);
    expect(repo.createCalls, isEmpty);
  });

  testWidgets('without the view permission it explains instead of listing', (
    tester,
  ) async {
    final repo = await _open(tester, denied: {PermissionAction.view});

    expect(find.text('Rafiq Hasan'), findsNothing);
    expect(repo.listQueries, isEmpty);
  });

  testWidgets('an empty list offers to create the first loan', (tester) async {
    await _open(
      tester,
      repository: FakeLoanManagementRepository()..list = loanListJson([]),
    );

    expect(find.text('No Loans Found'), findsOneWidget);
    expect(find.text('Create Loan Request'), findsOneWidget);
  });
}
