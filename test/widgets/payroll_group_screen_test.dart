import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/payroll_group_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_group_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/payroll/modals/payroll_group_modals.dart';
import 'package:nexora/screens/payroll/payroll_group_screen.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/filters/multi_select_searchable_dropdown.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/payroll_group_fixtures.dart';

Widget _app({
  required FakePayrollGroupRepository repo,
  Set<String> denied = const {},
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      ChangeNotifierProvider(
        create: (_) => PayrollGroupProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: const PayrollGroupScreen(),
      ),
    ),
  );
}

Future<FakePayrollGroupRepository> _open(
  WidgetTester tester, {
  FakePayrollGroupRepository? repository,
  Set<String> denied = const {},
}) async {
  // Wide enough for the dropdown's panel header in the test font.
  tester.view.physicalSize = const Size(600, 2800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = repository ?? FakePayrollGroupRepository();
  await tester.pumpWidget(_app(repo: repo, denied: denied));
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

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

final _formSubmit = find.descendant(
  of: find.byType(PayrollGroupFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _openCreateForm(WidgetTester tester) async {
  // Model history and Create share an expandable FAB.
  await tester.tap(
    find.descendant(
      of: find.byType(ExpandableFab),
      matching: find.byType(FloatingActionButton),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Create Payroll Group'));
  await tester.pumpAndSettle();
}

final _employeeField = find.byWidgetPredicate(
  (w) => w is MultiSelectSearchableDropdown<PayrollGroupEmployeeOption>,
);

/// What the dropdown holds now (its "Selected: N" badge).
int _pickedCount(WidgetTester tester) => tester
    .widget<MultiSelectSearchableDropdown<PayrollGroupEmployeeOption>>(
      _employeeField,
    )
    .selectedItems
    .length;

Future<void> _openEmployees(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: _employeeField, matching: find.byType(InputDecorator)),
  );
  await tester.pumpAndSettle();
}

/// A tap outside the open panel closes it (it would cover the submit button).
Future<void> _closeEmployees(WidgetTester tester) async {
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

Future<void> _pickEmployees(WidgetTester tester, List<String> options) async {
  await _openEmployees(tester);
  for (final option in options) {
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
  }
  await _closeEmployees(tester);
}

Future<void> _openMenu(
  WidgetTester tester,
  String entry, {
  int card = 0,
}) async {
  await tester.tap(_menuButtons.at(card));
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

void main() {
  group('list', () {
    testWidgets('shows each group with its status and member count', (
      tester,
    ) async {
      await _open(tester);

      expect(find.text('Operators'), findsOneWidget);
      expect(find.text('Drivers'), findsOneWidget);
      expect(find.text('Plant operators on shift pay.'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(find.text('2 members'), findsOneWidget);
      expect(find.text('1 member'), findsOneWidget);
      // The scope is named in the app bar.
      expect(find.text('Tanvir Constructions'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _open(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Operators'), findsNothing);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('says so when the company has no groups', (tester) async {
      await _open(tester, repository: FakePayrollGroupRepository(groups: []));

      expect(find.text('No Payroll Groups Yet'), findsOneWidget);
      expect(
        find.text('Create a group to filter the payroll screens by it.'),
        findsOneWidget,
      );
    });

    testWidgets('the menu holds only what the user may do', (tester) async {
      await _open(tester, denied: const {'update', 'delete', 'audit-view'});

      expect(_menuButtons, findsNothing);
    });

    testWidgets('tapping a card lists its members', (tester) async {
      final repo = await _open(tester);

      await tester.tap(find.text('Operators'));
      await tester.pumpAndSettle();

      expect(find.text('Payroll Group Details'), findsOneWidget);
      expect(repo.detailRequests, [2]);
      expect(find.text('Members (2)'), findsOneWidget);
      expect(find.text('Amina Rahman'), findsOneWidget);
      expect(find.text('TCL002'), findsOneWidget);
    });

    testWidgets('deleting confirms, deletes and reloads', (tester) async {
      final repo = await _open(tester);

      await _openMenu(tester, 'Delete');
      expect(find.text('Delete Payroll Group'), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();

      expect(repo.deleted, [2]);
      expect(find.text('Operators'), findsNothing);
      await _settleToasts(tester);
    });
  });

  group('create', () {
    testWidgets('picks members and saves the group', (tester) async {
      final repo = await _open(tester);

      await _openCreateForm(tester);
      expect(find.text('Create Payroll Group'), findsWidgets);
      expect(_pickedCount(tester), 0);

      await tester.enterText(_field('Group Name'), 'Night shift');
      await _pickEmployees(tester, [
        'Amina Rahman (TCL001)',
        'Bilal Hossain (TCL002)',
      ]);
      expect(_pickedCount(tester), 2);

      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(repo.created.single.name, 'Night shift');
      expect(repo.created.single.companyId, 1);
      expect(repo.created.single.employeeIds, ['E1', 'E2']);
      expect(repo.created.single.moveExisting, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('the name is required', (tester) async {
      final repo = await _open(tester);

      await _openCreateForm(tester);
      // Nothing to send without a name: the button is off.
      expect(tester.widget<ElevatedButton>(_formSubmit).onPressed, isNull);
      expect(repo.created, isEmpty);
    });

    testWidgets('someone in another group says so', (tester) async {
      await _open(tester);

      await _openCreateForm(tester);
      await _openEmployees(tester);

      expect(find.text('In Drivers'), findsOneWidget);
    });

    testWidgets('searching narrows the employees', (tester) async {
      await _open(tester);

      await _openCreateForm(tester);
      await _openEmployees(tester);
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText == 'Search by name, ID, location…',
        ),
        'chattogram',
      );
      await tester.pumpAndSettle();

      expect(find.text('Dana Karim (TCL003)'), findsOneWidget);
      expect(find.text('Amina Rahman (TCL001)'), findsNothing);
    });

    testWidgets('moving someone out of another group is confirmed first', (
      tester,
    ) async {
      final repo = FakePayrollGroupRepository()
        ..conflictForNextSave = const [
          PayrollGroupConflict(
            id: 'E3',
            employeeId: 'TCL003',
            name: 'Dana Karim',
            groupId: 1,
            groupName: 'Drivers',
          ),
        ];
      await _open(tester, repository: repo);

      await _openCreateForm(tester);
      await tester.enterText(_field('Group Name'), 'Night shift');
      await _pickEmployees(tester, ['Dana Karim (TCL003)']);
      expect(
        find.text('1 picked employee is in another group now.'),
        findsOneWidget,
      );
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      // Refused: the sheet lists who would move and the button says so.
      expect(repo.created, isEmpty);
      expect(
        find.text('1 employee is already in another group'),
        findsOneWidget,
      );
      expect(find.text('Dana Karim (TCL003) — Drivers'), findsOneWidget);
      expect(find.text('Move 1 & Save'), findsOneWidget);

      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(repo.created.single.moveExisting, isTrue);
      expect(repo.created.single.employeeIds, ['E3']);
      await _settleToasts(tester);
    });

    testWidgets('a refusal stays in the sheet with the backend\'s message', (
      tester,
    ) async {
      final repo = FakePayrollGroupRepository()
        ..mutationError = ApiException(
          statusCode: 400,
          message: 'A group named "Night shift" already exists.',
        );
      await _open(tester, repository: repo);

      await _openCreateForm(tester);
      await tester.enterText(_field('Group Name'), 'Night shift');
      await tester.pump();
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(
        find.text('A group named "Night shift" already exists.'),
        findsOneWidget,
      );
      expect(find.byType(PayrollGroupFormModal), findsOneWidget);
    });
  });

  group('edit', () {
    testWidgets('starts from the group and its members', (tester) async {
      await _open(tester);

      await _openMenu(tester, 'Edit');

      expect(find.text('Edit Payroll Group'), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Group Name')).controller!.text,
        'Operators',
      );
      expect(_pickedCount(tester), 2);
      // The members show as chips.
      expect(find.text('Amina Rahman (TCL001)'), findsOneWidget);
    });

    testWidgets('saves a changed member list as an update', (tester) async {
      final repo = await _open(tester);

      await _openMenu(tester, 'Edit');
      // Take Bilal out with the × on their chip (the second one).
      await tester.tap(
        find
            .descendant(
              of: _employeeField,
              matching: find.byIcon(Icons.close_rounded),
            )
            .at(1),
      );
      await tester.pump();
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(repo.updated.single.id, 2);
      expect(repo.updated.single.data.employeeIds, ['E1']);
      await _settleToasts(tester);
    });
  });
}
