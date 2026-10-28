import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/employee_salary_structure_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_salary_structure_details_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_salary_structures_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/employeeRepositories/employee_salary_structure_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/employee_salary_structure_details_screen.dart';
import 'package:nexora/screens/employees/employee_salary_structures_screen.dart';
import 'package:nexora/screens/employees/modals/employee_salary_structure_form_modal.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/employee_salary_structure_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

/// What the stubbed details route was opened with, when a card was tapped.
EmployeeSalaryStructureDetailsArgs? _openedWith;

Widget _app({
  required FakeEmployeeSalaryStructureRepository repo,
  Set<String> denied = const {},
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      Provider<EmployeeSalaryStructureRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => EmployeeSalaryStructuresProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => EmployeeSalaryStructureDetailsProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        routes: {
          AppRoutes.employeeSalaryStructureDetails: (context) {
            _openedWith =
                ModalRoute.of(context)!.settings.arguments
                    as EmployeeSalaryStructureDetailsArgs;
            return const Scaffold(body: Text('details page'));
          },
        },
        home: home,
      ),
    ),
  );
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 2800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<FakeEmployeeSalaryStructureRepository> _openList(
  WidgetTester tester, {
  FakeEmployeeSalaryStructureRepository? repository,
  Set<String> denied = const {},
}) async {
  _openedWith = null;
  _tall(tester);
  final repo = repository ?? FakeEmployeeSalaryStructureRepository();
  await tester.pumpWidget(
    _app(
      repo: repo,
      denied: denied,
      home: const EmployeeSalaryStructuresScreen(),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeEmployeeSalaryStructureRepository> _openDetails(
  WidgetTester tester, {
  FakeEmployeeSalaryStructureRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeEmployeeSalaryStructureRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SizedBox()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => const EmployeeSalaryStructureDetailsScreen(
        args: EmployeeSalaryStructureDetailsArgs(id: 5, companyId: 7),
      ),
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
  of: find.byType(EmployeeSalaryStructureFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _pick(WidgetTester tester, String hint, String option) async {
  await tester.tap(find.text(hint));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

void main() {
  group('list', () {
    testWidgets('shows the company\'s assignments as cards', (tester) async {
      await _openList(tester);

      expect(find.text('Employee Salary Structures'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Carl Base'), findsOneWidget);
      expect(find.text('Bob Hourly'), findsOneWidget);
      expect(find.text('Amy Base'), findsOneWidget);
      expect(find.text('EMP-002'), findsOneWidget);
      expect(find.text('Hourly Crew'), findsOneWidget);
      expect(find.text('Active'), findsNWidgets(2));
      expect(find.text('Inactive'), findsOneWidget);
      expect(
        find.textContaining('৳30,000.00', findRichText: true),
        findsWidgets,
      );
      expect(
        find.textContaining('৳250.00 / hr', findRichText: true),
        findsOneWidget,
      );
      // The assignment that ended shows its closing date, the others "Present".
      expect(
        find.textContaining('30 Jun 2026', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Present', findRichText: true),
        findsNWidgets(2),
      );
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['employee_id'], isNull);
      expect(query['structure_id'], isNull);
      expect(query['is_active'], isNull);
      expect(query['page_size'], 20);
    });

    testWidgets('says so when there are none, and offers to assign', (
      tester,
    ) async {
      await _openList(
        tester,
        repository: FakeEmployeeSalaryStructureRepository(assignments: []),
      );

      expect(
        find.text('No Salary Structure Assignments Found'),
        findsOneWidget,
      );
      expect(find.text('Assign Salary Structure'), findsWidgets);
    });

    testWidgets('without create permission an empty list offers no button', (
      tester,
    ) async {
      await _openList(
        tester,
        repository: FakeEmployeeSalaryStructureRepository(assignments: []),
        denied: const {'create'},
      );

      expect(
        find.text('No Salary Structure Assignments Found'),
        findsOneWidget,
      );
      expect(find.text('Assign Salary Structure'), findsNothing);
    });

    testWidgets('a failed list shows the backend\'s message', (tester) async {
      final repo = FakeEmployeeSalaryStructureRepository()
        ..listError = apiError('Company ID is required');
      await _openList(tester, repository: repo);

      expect(find.text('Company ID is required'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a card opens the details page with its company', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(find.text('Bob Hourly'));
      await tester.pumpAndSettle();

      expect(find.text('details page'), findsOneWidget);
      expect(_openedWith?.id, 2);
      expect(_openedWith?.companyId, 7);
    });

    testWidgets('the card menu only offers the record\'s history', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(
        find
            .descendant(
              of: find.byType(EmployeeSalaryStructureListCard).first,
              matching: _menuButtons,
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, ['3']);
      expect(find.text('Employee Salary Structure History'), findsOneWidget);
    });

    testWidgets('has no card menu without the audit permission', (
      tester,
    ) async {
      await _openList(tester, denied: const {'audit-view'});

      expect(
        find.descendant(
          of: find.byType(EmployeeSalaryStructureListCard),
          matching: _menuButtons,
        ),
        findsNothing,
      );
    });
  });

  group('assign', () {
    // Only create is permitted among the FAB's actions, so it is a plain FAB.
    const onlyCreate = {'audit-view-model'};

    Future<FakeEmployeeSalaryStructureRepository> openForm(
      WidgetTester tester,
    ) async {
      final repo = await _openList(tester, denied: onlyCreate);
      await tester.tap(find.byTooltip('Assign Salary Structure'));
      await tester.pumpAndSettle();
      expect(find.byType(EmployeeSalaryStructureFormModal), findsOneWidget);
      return repo;
    }

    testWidgets('picks an employee and a structure and sends them', (
      tester,
    ) async {
      final repo = await openForm(tester);
      // Lists for the filtered company, in one call.
      expect(repo.scopedQueries.last['company_id'], 7);
      expect(repo.scopedQueries.last['employees'], isTrue);
      expect(repo.scopedQueries.last['structures'], isTrue);

      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      await _pick(
        tester,
        'Select Salary Structure',
        'Standard Staff (Base: 30000.00)',
      );
      await tester.enterText(_field('Custom Base Salary (৳)'), '35000');
      await tester.enterText(_field('Remarks'), 'Promoted');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      final payload = repo.created.single;
      expect(payload['employee'], 'EMP-001');
      expect(payload['salary_structure'], 3);
      expect(payload['custom_base_salary'], '35000.00');
      expect(payload['custom_hourly_rate'], isNull);
      expect(payload['effective_from'], matches(r'^\d{4}-\d{2}-\d{2}$'));
      expect(payload['effective_to'], isNull);
      expect(payload['is_active'], isTrue);
      expect(payload['remarks'], 'Promoted');
      expect(payload.containsKey('company'), isFalse);
      await _settleToasts(tester);
    });

    testWidgets('the company is a dropdown that starts on the list\'s', (
      tester,
    ) async {
      await openForm(tester);

      final form = find.byType(EmployeeSalaryStructureFormModal);
      expect(
        find.descendant(of: form, matching: find.text('Tanvir Constructions')),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(of: form, matching: find.text('Tanvir Constructions')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tanvir Textiles'), findsOneWidget);
    });

    testWidgets('changing the company reloads the lists and drops the picks', (
      tester,
    ) async {
      final repo = await openForm(tester);
      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      await _pick(
        tester,
        'Select Salary Structure',
        'Standard Staff (Base: 30000.00)',
      );
      // Picking clears the search boxes, which schedules a (now pointless)
      // search; let those run before counting what the company change asks for.
      await tester.pump(const Duration(seconds: 1));
      repo.scopedQueries.clear();

      final form = find.byType(EmployeeSalaryStructureFormModal);
      await tester.tap(
        find.descendant(of: form, matching: find.text('Tanvir Constructions')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tanvir Textiles').last);
      await tester.pumpAndSettle();

      expect(repo.scopedQueries.single['company_id'], 8);
      expect(repo.scopedQueries.single['employees'], isTrue);
      expect(repo.scopedQueries.single['structures'], isTrue);
      // Both picks belonged to the old company.
      expect(find.text('Select Employee'), findsOneWidget);
      expect(find.text('Select Salary Structure'), findsOneWidget);

      await tester.tap(_formSubmit());
      await tester.pump();
      expect(repo.created, isEmpty);
      await _settleToasts(tester);

      await _pick(tester, 'Select Employee', 'EMP-002 - John Q Public');
      await _pick(
        tester,
        'Select Salary Structure',
        'Hourly Crew (Hourly: 250.00)',
      );
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single['employee'], 'EMP-002');
      expect(repo.created.single['salary_structure'], 4);
      await _settleToasts(tester);
    });

    testWidgets('missing picks are refused and nothing is sent', (
      tester,
    ) async {
      final repo = await openForm(tester);

      await tester.tap(_formSubmit());
      await tester.pump();
      expect(repo.created, isEmpty);
      expect(find.byType(EmployeeSalaryStructureFormModal), findsOneWidget);
      await _settleToasts(tester);

      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      // No structure yet.
      await tester.tap(_formSubmit());
      await tester.pump();
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a custom base salary and a custom hourly rate together are '
        'refused', (tester) async {
      final repo = await openForm(tester);
      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      await _pick(
        tester,
        'Select Salary Structure',
        'Standard Staff (Base: 30000.00)',
      );

      await tester.enterText(_field('Custom Base Salary (৳)'), '35000');
      await tester.enterText(_field('Custom Hourly Rate (৳)'), '300');
      await tester.tap(_formSubmit());
      await tester.pump();

      expect(repo.created, isEmpty);
      expect(find.byType(EmployeeSalaryStructureFormModal), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('only the hourly override is sent when only it is typed', (
      tester,
    ) async {
      final repo = await openForm(tester);
      await _pick(tester, 'Select Employee', 'EMP-002 - John Q Public');
      await _pick(
        tester,
        'Select Salary Structure',
        'Hourly Crew (Hourly: 250.00)',
      );

      await tester.enterText(_field('Custom Hourly Rate (৳)'), '300.5');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single['employee'], 'EMP-002');
      expect(repo.created.single['salary_structure'], 4);
      expect(repo.created.single['custom_hourly_rate'], '300.50');
      expect(repo.created.single['custom_base_salary'], isNull);
      await _settleToasts(tester);
    });

    testWidgets('a refused assignment is not created and the list is not '
        'reloaded', (tester) async {
      final repo = await openForm(tester);
      repo.mutationError = apiError('Employee already has a structure');
      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      await _pick(
        tester,
        'Select Salary Structure',
        'Standard Staff (Base: 30000.00)',
      );
      final listCalls = repo.listQueries.length;

      await tester.tap(_formSubmit());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(repo.created, isEmpty);
      expect(repo.listQueries.length, listCalls);
      await _settleToasts(tester);
    });
  });

  group('details', () {
    testWidgets('shows the assignment, the pay and the breakdown', (
      tester,
    ) async {
      await _openDetails(tester);

      expect(find.text('Salary Structure Details'), findsOneWidget);
      expect(find.text('Jane Doe - Standard Staff'), findsOneWidget);
      expect(find.text('Assignment Information'), findsOneWidget);
      expect(find.text('Finance'), findsOneWidget);
      expect(find.text('Accountant'), findsOneWidget);
      expect(find.text('Grade B'), findsOneWidget);
      expect(find.text('Not overridden'), findsNWidgets(2));
      expect(find.text('Present / Open'), findsOneWidget);

      expect(find.text('Salary Breakdown'), findsOneWidget);
      expect(find.text('House Rent (HR)'), findsOneWidget);
      expect(find.text('Medical (MED)'), findsOneWidget);
      expect(find.text('Provident Fund (PF)'), findsOneWidget);
      // The line the employee carries themselves, with its own amount.
      expect(find.text('Employee · Custom'), findsOneWidget);
      expect(find.text('৳40,500.00'), findsOneWidget);
      expect(find.text('৳43,500.00'), findsOneWidget);
    });

    testWidgets('a custom base salary is shown as the pay and as an override', (
      tester,
    ) async {
      final repo = FakeEmployeeSalaryStructureRepository()
        ..detail = EmployeeSalaryStructureDetailModel.fromJson(
          assignmentDetailJson(id: 5, customBaseSalary: '35000.00'),
        );
      await _openDetails(tester, repository: repo);

      expect(find.text('৳35,000.00'), findsWidgets);
      expect(find.text('Not overridden'), findsOneWidget);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      final repo = FakeEmployeeSalaryStructureRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      await _openDetails(tester, repository: repo);

      expect(find.text('Not found'), findsOneWidget);
    });

    testWidgets('without view permission the record is not requested', (
      tester,
    ) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('edit fixes the employee and leaves an unchanged structure '
        'out', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Edit Assignment'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Salary Structure'), findsOneWidget);
      // The employee is shown as a card, not a picker, and the lists skip them.
      expect(find.text('Select Employee'), findsNothing);
      expect(repo.scopedQueries.last['employees'], isFalse);
      expect(repo.scopedQueries.last['company_id'], 7);
      // The employee fixes the company, so there is nothing to pick.
      expect(
        find.descendant(
          of: find.byType(EmployeeSalaryStructureFormModal),
          matching: find.text('Company'),
        ),
        findsNothing,
      );

      await tester.enterText(_field('Custom Base Salary (৳)'), '36000');
      await tester.enterText(_field('Remarks'), 'Annual review');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 5);
      final data = repo.updated.single.data;
      expect(data['custom_base_salary'], '36000.00');
      expect(data['custom_hourly_rate'], isNull);
      expect(data['remarks'], 'Annual review');
      expect(data['effective_from'], '2026-01-01');
      expect(data['effective_to'], isNull);
      expect(data['is_active'], isTrue);
      expect(data.containsKey('employee'), isFalse);
      expect(data.containsKey('salary_structure'), isFalse);
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('edit sends a structure that was changed', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );
      await tester.tap(find.byTooltip('Edit Assignment'));
      await tester.pumpAndSettle();

      await _pick(
        tester,
        'Standard Staff (Base: 30000.00)',
        'Hourly Crew (Hourly: 250.00)',
      );
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.data['salary_structure'], 4);
      await _settleToasts(tester);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Assignment'));
      await tester.pumpAndSettle();
      expect(repo.deleted, isEmpty);
      await tester.tap(_dialogButton('Delete'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [5]);
      expect(find.byType(EmployeeSalaryStructureDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the page', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );
      repo.mutationError = apiError('Cannot delete');

      await tester.tap(find.byTooltip('Delete Assignment'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('Delete'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.byType(EmployeeSalaryStructureDetailsScreen), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('history is fetched for this record', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'delete'},
      );

      await tester.tap(find.byTooltip('Audit History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, ['5']);
      expect(find.text('Employee Salary Structure History'), findsOneWidget);
    });

    testWidgets('with only view permission there are no actions', (
      tester,
    ) async {
      await _openDetails(
        tester,
        denied: const {'update', 'delete', 'audit-view'},
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });
  });
}
