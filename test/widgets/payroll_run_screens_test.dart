import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';
import 'package:nexora/models/payroll/payroll_run_models.dart';
import 'package:nexora/models/payroll/payroll_run_simulation_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_run_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/payrollRepositories/bank_advice_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_cost_center_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_run_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/screens/payroll/modals/payroll_cost_center_modal.dart';
import 'package:nexora/screens/payroll/modals/payroll_run_bank_advice_modal.dart';
import 'package:nexora/screens/payroll/modals/payroll_run_calculate_modal.dart';
import 'package:nexora/screens/payroll/modals/payroll_run_employee_picker.dart';
import 'package:nexora/screens/payroll/modals/payroll_run_modals.dart';
import 'package:nexora/screens/payroll/modals/payroll_run_simulation_modal.dart';
import 'package:nexora/screens/payroll/modals/payroll_run_simulation_result.dart';
import 'package:nexora/screens/payroll/payroll_run_details_screen.dart';
import 'package:nexora/screens/payroll/payroll_run_screen.dart';
import 'package:nexora/screens/payroll/utils/payroll_run_widgets.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/charts/app_charts.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bank_advice_fixtures.dart' show FeatureGatedPermissions;
import '../helpers/my_advance_fixtures.dart' show FakeAuthProvider;
import '../helpers/payroll_run_fixtures.dart';

