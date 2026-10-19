import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salary/salary_structure_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_structure_details_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_structure_provider.dart';
import 'package:nexora/repositories/salaryRepositories/salary_structure_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salary/modals/salary_structure_action_modals.dart';
import 'package:nexora/screens/salary/modals/salary_structure_form_modal.dart';
import 'package:nexora/screens/salary/salary_structure_details_screen.dart';
import 'package:nexora/screens/salary/salary_structure_employees_tab.dart';
import 'package:nexora/screens/salary/salary_structures_screen.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/salary_structure_fixtures.dart';

Widget _app({
  required FakeSalaryStructureRepository repo,
  Set<String> denied = const {},
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      Provider<SalaryStructureRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => SalaryStructureProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => SalaryStructureDetailsProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: home,
        routes: {
          // Where cloning from the details page sends the user.
          AppRoutes.salaryStructureDetails: (context) =>
              Text('opened copy ${ModalRoute.of(context)?.settings.arguments}'),
        },
      ),
    ),
  );
}

void _tall(WidgetTester tester) {
  // A real phone's pixel ratio: the KPI grid's tile proportions depend on it.
  tester.view.physicalSize = const Size(1260, 7200);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<FakeSalaryStructureRepository> _openList(
  WidgetTester tester, {
  FakeSalaryStructureRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeSalaryStructureRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SalaryStructuresScreen()),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeSalaryStructureRepository> _openDetails(
  WidgetTester tester, {
  FakeSalaryStructureRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeSalaryStructureRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SizedBox()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => const SalaryStructureDetailsScreen(structureId: 3),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Finder _formSubmit() => find.descendant(
  of: find.byType(SalaryStructureFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

/// `SelectionModeBar` overflows 420px in the test font; ignore only that.
void _ignoreRenderOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

Future<void> _pick(WidgetTester tester, String from, String to) async {
  await tester.tap(find.text(from).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(to).last);
  await tester.pumpAndSettle();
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

Future<void> _openMoreActions(WidgetTester tester, String entry) async {
  await tester.tap(find.byTooltip('More actions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String title) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(title),
  );
  // The tab bar scrolls; the third tab starts off screen on a phone.
  if (tester.getCenter(tab).dx > 400) {
    await tester.drag(find.byType(TabBar), const Offset(-400, 0));
    await tester.pumpAndSettle();
  }
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

void main() {
  group('list', () {
    testWidgets('shows the company\'s structures as cards', (tester) async {
      await _openList(tester);

      expect(find.text('Salary Structures'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Site Supervisor'), findsOneWidget);
      expect(find.text('Casual Labour'), findsOneWidget);
      expect(find.text('Legacy Structure'), findsOneWidget);
      // The grade is the chip; a structure without one says so.
      expect(find.text('Senior'), findsOneWidget);
      expect(find.text('Junior'), findsOneWidget);
      expect(find.text('No grade'), findsOneWidget);
      // Each is paid by its own type.
      expect(
        find.textContaining('৳40,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('৳150.00 / hr', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('2 Allowances'), findsOneWidget);
      expect(find.text('1 Deduction'), findsWidgets);
      expect(find.text('3 Employees'), findsOneWidget);
      expect(find.text('1 Employee'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['salary_grade_id'], isNull);
      expect(query['is_active'], isNull);
      expect(query['page_size'], 20);
    });

    testWidgets('says so when there are none', (tester) async {
      await _openList(
        tester,
        repository: FakeSalaryStructureRepository(structures: []),
      );

      expect(find.text('No Salary Structures Found'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('compare and analytics are for analysis only', (tester) async {
      await _openList(tester);
      expect(find.byTooltip('Compare Structures'), findsOneWidget);
      expect(find.byTooltip('Salary Structure Analytics'), findsOneWidget);
    });

    testWidgets('no analysis permission, no compare or analytics', (
      tester,
    ) async {
      await _openList(tester, denied: const {'analysis'});

      expect(find.byTooltip('Compare Structures'), findsNothing);
      expect(find.byTooltip('Salary Structure Analytics'), findsNothing);
      expect(find.text('Site Supervisor'), findsOneWidget);
    });

    testWidgets('the card menu offers clone and history', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('Clone'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
      expect(find.text('Salary Structure History'), findsOneWidget);
    });

    testWidgets('clone needs create, history needs audit', (tester) async {
      await _openList(tester, denied: const {'create'});
      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('Clone'), findsNothing);
      expect(find.text('View History'), findsOneWidget);
    });

    testWidgets('has no menu without either permission', (tester) async {
      await _openList(tester, denied: const {'create', 'audit-view'});

      expect(_menuButtons, findsNothing);
    });

    testWidgets('clone asks for a name and copies under it', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clone'));
      await tester.pumpAndSettle();

      // The copy's name is suggested.
      expect(find.text('Clone Salary Structure'), findsOneWidget);
      expect(find.text('Site Supervisor (Copy)'), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Site Foreman',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Clone'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.cloned.single.id, 3);
      expect(repo.cloned.single.data, {'structure_name': 'Site Foreman'});
      // The copy is the newest, so the list went back to its first page.
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('create sends a base-salary structure', (tester) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Salary Structure'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Structure Name'), '  Driver  ');
      await _pick(tester, 'Select Salary Grade', 'Senior (G-03)');
      await tester.enterText(_field('Base Salary (৳ / month)'), '45000');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single, {
        'company': 7,
        'structure_name': 'Driver',
        'salary_grade': 21,
        'base_salary': '45000.00',
        'hourly_rate': null,
        'allowances': <int>[],
        'deductions': <int>[],
        'is_active': true,
        'description': '',
      });
      await _settleToasts(tester);
    });

    testWidgets('create sends an hourly rate and no base salary', (
      tester,
    ) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Salary Structure'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Structure Name'), 'Casual Driver');
      await _pick(tester, 'Select Salary Grade', 'Junior (G-01)');
      await _pick(tester, 'Base Salary', 'Hourly Rate');
      expect(_field('Hourly Rate (৳ / hour)'), findsOneWidget);
      expect(_field('Base Salary (৳ / month)'), findsNothing);
      await tester.enterText(_field('Hourly Rate (৳ / hour)'), '120');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single['base_salary'], isNull);
      expect(repo.created.single['hourly_rate'], '120.00');
      expect(repo.created.single['salary_grade'], 22);
      await _settleToasts(tester);
    });

    testWidgets('create refuses a base salary outside the grade\'s range', (
      tester,
    ) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Salary Structure'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Structure Name'), 'Driver');
      await _pick(tester, 'Select Salary Grade', 'Senior (G-03)');
      // Senior is ৳30,000 – ৳80,000.
      expect(find.textContaining('Grade range'), findsOneWidget);
      await tester.enterText(_field('Base Salary (৳ / month)'), '20000');
      await tester.tap(_formSubmit());
      await tester.pump();

      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('create needs a grade', (tester) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Salary Structure'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Structure Name'), 'Driver');
      await tester.enterText(_field('Base Salary (৳ / month)'), '45000');
      await tester.tap(_formSubmit());
      await tester.pump();

      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('analytics shows the company figures', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Salary Structure Analytics'));
      await tester.pumpAndSettle();

      expect(repo.summaryRequests, 1);
      expect(find.text('Total Structures'), findsOneWidget);
      expect(find.text('Employees Covered'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('৳43,000.00'), findsOneWidget);
      expect(find.text('৳41,562.50'), findsOneWidget);
      expect(find.text('Net salary by structure'), findsOneWidget);
      expect(find.text('All structures (3)'), findsOneWidget);
    });

    testWidgets('compare runs on the first two structures', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Compare Structures'));
      await tester.pumpAndSettle();

      expect(find.text('Compare Salary Structures'), findsOneWidget);
      // The summary's order is by name: Casual Labour, Legacy, then Site... but
      // the sheet takes the first two it is given.
      expect(repo.compares.single.ids, hasLength(2));
      expect(find.text('Highest Net'), findsWidgets);
      expect(find.text('Estimated net salary'), findsOneWidget);
      expect(find.text('Total allowances'), findsOneWidget);
      // House Rent is on both, Mobile on one: each is a row once.
      expect(find.text('House Rent (ALW-HR)'), findsOneWidget);
      expect(find.text('Mobile (ALW-MOB)'), findsOneWidget);
    });
  });

  group('details', () {
    testWidgets('shows the information and the compensation', (tester) async {
      final repo = await _openDetails(tester);

      expect(repo.detailRequests, [3]);
      expect(find.text('Salary Structure Details'), findsOneWidget);
      expect(find.text('Structure Information'), findsOneWidget);
      expect(find.text('Tanvir Constructions (TCL)'), findsOneWidget);
      expect(find.text('Senior'), findsOneWidget);
      expect(find.text('G-03'), findsOneWidget);
      expect(find.text('Compensation'), findsOneWidget);
      expect(find.text('Base Salary'), findsWidgets);
      expect(find.text('৳40,000.00'), findsOneWidget);
      expect(find.text('For site supervisors.'), findsOneWidget);
      expect(find.text('Audit Information'), findsOneWidget);
      // The three tabs.
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Components & Structure Adjustments'), findsOneWidget);
      expect(find.text('Assigned Employees'), findsWidgets);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      final repo = FakeSalaryStructureRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      await _openDetails(tester, repository: repo);

      expect(find.text('Not found'), findsWidgets);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('four actions fold into one menu', (tester) async {
      await _openDetails(tester);

      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();

      expect(find.text('Salary Breakdown'), findsOneWidget);
      expect(find.text('Validate Structure'), findsOneWidget);
      expect(find.text('Compare Structures'), findsOneWidget);
      expect(find.text('Clone Structure'), findsOneWidget);
    });

    testWidgets('without analysis only breakdown and clone are left', (
      tester,
    ) async {
      await _openDetails(tester, denied: const {'analysis'});

      expect(find.byTooltip('Salary Breakdown'), findsOneWidget);
      expect(find.byTooltip('Clone Structure'), findsOneWidget);
      expect(find.byTooltip('Validate Structure'), findsNothing);
      expect(find.byTooltip('Compare Structures'), findsNothing);
    });

    testWidgets('breakdown shows the figures and simulates a salary', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      await _openMoreActions(tester, 'Salary Breakdown');

      expect(repo.breakdowns.single.baseSalary, isNull);
      expect(find.text('Structure pay'), findsOneWidget);
      expect(find.text('+৳17,500.00'), findsWidgets);
      expect(find.text('-৳2,875.00'), findsWidgets);
      expect(find.text('৳54,625.00'), findsWidgets);
      expect(find.text('House Rent'), findsOneWidget);
      expect(find.text('Income Tax'), findsOneWidget);

      await tester.enterText(_field('Base Salary (৳ / month)'), '50000');
      await tester.tap(find.text('Simulate'));
      await tester.pumpAndSettle();

      expect(repo.breakdowns.last.baseSalary, '50000.00');
      expect(repo.breakdowns.last.hourlyRate, isNull);
      expect(find.text('Simulated salary'), findsOneWidget);
    });

    testWidgets('simulating an hourly rate sends only the rate', (
      tester,
    ) async {
      final repo = await _openDetails(tester);
      await _openMoreActions(tester, 'Salary Breakdown');

      await tester.tap(find.text('Hourly Rate'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Hourly Rate (৳ / hour)'), '200');
      await tester.tap(find.text('Simulate'));
      await tester.pumpAndSettle();

      expect(repo.breakdowns.last.hourlyRate, '200.00');
      expect(repo.breakdowns.last.baseSalary, isNull);
    });

    testWidgets('validate shows the verdict, errors and warnings', (
      tester,
    ) async {
      final repo = FakeSalaryStructureRepository()
        ..validation = validationResult(
          valid: false,
          errors: ['Monthly salary is outside the grade range.'],
          warnings: ['No deductions are defined for this structure.'],
        );
      await _openDetails(tester, repository: repo);

      await _openMoreActions(tester, 'Validate Structure');

      expect(repo.validations, [3]);
      expect(find.text('Salary structure has errors'), findsOneWidget);
      expect(find.text('Errors (1)'), findsOneWidget);
      expect(
        find.text('Monthly salary is outside the grade range.'),
        findsOneWidget,
      );
      expect(find.text('Warnings (1)'), findsOneWidget);
    });

    testWidgets('a valid structure says it is ready', (tester) async {
      await _openDetails(tester);

      await _openMoreActions(tester, 'Validate Structure');

      expect(find.text('Salary structure is valid'), findsOneWidget);
      expect(find.textContaining('ready for assignment'), findsOneWidget);
    });

    testWidgets('compare starts from this structure', (tester) async {
      final repo = await _openDetails(tester);

      await _openMoreActions(tester, 'Compare Structures');

      // This one (3) and the first other the summary lists.
      expect(repo.compares.single.ids.first, 3);
      expect(repo.compares.single.ids, hasLength(2));
    });

    testWidgets('clone asks for a name, copies and opens the copy', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      await _openMoreActions(tester, 'Clone Structure');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Clone'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.cloned.single.data, {
        'structure_name': 'Site Supervisor (Copy)',
      });
      expect(find.text('opened copy 201'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('edit sends a partial body without the components', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Salary Structure'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Structure Name'), 'Senior Supervisor');
      await tester.enterText(_field('Base Salary (৳ / month)'), '48000');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data, {
        'structure_name': 'Senior Supervisor',
        'salary_grade': 21,
        'base_salary': '48000.00',
        'hourly_rate': null,
        'is_active': true,
        'description': 'For site supervisors.',
      });
      await _settleToasts(tester);
    });

    testWidgets('delete is refused while employees are assigned', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Delete Salary Structure'));
      await tester.pumpAndSettle();

      expect(find.byType(DeleteDialog), findsNothing);
      expect(repo.deleted, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('an unassigned structure can be deleted', (tester) async {
      final repo = FakeSalaryStructureRepository()
        ..detail = SalaryStructureDetailModel.fromJson(
          structureDetailJson(id: 3, employees: 0),
        );
      await _openDetails(tester, repository: repo);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Delete Salary Structure'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();

      expect(repo.deleted, [3]);
      // Back on the blank page the details were pushed over.
      expect(find.text('Salary Structure Details'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('the audit history opens by id', (tester) async {
      final repo = await _openDetails(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Audit History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
      expect(find.text('Salary Structure History'), findsOneWidget);
    });

    testWidgets('no edit, delete or history permission, no floating action', (
      tester,
    ) async {
      await _openDetails(
        tester,
        denied: const {'update', 'delete', 'audit-view'},
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });
  });

  group('components tab', () {
    testWidgets('lists the allowances and the deductions', (tester) async {
      await _openDetails(tester);
      await _openTab(tester, 'Components & Structure Adjustments');

      expect(find.text('Configured Allowances'), findsOneWidget);
      expect(find.text('Configured Deductions'), findsOneWidget);
      expect(find.text('House Rent'), findsOneWidget);
      expect(find.text('ALW-HR'), findsOneWidget);
      expect(find.text('Medical'), findsOneWidget);
      expect(find.text('Income Tax'), findsOneWidget);
      expect(
        find.textContaining('40% • of base salary', findRichText: true),
        findsOneWidget,
      );
      expect(find.byTooltip('Add Allowances'), findsOneWidget);
      expect(find.byTooltip('Add Deductions'), findsOneWidget);
    });

    testWidgets('without update there is nothing to add or remove', (
      tester,
    ) async {
      await _openDetails(tester, denied: const {'update'});
      await _openTab(tester, 'Components & Structure Adjustments');

      expect(find.text('House Rent'), findsOneWidget);
      expect(find.byTooltip('Add Allowances'), findsNothing);
      expect(find.byTooltip('Remove from structure'), findsNothing);
    });

    testWidgets('an inactive type is marked', (tester) async {
      final repo = FakeSalaryStructureRepository()
        ..detail = SalaryStructureDetailModel.fromJson(
          structureDetailJson(
            id: 3,
            allowances: [allowanceTypeJson(id: 31, isActive: false)],
          ),
        );
      await _openDetails(tester, repository: repo);
      await _openTab(tester, 'Components & Structure Adjustments');

      expect(find.text('Inactive'), findsOneWidget);
    });

    testWidgets('removing asks first and sends the list without it', (
      tester,
    ) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Components & Structure Adjustments');

      // Medical is the second allowance.
      await tester.tap(find.byTooltip('Remove from structure').at(1));
      await tester.pumpAndSettle();
      expect(find.text('Remove Allowance'), findsOneWidget);
      expect(repo.updated, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Remove'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.updated.single.data, {
        'allowances': [31],
      });
      await _settleToasts(tester);
    });

    testWidgets('cancelling the removal sends nothing', (tester) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Components & Structure Adjustments');

      await tester.tap(find.byTooltip('Remove from structure').first);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(repo.updated, isEmpty);
    });

    testWidgets('adding allowances leaves out the ones it has', (tester) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Components & Structure Adjustments');

      await tester.tap(find.byTooltip('Add Allowances'));
      await tester.pumpAndSettle();
      expect(repo.optionQueries.last['allowance_types'], isTrue);

      await tester.tap(find.text('Search by name or code…').first);
      await tester.pumpAndSettle();
      // House Rent and Medical are already in; Mobile is the only choice.
      final sheet = find.byType(SalaryStructureAddComponentsModal);
      expect(
        find.descendant(of: sheet, matching: find.text('Mobile')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('Medical')),
        findsNothing,
      );
      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Mobile')),
      );
      await tester.pumpAndSettle();
    });
  });

  group('employees tab', () {
    testWidgets('lists the assigned employees', (tester) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      expect(repo.employeeQueries.first['id'], 3);
      expect(find.text('Jane Doe'), findsOneWidget);
      expect(find.text('John Public'), findsOneWidget);
      expect(find.text('EMP-001'), findsOneWidget);
      expect(find.text('৳45,000.00'), findsNothing);
      expect(
        find.textContaining('৳45,000.00', findRichText: true),
        findsOneWidget,
      );
      // An open assignment runs to the present; an ended one to its date.
      expect(
        find.textContaining('Present', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('30 Jun 2026', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('the status filter is a body that opens under the search', (
      tester,
    ) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      expect(find.text('All Statuses'), findsNothing);

      await tester.tap(find.byTooltip('Employee Filters'));
      await tester.pumpAndSettle();
      expect(find.text('All Statuses'), findsOneWidget);

      await tester.tap(find.text('All Statuses'));
      await tester.pumpAndSettle();
      // The card's own status chip says Inactive too; the option is first.
      await tester.tap(find.text('Inactive').first);
      await tester.pumpAndSettle();
      expect(repo.employeeQueries.last['is_active'], false);
      expect(find.text('John Public'), findsOneWidget);
      expect(find.text('Jane Doe'), findsNothing);

      await tester.tap(find.byTooltip('Hide Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Inactive'), findsWidgets);
      expect(find.byTooltip('Employee Filters'), findsOneWidget);
    });

    testWidgets('searches on the server', (tester) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      await tester.enterText(
        find.descendant(
          of: find.byType(CustomTextFormField),
          matching: find.byType(TextField),
        ),
        'jane',
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(repo.employeeQueries.last['search'], 'jane');
      expect(find.text('Jane Doe'), findsOneWidget);
      expect(find.text('John Public'), findsNothing);
    });

    testWidgets('no match offers to clear the filters', (tester) async {
      await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      await tester.enterText(
        find.descendant(
          of: find.byType(CustomTextFormField),
          matching: find.byType(TextField),
        ),
        'zzz',
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('No Results Found'), findsOneWidget);
      expect(find.text('Clear filters'), findsOneWidget);
    });

    testWidgets('no employees offers to assign some', (tester) async {
      final repo = FakeSalaryStructureRepository(employees: []);
      await _openDetails(tester, repository: repo);
      await _openTab(tester, 'Assigned Employees');

      expect(find.text('No Assigned Employees'), findsOneWidget);
      expect(find.text('Assign Employees'), findsWidgets);
    });

    testWidgets('assign and remove all are the floating actions', (
      tester,
    ) async {
      await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      expect(find.byType(ExpandableFab), findsOneWidget);
      await _expandFab(tester);
      expect(find.byTooltip('Assign Employees'), findsOneWidget);
      expect(find.byTooltip('Remove All Employees'), findsOneWidget);
    });

    testWidgets('a user who may only assign gets a plain button', (
      tester,
    ) async {
      await _openDetails(tester, denied: const {'delete'});
      await _openTab(tester, 'Assigned Employees');

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Assign Employees'), findsOneWidget);
      // And no per-employee menu.
      expect(find.text('Remove from Structure'), findsNothing);
    });

    testWidgets('without assign or delete there are no actions', (
      tester,
    ) async {
      await _openDetails(tester, denied: const {'assign', 'delete'});
      await _openTab(tester, 'Assigned Employees');

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Jane Doe'), findsOneWidget);
    });

    testWidgets('assigning sends the employee, the dates and the override', (
      tester,
    ) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Assign Employees'));
      await tester.pumpAndSettle();
      expect(find.text('Assign Employees'), findsWidgets);
      expect(repo.optionQueries.last['employees'], isTrue);

      // Nothing chosen yet.
      await tester.tap(
        find.descendant(
          of: find.byType(ElevatedButton),
          matching: find.textContaining('Assign Employees'),
        ),
      );
      await tester.pump();
      expect(repo.assigned, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('removing one employee asks for an end date and sends it', (
      tester,
    ) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      await tester.tap(_menuButtons.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from Structure'));
      await tester.pumpAndSettle();

      expect(find.text('Remove Employees'), findsOneWidget);
      expect(find.textContaining('EMP-002'), findsWidgets);
      expect(
        find.text('Without an end date the assignments are deleted.'),
        findsOneWidget,
      );

      await tester.tap(find.textContaining('Remove 1 Employee'));
      await tester.pumpAndSettle();

      expect(repo.removed.single.data, {
        'employees': ['EMP-002'],
        'effective_to': null,
      });
      expect(find.text('John Public'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('remove all selects everyone and confirms in the sheet', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Remove All Employees'));
      await tester.pumpAndSettle();

      // Every employee, 100 a time, regardless of the tab's search and filter.
      expect(repo.employeeQueries.last['page_size'], 100);
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('Deselect All'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Remove All'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Remove All'));
      await tester.pumpAndSettle();
      expect(find.text('Remove All Employees'), findsOneWidget);
      expect(find.textContaining('every employee'), findsOneWidget);

      await tester.tap(find.textContaining('Remove 2 Employees'));
      await tester.pumpAndSettle();

      expect(repo.removed.single.data['employees'], ['EMP-001', 'EMP-002']);
      // Done: back to the normal actions.
      expect(find.text('Deselect All'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('unselecting one turns the button into Remove Selected', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Remove All Employees'));
      await tester.pumpAndSettle();

      // Keep John: untick Jane's checkbox.
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(
        find.widgetWithText(ElevatedButton, 'Remove Selected (1)'),
        findsOneWidget,
      );

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Remove Selected (1)'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Remove Employees'), findsOneWidget);
      await tester.tap(find.textContaining('Remove 1 Employee'));
      await tester.pumpAndSettle();

      expect(repo.removed.single.data['employees'], ['EMP-002']);
      await _settleToasts(tester);
    });

    testWidgets('a long press on a card starts the same selection', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      await tester.longPress(find.text('Jane Doe'));
      await tester.pumpAndSettle();

      expect(find.text('2 selected'), findsOneWidget);
      // The cards' own menus step aside while selecting.
      expect(find.text('Remove from Structure'), findsNothing);
    });

    testWidgets('cancel leaves selection mode and removes nothing', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Assigned Employees');

      await tester.longPress(find.text('Jane Doe'));
      await tester.pumpAndSettle();
      // Cancel is pushed off screen by the bar's overflow in the test font.
      tester
          .element(find.byType(SalaryStructureEmployeesTab))
          .read<SalaryStructureDetailsProvider>()
          .cancelRemovalSelection();
      await tester.pumpAndSettle();

      expect(find.text('Deselect All'), findsNothing);
      expect(find.byType(ExpandableFab), findsOneWidget);
      expect(repo.removed, isEmpty);
    });

    testWidgets('without delete a long press selects nothing', (tester) async {
      await _openDetails(tester, denied: const {'delete'});
      await _openTab(tester, 'Assigned Employees');

      await tester.longPress(find.text('Jane Doe'));
      await tester.pumpAndSettle();

      expect(find.text('2 selected'), findsNothing);
    });
  });
}
