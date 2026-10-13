import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAdvance/my_advance_details_screen.dart';
import 'package:nexora/screens/salaryAdvance/utils/my_advance_widgets.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart';

Future<FakeMyAdvanceRepository> _open(
  WidgetTester tester, {
  FakeMyAdvanceRepository? repository,
  Set<String> denied = const {},
  int advanceId = 105,
  int? companyId = 7,
}) async {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeMyAdvanceRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<MyAdvanceRepository>.value(value: repo),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: MyAdvanceDetailsScreen(
            args: MyAdvanceDetailsArgs(
              advanceId: advanceId,
              companyId: companyId,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Opens the actions menu: the FAB is the widget's corner button, not its
/// centre (the widget spans the whole expanded menu).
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
  testWidgets('shows the Draft and what the employee may do to it', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Salary Advance #105'), findsOneWidget);
    expect(find.text('Draft'), findsWidgets);
    expect(find.text('Advance Details'), findsOneWidget);
    expect(find.text('Recovery Information'), findsOneWidget);
    expect(find.text('Personal financial requirements'), findsOneWidget);
    // Edit / submit / delete, all permitted.
    expect(find.byType(ExpandableFab), findsOneWidget);
    // Who it is for is the page title, and the audit trail is not theirs.
    expect(find.text('Employee'), findsNothing);
    expect(find.text('Audit'), findsNothing);
    // No approval layers yet, so no Signatories tab.
    expect(find.text('Signatories'), findsNothing);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Recovery'), findsOneWidget);
  });

  testWidgets('without the view permission it explains instead of loading', (
    tester,
  ) async {
    final repo = await _open(tester, denied: {PermissionAction.view});

    expect(find.text('Salary Advance #105'), findsNothing);
    expect(find.byType(ExpandableFab), findsNothing);
    expect(repo.detailsCalls, 0);
    expect(repo.portfolioCalls, 0);
  });

  testWidgets('a submitted request can only be read', (tester) async {
    await _open(
      tester,
      repository: FakeMyAdvanceRepository(
        details: myAdvanceDetailsJson(status: 'PENDING'),
      ),
    );

    expect(find.text('Salary Advance #105'), findsOneWidget);
    expect(find.text('Pending Approval'), findsWidgets);
    expect(find.byType(ExpandableFab), findsNothing);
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

    expect(find.text('Salary Advance #105'), findsOneWidget);
    expect(find.byType(ExpandableFab), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('submitting asks first, then refetches the advance', (
    tester,
  ) async {
    final repo = await _open(tester);

    await _expandFab(tester);
    await tester.tap(find.byTooltip('Submit for Approval'));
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
    // Loaded once on open, once after the submit.
    expect(repo.detailsCalls, 2);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('editing opens the form with the advance and saves it', (
    tester,
  ) async {
    final repo = await _open(tester);

    await _expandFab(tester);
    await tester.tap(find.byTooltip('Edit Request'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Advance Request'), findsOneWidget);
    expect(find.text('5000'), findsOneWidget);

    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(repo.updateCalls.single.id, 105);
    expect(repo.updateCalls.single.data['advance_amount'], 5000);
    // The schedule is derived from what was edited, so both slices reload.
    expect(repo.portfolioCalls, 2);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('editing needs the company, from the page or the portfolio', (
    tester,
  ) async {
    // Opened without a company and the schedule failed to load: nothing to
    // scope the pay periods to, so the form doesn't open.
    final repo = FakeMyAdvanceRepository()
      ..portfolioError = apiError('ERP down');
    await _open(tester, repository: repo, companyId: null);

    await _expandFab(tester);
    await tester.tap(find.byTooltip('Edit Request'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Advance Request'), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('a failed schedule leaves the advance readable', (tester) async {
    await _open(
      tester,
      repository: FakeMyAdvanceRepository()
        ..portfolioError = apiError('ERP down'),
    );

    expect(find.text('Salary Advance #105'), findsOneWidget);
    expect(find.text('Personal financial requirements'), findsOneWidget);

    await tester.tap(find.text('Recovery'));
    await tester.pumpAndSettle();

    expect(find.text('ERP down'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a Draft has no schedule yet, and says so', (tester) async {
    await _open(tester);

    await tester.tap(find.text('Recovery'));
    await tester.pumpAndSettle();

    expect(find.text('Advance Amount'), findsOneWidget);
    expect(
      find.textContaining('it appears once your advance has been approved'),
      findsOneWidget,
    );
  });

  testWidgets('the recovery tab lists the schedule, vouchers as plain text', (
    tester,
  ) async {
    await _open(
      tester,
      repository: FakeMyAdvanceRepository(
        details: myAdvanceDetailsJson(id: 99, status: 'DISBURSED'),
      ),
      advanceId: 99,
    );

    await tester.tap(find.text('Recovery'));
    await tester.pumpAndSettle();

    expect(find.text('Recovery Breakdown'), findsOneWidget);
    expect(find.textContaining('1.  October 2026'), findsOneWidget);
    expect(find.text('Recovered'), findsWidgets);
    expect(find.text('projected'), findsOneWidget);
    expect(find.text('JV-2026-000010'), findsOneWidget);
    expect(find.byIcon(Icons.open_in_new_rounded), findsNothing);
  });

  testWidgets('the application PDF offers the company\'s templates', (
    tester,
  ) async {
    await _open(tester);

    await tester.tap(find.byTooltip('Download Application'));
    await tester.pumpAndSettle();

    expect(find.text('Application — Standard'), findsOneWidget);
    expect(find.text('Application — Short Form'), findsOneWidget);
  });
}
