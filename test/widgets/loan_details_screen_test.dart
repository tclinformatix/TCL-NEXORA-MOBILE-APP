import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/loanProviders/loan_management_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/loanRepositories/loan_management_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/loan/loan_details_screen.dart';
import 'package:nexora/screens/loan/utils/loan_utils.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_fixtures.dart';
import '../helpers/my_advance_fixtures.dart' show FakePermissionsProvider;

Future<FakeLoanManagementRepository> _open(
  WidgetTester tester, {
  FakeLoanManagementRepository? repository,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeLoanManagementRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<LoanManagementRepository>.value(value: repo),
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
          home: const LoanDetailsScreen(
            args: LoanDetailsArgs(loanId: 41, companyId: 7),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The tab bar scrolls sideways; on a phone the later tabs start off-screen.
Future<void> _goToTab(WidgetTester tester, String label) async {
  final tab = find.text(label);
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  if (tester.getCenter(tab).dx > width - 48) {
    await tester.drag(find.byType(TabBar), const Offset(-400, 0));
    await tester.pumpAndSettle();
  }
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the loan, who it is for and its actions', (tester) async {
    await _open(tester);

    expect(find.text('Loan #41'), findsWidgets);
    expect(find.text('Ahsanul Amin Shanto (TCL10125)'), findsOneWidget);
    expect(find.text('Loan Details'), findsOneWidget);
    expect(find.text('Repayment Terms'), findsOneWidget);
    expect(find.text('Purpose & Reason'), findsOneWidget);
    expect(find.text('Tanvir Constructions Limited'), findsOneWidget);
    // Edit / submit / delete / audit history for a draft, all permitted.
    expect(find.byType(ExpandableFab), findsOneWidget);
    // Not approved yet, so there is nothing to disburse.
    expect(find.byTooltip('Disburse'), findsNothing);
    // Interest off: no amortization tab.
    expect(find.text('Amortization'), findsNothing);
  });

  testWidgets('without the view permission it explains instead of loading', (
    tester,
  ) async {
    await _open(tester, denied: {PermissionAction.view});

    expect(find.text('Loan #41'), findsNothing);
    expect(find.byType(ExpandableFab), findsNothing);
  });

  testWidgets('a draft can only be changed by someone allowed to', (
    tester,
  ) async {
    await _open(
      tester,
      denied: {
        PermissionAction.update,
        PermissionAction.delete,
        PermissionAction.submit,
        PermissionAction.auditView,
      },
    );

    expect(find.text('Loan #41'), findsWidgets);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('the repayment tab lists the schedule, its skipped period and '
      'its voucher', (tester) async {
    await _open(tester);

    await tester.tap(find.text('Repayment'));
    await tester.pumpAndSettle();

    expect(find.text('Repayment Breakdown'), findsOneWidget);
    expect(find.textContaining('October 2026'), findsWidgets);
    expect(find.text('Paid'), findsWidgets);
    // Payroll suspended November's deduction: neither paid nor missed.
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.text('projected'), findsOneWidget);
    expect(find.text('JV-2026-000010'), findsOneWidget);
  });

  testWidgets('the disbursements tab shows the payout and offers to void', (
    tester,
  ) async {
    await _open(
      tester,
      repository:
          FakeLoanManagementRepository(
              details: loanDetailsJson(status: 'DISBURSED'),
            )
            ..disbursements = loanDisbursementsJson(
              outstanding: '0.00',
              withRow: true,
            ),
    );

    await _goToTab(tester, 'Disbursements');

    expect(find.text('Bank transfer'), findsOneWidget);
    expect(find.text('BPV-2610-0010'), findsOneWidget);
    expect(find.text('Awaiting posting'), findsOneWidget);
    expect(find.text('Void'), findsOneWidget);
    // Everything has been paid out, so Disburse is not offered.
    expect(find.byTooltip('Disburse'), findsNothing);
  });

  testWidgets('an approved loan with no payout says so and offers Disburse', (
    tester,
  ) async {
    await _open(
      tester,
      repository: FakeLoanManagementRepository(
        details: loanDetailsJson(status: 'APPROVED'),
      ),
    );

    expect(find.byTooltip('Disburse'), findsOneWidget);

    await _goToTab(tester, 'Disbursements');
    expect(find.text('Nothing has been disbursed yet'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Disburse'));
    await tester.pumpAndSettle();

    expect(find.text('Disburse Loan'), findsOneWidget);
    expect(
      find.textContaining('Still to disburse: ৳60,000.00'),
      findsOneWidget,
    );
  });

  testWidgets('a part-paid ACTIVE loan with money still owed can be paid '
      'further', (tester) async {
    await _open(
      tester,
      repository:
          FakeLoanManagementRepository(
              details: loanDetailsJson(status: 'ACTIVE'),
            )
            ..disbursements = loanDisbursementsJson(
              outstanding: '10000.00',
              withRow: true,
            ),
    );

    expect(find.byTooltip('Disburse'), findsOneWidget);
  });

  testWidgets('without the disburse permission there is no Disburse or Void', (
    tester,
  ) async {
    await _open(
      tester,
      repository: FakeLoanManagementRepository(
        details: loanDetailsJson(status: 'APPROVED'),
      ),
      denied: {PermissionAction.disburse},
    );

    expect(find.byTooltip('Disburse'), findsNothing);
  });

  testWidgets('a loan with an amortization schedule gets its own tab', (
    tester,
  ) async {
    await _open(
      tester,
      repository: FakeLoanManagementRepository(
        details: loanDetailsJson(status: 'DISBURSED'),
      )..amortization = amortizationJson(withSchedule: true),
    );

    await _goToTab(tester, 'Amortization');

    expect(find.text('Total Payable'), findsOneWidget);
    expect(find.text('৳61,500.00'), findsOneWidget);
    expect(find.text('reducing balance'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Due'), findsOneWidget);
  });

  testWidgets('the history tab lists the employee\'s other loans', (
    tester,
  ) async {
    await _open(tester);

    await _goToTab(tester, 'History');

    expect(find.text('Salary Loan'), findsOneWidget);
    expect(find.text('Loans Taken'), findsOneWidget);
    expect(find.text('Excludes the loan shown above'), findsOneWidget);
    expect(find.text('Cleared'), findsOneWidget);
  });
}
