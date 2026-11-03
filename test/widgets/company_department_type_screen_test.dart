import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_department_type_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/businessAndCompany/company_department_type_screen.dart';
import 'package:nexora/screens/businessAndCompany/modals/company_department_type_modals.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_department_type_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

Widget _app({
  required FakeDepartmentTypeRepository repo,
  Set<String> denied = const {},
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      ChangeNotifierProvider(
        create: (_) => CompanyDepartmentTypeProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(navigatorKey: AppRoutes.navigatorKey, home: home),
    ),
  );
}

void _tall(WidgetTester tester, {double height = 2400}) {
  tester.view.physicalSize = Size(420, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<FakeDepartmentTypeRepository> _openList(
  WidgetTester tester, {
  FakeDepartmentTypeRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeDepartmentTypeRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const CompanyDepartmentTypeScreen()),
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

/// A toast cannot be asserted after `pumpAndSettle` (its progress bar animates
/// until it closes), so step through its entrance by hand.
Future<void> _showToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

final _formSubmit = find.descendant(
  of: find.byType(DepartmentTypeFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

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
    testWidgets('shows each type with its description clipped', (tester) async {
      await _openList(tester);

      expect(find.text('Engineering'), findsOneWidget);
      expect(find.text('Finance & Accounts'), findsOneWidget);
      expect(find.text('HR & Admin'), findsOneWidget);
      expect(
        find.text('Design, build and site engineering teams.'),
        findsOneWidget,
      );
      // The scope is named in the app bar.
      expect(find.text('Tanvir Constructions'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Engineering'), findsNothing);
      expect(repo.utilsCalls, 0);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('says so when the company has no types', (tester) async {
      await _openList(
        tester,
        repository: FakeDepartmentTypeRepository(
          typesByCompany: {1: [], 2: []},
        ),
      );

      expect(find.text('No Department Types Found'), findsOneWidget);
      expect(find.text('Create Department Type'), findsWidgets);
    });

    testWidgets('says so when the user has no company', (tester) async {
      final repo = await _openList(
        tester,
        repository: FakeDepartmentTypeRepository(companies: []),
      );

      expect(find.text('No companies are available to you.'), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a failed list shows the message', (tester) async {
      await _openList(
        tester,
        repository: FakeDepartmentTypeRepository()
          ..listError = typeApiError('Company ID is required'),
      );

      expect(find.text('Company ID is required'), findsOneWidget);
    });

    testWidgets('the card menu follows the permissions', (tester) async {
      await _openList(tester);
      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('View History'), findsOneWidget);
    });

    testWidgets('a card without any permission has no menu', (tester) async {
      await _openList(tester, denied: const {'update', 'delete', 'audit-view'});

      expect(_menuButtons, findsNothing);
    });

    testWidgets('searching asks the server and narrows the list', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.enterText(find.byType(TextField).first, 'Fin');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'Fin');
      expect(find.text('Finance & Accounts'), findsOneWidget);
      expect(find.text('Engineering'), findsNothing);
    });

    testWidgets('the filter drawer switches the company being listed', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Department Type Filters'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Tanvir Constructions'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apex Textiles').last);
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['company_id'], 2);
      expect(repo.listQueries.last['page'], 1);
      expect(find.text('Weaving'), findsOneWidget);
      expect(find.text('Engineering'), findsNothing);
    });
  });

  group('details sheet', () {
    testWidgets('tapping a card shows the whole row', (tester) async {
      await _openList(tester);

      await tester.tap(find.text('Engineering'));
      await tester.pumpAndSettle();

      expect(find.text('Department Type Details'), findsOneWidget);
      expect(find.text('Department Type Information'), findsOneWidget);
      expect(
        find.text('Design, build and site engineering teams.'),
        findsNWidgets(2),
      );
    });

    testWidgets('a type without a description says so', (tester) async {
      await _openList(tester);

      await tester.tap(find.text('HR & Admin'));
      await tester.pumpAndSettle();

      expect(find.text('No description provided.'), findsOneWidget);
    });
  });

  group('create', () {
    testWidgets('the form is sent, then the list is asked for again', (
      tester,
    ) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Department Type'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Department Type'), 'Sales');
      await tester.enterText(_field('Description'), 'Revenue teams');
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      final sent = repo.created.single;
      expect(sent.companyId, 1);
      expect(sent.departmentType, 'Sales');
      expect(sent.description, 'Revenue teams');
      expect(repo.listQueries.length, 2);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('an empty name is refused in the form', (tester) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Department Type'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await _showToast(tester);

      expect(find.text('Please enter a department type name'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a one-letter name is refused in the form', (tester) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Department Type'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Department Type'), 'A');
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await _showToast(tester);

      expect(find.textContaining('at least 2 characters'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('the name is capped at the model\'s 50 characters', (
      tester,
    ) async {
      await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Department Type'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Department Type'), 'x' * 80);

      final field = tester.widget<TextField>(_field('Department Type'));
      expect(field.controller?.text.length, 50);
    });

    testWidgets('without create permission there is no create action', (
      tester,
    ) async {
      await _openList(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byType(FloatingActionButton), findsNothing);
    });
  });

  group('edit', () {
    testWidgets('opens seeded with the record and sends only the type', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await _openMenu(tester, 'Edit');
      expect(find.text('Edit Department Type'), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Department Type')).controller?.text,
        'Engineering',
      );

      await tester.enterText(_field('Department Type'), 'Engineering & Works');
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data.departmentType, 'Engineering & Works');
      expect(
        repo.updated.single.data.toJson(forUpdate: true).containsKey('company'),
        isFalse,
      );
      // The page it was on is asked for again.
      expect(repo.listQueries.length, 2);
      await _settleToasts(tester);
    });

    testWidgets('the company cannot be changed', (tester) async {
      await _openList(tester);

      await _openMenu(tester, 'Edit');

      final dropdown = find.descendant(
        of: find.byType(DepartmentTypeFormModal),
        matching: find.text('Tanvir Constructions'),
      );
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      expect(find.text('Apex Textiles'), findsNothing);
    });
  });

  group('delete', () {
    testWidgets('asks first, then deletes the row the menu belongs to', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await _openMenu(tester, 'Delete', card: 1);
      expect(find.text('Delete Department Type'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [2]);
      await _settleToasts(tester);
    });

    testWidgets('cancelling the confirmation deletes nothing', (tester) async {
      final repo = await _openList(tester);

      await _openMenu(tester, 'Delete');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repo.deleted, isEmpty);
    });
  });

  group('history', () {
    testWidgets('is fetched for the type the menu belongs to', (tester) async {
      final repo = await _openList(tester);

      await _openMenu(tester, 'View History', card: 2);

      expect(repo.historyRequests, [1]);
      await _settleToasts(tester);
    });
  });
}
