import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/emergency_advance_payout_details_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/emergency_advance_payouts_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_disbursement_repository.dart';
import 'package:nexora/screens/payroll/modals/payroll_single_pay_modal.dart';
import 'package:nexora/screens/salaryAdvance/emergency_advance_payout_details_screen.dart';
import 'package:nexora/screens/salaryAdvance/emergency_advance_payouts_screen.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_emergency_advance_repository.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/payroll_disbursement_fixtures.dart'
    show FakePayrollDisbursementRepository;

/// The id the details route was opened with.
Object? _openedWith;

Future<FakeEmergencyAdvanceRepository> _openList(
  WidgetTester tester, {
  FakeEmergencyAdvanceRepository? repository,
  Set<String> denied = const {},
  EmergencyAdvancePayoutsArgs? args,
}) async {
  // A phone's pixel ratio: the KPI grid's tile proportions scale with it.
  tester.view.physicalSize = const Size(420, 1000) * 2.875;
  tester.view.devicePixelRatio = 2.875;
  addTearDown(tester.view.reset);
  _openedWith = null;

  final repo = repository ?? FakeEmergencyAdvanceRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<EmergencyAdvancePayoutRepository>.value(value: repo),
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => EmergencyAdvancePayoutsProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: {
            AppRoutes.emergencyAdvancePayoutDetails: (context) {
              _openedWith = ModalRoute.of(context)!.settings.arguments;
              return const Scaffold(body: Text('details page'));
            },
          },
          home: EmergencyAdvancePayoutsScreen(args: args),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

({FakeEmergencyAdvanceRepository repo, FakeAdvanceActionsRepository advances})
_repos({EmergencyScenario scenario = EmergencyScenario.payable}) {
  final repo = FakeEmergencyAdvanceRepository()
    ..detailJson = (id) => emergencyRecordJson(id: id, scenario: scenario);
  return (repo: repo, advances: FakeAdvanceActionsRepository());
}

Future<FakeEmergencyAdvanceRepository> _openDetails(
  WidgetTester tester, {
  EmergencyScenario scenario = EmergencyScenario.payable,
  FakeEmergencyAdvanceRepository? repository,
  FakeAdvanceActionsRepository? advances,
  Set<String> denied = const {},
  int id = 8,
  String? openStep,
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(420, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? _repos(scenario: scenario).repo;
  final advanceRepo = advances ?? FakeAdvanceActionsRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<EmergencyAdvancePayoutRepository>.value(value: repo),
        // The pay window reads payroll's settings.
        Provider<PayrollDisbursementRepository>.value(
          value: FakePayrollDisbursementRepository(),
        ),
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => EmergencyAdvancePayoutsProvider(repository: repo),
        ),
        ChangeNotifierProvider(
          create: (_) => EmergencyAdvancePayoutDetailsProvider(
            repository: repo,
            advanceRepository: advanceRepo,
          ),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: {
            AppRoutes.employeeEarlyPayoutDetails: (context) {
              _openedWith = ModalRoute.of(context)!.settings.arguments;
              return const Scaffold(body: Text('early payout page'));
            },
          },
          home: EmergencyAdvancePayoutDetailsScreen(
            recordId: id,
            openStep: openStep,
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // A toast keeps animating until it closes, so settling would outwait it.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  return repo;
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('list screen', () {
    testWidgets('shows the status, next step, employee, amount and payroll', (
      tester,
    ) async {
      final repo = await _openList(tester);

      expect(find.text('Emergency Advance & Early Payouts'), findsOneWidget);
      expect(find.text('Tanvir Constructions Limited'), findsOneWidget);
      expect(find.text('Unresolved'), findsOneWidget);
      expect(find.text('Pay from payroll'), findsOneWidget);
      expect(find.text('Syed Saurav Anwar Niloy (TCL10126)'), findsOneWidget);
      expect(
        find.textContaining('20,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Payroll approved', findRichText: true),
        findsOneWidget,
      );
      expect(repo.listCalls.single['companyId'], 1);
    });

    testWidgets('a resolved row shows its route and hides the next step', (
      tester,
    ) async {
      final repo = FakeEmergencyAdvanceRepository()
        ..rows = [
          emergencyListRowJson(scenario: EmergencyScenario.resolvedAdvance),
        ];
      await _openList(tester, repository: repo);

      expect(find.text('Resolved'), findsOneWidget);
      expect(
        find.textContaining(
          'Salary Advance (Advance #103)',
          findRichText: true,
        ),
        findsOneWidget,
      );
      // Nothing is left to do, so no next-step chip.
      expect(find.text('Disburse advance'), findsNothing);
    });

    testWidgets('an in-progress row shows the advance it waits on', (
      tester,
    ) async {
      final repo = FakeEmergencyAdvanceRepository()
        ..rows = [
          emergencyListRowJson(scenario: EmergencyScenario.advancePending),
        ];
      await _openList(tester, repository: repo);

      expect(find.text('In Progress'), findsOneWidget);
      expect(find.text('Awaiting approval'), findsOneWidget);
      expect(
        find.textContaining('Advance #103', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('tapping a card opens its details with the record id', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(find.text('Syed Saurav Anwar Niloy (TCL10126)'));
      await tester.pumpAndSettle();

      expect(find.text('details page'), findsOneWidget);
      expect(_openedWith, 8);
    });

    testWidgets('the filters offer Next Step and Resolved Through, not Type', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(find.byTooltip('Emergency Advance Filters'));
      await tester.pumpAndSettle();

      expect(find.text('All Statuses'), findsOneWidget);
      expect(find.text('All Next Steps'), findsOneWidget);
      expect(find.text('All Types'), findsNothing);
    });

    testWidgets('the summary button opens the KPI tiles', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Summary'));
      await tester.pumpAndSettle();

      expect(repo.summaryCalls.single['companyId'], 1);
      expect(find.text('Emergency Request Summary'), findsOneWidget);
      expect(find.textContaining('12 requests'), findsOneWidget);
      expect(find.text('Payable Now'), findsOneWidget);
      expect(find.text('Need Advance'), findsOneWidget);
      expect(find.text('In Progress'), findsWidgets);
      // The unresolved count.
      expect(find.text('5'), findsWidgets);
    });

    testWidgets('tapping a tile filters the list to it and closes the sheet', (
      tester,
    ) async {
      final repo = await _openList(tester);
      await tester.tap(find.byTooltip('Summary'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Payable Now'));
      await tester.pumpAndSettle();

      expect(find.text('Emergency Request Summary'), findsNothing);
      expect(repo.listCalls.last['nextAction'], 'PAY_FROM_PAYROLL');
      expect(repo.listCalls.last['status'], isNull);
      expect(repo.listCalls.last['page'], 1);
    });

    testWidgets('tapping the applied tile again clears the filter', (
      tester,
    ) async {
      final repo = await _openList(tester);
      await tester.tap(find.byTooltip('Summary'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Payable Now'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Summary'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Payable Now'));
      await tester.pumpAndSettle();

      expect(repo.listCalls.last['nextAction'], isNull);
    });

    testWidgets('without view permission there is no summary button', (
      tester,
    ) async {
      await _openList(tester, denied: {PermissionAction.view});
      expect(find.byTooltip('Summary'), findsNothing);
    });

    testWidgets('create is offered with the create permission', (tester) async {
      await _openList(tester);
      expect(
        find.byTooltip('Create Emergency Advance / Early Payout'),
        findsOneWidget,
      );
    });

    testWidgets('several requests can be recorded at once, with create', (
      tester,
    ) async {
      await _openList(tester);
      expect(find.byTooltip('Record Several Requests'), findsOneWidget);
    });

    testWidgets('without create there is no bulk recorder either', (
      tester,
    ) async {
      await _openList(tester, denied: {PermissionAction.create});
      expect(find.byTooltip('Record Several Requests'), findsNothing);
    });

    testWidgets('the reports page is one tap away with view', (tester) async {
      await _openList(tester);
      expect(find.byTooltip('Reports'), findsOneWidget);
    });

    testWidgets('a banner link starts the list on its company and next step', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        args: const EmergencyAdvancePayoutsArgs(
          companyId: 2,
          nextAction: EmergencyAdvanceNextAction.disburseAdvance,
        ),
      );

      expect(repo.listCalls.first['companyId'], 2);
      expect(repo.listCalls.first['nextAction'], 'DISBURSE_ADVANCE');
    });

    testWidgets('a plain visit starts on the first company with no filter', (
      tester,
    ) async {
      final repo = await _openList(tester);

      expect(repo.listCalls.first['companyId'], 1);
      expect(repo.listCalls.first['nextAction'], isNull);
    });

    testWidgets('without create the FAB is gone', (tester) async {
      await _openList(tester, denied: {PermissionAction.create});
      expect(
        find.byTooltip('Create Emergency Advance / Early Payout'),
        findsNothing,
      );
    });

    testWidgets('a card has a history menu only with audit-view', (
      tester,
    ) async {
      await _openList(tester);
      expect(find.byType(PopupMenuButton<void>), findsOneWidget);
    });

    testWidgets('without audit-view the card has no menu', (tester) async {
      await _openList(tester, denied: {PermissionAction.auditView});
      expect(find.byType(PopupMenuButton<void>), findsNothing);
    });

    testWidgets('without view permission nothing is fetched', (tester) async {
      final repo = await _openList(tester, denied: {PermissionAction.view});

      expect(repo.listCalls, isEmpty);
      expect(find.text('Syed Saurav Anwar Niloy (TCL10126)'), findsNothing);
    });
  });

  group('details screen', () {
    testWidgets('shows the request, its payroll and the activity trail', (
      tester,
    ) async {
      await _openDetails(tester);

      expect(find.text('Emergency Request #8'), findsOneWidget);
      expect(find.text('Resolution'), findsOneWidget);
      expect(find.text('Request'), findsOneWidget);
      expect(find.text('Payroll for the Period'), findsOneWidget);
      expect(find.text('Medical'), findsOneWidget);
      expect(find.textContaining('20,000.00'), findsWidgets);
      expect(find.text('HO November 2026'), findsOneWidget);
      expect(find.text('Activity'), findsOneWidget);
      expect(
        find.text('Recorded 20,000.00 for November 2026.'),
        findsOneWidget,
      );
      // The path: recorded, payroll approved, paid.
      expect(find.text('Payroll approved'), findsOneWidget);
      expect(find.text('Paid from payroll'), findsOneWidget);
    });

    group('next step', () {
      testWidgets(
        'an approved payroll offers paying from it, through the pay window',
        (tester) async {
          final repo = await _openDetails(tester);

          expect(find.text('NEXT STEP'), findsOneWidget);
          expect(find.byType(ElevatedButton), findsOneWidget);

          await tester.tap(find.byType(ElevatedButton));
          await tester.pumpAndSettle();
          // Nothing is paid until it is sent from the window.
          expect(find.byType(PayrollSinglePayModal), findsOneWidget);
          expect(find.text('Pay From Payroll'), findsOneWidget);
          expect(repo.payrollCalls, isEmpty);

          await tester.tap(
            find.descendant(
              of: find.byType(PayrollSinglePayModal),
              matching: find.bySubtype<ElevatedButton>(),
            ),
          );
          await tester.pumpAndSettle();
          await _settleToasts(tester);

          expect(repo.payrollCalls, [8]);
          expect(
            repo.payrollPayments.single!.keys,
            containsAll(['payment_date', 'disbursement']),
          );
          // The page now shows the record resolved.
          expect(find.text('NEXT STEP'), findsNothing);
          expect(find.text('Paid from payroll on this record'), findsOneWidget);
          expect(find.byType(ElevatedButton), findsNothing);
        },
      );

      testWidgets('closing the pay window pays nothing', (tester) async {
        final repo = await _openDetails(tester);

        await tester.tap(find.byType(ElevatedButton));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(PayrollSinglePayModal),
            matching: find.byIcon(Icons.close),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PayrollSinglePayModal), findsNothing);
        expect(repo.payrollCalls, isEmpty);
      });

      testWidgets(
        'without the resolve permission the step is shown, not offered',
        (tester) async {
          await _openDetails(tester, denied: {PermissionAction.resolve});

          expect(find.text('Pay from payroll'), findsWidgets);
          expect(find.byType(ElevatedButton), findsNothing);
          expect(
            find.textContaining('You can see this step but not take it'),
            findsOneWidget,
          );
        },
      );

      testWidgets('without mark-as-pay the payment is not offered either', (
        tester,
      ) async {
        await _openDetails(tester, denied: {PermissionAction.markAsPay});

        expect(find.byType(ElevatedButton), findsNothing);
        expect(
          find.textContaining('You can see this step but not take it'),
          findsOneWidget,
        );
      });

      testWidgets('an unapproved payroll offers raising an advance', (
        tester,
      ) async {
        final repo = await _openDetails(
          tester,
          scenario: EmergencyScenario.needsAdvance,
        );

        expect(find.text('Raise salary advance'), findsWidgets);
        await tester.tap(find.byType(ElevatedButton));
        await tester.pumpAndSettle();
        expect(find.text('Raise Salary Advance'), findsOneWidget);

        await tester.tap(find.text('Raise Advance'));
        await tester.pumpAndSettle();
        await _settleToasts(tester);

        expect(repo.advanceCalls.single['id'], 8);
        // The request was for 20,000; the limit allows 15,000.
        expect(repo.advanceCalls.single['amount'], 15000.0);
        // The page follows the new state: an emergency advance is approved as
        // it is raised, so the next step is to disburse it.
        expect(find.textContaining('Disburse'), findsWidgets);
        expect(find.textContaining('Advance #103'), findsWidgets);
      });

      testWidgets('without the advance create permission it is not offered', (
        tester,
      ) async {
        await _openDetails(
          tester,
          scenario: EmergencyScenario.needsAdvance,
          denied: {PermissionAction.create},
        );

        expect(find.byType(ElevatedButton), findsNothing);
        expect(
          find.textContaining('You can see this step but not take it'),
          findsOneWidget,
        );
      });

      testWidgets(
        'a draft advance is submitted through Salary Advance Management',
        (tester) async {
          final repo = _repos(scenario: EmergencyScenario.advanceDraft).repo;
          final advances = FakeAdvanceActionsRepository()
            ..onSubmitted = () => repo.detailJson = (id) => emergencyRecordJson(
              id: id,
              scenario: EmergencyScenario.advancePending,
            );
          await _openDetails(tester, repository: repo, advances: advances);

          expect(find.text('Submit for approval'), findsOneWidget);
          await tester.tap(find.byType(ElevatedButton));
          await tester.pumpAndSettle();
          await _settleToasts(tester);

          expect(advances.submitCalls, [103]);
          expect(find.text('Submit for approval'), findsNothing);
          expect(find.text('Awaiting approval'), findsWidgets);
        },
      );

      testWidgets('an advance with the approvers has nothing to press', (
        tester,
      ) async {
        await _openDetails(tester, scenario: EmergencyScenario.advancePending);

        expect(find.text('Awaiting approval'), findsWidgets);
        expect(find.byType(ElevatedButton), findsNothing);
        expect(
          find.textContaining('You can see this step but not take it'),
          findsNothing,
        );
      });

      testWidgets('an approved advance offers disbursing it', (tester) async {
        await _openDetails(tester, scenario: EmergencyScenario.advanceApproved);

        expect(find.text('Disburse advance'), findsWidgets);
        expect(find.byType(ElevatedButton), findsOneWidget);
      });

      testWidgets('a blocked record shows why and offers nothing', (
        tester,
      ) async {
        await _openDetails(tester, scenario: EmergencyScenario.blocked);

        expect(find.text('Blocked'), findsWidgets);
        expect(find.textContaining('The salary is on hold.'), findsWidgets);
        expect(find.byType(ElevatedButton), findsNothing);
        expect(find.text('On hold'), findsOneWidget);
      });
    });

    testWidgets('a record resolved through payroll shows the payment', (
      tester,
    ) async {
      await _openDetails(tester, scenario: EmergencyScenario.resolvedPayroll);

      expect(find.text('Paid from payroll on this record'), findsOneWidget);
      expect(find.textContaining('paid from HO November 2026'), findsOneWidget);
      expect(find.text('NEXT STEP'), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.text('Resolved'), findsWidgets);
    });

    testWidgets('a record resolved by an advance links to it', (tester) async {
      await _openDetails(tester, scenario: EmergencyScenario.resolvedAdvance);

      expect(find.text('Salary advance disbursed'), findsOneWidget);
      expect(find.textContaining('Advance #103'), findsWidgets);
    });

    testWidgets('edit and delete are offered while the record can change', (
      tester,
    ) async {
      await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.edit_rounded), findsOneWidget);
      expect(find.byIcon(Icons.delete_rounded), findsOneWidget);
    });

    testWidgets('no edit or delete once an advance is in progress', (
      tester,
    ) async {
      // Only the record's own can_edit / can_delete flags gate these, so deny
      // the history action to see no FAB at all.
      await _openDetails(
        tester,
        scenario: EmergencyScenario.advancePending,
        denied: {PermissionAction.auditView},
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('without update and delete only history is left', (
      tester,
    ) async {
      await _openDetails(
        tester,
        denied: {PermissionAction.update, PermissionAction.delete},
      );

      expect(find.byIcon(Icons.edit_rounded), findsNothing);
      expect(find.byIcon(Icons.delete_rounded), findsNothing);
      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
    });

    testWidgets('the details page has no model-wide history action', (
      tester,
    ) async {
      await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
      expect(find.byIcon(Icons.manage_history_rounded), findsNothing);
    });

    testWidgets('editing sends only the field that changed', (tester) async {
      final repo = await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Edit Emergency Request'), findsOneWidget);

      // Fields: amount, reason, remarks.
      await tester.enterText(find.byType(TextField).at(1), 'Surgery');
      await tester.pump();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.updateCalls.single, {
        'id': 8,
        'amount': null,
        'reason': 'Surgery',
        'remarks': null,
        'acknowledgeOverCap': false,
      });
      expect(find.text('Surgery'), findsOneWidget);
    });

    testWidgets('moving the period sends it with the amount', (tester) async {
      final repo = await _openDetails(tester);
      repo.periodResults = const [
        emergencyPayPeriod,
        EmergencyAdvancePayPeriodOption(id: 27, periodName: 'December 2026'),
      ];

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('November 2026').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('December 2026'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.updateCalls.single, {
        'id': 8,
        'payPeriodId': 27,
        'amount': 48500.0,
        'reason': null,
        'remarks': null,
        'acknowledgeOverCap': false,
      });
    });

    testWidgets('saving without changes sends nothing', (tester) async {
      final repo = await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.updateCalls, isEmpty);
    });

    testWidgets('deleting asks first, then removes the record', (tester) async {
      final repo = await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_rounded));
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.deleteCalls, [8]);
    });

    testWidgets('without view permission nothing is fetched', (tester) async {
      await _openDetails(tester, denied: {PermissionAction.view});

      expect(find.text('Medical'), findsNothing);
      expect(find.text('NEXT STEP'), findsNothing);
    });
  });

  // Web 80172de57 / cc355196c / 5e33aac81, API 647fe62e / 980d620b.
  group('sync of 2026-12-03', () {
    testWidgets('the next-step chip opens the record with that step', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(find.text('Pay from payroll'));
      await tester.pumpAndSettle();

      expect(find.text('details page'), findsOneWidget);
      final args = _openedWith as EmergencyAdvancePayoutDetailsArgs;
      expect(args.recordId, 8);
      expect(args.openStep, EmergencyAdvanceNextAction.payFromPayroll);
    });

    testWidgets('a step the list cannot jump into opens the record plainly', (
      tester,
    ) async {
      final repo = FakeEmergencyAdvanceRepository()
        ..rows = [
          emergencyListRowJson(scenario: EmergencyScenario.advancePending),
        ];
      await _openList(tester, repository: repo);

      await tester.tap(find.text('Awaiting approval'));
      await tester.pumpAndSettle();

      expect(_openedWith, 8);
    });

    testWidgets('a card shows when the money went out, once it has', (
      tester,
    ) async {
      final repo = FakeEmergencyAdvanceRepository()
        ..rows = [
          {
            ...emergencyListRowJson(
              scenario: EmergencyScenario.resolvedPayroll,
            ),
            'disbursement_date': '2026-12-02',
          },
          emergencyListRowJson(id: 9),
        ];
      await _openList(tester, repository: repo);

      expect(find.textContaining('Disbursed:', findRichText: true), findsOne);
      expect(
        find.textContaining('02 Dec 2026', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('arriving with a step opens its sheet', (tester) async {
      final repo = await _openDetails(
        tester,
        openStep: EmergencyAdvanceNextAction.payFromPayroll,
      );

      expect(find.byType(PayrollSinglePayModal), findsOneWidget);
      expect(repo.payrollCalls, isEmpty);
    });

    testWidgets('a step that moved on only says so', (tester) async {
      await _openDetails(
        tester,
        scenario: EmergencyScenario.needsAdvance,
        openStep: EmergencyAdvanceNextAction.payFromPayroll,
        settle: false,
      );

      expect(find.byType(PayrollSinglePayModal), findsNothing);
      expect(find.text('Raise Salary Advance'), findsNothing);
      expect(
        find.textContaining('is no longer the next step for this request.'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('without the permissions the step is not opened', (
      tester,
    ) async {
      await _openDetails(
        tester,
        denied: {PermissionAction.resolve},
        openStep: EmergencyAdvanceNextAction.payFromPayroll,
      );

      expect(find.byType(PayrollSinglePayModal), findsNothing);
    });

    testWidgets(
      'a resolved record links the early payouts its payment settled',
      (tester) async {
        final repo = FakeEmergencyAdvanceRepository()
          ..detailJson = (id) => {
            ...emergencyRecordJson(
              id: id,
              scenario: EmergencyScenario.resolvedPayroll,
            ),
            'disbursement_date': '2026-12-02',
            'early_payout_requests': [
              {
                'id': 41,
                'status': 'PAID',
                'status_display': 'Paid',
                'amount': '20000.00',
                'closed_by_this_record': true,
              },
            ],
          };
        await _openDetails(tester, repository: repo);

        expect(find.text('Disbursement Date'), findsOneWidget);
        expect(find.text('02 Dec 2026'), findsOneWidget);
        await tester.tap(find.textContaining('Early payout #41 · '));
        await tester.pumpAndSettle();

        expect(find.text('early payout page'), findsOneWidget);
        expect(_openedWith, 41);
      },
    );
  });
}
