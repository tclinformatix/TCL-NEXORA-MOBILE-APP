import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_designation_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_designation_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_designation_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_designation_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/businessAndCompany/company_designation_details_screen.dart';
import 'package:nexora/screens/businessAndCompany/company_designation_employees_tab.dart';
import 'package:nexora/screens/businessAndCompany/company_designation_screen.dart';
import 'package:nexora/screens/businessAndCompany/modals/company_designation_assign_modals.dart';
import 'package:nexora/screens/businessAndCompany/modals/company_designation_modals.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_designation_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

Widget _app({
  required FakeCompanyDesignationRepository repo,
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
      Provider<CompanyDesignationRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => CompanyDesignationProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => CompanyDesignationDetailsProvider(repository: repo),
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

Future<FakeCompanyDesignationRepository> _openList(
  WidgetTester tester, {
  FakeCompanyDesignationRepository? repository,
  Set<String> denied = const {},
  // A form opened over the screen needs a tall window: its fields are a lazy
  // list, so the submit button below the fold is not built.
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeCompanyDesignationRepository();
  await tester.pumpWidget(
    _app(
      repo: repo,
      denied: denied,
      home: const CompanyDesignationScreen(),
      onGenerateRoute: _recordRoute,
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeCompanyDesignationRepository> _openDetails(
  WidgetTester tester, {
  FakeCompanyDesignationRepository? repository,
  Set<String> denied = const {},
  int id = 3,
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeCompanyDesignationRepository();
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
      builder: (_) => CompanyDesignationDetailsScreen(designationId: id),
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
  int field = 0,
}) async {
  await tester.tap(find.text(openedBy).at(field));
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

bool _rich(String text) =>
    find.textContaining(text, findRichText: true).evaluate().isNotEmpty;

void main() {
  group('list', () {
    testWidgets('shows each designation with its code, roles and numbers', (
      tester,
    ) async {
      await _openList(tester);

      expect(find.text('Chief Executive'), findsOneWidget);
      expect(find.text('Project Manager'), findsOneWidget);
      expect(find.text('Site Engineer'), findsOneWidget);
      expect(find.text('DSG-CEO-003'), findsOneWidget);
      // Roles are chips: two management designations, one of them executive.
      expect(find.text('Management'), findsNWidgets(2));
      expect(find.text('Executive'), findsOneWidget);
      expect(_rich('Weight: 100'), isTrue);
      expect(_rich('Weight: 10'), isTrue);
      expect(_rich('Employees: 3'), isTrue);
      expect(_rich('Created: '), isTrue);
      // The scope is named in the app bar.
      expect(find.text('Tanvir Constructions'), findsOneWidget);
    });

    testWidgets('the role chips sit on the code row, to its right', (
      tester,
    ) async {
      await _openList(tester);

      // The test font is wider than the app's, so use the card with one chip.
      final code = tester.getRect(find.text('DSG-PM-002'));
      final role = tester.getRect(find.text('Management').last);
      final title = tester.getRect(find.text('Project Manager'));
      expect((role.center.dy - code.center.dy).abs(), lessThan(8));
      expect(role.left, greaterThan(code.right));
      expect(title.top, greaterThan(role.bottom));
      // Right-aligned: the chip ends where the menu begins.
      final menu = tester.getRect(_cardMenus.at(1));
      expect(role.right, lessThanOrEqualTo(menu.left));
      expect(menu.left - role.right, lessThan(24));
    });

    testWidgets('the description shows in the panel, cut at two lines', (
      tester,
    ) async {
      final long = List.filled(40, 'responsibilities').join(' ');
      await _openList(
        tester,
        repository: FakeCompanyDesignationRepository(
          designationsByCompany: {
            1: [
              designationRow(id: 5, title: 'Clerk', description: long),
              designationRow(id: 6, title: 'Peon'),
            ],
          },
        ),
      );

      final description = find.textContaining(
        'Description:',
        findRichText: true,
      );
      // Only the designation that has one shows the row.
      expect(description, findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(description);
      expect(paragraph.maxLines, 2);
      expect(paragraph.didExceedMaxLines, isTrue);
    });

    testWidgets('a plain designation has no role chips', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyDesignationRepository(
          designationsByCompany: {
            1: [designationRow(id: 5, title: 'Clerk', code: 'DSG-CLK')],
          },
        ),
      );

      expect(find.text('Clerk'), findsOneWidget);
      expect(find.text('Management'), findsNothing);
      expect(find.text('Executive'), findsNothing);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Chief Executive'), findsNothing);
      expect(repo.utilsCalls, 0);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('says so when the company has no designations', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyDesignationRepository(
          designationsByCompany: {1: [], 2: []},
        ),
      );

      expect(find.text('No Company Designations Found'), findsOneWidget);
      expect(find.text('Create Company Designation'), findsWidgets);
    });

    testWidgets('says so when the user has no company', (tester) async {
      final repo = await _openList(
        tester,
        repository: FakeCompanyDesignationRepository(companies: []),
      );

      expect(find.text('No companies are available to you.'), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a failed list shows the message', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyDesignationRepository()
          ..listError = desigApiError('Company ID is required.'),
      );

      expect(find.text('Company ID is required.'), findsOneWidget);
    });

    testWidgets('tapping a card opens the details page for that designation', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(find.text('Project Manager'));
      await tester.pumpAndSettle();

      expect(_opened.last.name, AppRoutes.companyDesignationDetails);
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

      expect(_cardMenus, findsNothing);
    });

    testWidgets('history is fetched for the designation the menu belongs to', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(_cardMenus.at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [2]);
      await _settleToasts(tester);
    });

    testWidgets('search asks the server and narrows the list', (tester) async {
      final repo = await _openList(tester);

      await tester.enterText(find.byType(TextField).first, 'project');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'project');
      expect(find.text('Project Manager'), findsOneWidget);
      expect(find.text('Site Engineer'), findsNothing);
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
    Future<void> openDrawer(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Company Designation Filters'));
      await tester.pumpAndSettle();
    }

    testWidgets('the drawer filters by department', (tester) async {
      final repo = await _openList(tester);
      final before = repo.optionQueries.length;

      await openDrawer(tester);
      await _pickLoaded(
        tester,
        openedBy: 'All Departments',
        entry: 'Finance (DEP-FIN-002)',
      );

      expect(repo.listQueries.last['department_id'], 2);
      expect(repo.listQueries.last['company_id'], 1);
      // The departments were asked for with the page, not again on opening.
      expect(before, 1);
      expect(repo.optionQueries.last.lists, {
        DesignationOptionList.departments,
      });
    });

    testWidgets('a department is told apart by where it sits', (tester) async {
      await _openList(tester);

      await openDrawer(tester);
      await tester.tap(find.text('All Departments'));
      await tester.pumpAndSettle();

      expect(
        find.text('Civil Engineering (DEP-CIV-003) · Ashulia Plant'),
        findsOneWidget,
      );
    });

    testWidgets('the drawer filters by management role', (tester) async {
      final repo = await _openList(tester);

      await openDrawer(tester);
      await _pickLoaded(
        tester,
        openedBy: 'All Roles',
        entry: 'Non-Management',
        field: 0,
      );

      expect(repo.listQueries.last['is_management'], isFalse);
      expect(find.text('Site Engineer'), findsOneWidget);
      expect(find.text('Project Manager'), findsNothing);
    });

    testWidgets('the drawer filters by executive role', (tester) async {
      final repo = await _openList(tester);

      await openDrawer(tester);
      // Both role filters read "All Roles"; the executive one is the second.
      await _pickLoaded(
        tester,
        openedBy: 'All Roles',
        entry: 'Executive',
        field: 1,
      );

      expect(repo.listQueries.last['is_executive'], isTrue);
      expect(repo.listQueries.last['is_management'], isNull);
      expect(find.text('Chief Executive'), findsOneWidget);
      expect(find.text('Site Engineer'), findsNothing);
    });

    testWidgets('the drawer switches the company and its departments', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await openDrawer(tester);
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
      expect(repo.optionQueries.last.companyId, 2);
      expect(find.text('Loom Operator'), findsOneWidget);
      expect(find.text('Chief Executive'), findsNothing);
    });

    testWidgets(
      'reset clears the filters and the search but keeps the company',
      (tester) async {
        final repo = await _openList(tester);
        await openDrawer(tester);
        await _pickLoaded(
          tester,
          openedBy: 'All Roles',
          entry: 'Non-Management',
        );

        await tester.tap(find.text('Reset Filters'));
        await tester.pumpAndSettle();

        expect(repo.listQueries.last['is_management'], isNull);
        expect(repo.listQueries.last['company_id'], 1);
        expect(find.text('Chief Executive'), findsOneWidget);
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
      await tester.tap(find.byTooltip('Create Company Designation'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'the form is sent with its picks, then the list is asked again',
      (tester) async {
        final repo = await _openList(
          tester,
          denied: const {'audit-view-model'},
          height: 4800,
        );

        await openCreate(tester);
        expect(find.text('Create Company Designation'), findsOneWidget);
        await tester.enterText(_field('Designation Title'), 'Quality Lead');
        // Digits only: the letters are dropped as they are typed.
        await tester.enterText(_field('Hierarchy Weight'), 'a1b2');
        expect(_text(tester, 'Hierarchy Weight'), '12');
        await tester.tap(
          find.byKey(const ValueKey('designation-is-management')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          _field('Description / Job Responsibilities'),
          'Leads quality',
        );
        await _submit(tester, CompanyDesignationFormModal);

        final sent = repo.created.single;
        expect(sent.companyId, 1);
        expect(sent.title, 'Quality Lead');
        expect(sent.designationWeight, 12);
        expect(sent.isManagement, isTrue);
        expect(sent.isExecutive, isFalse);
        expect(sent.description, 'Leads quality');
        // The list asked again, from the first page.
        expect(repo.listQueries.last['page'], 1);
        expect(repo.listQueries.length, 2);
        await _settleToasts(tester);
      },
    );

    testWidgets('only a title is needed', (tester) async {
      final repo = await _openList(
        tester,
        denied: const {'audit-view-model'},
        height: 4800,
      );

      await openCreate(tester);
      await tester.enterText(_field('Designation Title'), 'Clerk');
      await _submit(tester, CompanyDesignationFormModal);

      final sent = repo.created.single;
      expect(sent.designationWeight, 0);
      expect(sent.isManagement, isFalse);
      expect(sent.isExecutive, isFalse);
      expect(sent.description, '');
      await _settleToasts(tester);
    });

    testWidgets('the form asks for a title, a long enough one and a weight', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        denied: const {'audit-view-model'},
        height: 4800,
      );
      await openCreate(tester);

      await _expectWarning(
        tester,
        CompanyDesignationFormModal,
        'Please enter a designation title',
      );
      await tester.enterText(_field('Designation Title'), 'A');
      await _expectWarning(
        tester,
        CompanyDesignationFormModal,
        'The designation title must be at least 2 characters',
      );
      await tester.enterText(_field('Designation Title'), 'Clerk');
      await tester.enterText(_field('Hierarchy Weight'), '');
      await _expectWarning(
        tester,
        CompanyDesignationFormModal,
        'The hierarchy weight must be a whole number (0 or more)',
      );
      expect(repo.created, isEmpty);
    });

    testWidgets("the title is capped at the model's 100 characters", (
      tester,
    ) async {
      await _openList(tester, denied: const {'audit-view-model'}, height: 4800);

      await openCreate(tester);
      await tester.enterText(_field('Designation Title'), 'x' * 140);

      expect(_text(tester, 'Designation Title')?.length, 100);
    });

    testWidgets('a refused create keeps the form open and says why', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        repository: FakeCompanyDesignationRepository()
          ..mutationError = desigApiError('Designation title cannot be empty.'),
        denied: const {'audit-view-model'},
        height: 4800,
      );
      await openCreate(tester);
      await tester.enterText(_field('Designation Title'), 'Clerk');

      await tester.ensureVisible(_submitOf(CompanyDesignationFormModal));
      await tester.tap(_submitOf(CompanyDesignationFormModal));
      await _showToast(tester);

      expect(find.text('Designation title cannot be empty.'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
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
      final repo = await _openList(tester, height: 6000);

      await _bulk(tester, 'Bulk Create');
      expect(find.text('Bulk Create Designations'), findsOneWidget);
      expect(find.text('Designation #1'), findsOneWidget);
      expect(find.text('Designation #2'), findsOneWidget);
      await tester.enterText(_field('Designation Title'), 'Quality Lead');
      await tester.enterText(_field('Hierarchy Weight'), '6');
      await _submit(tester, CompanyDesignationBulkCreateModal);

      final sent = repo.bulkCreated.single;
      expect(sent, hasLength(1));
      expect(sent.single.title, 'Quality Lead');
      expect(sent.single.designationWeight, 6);
      expect(sent.single.companyId, 1);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('each row keeps its own switches', (tester) async {
      final repo = await _openList(tester, height: 6000);

      await _bulk(tester, 'Bulk Create');
      await tester.enterText(_field('Designation Title'), 'Director');
      await tester.enterText(_field('Designation Title', at: 1), 'Clerk');
      // The switches are in the same order as the rows: management, executive.
      await tester.tap(
        find.byKey(const ValueKey('designation-is-executive')).first,
      );
      await tester.pumpAndSettle();
      await _submit(tester, CompanyDesignationBulkCreateModal);

      final sent = repo.bulkCreated.single;
      expect(sent.map((d) => d.title), ['Director', 'Clerk']);
      expect(sent.map((d) => d.isExecutive), [true, false]);
      await _settleToasts(tester);
    });

    testWidgets('a half-filled row is named, not skipped', (tester) async {
      final repo = await _openList(tester, height: 6000);

      await _bulk(tester, 'Bulk Create');
      await tester.enterText(_field('Designation Title', at: 1), 'A');
      await _expectWarning(
        tester,
        CompanyDesignationBulkCreateModal,
        'Designation #2: The designation title must be at least 2 characters',
      );
      expect(repo.bulkCreated, isEmpty);
    });

    testWidgets('all rows blank is refused', (tester) async {
      final repo = await _openList(tester, height: 6000);

      await _bulk(tester, 'Bulk Create');
      await _expectWarning(
        tester,
        CompanyDesignationBulkCreateModal,
        'Please fill in at least one designation',
      );
      expect(repo.bulkCreated, isEmpty);
    });

    testWidgets('rows can be added and removed', (tester) async {
      await _openList(tester, height: 8000);

      await _bulk(tester, 'Bulk Create');
      await tester.tap(find.text('Add Another Designation'));
      await tester.pumpAndSettle();
      expect(find.text('Designation #3'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove Designation #3'));
      await tester.pumpAndSettle();
      expect(find.text('Designation #3'), findsNothing);
      expect(find.text('Designation #2'), findsOneWidget);
    });
  });

  group('assign from the list', () {
    Future<void> openAssign(WidgetTester tester) =>
        _bulk(tester, 'Bulk Assign Employees');

    testWidgets('gives the chosen employees the chosen designation', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repo = await _openList(tester, height: 4800);

      await openAssign(tester);
      expect(find.byType(CompanyDesignationAssignModal), findsOneWidget);
      await _pickLoaded(
        tester,
        openedBy: 'Select Designation',
        entry: 'Project Manager (DSG-PM-002)',
      );
      await _pickMany(
        tester,
        openedBy: 'Search by name or ID…',
        entries: ['Nasrin Akter', 'Jamal Hossain'],
      );
      await _submit(tester, CompanyDesignationAssignModal);

      final sent = repo.assigned.single;
      expect(sent.designationId, 2);
      expect(sent.employeeIds, ['EMP-010', 'EMP-011']);
      // The cards count employees, so the list was asked again.
      expect(repo.listQueries.length, greaterThan(1));
      await _settleToasts(tester);
    });

    testWidgets('the employee choices say what each person holds now', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      await _openList(tester, height: 4800);

      await openAssign(tester);
      await tester.tap(find.text('Search by name or ID…').first);
      await tester.pumpAndSettle();

      expect(find.text('Accountant • Finance'), findsOneWidget);
      expect(find.text('No designation • Stores'), findsOneWidget);
      expect(find.text('Clerk'), findsOneWidget);
    });

    testWidgets('the designation choices are paged from the list route', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repo = await _openList(tester, height: 4800);
      final before = repo.listQueries.length;

      await openAssign(tester);

      expect(repo.listQueries.length - before, 1);
      expect(repo.listQueries.last['company_id'], 1);
      expect(repo.listQueries.last['page_size'], 20);
    });

    testWidgets('asks for a designation and for someone to give it to', (
      tester,
    ) async {
      final repo = await _openList(tester, height: 4800);

      await openAssign(tester);
      await _expectWarning(
        tester,
        CompanyDesignationAssignModal,
        'Please select a designation',
      );
      await _pickLoaded(
        tester,
        openedBy: 'Select Designation',
        entry: 'Project Manager (DSG-PM-002)',
      );
      await _expectWarning(
        tester,
        CompanyDesignationAssignModal,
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
        openedBy: 'Select Designation',
        entry: 'Project Manager (DSG-PM-002)',
      );
      await _pickMany(
        tester,
        openedBy: 'Search by name or ID…',
        entries: ['Nasrin Akter', 'Jamal Hossain'],
      );
      await _submit(tester, CompanyDesignationAssignModal);

      expect(find.text('Some employees were not assigned'), findsOneWidget);
      expect(find.text('Skipped EMP-011 (EMP-011)'), findsOneWidget);
      expect(
        find.text('Employee and designation belong to different companies'),
        findsOneWidget,
      );
      expect(find.text('1 of 2 was left alone:'), findsOneWidget);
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

      expect(
        find.descendant(of: find.byType(TabBar), matching: find.byType(Text)),
        findsNWidgets(2),
      );
      expect(find.text('Designation Overview'), findsOneWidget);
      expect(find.text('Chief Executive'), findsWidgets);
      expect(find.text('DSG-CEO-003'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('Management'), findsOneWidget);
      expect(find.text('Executive'), findsOneWidget);
      expect(find.text('3 employees'), findsOneWidget);
      expect(find.text('Leads the company.'), findsOneWidget);
      expect(find.text('System & Audit Information'), findsOneWidget);
    });

    testWidgets('a plain designation says so', (tester) async {
      await _openDetails(
        tester,
        repository: FakeCompanyDesignationRepository(
          detailsById: {
            3: designationDetails(id: 3, title: 'Clerk', code: 'DSG-CLK'),
          },
        ),
      );

      expect(find.text('Non-Management'), findsOneWidget);
      expect(find.text('Non-Executive'), findsOneWidget);
      expect(find.text('No description provided.'), findsOneWidget);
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
        repository: FakeCompanyDesignationRepository()
          ..detailsError = desigApiError('Not found', statusCode: 404),
      );

      expect(find.text('Not found'), findsOneWidget);
    });

    testWidgets(
      'edit opens seeded, keeps the company fixed and sends the change',
      (tester) async {
        final repo = await _openDetails(tester, height: 4800);

        await _expandFab(tester);
        await tester.tap(find.byTooltip('Edit Company Designation'));
        await tester.pumpAndSettle();

        expect(find.text('Edit Company Designation'), findsOneWidget);
        expect(_text(tester, 'Designation Title'), 'Chief Executive');
        expect(_text(tester, 'Hierarchy Weight'), '100');
        expect(
          _text(tester, 'Description / Job Responsibilities'),
          'Leads the company.',
        );
        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const ValueKey('designation-is-management')),
              )
              .value,
          isTrue,
        );
        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const ValueKey('designation-is-executive')),
              )
              .value,
          isTrue,
        );

        await tester.enterText(_field('Designation Title'), 'Group CEO');
        await tester.tap(
          find.byKey(const ValueKey('designation-is-executive')),
        );
        await tester.pumpAndSettle();
        await _submit(tester, CompanyDesignationFormModal);

        final sent = repo.updated.single;
        expect(sent.id, 3);
        expect(sent.data.title, 'Group CEO');
        expect(sent.data.designationWeight, 100);
        expect(sent.data.isManagement, isTrue);
        expect(sent.data.isExecutive, isFalse);
        expect(
          sent.data.toJson(forUpdate: true).containsKey('company'),
          isFalse,
        );
        // The page shows the new title.
        expect(find.text('Group CEO'), findsWidgets);
        await _settleToasts(tester);
      },
    );

    testWidgets('edit is hidden without update permission', (tester) async {
      await _openDetails(tester, denied: const {'update'});

      await _expandFab(tester);
      expect(find.byTooltip('Edit Company Designation'), findsNothing);
      expect(find.byTooltip('Delete Company Designation'), findsOneWidget);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await _expandFabIfAny(tester);
      await tester.tap(find.byTooltip('Delete Company Designation'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Company Designation'), findsOneWidget);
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
      expect(find.byType(CompanyDesignationDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the page and says why', (tester) async {
      final repo = await _openDetails(
        tester,
        repository: FakeCompanyDesignationRepository()
          ..mutationError = desigApiError(
            'This designation cannot be deleted because employees are '
            'assigned to it. Reassign or remove them first.',
          ),
        denied: const {'update', 'audit-view'},
      );

      await _expandFabIfAny(tester);
      await tester.tap(find.byTooltip('Delete Company Designation'));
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
      expect(find.byType(CompanyDesignationDetailsScreen), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('cancelling the confirmation deletes nothing', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await _expandFabIfAny(tester);
      await tester.tap(find.byTooltip('Delete Company Designation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repo.deleted, isEmpty);
      expect(find.byType(CompanyDesignationDetailsScreen), findsOneWidget);
    });

    testWidgets('audit history is fetched for the designation', (tester) async {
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
    Future<FakeCompanyDesignationRepository> openTab(
      WidgetTester tester, {
      FakeCompanyDesignationRepository? repository,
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

    Finder dialogConfirm() => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.bySubtype<ElevatedButton>(),
    );

    testWidgets('lists everyone with their department, place and status', (
      tester,
    ) async {
      await openTab(tester);

      expect(find.text('Rahim Uddin'), findsOneWidget);
      expect(find.text('Karim Ali'), findsOneWidget);
      expect(find.text('Salma Khatun'), findsOneWidget);
      expect(find.text('EMP-001'), findsOneWidget);
      expect(find.text('On Leave'), findsOneWidget);
      expect(find.text('Active'), findsNWidgets(2));
      expect(_rich('Department: Civil Engineering'), isTrue);
      expect(_rich('Location: Dhaka HQ'), isTrue);
      expect(_rich('Joined: '), isTrue);
    });

    testWidgets('the search filters on the device', (tester) async {
      final repo = await openTab(tester);
      final search = find.descendant(
        of: find.byType(CompanyDesignationEmployeesTab),
        matching: find.byType(TextField),
      );

      await tester.enterText(search, 'finance');
      await tester.pumpAndSettle();

      expect(find.text('Salma Khatun'), findsOneWidget);
      expect(find.text('Rahim Uddin'), findsNothing);
      expect(repo.detailRequests, [3]);

      await tester.enterText(search, 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No Results Found'), findsOneWidget);
    });

    testWidgets('an empty designation says so and offers to assign', (
      tester,
    ) async {
      await openTab(
        tester,
        repository: FakeCompanyDesignationRepository(
          detailsById: {3: designationDetails(id: 3, title: 'Chief Executive')},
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
        expect(
          find.textContaining('lose the Chief Executive designation'),
          findsOneWidget,
        );
        expect(find.text('2 employees'), findsOneWidget);
        expect(find.text('Rahim Uddin (EMP-001)'), findsOneWidget);
        await tester.tap(dialogConfirm());
        await tester.pumpAndSettle();

        expect(repo.removed.single.designationId, 3);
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

      testWidgets("a card's menu removes just that employee", (tester) async {
        final repo = await openTab(tester);

        await tester.tap(
          find.descendant(of: find.byType(Card), matching: _menuButtons).at(1),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Remove from Designation'));
        await tester.pumpAndSettle();
        await tester.tap(dialogConfirm());
        await tester.pumpAndSettle();

        expect(repo.removed.single.employeeIds, ['EMP-002']);
        expect(find.text('Karim Ali'), findsNothing);
        await _settleToasts(tester);
      });

      testWidgets('lists the employees that could not be removed', (
        tester,
      ) async {
        final repo = await openTab(tester);
        repo.skipOnAction.add('EMP-002');
        await tester.longPress(find.text('Karim Ali'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Checkbox).at(1));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Remove Selected (2)'));
        await tester.pumpAndSettle();
        await tester.tap(dialogConfirm());
        await tester.pumpAndSettle();

        expect(find.text('Some employees were not removed'), findsOneWidget);
        expect(find.text('1 of 2 could not be removed:'), findsOneWidget);
        expect(find.text('Karim Ali (EMP-002)'), findsOneWidget);
        expect(
          find.text('Designation does not belong to company'),
          findsOneWidget,
        );
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        // Rahim went; Karim is still there, and the mode is over.
        expect(find.text('Rahim Uddin'), findsNothing);
        expect(find.text('Karim Ali'), findsOneWidget);
        expect(find.byType(Checkbox), findsNothing);
        await _settleToasts(tester);
      });

      testWidgets('a refusal removes nobody and says why', (tester) async {
        final repo = await openTab(tester);
        repo.mutationError = desigApiError('Employee not found');
        await tester.longPress(find.text('Karim Ali'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Remove Selected (1)'));
        await tester.pumpAndSettle();
        await tester.tap(dialogConfirm());
        await _showToast(tester);

        expect(find.text('Could not remove the employee'), findsOneWidget);
        await _settleToasts(tester);
        expect(find.text('Employee not found'), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.text('Karim Ali'), findsOneWidget);
        await _settleToasts(tester);
      });
    });

    group('assign', () {
      testWidgets('the sheet fixes the designation and gives the picks to it', (
        tester,
      ) async {
        _ignoreRenderOverflow();
        final repo = await openTab(tester, height: 4800);

        await _expandFab(tester);
        await tester.tap(find.byTooltip('Assign Employees'));
        await tester.pumpAndSettle();

        expect(find.byType(CompanyDesignationAssignModal), findsOneWidget);
        // The designation is the page's, read-only.
        expect(_text(tester, 'Designation'), 'Chief Executive');
        // It does not ask for a list of designations at all.
        expect(repo.listQueries, isEmpty);
        expect(repo.optionQueries.last.lists, {
          DesignationOptionList.employees,
        });

        await _pickMany(
          tester,
          openedBy: 'Search by name or ID…',
          entries: ['Jamal Hossain'],
        );
        await _submit(tester, CompanyDesignationAssignModal);

        final sent = repo.assigned.single;
        expect(sent.designationId, 3);
        expect(sent.employeeIds, ['EMP-011']);
        // The tab shows the new holder.
        expect(find.text('Assigned EMP-011'), findsOneWidget);
        await _settleToasts(tester);
      });

      testWidgets("the empty state's button opens the same sheet", (
        tester,
      ) async {
        await openTab(
          tester,
          repository: FakeCompanyDesignationRepository(
            detailsById: {
              3: designationDetails(id: 3, title: 'Chief Executive'),
            },
          ),
        );

        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Assign Employees'),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CompanyDesignationAssignModal), findsOneWidget);
      });
    });
  });
}
