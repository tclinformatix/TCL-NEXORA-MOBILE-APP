import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_department_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_department_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_department_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_department_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/businessAndCompany/company_department_details_screen.dart';
import 'package:nexora/screens/businessAndCompany/company_department_employees_tab.dart';
import 'package:nexora/screens/businessAndCompany/company_department_screen.dart';
import 'package:nexora/screens/businessAndCompany/modals/company_department_assign_modals.dart';
import 'package:nexora/screens/businessAndCompany/modals/company_department_modals.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_department_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

Widget _app({
  required FakeCompanyDepartmentRepository repo,
  Set<String> denied = const {},
  required Widget home,
  RouteFactory? onGenerateRoute,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      Provider<CompanyDepartmentRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => CompanyDepartmentProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => CompanyDepartmentDetailsProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: home,
        onGenerateRoute: onGenerateRoute,
      ),
    ),
  );
}

/// What the app asked the navigator to open.
final List<RouteSettings> _opened = [];

Route<dynamic>? _recordRoute(RouteSettings settings) {
  _opened.add(settings);
  return MaterialPageRoute<void>(
    settings: settings,
    builder: (_) => Scaffold(body: Text('opened ${settings.name}')),
  );
}

void _tall(WidgetTester tester, {double height = 2400}) {
  tester.view.physicalSize = Size(420, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The pickers' option rows are a hair too wide in the test font.
void _ignoreRenderOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

Future<FakeCompanyDepartmentRepository> _openList(
  WidgetTester tester, {
  FakeCompanyDepartmentRepository? repository,
  Set<String> denied = const {},
  // A form opened over the screen needs a tall window: its fields are a lazy
  // list, so the submit button below the fold is not built.
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeCompanyDepartmentRepository();
  await tester.pumpWidget(
    _app(
      repo: repo,
      denied: denied,
      home: const CompanyDepartmentScreen(),
      onGenerateRoute: _recordRoute,
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeCompanyDepartmentRepository> _openDetails(
  WidgetTester tester, {
  FakeCompanyDepartmentRepository? repository,
  Set<String> denied = const {},
  int id = 3,
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeCompanyDepartmentRepository();
  await tester.pumpWidget(
    _app(
      repo: repo,
      denied: denied,
      home: const SizedBox(),
      onGenerateRoute: _recordRoute,
    ),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => CompanyDepartmentDetailsScreen(departmentId: id),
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

/// A toast cannot be asserted after `pumpAndSettle` (its progress bar animates
/// until it closes), so step through its entrance by hand.
Future<void> _showToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label, {int at = 0}) => find
    .descendant(
      of: find.byWidgetPredicate(
        (w) => w is CustomTextFormField && w.label == label,
      ),
      matching: find.byType(TextField),
    )
    .at(at);

String? _text(WidgetTester tester, String label, {int at = 0}) =>
    tester.widget<TextField>(_field(label, at: at)).controller?.text;

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

/// The menus on the cards (the app bar's Bulk menu is not one).
final _cardMenus = find.descendant(
  of: find.byType(Card),
  matching: _menuButtons,
);

Finder _submitOf(Type sheet) => find.descendant(
  of: find.byType(sheet),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _submit(WidgetTester tester, Type sheet) async {
  await tester.ensureVisible(_submitOf(sheet));
  await tester.tap(_submitOf(sheet));
  await tester.pumpAndSettle();
}

/// Taps submit and expects a warning toast, then lets it expire. (No
/// `pumpAndSettle`: it would wait the toast out before it could be seen.)
Future<void> _expectWarning(
  WidgetTester tester,
  Type sheet,
  String message,
) async {
  await tester.ensureVisible(_submitOf(sheet));
  await tester.tap(_submitOf(sheet));
  await _showToast(tester);
  expect(find.text(message), findsOneWidget);
  await _settleToasts(tester);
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

/// A single available action is a plain button, not an expandable one.
Future<void> _expandFabIfAny(WidgetTester tester) async {
  if (find.byType(ExpandableFab).evaluate().isEmpty) return;
  await _expandFab(tester);
}

Future<void> _openTab(WidgetTester tester, String title) async {
  await tester.tap(
    find.descendant(of: find.byType(TabBar), matching: find.text(title)),
  );
  await tester.pumpAndSettle();
}

/// Opens the app bar's Bulk menu and taps [entry].
Future<void> _bulk(WidgetTester tester, String entry) async {
  await tester.tap(find.byTooltip('Bulk'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

/// Picks an entry that is already in a single-select dropdown's open panel.
Future<void> _pickLoaded(
  WidgetTester tester, {
  required String openedBy,
  required String entry,
}) async {
  await tester.tap(find.text(openedBy));
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry).last);
  await tester.pumpAndSettle();
}

/// Opens a multi-select and picks [entries] from it, then closes the panel.
Future<void> _pickMany(
  WidgetTester tester, {
  required String openedBy,
  required List<String> entries,
  int field = 0,
}) async {
  await tester.tap(find.text(openedBy).at(field));
  await tester.pumpAndSettle();
  for (final entry in entries) {
    await tester.tap(find.text(entry).last);
    await tester.pumpAndSettle();
  }
  // The panel stays open after a pick; tapping outside it closes it.
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

void main() {
  group('list', () {
    testWidgets('shows each department with its code, types and place', (
      tester,
    ) async {
      await _openList(tester);

      expect(find.text('Civil Engineering'), findsOneWidget);
      expect(find.text('Finance'), findsOneWidget);
      expect(find.text('Store'), findsOneWidget);
      expect(find.text('DEP-CIV-003'), findsOneWidget);
      // Types are chips: Store has two, one shared with Finance.
      expect(find.text('Engineering'), findsOneWidget);
      expect(find.text('Finance & Accounts'), findsNWidgets(2));
      expect(find.text('HR & Admin'), findsOneWidget);
      bool rich(String text) =>
          find.textContaining(text, findRichText: true).evaluate().isNotEmpty;
      expect(rich('Ashulia Plant'), isTrue);
      expect(rich('Dhaka HQ'), isTrue);
      expect(rich('Parent: Civil Engineering'), isTrue);
      expect(rich('ID Prefix: 101'), isTrue);
      // The scope is named in the app bar.
      expect(find.text('Tanvir Constructions'), findsOneWidget);
    });

    testWidgets('a department with no location or parent shows neither', (
      tester,
    ) async {
      await _openList(
        tester,
        repository: FakeCompanyDepartmentRepository(
          departmentsByCompany: {
            1: [departmentRow(id: 5, name: 'Admin', code: 'DEP-ADM')],
          },
        ),
      );

      expect(
        find.textContaining('Location:', findRichText: true),
        findsNothing,
      );
      expect(find.textContaining('Parent:', findRichText: true), findsNothing);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Civil Engineering'), findsNothing);
      expect(repo.utilsCalls, 0);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('says so when the company has no departments', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyDepartmentRepository(
          departmentsByCompany: {1: [], 2: []},
        ),
      );

      expect(find.text('No Company Departments Found'), findsOneWidget);
      expect(find.text('Create Company Department'), findsWidgets);
    });

    testWidgets('says so when the user has no company', (tester) async {
      final repo = await _openList(
        tester,
        repository: FakeCompanyDepartmentRepository(companies: []),
      );

      expect(find.text('No companies are available to you.'), findsOneWidget);
      expect(repo.listQueries, isEmpty);
      expect(find.byTooltip('Bulk'), findsNothing);
    });

    testWidgets('a failed list shows the message', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyDepartmentRepository()
          ..listError = deptApiError('Company ID is required'),
      );

      expect(find.text('Company ID is required'), findsOneWidget);
    });

    testWidgets('tapping a card opens the details page for that department', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(find.text('Finance'));
      await tester.pumpAndSettle();

      expect(_opened.last.name, AppRoutes.companyDepartmentDetails);
      expect(_opened.last.arguments, 2);
    });

    testWidgets('the card menu has history only, and does not open details', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(_cardMenus.first);
      await tester.pumpAndSettle();
      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(_opened, isEmpty);
    });

    testWidgets('without audit permission the card has no menu', (
      tester,
    ) async {
      await _openList(tester, denied: const {'audit-view'});

      // The app bar's Bulk menu is the only menu left.
      expect(_menuButtons, findsOneWidget);
      expect(
        find.descendant(of: find.byType(Card), matching: _menuButtons),
        findsNothing,
      );
    });

    testWidgets('history is fetched for the department the menu belongs to', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(
        find.descendant(of: find.byType(Card), matching: _menuButtons).at(2),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [1]);
      await _settleToasts(tester);
    });

    testWidgets('search asks the server and narrows the list', (tester) async {
      final repo = await _openList(tester);

      await tester.enterText(find.byType(TextField).first, 'fin');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'fin');
      expect(find.text('Finance'), findsOneWidget);
      expect(find.text('Store'), findsNothing);
    });

    testWidgets('a search that matches nothing says so', (tester) async {
      await _openList(tester);

      await tester.enterText(find.byType(TextField).first, 'nothing like it');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(find.text('No Results Found'), findsOneWidget);
    });
  });

  group('filters', () {
    testWidgets('the drawer filters by location', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Company Department Filters'));
      await tester.pumpAndSettle();
      await _pickLoaded(
        tester,
        openedBy: 'All Locations',
        entry: 'Dhaka HQ (TCL-D)',
      );

      expect(repo.listQueries.last['location_id'], 2);
      expect(repo.listQueries.last['company_id'], 1);
      expect(find.text('Store'), findsOneWidget);
      expect(find.text('Finance'), findsNothing);
    });

    testWidgets('the drawer filters by department type', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Company Department Filters'));
      await tester.pumpAndSettle();
      await _pickLoaded(
        tester,
        openedBy: 'All Department Types',
        entry: 'Engineering',
      );

      expect(repo.listQueries.last['department_type_id'], 3);
      expect(find.text('Civil Engineering'), findsOneWidget);
      expect(find.text('Store'), findsNothing);
    });

    testWidgets('the drawer switches the company and its options', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Company Department Filters'));
      await tester.pumpAndSettle();
      // The app bar's subtitle shows the same name, so open the drawer's field.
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
      // The location and type filters were asked for again, for that company.
      expect(repo.optionQueries.last.companyId, 2);
      expect(find.text('Weaving'), findsOneWidget);
      expect(find.text('Civil Engineering'), findsNothing);
    });

    testWidgets(
      'reset clears the filters and the search but keeps the company',
      (tester) async {
        final repo = await _openList(tester);
        await tester.tap(find.byTooltip('Company Department Filters'));
        await tester.pumpAndSettle();
        await _pickLoaded(
          tester,
          openedBy: 'All Locations',
          entry: 'Dhaka HQ (TCL-D)',
        );

        await tester.tap(find.text('Reset Filters'));
        await tester.pumpAndSettle();

        expect(repo.listQueries.last['location_id'], isNull);
        expect(repo.listQueries.last['company_id'], 1);
        expect(find.text('Civil Engineering'), findsOneWidget);
      },
    );
  });

  group('bulk menu', () {
    testWidgets('holds every bulk action for a user who may use them', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(find.byTooltip('Bulk'));
      await tester.pumpAndSettle();

      expect(find.text('Bulk Create'), findsOneWidget);
      expect(find.text('Bulk Assign Employees'), findsOneWidget);
      expect(find.text('Bulk Upload'), findsOneWidget);
      expect(find.text('Upload History'), findsOneWidget);
    });

    testWidgets('lists only what the permissions allow', (tester) async {
      await _openList(
        tester,
        denied: const {
          'create',
          'bulk-upload',
          'bulk-upload-excel',
          'bulk-upload-csv',
          'bulk-upload-json',
        },
      );

      await tester.tap(find.byTooltip('Bulk'));
      await tester.pumpAndSettle();

      expect(find.text('Bulk Assign Employees'), findsOneWidget);
      expect(find.text('Bulk Create'), findsNothing);
      expect(find.text('Bulk Upload'), findsNothing);
      expect(find.text('Upload History'), findsNothing);
    });

    testWidgets('a user with none of them has no Bulk menu', (tester) async {
      await _openList(
        tester,
        denied: const {
          'create',
          'assign',
          'bulk-upload',
          'bulk-upload-excel',
          'bulk-upload-csv',
          'bulk-upload-json',
        },
      );

      expect(find.byTooltip('Bulk'), findsNothing);
    });
  });

  group('create', () {
    Future<void> openCreate(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Create Company Department'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'the form is sent with its picks, then the list is asked again',
      (tester) async {
        _ignoreRenderOverflow();
        final repo = await _openList(
          tester,
          denied: const {'audit-view-model'},
          height: 4800,
        );

        await openCreate(tester);
        expect(find.text('Create Company Department'), findsOneWidget);
        await tester.enterText(_field('Department Name'), 'Quality Control');
        // Digits only: the letters are dropped as they are typed.
        await tester.enterText(_field('Department ID Prefix'), 'a1b2');
        expect(_text(tester, 'Department ID Prefix'), '12');
        await _pickLoaded(
          tester,
          openedBy: 'No Location (Optional)',
          entry: 'Dhaka HQ (TCL-D)',
        );
        await _pickLoaded(
          tester,
          openedBy: 'No Parent Department (Optional)',
          entry: 'Finance (DEP-FIN-002)',
        );
        await _pickMany(
          tester,
          openedBy: 'Select department types…',
          entries: ['Engineering', 'HR & Admin'],
        );
        await tester.enterText(_field('Description / Notes'), 'Inspects work');
        await _submit(tester, CompanyDepartmentFormModal);

        final sent = repo.created.single;
        expect(sent.companyId, 1);
        expect(sent.name, 'Quality Control');
        expect(sent.departmentIdPrefix, '12');
        expect(sent.locationId, 2);
        expect(sent.parentDepartmentId, 2);
        expect(sent.departmentTypeIds, [3, 1]);
        expect(sent.description, 'Inspects work');
        // The list asked again, from the first page.
        expect(repo.listQueries.last['page'], 1);
        expect(repo.listQueries.length, 2);
        await _settleToasts(tester);
      },
    );

    testWidgets('only a name and a type are needed', (tester) async {
      _ignoreRenderOverflow();
      final repo = await _openList(
        tester,
        denied: const {'audit-view-model'},
        height: 4800,
      );

      await openCreate(tester);
      await tester.enterText(_field('Department Name'), 'Admin');
      await _pickMany(
        tester,
        openedBy: 'Select department types…',
        entries: ['HR & Admin'],
      );
      await _submit(tester, CompanyDepartmentFormModal);

      final sent = repo.created.single;
      expect(sent.departmentIdPrefix, '0');
      expect(sent.locationId, isNull);
      expect(sent.parentDepartmentId, isNull);
      expect(sent.description, '');
      await _settleToasts(tester);
    });

    testWidgets(
      'the form asks for a name, a long enough one, a prefix and a type',
      (tester) async {
        final repo = await _openList(
          tester,
          denied: const {'audit-view-model'},
          height: 4800,
        );
        await openCreate(tester);

        await _expectWarning(
          tester,
          CompanyDepartmentFormModal,
          'Please enter a department name',
        );
        await tester.enterText(_field('Department Name'), 'A');
        await _expectWarning(
          tester,
          CompanyDepartmentFormModal,
          'The department name must be at least 2 characters',
        );
        await tester.enterText(_field('Department Name'), 'Admin');
        await tester.enterText(_field('Department ID Prefix'), '');
        await _expectWarning(
          tester,
          CompanyDepartmentFormModal,
          'Please enter the department ID prefix',
        );
        await tester.enterText(_field('Department ID Prefix'), '5');
        await _expectWarning(
          tester,
          CompanyDepartmentFormModal,
          'Please select at least one department type',
        );
        expect(repo.created, isEmpty);
      },
    );

    testWidgets('the name is capped at the model\'s 100 characters', (
      tester,
    ) async {
      await _openList(tester, denied: const {'audit-view-model'}, height: 4800);

      await openCreate(tester);
      await tester.enterText(_field('Department Name'), 'x' * 140);

      expect(_text(tester, 'Department Name')?.length, 100);
    });

    testWidgets('the form loads the company\'s options in one request', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        denied: const {'audit-view-model'},
        height: 4800,
      );
      final before = repo.optionQueries.length;

      await openCreate(tester);

      final queries = repo.optionQueries.skip(before).toList();
      expect(queries, hasLength(1));
      expect(queries.single.companyId, 1);
      expect(queries.single.lists, {
        DepartmentOptionList.locations,
        DepartmentOptionList.parentDepartments,
        DepartmentOptionList.departmentTypes,
      });
    });

    testWidgets('without create permission there is no create action', (
      tester,
    ) async {
      await _openList(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byType(FloatingActionButton), findsNothing);
    });
  });

  group('bulk create', () {
    testWidgets('sends the filled rows together and leaves a blank one out', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repo = await _openList(tester, height: 6000);

      await _bulk(tester, 'Bulk Create');
      expect(find.text('Bulk Create Departments'), findsOneWidget);
      expect(find.text('Department #1'), findsOneWidget);
      expect(find.text('Department #2'), findsOneWidget);
      await tester.enterText(_field('Department Name'), 'Quality Control');
      await _pickMany(
        tester,
        openedBy: 'Select department types…',
        entries: ['Engineering'],
      );
      await _submit(tester, CompanyDepartmentBulkCreateModal);

      final sent = repo.bulkCreated.single;
      expect(sent, hasLength(1));
      expect(sent.single.name, 'Quality Control');
      expect(sent.single.companyId, 1);
      expect(sent.single.departmentTypeIds, [3]);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a half-filled row is named, not skipped', (tester) async {
      final repo = await _openList(tester, height: 6000);

      await _bulk(tester, 'Bulk Create');
      await tester.enterText(_field('Department Name', at: 1), 'Planning');
      await _expectWarning(
        tester,
        CompanyDepartmentBulkCreateModal,
        'Department #2: Please select at least one department type',
      );
      expect(repo.bulkCreated, isEmpty);
    });

    testWidgets('all rows blank is refused', (tester) async {
      final repo = await _openList(tester, height: 6000);

      await _bulk(tester, 'Bulk Create');
      await _expectWarning(
        tester,
        CompanyDepartmentBulkCreateModal,
        'Please fill in at least one department',
      );
      expect(repo.bulkCreated, isEmpty);
    });

    testWidgets('rows can be added and removed', (tester) async {
      await _openList(tester, height: 8000);

      await _bulk(tester, 'Bulk Create');
      await tester.tap(find.text('Add Another Department'));
      await tester.pumpAndSettle();
      expect(find.text('Department #3'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove Department #3'));
      await tester.pumpAndSettle();
      expect(find.text('Department #3'), findsNothing);
      expect(find.text('Department #2'), findsOneWidget);
    });

    testWidgets('every row has its own option lists', (tester) async {
      final repo = await _openList(tester, height: 6000);
      final before = repo.optionQueries.length;

      await _bulk(tester, 'Bulk Create');

      // Two rows, one request each, so one row's search never changes the
      // other's choices.
      expect(repo.optionQueries.length - before, 2);
    });
  });

  group('assign from the list', () {
    Future<void> openAssign(WidgetTester tester) =>
        _bulk(tester, 'Bulk Assign Employees');

    testWidgets('moves the chosen employees into the chosen department', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repo = await _openList(tester, height: 4800);

      await openAssign(tester);
      expect(find.byType(CompanyDepartmentAssignModal), findsOneWidget);
      await _pickLoaded(
        tester,
        openedBy: 'Select Department',
        entry: 'Finance (DEP-FIN-002)',
      );
      await _pickMany(
        tester,
        openedBy: 'Search by name or ID…',
        entries: ['Nasrin Akter'],
      );
      await _pickLoaded(
        tester,
        openedBy: 'Keep Current Designation (Optional)',
        entry: 'Senior Engineer (SE)',
      );
      await _submit(tester, CompanyDepartmentAssignModal);

      final sent = repo.assigned.single;
      expect(sent.companyId, 1);
      expect(sent.departmentId, 2);
      expect(sent.employeeIds, ['EMP-010']);
      expect(sent.designationId, 5);
      await _settleToasts(tester);
    });

    testWidgets('the employee choices say where each person is now', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      await _openList(tester, height: 4800);

      await openAssign(tester);
      await tester.tap(find.text('Search by name or ID…').first);
      await tester.pumpAndSettle();

      expect(find.text('Accountant • Finance'), findsOneWidget);
      expect(find.text('Clerk • No department'), findsOneWidget);
    });

    testWidgets('asks for a department and for someone to move', (
      tester,
    ) async {
      final repo = await _openList(tester, height: 4800);

      await openAssign(tester);
      await _expectWarning(
        tester,
        CompanyDepartmentAssignModal,
        'Please select a department',
      );
      await _pickLoaded(
        tester,
        openedBy: 'Select Department',
        entry: 'Finance (DEP-FIN-002)',
      );
      await _expectWarning(
        tester,
        CompanyDepartmentAssignModal,
        'Please select at least one employee',
      );
      expect(repo.assigned, isEmpty);
    });

    testWidgets('lists the employees the server left alone', (tester) async {
      _ignoreRenderOverflow();
      final repo = await _openList(tester, height: 4800)
        ..skipOnAction.add('EMP-011');

      await openAssign(tester);
      await _pickLoaded(
        tester,
        openedBy: 'Select Department',
        entry: 'Finance (DEP-FIN-002)',
      );
      await _pickMany(
        tester,
        openedBy: 'Search by name or ID…',
        entries: ['Nasrin Akter', 'Jamal Hossain'],
      );
      await _submit(tester, CompanyDepartmentAssignModal);

      expect(find.text('Some employees were not assigned'), findsOneWidget);
      expect(find.text('Skipped EMP-011 (EMP-011)'), findsOneWidget);
      expect(
        find.text('Employee and department belong to different companies'),
        findsOneWidget,
      );
      expect(repo.assigned.single.employeeIds, ['EMP-010', 'EMP-011']);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);
    });
  });

  // ── Details ───────────────────────────────────────────────────────────────

  group('details', () {
    testWidgets('shows the overview, description and audit in the first tab', (
      tester,
    ) async {
      await _openDetails(tester);

      final tabs = find.descendant(
        of: find.byType(TabBar),
        matching: find.byType(Text),
      );
      expect(tabs, findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byType(TabBar),
          matching: find.text('Primary Details'),
        ),
        findsOneWidget,
      );
      expect(find.text('Department Overview'), findsOneWidget);
      expect(find.text('Civil Engineering'), findsWidgets);
      expect(find.text('DEP-CIV-003'), findsOneWidget);
      expect(find.text('101'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Ashulia Plant'), findsOneWidget);
      expect(find.text('Engineering'), findsOneWidget);
      expect(find.text('3 employees'), findsOneWidget);
      expect(
        find.text('Plans, builds and inspects the civil works.'),
        findsOneWidget,
      );
      expect(find.text('System & Audit Information'), findsOneWidget);
    });

    testWidgets('a department with no location or parent shows dashes', (
      tester,
    ) async {
      await _openDetails(
        tester,
        repository: FakeCompanyDepartmentRepository(
          detailsById: {
            3: departmentDetails(id: 3, name: 'Admin', code: 'DEP-ADM'),
          },
        ),
      );

      expect(find.text('No description provided.'), findsOneWidget);
      expect(find.text('—'), findsWidgets);
      expect(find.text('0 employees'), findsOneWidget);
    });

    testWidgets('without view permission nothing is fetched', (tester) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('a failed load shows the message', (tester) async {
      await _openDetails(
        tester,
        repository: FakeCompanyDepartmentRepository()
          ..detailsError = deptApiError('Not found', statusCode: 404),
      );

      expect(find.text('Not found'), findsOneWidget);
    });

    testWidgets(
      'edit opens seeded, keeps the company fixed and sends the change',
      (tester) async {
        _ignoreRenderOverflow();
        final repo = await _openDetails(tester, height: 4800);

        await _expandFab(tester);
        await tester.tap(find.byTooltip('Edit Company Department'));
        await tester.pumpAndSettle();

        expect(find.text('Edit Company Department'), findsOneWidget);
        expect(_text(tester, 'Department Name'), 'Civil Engineering');
        expect(_text(tester, 'Department ID Prefix'), '101');
        expect(
          _text(tester, 'Description / Notes'),
          'Plans, builds and inspects the civil works.',
        );
        // The picks the record carries show even before the lists are searched.
        expect(
          find.descendant(
            of: find.byType(CompanyDepartmentFormModal),
            matching: find.text('Engineering'),
          ),
          findsWidgets,
        );

        await tester.enterText(_field('Department Name'), 'Civil Works');
        await _submit(tester, CompanyDepartmentFormModal);

        final sent = repo.updated.single;
        expect(sent.id, 3);
        expect(sent.data.name, 'Civil Works');
        expect(sent.data.locationId, 1);
        expect(sent.data.departmentTypeIds, [3]);
        expect(
          sent.data.toJson(forUpdate: true).containsKey('company'),
          isFalse,
        );
        // The page shows the new name.
        expect(find.text('Civil Works'), findsWidgets);
        await _settleToasts(tester);
      },
    );

    testWidgets('the department cannot be its own parent', (tester) async {
      _ignoreRenderOverflow();
      await _openDetails(tester, height: 4800);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Company Department'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No Parent Department (Optional)'));
      await tester.pumpAndSettle();

      expect(find.text('Finance (DEP-FIN-002)'), findsOneWidget);
      expect(
        find.textContaining('Civil Engineering (DEP-CIV-003)'),
        findsNothing,
      );
    });

    testWidgets('clearing the location sends it as null', (tester) async {
      _ignoreRenderOverflow();
      final repo = await _openDetails(tester, height: 4800);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Company Department'));
      await tester.pumpAndSettle();
      await _pickLoaded(
        tester,
        openedBy: 'Ashulia Plant (TCL-A)',
        entry: 'No Location (Optional)',
      );
      await _submit(tester, CompanyDepartmentFormModal);

      expect(repo.updated.single.data.locationId, isNull);
      expect(
        repo.updated.single.data.toJson(forUpdate: true)['location'],
        isNull,
      );
      await _settleToasts(tester);
    });

    testWidgets('edit is hidden without update permission', (tester) async {
      await _openDetails(tester, denied: const {'update'});

      await _expandFab(tester);
      expect(find.byTooltip('Edit Company Department'), findsNothing);
      expect(find.byTooltip('Delete Company Department'), findsOneWidget);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await _expandFabIfAny(tester);
      await tester.tap(find.byTooltip('Delete Company Department'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Company Department'), findsOneWidget);
      expect(find.text('3 employees assigned'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [3]);
      expect(find.byType(CompanyDepartmentDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the page and says why', (tester) async {
      final repo = await _openDetails(
        tester,
        repository: FakeCompanyDepartmentRepository()
          ..mutationError = deptApiError(
            'This department cannot be deleted because employees are assigned to it. '
            'Reassign or remove them first.',
          ),
        denied: const {'update', 'audit-view'},
      );

      await _expandFabIfAny(tester);
      await tester.tap(find.byTooltip('Delete Company Department'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await _showToast(tester);

      expect(find.textContaining('cannot be deleted'), findsOneWidget);
      expect(repo.deleted, isEmpty);
      expect(find.byType(CompanyDepartmentDetailsScreen), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('cancelling the confirmation deletes nothing', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await _expandFabIfAny(tester);
      await tester.tap(find.byTooltip('Delete Company Department'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repo.deleted, isEmpty);
      expect(find.byType(CompanyDepartmentDetailsScreen), findsOneWidget);
    });

    testWidgets('audit history is fetched for the department', (tester) async {
      final repo = await _openDetails(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Audit History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
      await _settleToasts(tester);
    });
  });

  // ── Assigned employees ────────────────────────────────────────────────────

  group('assigned employees', () {
    Future<FakeCompanyDepartmentRepository> openTab(
      WidgetTester tester, {
      FakeCompanyDepartmentRepository? repository,
      Set<String> denied = const {},
      double height = 2400,
    }) async {
      // The shared selection bar is a hair too wide in the test font.
      _ignoreRenderOverflow();
      final repo = await _openDetails(
        tester,
        repository: repository,
        denied: denied,
        height: height,
      );
      await _openTab(tester, 'Assigned Employees');
      return repo;
    }

    testWidgets('lists everyone with their designation, place and status', (
      tester,
    ) async {
      await openTab(tester);

      expect(find.text('Rahim Uddin'), findsOneWidget);
      expect(find.text('Karim Ali'), findsOneWidget);
      expect(find.text('Salma Khatun'), findsOneWidget);
      expect(find.text('EMP-001'), findsOneWidget);
      expect(find.text('On Leave'), findsOneWidget);
      expect(find.text('Active'), findsNWidgets(2));
      bool rich(String text) =>
          find.textContaining(text, findRichText: true).evaluate().isNotEmpty;
      expect(rich('Designation: Site Engineer'), isTrue);
      expect(rich('Joined: '), isTrue);
    });

    testWidgets('the search filters on the device', (tester) async {
      final repo = await openTab(tester);

      await tester.enterText(
        find.descendant(
          of: find.byType(CompanyDepartmentEmployeesTab),
          matching: find.byType(TextField),
        ),
        'surveyor',
      );
      await tester.pumpAndSettle();

      expect(find.text('Salma Khatun'), findsOneWidget);
      expect(find.text('Rahim Uddin'), findsNothing);
      expect(repo.detailRequests, [3]);

      await tester.enterText(
        find.descendant(
          of: find.byType(CompanyDepartmentEmployeesTab),
          matching: find.byType(TextField),
        ),
        'zzz',
      );
      await tester.pumpAndSettle();
      expect(find.text('No Results Found'), findsOneWidget);
    });

    testWidgets('an empty department says so and offers to assign', (
      tester,
    ) async {
      await openTab(
        tester,
        repository: FakeCompanyDepartmentRepository(
          detailsById: {3: departmentDetails(id: 3, name: 'Civil Engineering')},
        ),
      );

      expect(find.text('No Employees Assigned'), findsOneWidget);
      expect(find.text('Assign Employees'), findsWidgets);
    });

    testWidgets('tapping an employee opens their profile', (tester) async {
      await openTab(tester);

      await tester.tap(find.text('Karim Ali'));
      await tester.pumpAndSettle();

      expect(_opened.last.name, AppRoutes.employeesEmployeeDetails);
      expect(_opened.last.arguments, 'EMP-002');
    });

    testWidgets('without assign permission the list is read-only', (
      tester,
    ) async {
      await openTab(tester, denied: const {'assign'});

      expect(find.text('Rahim Uddin'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(
        find.descendant(of: find.byType(Card), matching: _menuButtons),
        findsNothing,
      );
      // A long press starts nothing.
      await tester.longPress(find.text('Rahim Uddin'));
      await tester.pumpAndSettle();
      expect(find.text('0 selected'), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
    });

    group('removal', () {
      Future<void> startFromFab(WidgetTester tester) async {
        await _expandFab(tester);
        await tester.tap(find.byTooltip('Remove Employees'));
        await tester.pumpAndSettle();
      }

      testWidgets('the action starts a selection with nobody ticked', (
        tester,
      ) async {
        await openTab(tester);

        await startFromFab(tester);

        expect(find.byType(Checkbox), findsNWidgets(4));
        expect(find.text('0 selected'), findsOneWidget);
        final remove = find.widgetWithText(
          ElevatedButton,
          'Remove Selected (0)',
        );
        expect(tester.widget<ElevatedButton>(remove).onPressed, isNull);
      });

      testWidgets('Remove Selected removes only the ticked ones', (
        tester,
      ) async {
        final repo = await openTab(tester);
        await startFromFab(tester);
        // Rahim and Salma; the first checkbox is the bar's Select All.
        await tester.tap(find.byType(Checkbox).at(1));
        await tester.tap(find.byType(Checkbox).at(3));
        await tester.pumpAndSettle();
        expect(find.text('2 selected'), findsOneWidget);

        await tester.tap(find.text('Remove Selected (2)'));
        await tester.pumpAndSettle();
        expect(find.text('Remove Employees'), findsOneWidget);
        expect(find.text('2 employees'), findsOneWidget);
        expect(find.text('Rahim Uddin (EMP-001)'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.bySubtype<ElevatedButton>(),
          ),
        );
        await tester.pumpAndSettle();

        expect(repo.removed.single.departmentId, 3);
        expect(repo.removed.single.employeeIds, ['EMP-001', 'EMP-003']);
        // The mode ended and the list shows who is left.
        expect(find.byType(Checkbox), findsNothing);
        expect(find.text('Karim Ali'), findsOneWidget);
        expect(find.text('Rahim Uddin'), findsNothing);
        await _settleToasts(tester);
      });

      testWidgets('Select All ticks everyone and the button says Remove All', (
        tester,
      ) async {
        await openTab(tester);
        await startFromFab(tester);

        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();

        expect(find.text('3 selected'), findsOneWidget);
        expect(find.text('Remove All'), findsOneWidget);
        await tester.tap(find.text('Deselect All'));
        await tester.pumpAndSettle();
        expect(find.text('0 selected'), findsOneWidget);
      });

      testWidgets('a long press starts it with that employee ticked', (
        tester,
      ) async {
        await openTab(tester);

        await tester.longPress(find.text('Karim Ali'));
        await tester.pumpAndSettle();

        expect(find.text('1 selected'), findsOneWidget);
        expect(find.text('Remove Selected (1)'), findsOneWidget);
      });

      testWidgets(
        'tapping a card in the mode toggles it instead of opening it',
        (tester) async {
          await openTab(tester);
          await tester.longPress(find.text('Karim Ali'));
          await tester.pumpAndSettle();

          await tester.tap(find.text('Rahim Uddin'));
          await tester.pumpAndSettle();

          expect(find.text('2 selected'), findsOneWidget);
          expect(_opened, isEmpty);
        },
      );

      testWidgets('Cancel leaves the mode and removes nothing', (tester) async {
        final repo = await openTab(tester);
        await tester.longPress(find.text('Karim Ali'));
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
        await tester.pumpAndSettle();

        expect(find.byType(Checkbox), findsNothing);
        expect(repo.removed, isEmpty);
      });

      testWidgets('cancelling the confirmation keeps the selection', (
        tester,
      ) async {
        final repo = await openTab(tester);
        await tester.longPress(find.text('Karim Ali'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Remove Selected (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
        await tester.pumpAndSettle();

        expect(repo.removed, isEmpty);
        expect(find.text('Remove Selected (1)'), findsOneWidget);
      });

      testWidgets('a card\'s menu removes just that employee', (tester) async {
        final repo = await openTab(tester);

        await tester.tap(
          find.descendant(of: find.byType(Card), matching: _menuButtons).at(1),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Remove from Department'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.bySubtype<ElevatedButton>(),
          ),
        );
        await tester.pumpAndSettle();

        expect(repo.removed.single.employeeIds, ['EMP-002']);
        expect(find.text('Karim Ali'), findsNothing);
        await _settleToasts(tester);
      });

      testWidgets('lists the employees the server left alone', (tester) async {
        final repo = await openTab(tester);
        repo.skipOnAction.add('EMP-002');
        await tester.longPress(find.text('Karim Ali'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Remove Selected (1)'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.bySubtype<ElevatedButton>(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Some employees were not removed'), findsOneWidget);
        expect(
          find.text('Employee is not assigned to this department'),
          findsOneWidget,
        );
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        await _settleToasts(tester);
      });

      testWidgets('a refusal keeps the mode and the selection', (tester) async {
        final repo = await openTab(tester);
        repo.mutationError = deptApiError('Employees not found');
        await tester.longPress(find.text('Karim Ali'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Remove Selected (1)'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.bySubtype<ElevatedButton>(),
          ),
        );
        await _showToast(tester);

        expect(find.text('Employees not found'), findsOneWidget);
        expect(find.text('Remove Selected (1)'), findsOneWidget);
        expect(find.text('Karim Ali'), findsOneWidget);
        await _settleToasts(tester);
      });
    });

    group('assign', () {
      testWidgets('the sheet fixes the department and moves the picks in', (
        tester,
      ) async {
        _ignoreRenderOverflow();
        final repo = await openTab(tester, height: 4800);

        await _expandFab(tester);
        await tester.tap(find.byTooltip('Assign Employees'));
        await tester.pumpAndSettle();

        expect(find.byType(CompanyDepartmentAssignModal), findsOneWidget);
        // The department is the page's, read-only.
        expect(_text(tester, 'Department'), 'Civil Engineering');
        // It does not ask for a list of departments at all.
        expect(
          repo.optionQueries.last.lists,
          isNot(contains(DepartmentOptionList.parentDepartments)),
        );

        await _pickMany(
          tester,
          openedBy: 'Search by name or ID…',
          entries: ['Jamal Hossain'],
        );
        await _submit(tester, CompanyDepartmentAssignModal);

        final sent = repo.assigned.single;
        expect(sent.departmentId, 3);
        expect(sent.companyId, 1);
        expect(sent.employeeIds, ['EMP-011']);
        expect(sent.designationId, isNull);
        // The tab shows the new member.
        expect(find.text('Assigned EMP-011'), findsOneWidget);
        await _settleToasts(tester);
      });

      testWidgets('the empty state\'s button opens the same sheet', (
        tester,
      ) async {
        await openTab(
          tester,
          repository: FakeCompanyDepartmentRepository(
            detailsById: {
              3: departmentDetails(id: 3, name: 'Civil Engineering'),
            },
          ),
        );

        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Assign Employees'),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CompanyDepartmentAssignModal), findsOneWidget);
      });
    });
  });
}