/// Opens the Locations dropdown, picks [name] and closes the panel again.
Future<void> _pickLocation(WidgetTester tester, String name) async {
  await tester.tap(find.text('Select locations…'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget home,
  List<SingleChildWidget> providers = const [],
  Set<String> denied = const {},
  Set<String> deniedFeatures = const {},
  Map<String, WidgetBuilder> routes = const {},
}) async {
  // A phone-width window, tall enough for a whole form. The test font is far
  // wider than the real one, so rows that fit on a phone overflow here;
  // nothing else is excused.
  tester.view.physicalSize = const Size(420, 2600);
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
          value: FeatureGatedPermissions(
            denied: denied,
            deniedFeatures: deniedFeatures,
          ),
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

/// A toast cannot be asserted after `pumpAndSettle`, so step through its
/// entrance by hand.
Future<void> _showToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

Future<void> _pickFromCardMenu(
  WidgetTester tester, {
  required String text,
  required String entry,
}) async {
  final card = find.ancestor(
    of: find.text(text),
    matching: find.byType(PayrollRunListCard),
  );
  await tester.tap(find.descendant(of: card, matching: _menuButtons));
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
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

/// A page that says which route it is and what it was opened with.
Map<String, WidgetBuilder> _stubRoutes(List<String> opened) => {
  for (final route in [
    AppRoutes.payrollRunDetails,
    AppRoutes.payrollRunRecords,
    AppRoutes.payrollDisbursementDetails,
  ])
    route: (context) {
      opened.add('$route:${ModalRoute.of(context)?.settings.arguments}');
      return const Scaffold(body: Text('stub page'));
    },
};

/// Opens [sheet] from a button and keeps what it pops.
Future<List<Object?>> _openSheet(
  WidgetTester tester,
  Widget sheet, {
  List<SingleChildWidget> providers = const [],
}) async {
  final results = <Object?>[];
  await _pump(
    tester,
    providers: providers,
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            results.add(
              await showModalBottomSheet<Object?>(
                context: context,
                useSafeArea: true,
                isScrollControlled: true,
                builder: (_) => sheet,
              ),
            );
          },
          child: const Text('open sheet'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open sheet'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  // ── List ───────────────────────────────────────────────────────────────────

  group('Payroll Runs', () {
    Future<FakePayrollRunRepository> open(
      WidgetTester tester, {
      FakePayrollRunRepository? repository,
      FakePayrollCostCenterRepository? costCenters,
      Set<String> denied = const {},
      Set<String> deniedFeatures = const {},
      Map<String, WidgetBuilder> routes = const {},
    }) async {
      final repo = repository ?? FakePayrollRunRepository();
      final centres = costCenters ?? FakePayrollCostCenterRepository();
      await _pump(
        tester,
        home: const PayrollRunScreen(),
        denied: denied,
        deniedFeatures: deniedFeatures,
        routes: routes,
        providers: [
          Provider<PayrollRunRepository>.value(value: repo),
          Provider<PayrollCostCenterRepository>.value(value: centres),
          ChangeNotifierProvider(
            create: (_) => PayrollRunProvider(
              repository: repo,
              costCenterRepository: centres,
            ),
          ),
        ],
      );
      return repo;
    }

    testWidgets('lists the company\'s runs as cards', (tester) async {
      final repo = await open(tester);

      expect(find.text('Payroll Runs'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('March Draft'), findsOneWidget);
      expect(find.text('February Payroll'), findsOneWidget);
      expect(find.text('January Payroll'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('February 2026 · #2'), findsOneWidget);
      expect(
        find.text('Net Pay: 900,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Employees: 40', findRichText: true), findsOneWidget);
      expect(repo.listQueries.single['company_id'], 7);
    });

    testWidgets('a tap on the progress bar opens the run', (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PayrollRunListCard(
              run: PayrollRunListItem.fromJson(
                payrollRunListJson(
                  id: 2,
                  name: 'February Payroll',
                  status: 'APPROVED',
                  disbursement: {
                    'net_total': '900000.00',
                    'paid_total': '450000.00',
                    'held_amount': '0.00',
                    'partial_count': 1,
                    'held_count': 0,
                  },
                ),
              ),
              onTap: () => opened++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(tester.getCenter(find.byType(AppStackedBarChart)));
      await tester.pumpAndSettle();

      expect(opened, 1);
    });

    testWidgets('the cards keep clear of the screen edges', (tester) async {
      await open(tester);

      // The Card's margin is outside its Material.
      final card = tester.getRect(
        find
            .descendant(
              of: find.byType(PayrollRunListCard).first,
              matching: find.byType(Material),
            )
            .first,
      );
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(card.left, 16);
      expect(screen.width - card.right, 16);
    });

    testWidgets('without the view permission there is nothing but the notice', (
      tester,
    ) async {
      final repo = await open(
        tester,
        deniedFeatures: {PermissionFeature.payrollRunManagement},
      );
      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('an empty company offers to create its first run', (
      tester,
    ) async {
      await open(tester, repository: FakePayrollRunRepository(runs: []));
      expect(find.text('No Payroll Runs'), findsOneWidget);
      expect(find.text('Create Payroll Run'), findsOneWidget);
    });

    testWidgets('a card opens the run\'s page', (tester) async {
      final opened = <String>[];
      await open(tester, routes: _stubRoutes(opened));

      await tester.tap(find.text('February Payroll'));
      await tester.pumpAndSettle();

      expect(opened, ['${AppRoutes.payrollRunDetails}:2']);
    });

    testWidgets('the pipeline sheet counts each stage and filters by it', (
      tester,
    ) async {
      final repo = await open(tester);

      await tester.tap(find.byTooltip('Payroll pipeline'));
      await tester.pumpAndSettle();

      expect(find.text('Payroll Pipeline'), findsOneWidget);
      expect(find.byType(AnalyticsKpiTile), findsNWidgets(6));
      expect(find.text('Awaiting Pay'), findsOneWidget);
      expect(find.text('All Runs'), findsOneWidget);
      expect(find.text('1,780,000.00 net'), findsOneWidget);

      await tester.tap(find.text('Awaiting Pay'));
      await tester.pumpAndSettle();

      expect(find.text('Payroll Pipeline'), findsNothing);
      expect(repo.listQueries.last['status'], 'APPROVED');
      expect(find.text('February Payroll'), findsOneWidget);
      expect(find.text('March Draft'), findsNothing);
    });

    testWidgets('only a draft can be deleted, and only an approved run paid', (
      tester,
    ) async {
      final opened = <String>[];
      final repo = await open(tester, routes: _stubRoutes(opened));

      final paidCard = find.ancestor(
        of: find.text('January Payroll'),
        matching: find.byType(PayrollRunListCard),
      );
      await tester.tap(find.descendant(of: paidCard, matching: _menuButtons));
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Disburse'), findsNothing);
      expect(find.text('View History'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await _pickFromCardMenu(
        tester,
        text: 'February Payroll',
        entry: 'Disburse',
      );
      expect(opened, ['${AppRoutes.payrollDisbursementDetails}:2']);
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      await _pickFromCardMenu(tester, text: 'March Draft', entry: 'Delete');
      expect(find.text('Delete Payroll Run'), findsOneWidget);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.bySubtype<ElevatedButton>(),
            )
            .last,
      );
      await tester.pumpAndSettle();

      expect(repo.deleted, [3]);
      expect(find.text('March Draft'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('unassigned cost centres are warned about and badged', (
      tester,
    ) async {
      await open(
        tester,
        costCenters: FakePayrollCostCenterRepository(
          unassigned: const [
            PayrollCoverageEmployee(
              employeeId: 'E1',
              employeeName: 'Anika',
              reason: 'NO_COST_CENTER',
            ),
          ],
        ),
      );

      expect(find.byType(PayrollCostCenterAlert), findsOneWidget);
      expect(
        find.text('Payroll cannot be posted to the ledger yet'),
        findsOneWidget,
      );

      await tester.tap(find.text('Assign cost centres'));
      await tester.pumpAndSettle();
      expect(find.byType(PayrollCostCenterModal), findsOneWidget);
      expect(find.text('Employee Cost Centres'), findsOneWidget);
      expect(find.text('E1 · Anika'), findsOneWidget);
      expect(find.text('Location has no cost centre'), findsOneWidget);
    });

    testWidgets('the menu offers only what the user may do', (tester) async {
      await open(
        tester,
        denied: {
          PermissionAction.simulate,
          PermissionAction.export,
          PermissionAction.excelExport,
          PermissionAction.create,
        },
      );
      // The menu keeps the cost centres, and nothing else; the FAB is the
      // history alone.
      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('Employee Cost Centres'), findsOneWidget);
      expect(find.text('Simulate Payroll'), findsNothing);
      expect(find.text('Export by Pay Period'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('View Payroll Run History'), findsOneWidget);
    });

    testWidgets('Employee Cost Centres is in the menu, not the app bar', (
      tester,
    ) async {
      await open(tester);
      expect(find.byTooltip('Employee cost centres'), findsNothing);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Employee Cost Centres'));
      await tester.pumpAndSettle();

      expect(find.byType(PayrollCostCenterModal), findsOneWidget);
    });

    testWidgets('Simulate Payroll opens from the menu', (tester) async {
      await open(tester);
      // The app bar's own menu is the first; the cards' follow.
      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('Export by Pay Period'), findsOneWidget);
      await tester.tap(find.text('Simulate Payroll'));
      await tester.pumpAndSettle();

      expect(find.byType(PayrollRunSimulationModal), findsOneWidget);
      expect(find.text('Run Simulation'), findsOneWidget);
      expect(find.text('Calculation Options'), findsOneWidget);
    });

    testWidgets('creating a run opens it', (tester) async {
      final opened = <String>[];
      final repo = await open(tester, routes: _stubRoutes(opened));

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Create Payroll Run'));
      await tester.pumpAndSettle();
      expect(find.byType(PayrollRunFormModal), findsOneWidget);

      // Nothing chosen yet: the form says what is missing and stays open.
      await tester.tap(find.text('Create Run'));
      await _showToast(tester);
      expect(find.text('Please select at least one location'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });
  });

  // ── Create form ────────────────────────────────────────────────────────────

  group('Create Payroll Run form', () {
    testWidgets('pops the payload with the verified employees', (tester) async {
      final repo = FakePayrollRunRepository();
      final results = await _openSheet(
        tester,
        PayrollRunFormModal(
          companyId: 7,
          companyName: 'Tanvir Constructions',
          initialPayPeriod: payrollRunPayPeriods.first,
        ),
        providers: [Provider<PayrollRunRepository>.value(value: repo)],
      );

      expect(
        find.text('Select location(s) and pay period to review employee list.'),
        findsOneWidget,
      );
      await _pickLocation(tester, 'Head Office');

      expect(find.text('2 Included'), findsOneWidget);
      expect(find.text('1 Excluded'), findsOneWidget);

      await tester.enterText(_field('Run Name'), 'Regular Payroll - Jan');
      await tester.tap(find.text('Create Run'));
      await tester.pumpAndSettle();

      expect(results.single, {
        'company': 7,
        'location': [1],
        'pay_period': 31,
        'run_name': 'Regular Payroll - Jan',
        'notes': '',
        'employees': ['EMP-001', 'EMP-002'],
      });
    });

    testWidgets('the picker moves people between the two lists', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository();
      final results = await _openSheet(
        tester,
        PayrollRunFormModal(
          companyId: 7,
          companyName: 'Tanvir Constructions',
          initialPayPeriod: payrollRunPayPeriods.first,
        ),
        providers: [Provider<PayrollRunRepository>.value(value: repo)],
      );
      await _pickLocation(tester, 'Head Office');

      await tester.tap(find.text('Include / Exclude Employees'));
      await tester.pumpAndSettle();
      expect(find.byType(PayrollRunEmployeePickerSheet), findsOneWidget);
      expect(find.text('Included (2)'), findsOneWidget);
      expect(find.text('Excluded (1)'), findsOneWidget);

      await tester.tap(find.byTooltip('Exclude Employee').first);
      await tester.pumpAndSettle();
      expect(find.text('Included (1)'), findsOneWidget);
      expect(find.text('Excluded (2)'), findsOneWidget);

      await tester.tap(find.text('Excluded (2)'));
      await tester.pumpAndSettle();
      expect(find.text('No salary structure'), findsOneWidget);
      expect(find.text('Removed from this run by you'), findsOneWidget);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('1 Included'), findsOneWidget);

      await tester.enterText(_field('Run Name'), 'Partial');
      await tester.tap(find.text('Create Run'));
      await tester.pumpAndSettle();
      expect((results.single as Map)['employees'], ['EMP-002']);
    });
  });

  // ── Details ────────────────────────────────────────────────────────────────

  group('Payroll Run page', () {
    Future<FakePayrollRunRepository> open(
      WidgetTester tester, {
      FakePayrollRunRepository? repository,
      Set<String> denied = const {},
      Map<String, WidgetBuilder> routes = const {},
      FakeBankAdviceGenerateRepository? advice,
    }) async {
      final repo = repository ?? FakePayrollRunRepository();
      final centres = FakePayrollCostCenterRepository();
      await _pump(
        tester,
        home: const PayrollRunDetailsScreen(runId: 5),
        denied: denied,
        routes: routes,
        providers: [
          Provider<PayrollRunRepository>.value(value: repo),
          Provider<PayrollCostCenterRepository>.value(value: centres),
          Provider<BankAdviceRepository>.value(
            value: advice ?? FakeBankAdviceGenerateRepository(),
          ),
          ChangeNotifierProvider(
            create: (_) => PayrollRunProvider(
              repository: repo,
              costCenterRepository: centres,
            ),
          ),
        ],
      );
      return repo;
    }

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
    }

    testWidgets('the Overview holds everything above the web\'s tabs', (
      tester,
    ) async {
      await open(tester);

      expect(find.text('January Payroll'), findsOneWidget);
      expect(find.text('Tanvir Constructions | January 2026'), findsOneWidget);
      for (final tab in [
        'Overview',
        'Accounting',
        'Bank Advices',
        'Employees & Exceptions',
      ]) {
        // "Bank Advices" is a tab and a tile.
        expect(find.text(tab), findsWidgets, reason: tab);
      }
      expect(find.byType(PayrollRunLifecycleStepper), findsOneWidget);
      expect(find.text('Pay flow'), findsOneWidget);
      expect(
        find.textContaining('100,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Disbursement'), findsOneWidget);
      expect(find.text('Locations'), findsOneWidget);
      expect(find.text('Headcount'), findsOneWidget);
      expect(find.text('Vouchers'), findsOneWidget);
      expect(find.text('accrual posts on approval'), findsOneWidget);
      expect(find.text('Run profile'), findsOneWidget);
      expect(find.text('Payroll Officer'), findsOneWidget);
    });

    testWidgets('a draft shows no money cards and offers Calculate', (
      tester,
    ) async {
      await open(
        tester,
        repository: FakePayrollRunRepository(
          detailJson: payrollRunDetailJson(status: 'DRAFT'),
        ),
      );
      expect(find.text('Pay flow'), findsNothing);
      expect(find.text('Run profile'), findsOneWidget);
      // Even one action lives in the menu: the bar never reshuffles.
      expect(find.byTooltip('Calculate'), findsNothing);
      await openMenu(tester);
      expect(find.text('Calculate'), findsOneWidget);
    });

    testWidgets('the workflow is in the app bar, by status and permission', (
      tester,
    ) async {
      await open(tester);
      await openMenu(tester);

      for (final label in [
        'Payroll Record',
        'Recalculate',
        'Finalize',
        'Export PDF',
        'Export Excel',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Calculate'), findsNothing);
      expect(find.text('Disburse'), findsNothing);
    });

    testWidgets('without calculate and finalize those actions are gone', (
      tester,
    ) async {
      await open(
        tester,
        denied: {PermissionAction.calculate, PermissionAction.finalize},
      );
      // Still a menu, just a shorter one.
      expect(find.byTooltip('Payroll Record'), findsNothing);
      await openMenu(tester);
      expect(find.text('Payroll Record'), findsOneWidget);
      expect(find.text('Recalculate'), findsNothing);
      expect(find.text('Finalize'), findsNothing);
    });

    testWidgets('Payroll Record opens the records page', (tester) async {
      final opened = <String>[];
      await open(tester, routes: _stubRoutes(opened));
      await openMenu(tester);
      await tester.tap(find.text('Payroll Record'));
      await tester.pumpAndSettle();
      expect(opened, ['${AppRoutes.payrollRunRecords}:5']);
    });

    testWidgets('Finalize asks first, then moves the run on', (tester) async {
      final repo = await open(tester);
      await openMenu(tester);
      await tester.tap(find.text('Finalize'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.bySubtype<ElevatedButton>(),
            )
            .last,
      );
      await tester.pumpAndSettle();

      expect(repo.calls, contains('finalize'));
      await _settleToasts(tester);
    });

    testWidgets('Recalculate opens the options with the recovery preview', (
      tester,
    ) async {
      final repo = await open(tester);
      await openMenu(tester);
      await tester.tap(find.text('Recalculate'));
      await tester.pumpAndSettle();

      expect(find.byType(PayrollRunCalculateModal), findsOneWidget);
      expect(find.text('Recovery preview'), findsOneWidget);
      expect(find.text('Salary Advances'), findsOneWidget);
      // Loans on, advances off — as the run was last calculated.
      expect(find.text('Loans (2)'), findsOneWidget);
      expect(find.text('Off — nothing will be deducted'), findsOneWidget);
      // Babul's loan is skipped on the run already.
      expect(find.text('Skipped'), findsOneWidget);

      await tester.ensureVisible(find.text('Run Calculation'));
      await tester.tap(find.text('Run Calculation'));
      await tester.pumpAndSettle();

      expect(repo.calculated.single['include_advances'], isFalse);
      expect(repo.calculated.single['skip_loans_for_employees'], ['EMP-002']);
      expect(repo.calculated.single['apply_rebate_for_employees'], ['EMP-001']);
      await _settleToasts(tester);
    });

    testWidgets('Edit, Delete and Audit History are on the FAB', (
      tester,
    ) async {
      final repo = await open(tester);
      // Calculated: editable, not deletable.
      await _expandFab(tester);
      expect(find.byTooltip('Edit Payroll Run'), findsOneWidget);
      expect(find.byTooltip('Audit History'), findsOneWidget);
      expect(find.byTooltip('Delete Payroll Run'), findsNothing);

      await tester.tap(find.byTooltip('Edit Payroll Run'));
      await tester.pumpAndSettle();
      expect(find.byType(PayrollRunEditModal), findsOneWidget);

      await tester.enterText(_field('Run Name'), 'Renamed run');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(repo.updated.single['run_name'], 'Renamed run');
      expect(repo.updated.single['location'], [1, 2]);
      expect(find.text('Renamed run'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a draft can be deleted from the FAB, which leaves the page', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository(
        detailJson: payrollRunDetailJson(status: 'DRAFT'),
      );
      final centres = FakePayrollCostCenterRepository();
      await _pump(
        tester,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const PayrollRunDetailsScreen(runId: 5),
                ),
              ),
              child: const Text('open run'),
            ),
          ),
        ),
        providers: [
          Provider<PayrollRunRepository>.value(value: repo),
          Provider<PayrollCostCenterRepository>.value(value: centres),
          ChangeNotifierProvider(
            create: (_) => PayrollRunProvider(
              repository: repo,
              costCenterRepository: centres,
            ),
          ),
        ],
      );
      await tester.tap(find.text('open run'));
      await tester.pumpAndSettle();

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Delete Payroll Run'));
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.bySubtype<ElevatedButton>(),
            )
            .last,
      );
      await tester.pumpAndSettle();

      expect(repo.deleted, [5]);
      expect(find.text('open run'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('an approved run offers Disburse, which opens its page', (
      tester,
    ) async {
      final opened = <String>[];
      await open(
        tester,
        repository: FakePayrollRunRepository(
          detailJson: payrollRunDetailJson(status: 'APPROVED'),
        ),
        routes: _stubRoutes(opened),
      );
      await openMenu(tester);
      await tester.tap(find.text('Disburse'));
      await tester.pumpAndSettle();

      expect(opened, ['${AppRoutes.payrollDisbursementDetails}:5']);
    });

    testWidgets('ERP saying no blocks Disburse with the reason', (
      tester,
    ) async {
      final opened = <String>[];
      final repo =
          FakePayrollRunRepository(
              detailJson: payrollRunDetailJson(status: 'APPROVED'),
            )
            ..readiness = const PayrollErpReadiness(
              disbursementReady: false,
              blockers: ['No bank account is mapped.'],
            );
      await open(tester, repository: repo, routes: _stubRoutes(opened));

      expect(
        find.text('This company is not ready for payroll disbursement.'),
        findsOneWidget,
      );
      expect(find.text('• No bank account is mapped.'), findsOneWidget);

      await openMenu(tester);
      await tester.tap(find.text('Disburse'));
      await _showToast(tester);
      expect(opened, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('skipped employees are listed and can be dismissed', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository()
        ..skips = const PayrollCalculationSkips(
          skipCount: 1,
          skips: [
            PayrollCalculationSkip(
              id: 4,
              employeeId: 'EMP-009',
              employeeName: 'Rafi Khan',
              reason: 'No salary structure covering this pay period',
            ),
          ],
        );
      await open(tester, repository: repo);

      expect(
        find.text('1 employee was skipped during calculation'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text('Snooze for 24 hours'), findsOneWidget);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.bySubtype<ElevatedButton>(),
            )
            .last,
      );
      await tester.pumpAndSettle();

      expect(repo.calls, contains('dismissSkip:snooze'));
      expect(
        find.text('1 employee was skipped during calculation'),
        findsNothing,
      );
      await _settleToasts(tester);
    });

    testWidgets('a run still calculating says so and locks its actions', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository(
        detailJson: payrollRunDetailJson(status: 'PROCESSING'),
      );
      // Not settled with pumpAndSettle: the page polls while it calculates.
      tester.view.physicalSize = const Size(420, 2600);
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
            ChangeNotifierProvider<AuthProvider>.value(
              value: FakeAuthProvider(),
            ),
            ChangeNotifierProvider<PermissionsProvider>.value(
              value: FeatureGatedPermissions(),
            ),
            Provider<PayrollRunRepository>.value(value: repo),
          ],
          child: const MaterialApp(home: PayrollRunDetailsScreen(runId: 5)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Calculation in Progress'), findsOneWidget);
      expect(find.byType(ExpandableFab), findsNothing);

      // Leaving the page stops the polling.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('Accounting shows the vouchers and offers a retry on failure', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository()
        ..vouchers = PayrollRunVouchers.fromJson({
          'accrual': {
            'voucher_no': '',
            'status': 'FAILED',
            'amount': '80000.00',
            'source_type': 'PAYROLL_ACCRUAL',
            'last_error': 'No GL account mapped for Provident Fund',
            'attempts': 5,
          },
          'has_failure': true,
          'can_retry_any': true,
        });
      await open(tester, repository: repo);

      expect(find.text('Failed'), findsOneWidget);
      await tester.tap(find.text('Vouchers'));
      await tester.pumpAndSettle();

      expect(find.text('Ledger Vouchers'), findsOneWidget);
      expect(find.text('Linked Documents'), findsOneWidget);
      expect(
        find.text('No GL account mapped for Provident Fund (5 attempts)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Retry posting'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('retryVouchers'));
      await _settleToasts(tester);
    });

    testWidgets('Bank Advices lists the letters; raising one needs approval', (
      tester,
    ) async {
      final repo = FakePayrollRunRepository()
        ..advices = [
          PayrollBankAdvice.fromJson({
            'id': 40,
            'reference_no': 'TBL/2026/01',
            'status': 'ISSUED',
            'status_display': 'Issued',
            'bank_name': 'Trust Bank Ltd',
            'total_amount': '78000.00',
            'employee_count': 2,
          }),
        ];
      await open(tester, repository: repo);

      // The Overview's tile jumps to the tab.
      await tester.tap(find.text('Bank Advices').last);
      await tester.pumpAndSettle();

      expect(find.text('TBL/2026/01'), findsOneWidget);
      // Calculated, not approved: nothing to raise yet.
      expect(find.text('Generate'), findsNothing);
    });

    testWidgets('an approved run can raise a bank advice', (tester) async {
      await open(
        tester,
        repository: FakePayrollRunRepository(
          detailJson: payrollRunDetailJson(status: 'APPROVED'),
        ),
      );
      // The Overview's tile jumps to the tab.
      await tester.tap(find.text('Bank Advices').last);
      await tester.pumpAndSettle();
      expect(find.text('No Bank Advice'), findsOneWidget);

      await tester.tap(find.text('Generate'));
      await tester.pumpAndSettle();

      expect(find.byType(PayrollRunBankAdviceModal), findsOneWidget);
      expect(find.text('Employees this advice covers'), findsOneWidget);
      expect(find.text('2 of 2 employees selected'), findsOneWidget);
      expect(find.text('Show flagged (2)'), findsOneWidget);
      // The configured account filled in the bank block.
      expect(
        tester.widget<TextField>(_field('Bank Name')).controller!.text,
        'Trust Bank Ltd',
      );
      expect(
        tester.widget<TextField>(_field('Account to Debit')).controller!.text,
        '0011',
      );
    });

    testWidgets('the letter cannot tick someone approved as cash', (
      tester,
    ) async {
      await open(
        tester,
        repository: FakePayrollRunRepository(
          detailJson: payrollRunDetailJson(status: 'APPROVED'),
        ),
        advice: FakeBankAdviceGenerateRepository()
          ..eligibility = adviceEligibilityWithCashJson(),
      );
      await tester.tap(find.text('Bank Advices').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generate'));
      await tester.pumpAndSettle();

      expect(find.text('1 of 1 employees selected'), findsOneWidget);
      expect(find.text('Show flagged (3)'), findsOneWidget);
      expect(find.text('Approved as cash in this run'), findsOneWidget);
      final row = find
          .ancestor(
            of: find.text('Babul Mia (EMP-002)'),
            matching: find.byType(Row),
          )
          .first;
      expect(
        tester
            .widget<Checkbox>(
              find.descendant(of: row, matching: find.byType(Checkbox)),
            )
            .onChanged,
        isNull,
      );
    });

    testWidgets('Employees & Exceptions names the rebate and skip lists', (
      tester,
    ) async {
      await open(tester);
      await tester.drag(find.byType(TabBar), const Offset(-300, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Employees & Exceptions'));
      await tester.pumpAndSettle();

      expect(find.text('Apply Rebate for Employees'), findsOneWidget);
      expect(find.text('Anika Rahman'), findsOneWidget);
      expect(find.text('Skip Loans for Employees'), findsOneWidget);
      expect(find.text('Babul Mia'), findsOneWidget);
    });

    testWidgets('a run that cannot be loaded offers a retry', (tester) async {
      final repo = FakePayrollRunRepository()..failing.add('fetchDetails');
      await open(tester, repository: repo);
      expect(find.text('Could not load the payroll run'), findsOneWidget);

      repo.failing.clear();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Run profile'), findsOneWidget);
    });

    group('Export Payroll Data', () {
      Future<FakePayrollRunRepository> openExport(WidgetTester tester) async {
        final repo = await open(tester);
        await openMenu(tester);
        await tester.tap(find.text('Export PDF'));
        await tester.pumpAndSettle();
        return repo;
      }

      Future<void> pickLocations(
        WidgetTester tester,
        List<String> names,
      ) async {
        await tester.tap(find.text('Select locations…'));
        await tester.pumpAndSettle();
        for (final name in names) {
          await tester.tap(find.text(name).last);
          await tester.pumpAndSettle();
        }
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
      }

      Future<void> submit(WidgetTester tester) async {
        await tester.ensureVisible(find.text('Export PDF'));
        await tester.tap(find.text('Export PDF'));
        await tester.pumpAndSettle();
      }

      final layoutDialog = find.byType(AlertDialog);

      testWidgets('asks how to lay out several locations, per location first', (
        tester,
      ) async {
        final repo = await openExport(tester);
        await pickLocations(tester, ['Head Office', 'Plant 2']);

        await submit(tester);

        expect(find.text('Employee Table Layout'), findsOneWidget);
        expect(
          find.text(
            'One table per location, each on its own page with its own '
            'totals.',
          ),
          findsOneWidget,
        );
        expect(repo.exportUrls, isEmpty);

        await tester.tap(
          find.descendant(of: layoutDialog, matching: find.text('Export PDF')),
        );
        await tester.pumpAndSettle();

        // The server's own default: nothing is sent for it.
        expect(repo.exportUrls.single, isNot(contains('group_by')));
        await _settleToasts(tester);
      });

      testWidgets('sends one table for everyone as group_by=none', (
        tester,
      ) async {
        final repo = await openExport(tester);
        await pickLocations(tester, ['Head Office', 'Plant 2']);
        await submit(tester);

        await tester.tap(find.text('One table'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('titled Tanvir Constructions'),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(of: layoutDialog, matching: find.text('Export PDF')),
        );
        await tester.pumpAndSettle();

        expect(repo.exportUrls.single, endsWith('&group_by=none'));
        await _settleToasts(tester);
      });

      testWidgets(
        'cancelling the question keeps the sheet and exports nothing',
        (tester) async {
          final repo = await openExport(tester);
          await pickLocations(tester, ['Head Office', 'Plant 2']);
          await submit(tester);

          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          expect(layoutDialog, findsNothing);
          expect(find.text('Export Payroll Data'), findsOneWidget);
          expect(find.text('2 of 2 employee(s) selected'), findsOneWidget);
          expect(repo.exportUrls, isEmpty);
        },
      );

      testWidgets('one location has one layout, so nothing is asked', (
        tester,
      ) async {
        final repo = await openExport(tester);
        await pickLocations(tester, ['Head Office']);

        await submit(tester);

        expect(layoutDialog, findsNothing);
        expect(repo.exportUrls, hasLength(1));
        await _settleToasts(tester);
      });

      testWidgets('lists paid and unpaid employees, both ticked to start', (
        tester,
      ) async {
        await openExport(tester);
        await pickLocations(tester, ['Head Office', 'Plant 2']);

        expect(find.text('Payment Status'), findsOneWidget);
        expect(
          find.text('Partly paid employees count as unpaid.'),
          findsOneWidget,
        );
        expect(find.text('2 of 2 employee(s) selected'), findsOneWidget);
      });

      testWidgets(
        'leaves the unpaid out of the file when only Paid is ticked',
        (tester) async {
          final repo = await openExport(tester);
          await pickLocations(tester, ['Head Office', 'Plant 2']);

          await tester.tap(find.text('Unpaid'));
          await tester.pumpAndSettle();
          expect(find.text('1 of 1 employee(s) selected'), findsOneWidget);

          await submit(tester);
          await tester.tap(
            find.descendant(
              of: layoutDialog,
              matching: find.text('Export PDF'),
            ),
          );
          await tester.pumpAndSettle();

          // The one paid employee is the only one sent; the unpaid one is
          // neither listed nor in the file.
          expect(repo.exportUrls.single, contains('employee_ids=EMP-001'));
          await _settleToasts(tester);
        },
      );

      testWidgets('wants Paid, Unpaid or both before it will export', (
        tester,
      ) async {
        final repo = await openExport(tester);
        await pickLocations(tester, ['Head Office', 'Plant 2']);

        await tester.tap(find.widgetWithText(CheckboxListTile, 'Paid'));
        await tester.tap(find.widgetWithText(CheckboxListTile, 'Unpaid'));
        await tester.pumpAndSettle();
        expect(find.text('Tick Paid, Unpaid or both'), findsOneWidget);

        await tester.ensureVisible(find.text('Export PDF'));
        await tester.tap(find.text('Export PDF'));
        await _showToast(tester);

        expect(find.text('Please select at least one employee'), findsWidgets);
        expect(layoutDialog, findsNothing);
        expect(repo.exportUrls, isEmpty);
        await _settleToasts(tester);
      });
    });
  });
  // ── Simulation result ──────────────────────────────────────────────────────

  group('Simulate Payroll', () {
    PayrollSimulationResult result() =>
        PayrollSimulationResult.fromJson(simulationResultJson());

    Future<void> openResult(WidgetTester tester) async {
      await _openSheet(
        tester,
        PayrollRunSheet(
          icon: Icons.science_outlined,
          title: 'Result',
          children: [PayrollSimulationResultView(result: result())],
        ),
      );
    }

    testWidgets('running a simulation scrolls its result into view', (
      tester,
    ) async {
      await _openSheet(
        tester,
        const PayrollRunSimulationModal(
          companyId: 7,
          companyName: 'Tanvir Constructions',
        ),
        providers: [
          Provider<PayrollRunRepository>.value(
            value: FakePayrollRunRepository(),
          ),
        ],
      );
      // A short window, so the result is well below the fold.
      tester.view.physicalSize = const Size(420, 700);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Select Pay Period'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('January 2026').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Select locations…'));
      await tester.pumpAndSettle();
      await _pickLocation(tester, 'Head Office');
      expect(find.text('Simulation Result'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Run Simulation'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(PayrollRunSimulationModal),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Run Simulation'));
      await tester.pumpAndSettle();

      expect(find.text('Simulation Result'), findsOneWidget);
      final top = tester.getTopLeft(find.text('Simulation Result')).dy;
      expect(top, greaterThanOrEqualTo(0));
      expect(top, lessThan(700 / 2));
    });

    testWidgets('one employee opens at a time, and slowly', (tester) async {
      await openResult(tester);
      expect(find.text('Net Salary'), findsNothing);

      await tester.tap(find.text('Anika Rahman'));
      await tester.pumpAndSettle();
      expect(find.text('Net Salary'), findsOneWidget);

      await tester.tap(find.text('Babul Mia'));
      // Mid-way the first is still closing while the second opens.
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Net Salary'), findsNWidgets(2));
      await tester.pumpAndSettle();
      expect(find.text('Net Salary'), findsOneWidget);

      // Tapping the open one closes it.
      await tester.tap(find.text('Babul Mia'));
      await tester.pumpAndSettle();
      expect(find.text('Net Salary'), findsNothing);
    });

    testWidgets('the component breakdown opens one component at a time', (
      tester,
    ) async {
      await _openSheet(
        tester,
        PayrollComponentBreakdownSheet(records: result().records),
      );
      expect(find.text('Total Sum'), findsNothing);

      await tester.tap(find.textContaining('House Rent  ('));
      await tester.pumpAndSettle();
      expect(find.text('Total Sum'), findsOneWidget);

      await tester.tap(find.textContaining('Medical  ('));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Total Sum'), findsNWidgets(2));
      await tester.pumpAndSettle();
      expect(find.text('Total Sum'), findsOneWidget);
    });

    testWidgets('the buttons in the sheets are dense', (tester) async {
      await openResult(tester);
      final button = tester.getSize(
        find.widgetWithText(OutlinedButton, 'Component Breakdown'),
      );
      // A stock outlined button with an icon is 40 high.
      expect(button.height, lessThan(40));
    });
  });
}
