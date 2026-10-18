import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/loanRepositories/my_loan_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/loan/my_loan_details_screen.dart';
import 'package:nexora/screens/loan/utils/loan_utils.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_fixtures.dart';
import '../helpers/my_advance_fixtures.dart' show FakePermissionsProvider;

Future<FakeMyLoanRepository> _open(
  WidgetTester tester, {
  FakeMyLoanRepository? repository,
  Set<String> denied = const {},
  int loanId = 55,
  int? companyId = 7,
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeMyLoanRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<MyLoanRepository>.value(value: repo),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: MyLoanDetailsScreen(
            args: MyLoanDetailsArgs(loanId: loanId, companyId: companyId),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _expandFab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ExpandableFab),
      matching: find.byType(FloatingActionButton),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the Draft and what the borrower may do to it', (
    tester,
  ) async {
    await _open(tester);

    // The page is titled by the loan type, and the status is its subtitle.
    expect(find.text('Car Loan'), findsWidgets);
    expect(find.text('Draft'), findsWidgets);
    expect(find.text('Loan Details'), findsOneWidget);
    expect(find.text('Repayment Terms'), findsOneWidget);
    expect(find.text('Purpose & Reason'), findsOneWidget);
    expect(find.text('For the commute'), findsOneWidget);
    // Edit / submit / delete, all permitted.
    expect(find.byType(ExpandableFab), findsOneWidget);
    // Who it is for is the page title, and the audit trail is not theirs.
    expect(find.text('Employee'), findsNothing);
    expect(find.text('Audit'), findsNothing);
    expect(find.text('Signatories'), findsNothing);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Repayment'), findsOneWidget);
    // Interest off: no amortization tab.
    expect(find.text('Interest Breakdown'), findsNothing);
  });

  testWidgets('without the view permission it explains instead of loading', (
    tester,
  ) async {
    final repo = await _open(tester, denied: {PermissionAction.view});

    expect(find.text('Loan Details'), findsNothing);
    expect(find.byType(ExpandableFab), findsNothing);
    expect(repo.portfolioCalls, 0);
  });

  testWidgets('a submitted request can only be read', (tester) async {
    await _open(
      tester,
      repository: FakeMyLoanRepository(
        details: loanDetailsJson(id: 55, status: 'PENDING'),
      ),
    );

    expect(find.text('Pending Approval'), findsWidgets);
    expect(find.byType(FloatingActionButton), findsNothing);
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

    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('the repayment tab shows the schedule from the portfolio', (
    tester,
  ) async {
    await _open(
      tester,
      loanId: 41,
      repository: FakeMyLoanRepository(
        details: loanDetailsJson(id: 41, status: 'DISBURSED'),
      ),
    );

    await tester.tap(find.text('Repayment'));
    await tester.pumpAndSettle();

    expect(find.text('Repayment Breakdown'), findsOneWidget);
    expect(find.textContaining('November 2026'), findsWidgets);
    expect(find.text('Current'), findsOneWidget);
    // An employee has no business in Accounting, so no voucher link.
    expect(find.text('Recognised in:'), findsNothing);
  });

  testWidgets('a loan with no schedule yet says when one appears', (
    tester,
  ) async {
    await _open(tester);

    await tester.tap(find.text('Repayment'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No repayment schedule yet'), findsOneWidget);
  });

  testWidgets('a loan with an amortization schedule gets a breakdown tab', (
    tester,
  ) async {
    await _open(
      tester,
      repository: FakeMyLoanRepository(
        details: loanDetailsJson(id: 41, status: 'DISBURSED'),
      )..amortization = amortizationJson(withSchedule: true),
      loanId: 41,
    );

    expect(find.text('Interest Breakdown'), findsOneWidget);
    // The tab bar scrolls sideways, and this tab starts off-screen.
    await tester.drag(find.byType(TabBar), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Interest Breakdown'));
    await tester.pumpAndSettle();

    expect(find.text('Total Payable'), findsOneWidget);
    expect(find.text('৳61,500.00'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('deleting from the page leaves it', (tester) async {
    final repo = await _open(tester);

    await _expandFab(tester);
    await tester.tap(find.byTooltip('Delete Request'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repo.deleteCalls, [55]);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });
}
