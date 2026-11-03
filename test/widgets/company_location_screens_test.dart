import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_location_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_location_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_location_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_location_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/businessAndCompany/company_location_details_screen.dart';
import 'package:nexora/screens/businessAndCompany/company_location_screen.dart';
import 'package:nexora/screens/businessAndCompany/modals/company_location_modals.dart';
import 'package:nexora/utils/geo_data.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_location_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

/// The countries the tests pick or seed, loaded up front: asset reads are real
/// I/O, which a widget test's fake clock would never complete on its own.
Future<GeoData> _geo(WidgetTester tester) async {
  final geo = GeoData();
  await tester.runAsync(() async {
    await geo.countries();
    for (final code in ['BD', 'GB']) {
      await geo.citiesOf(code);
    }
  });
  return geo;
}

Widget _app({
  required FakeCompanyLocationRepository repo,
  required GeoData geo,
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
      Provider<CompanyLocationRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => CompanyLocationProvider(repository: repo, geo: geo),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            CompanyLocationDetailsProvider(repository: repo, geo: geo),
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

/// What the app asked the navigator to open from the list.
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

Future<FakeCompanyLocationRepository> _openList(
  WidgetTester tester, {
  FakeCompanyLocationRepository? repository,
  Set<String> denied = const {},
  // A form opened over the screen needs a tall window: its fields are a lazy
  // list, so the submit button below the fold is not built.
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeCompanyLocationRepository();
  final geo = await _geo(tester);
  await tester.pumpWidget(
    _app(
      repo: repo,
      geo: geo,
      denied: denied,
      home: const CompanyLocationScreen(),
      onGenerateRoute: _recordRoute,
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeCompanyLocationRepository> _openDetails(
  WidgetTester tester, {
  FakeCompanyLocationRepository? repository,
  Set<String> denied = const {},
  int id = 3,
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeCompanyLocationRepository();
  final geo = await _geo(tester);
  await tester.pumpWidget(
    _app(
      repo: repo,
      geo: geo,
      denied: denied,
      home: const SizedBox(),
      onGenerateRoute: _recordRoute,
    ),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => CompanyLocationDetailsScreen(locationId: id),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Opens [CompanyLocationFormModal] in a bottom sheet over a button, and
/// collects what it pops.
Future<List<CompanyLocationFormData?>> _openForm(
  WidgetTester tester, {
  CompanyLocationDetailModel? initial,
  List<CompanyLocationCompany> companies = defaultLocationCompanies,
  List<CompanyLocationChoice> locationTypes = defaultLocationTypes,
  int? preselectedCompanyId,
  GeoData? geo,
}) async {
  _tall(tester, height: 4800);

  final results = <CompanyLocationFormData?>[];
  final geoData = geo ?? await _geo(tester);
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                results.add(
                  await showModalBottomSheet<CompanyLocationFormData>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    requestFocus: false,
                    builder: (_) => CompanyLocationFormModal(
                      initial: initial,
                      companies: companies,
                      locationTypes: locationTypes,
                      preselectedCompanyId: preselectedCompanyId,
                      geo: geoData,
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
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

String? _text(WidgetTester tester, String label) =>
    tester.widget<TextField>(_field(label)).controller?.text;

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

final _formSubmit = find.descendant(
  of: find.byType(CompanyLocationFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _submit(WidgetTester tester) async {
  await tester.ensureVisible(_formSubmit);
  await tester.tap(_formSubmit);
  await tester.pumpAndSettle();
}

/// Brings a tab of the open form to the front. A tab's page is built when it is
/// first shown, so a field on another tab does not exist until then.
Future<void> _goToTab(WidgetTester tester, String title) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(title),
  );
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

int _currentTab(WidgetTester tester) =>
    tester.widget<TabBar>(find.byType(TabBar)).controller!.index;

/// Taps submit and expects a warning toast, then lets it expire. (No
/// `pumpAndSettle`: it would wait the toast out before it could be seen.)
Future<void> _expectWarning(WidgetTester tester, String message) async {
  await tester.ensureVisible(_formSubmit);
  await tester.tap(_formSubmit);
  await _showToast(tester);
  expect(find.text(message), findsOneWidget);
  await _settleToasts(tester);
}

/// Picks [entry] from the open dropdown panel by typing it into the panel's
/// search box (the city lists are long, so scrolling to it would be luck).
Future<void> _pickFromDropdown(
  WidgetTester tester, {
  required String openedBy,
  required String entry,
}) async {
  await tester.tap(find.text(openedBy));
  await tester.pumpAndSettle();
  final search = find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.hintText == 'Search',
  );
  await tester.enterText(search, entry);
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry).last);
  await tester.pumpAndSettle();
}

/// Picks an entry that is already in the open panel (no typing).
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

/// Fills in everything a new location needs, leaving the address tab open.
Future<void> _fillMinimum(WidgetTester tester) async {
  await tester.enterText(_field('Location Name'), 'Gulshan Branch');
  await tester.enterText(_field('Location ID Prefix'), '12');
  await _goToTab(tester, 'Address & Contact');
  await _pickFromDropdown(
    tester,
    openedBy: 'Select Country',
    entry: 'Bangladesh',
  );
  await _pickFromDropdown(
    tester,
    openedBy: 'Select or search city',
    entry: 'Dhaka',
  );
  await tester.enterText(_field('Address Line 1'), 'Road 1');
}

void main() {
  group('list', () {
    testWidgets('shows each location with its type, code, place and status', (
      tester,
    ) async {
      await _openList(tester);

      expect(
        find.textContaining('Head Office', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Rampura Site', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Chattogram Branch', findRichText: true),
        findsOneWidget,
      );
      // The short name sits under the name when there is one.
      expect(find.textContaining('[HQ]', findRichText: true), findsOneWidget);
      expect(find.text('Headquarters'), findsOneWidget);
      expect(find.text('Site'), findsOneWidget);
      expect(find.text('Branch Office'), findsOneWidget);
      // The panel under the header is "Title: value" rich text.
      bool rich(String text) =>
          find.textContaining(text, findRichText: true).evaluate().length == 1;
      // The code is a chip, and the app bar's subtitle is the listed company.
      expect(find.text('TCL-HQ-001'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      // City and the country's name, not its code.
      expect(rich('Location: Dhaka, Bangladesh'), isTrue);
      expect(rich('Location: United Kingdom'), isTrue);
      expect(rich('Phone: +8801700000000'), isTrue);
      expect(rich('Email: hq@tcl.com'), isTrue);
      expect(find.text('Active'), findsNWidgets(2));
      expect(find.text('Inactive'), findsOneWidget);
      expect(
        find.textContaining('Created: Mar 14, 2025', findRichText: true),
        findsNWidgets(3),
      );
    });

    testWidgets('asks for the first company\'s first page, unfiltered', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 1);
      expect(query['search'], isNull);
      expect(query['location_type'], isNull);
      expect(query['page_size'], 20);
      expect(
        find.text('Search by name, code, short name, city...'),
        findsOneWidget,
      );
    });

    testWidgets('searching waits for a pause in typing, then asks', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.enterText(find.byType(TextField).first, 'rampura');
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.listQueries.length, 1);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'rampura');
      expect(
        find.textContaining('Rampura Site', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Head Office', findRichText: true),
        findsNothing,
      );
    });

    testWidgets('the filter drawer filters by location type', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Company Location Filters'));
      await tester.pumpAndSettle();
      await _pickLoaded(
        tester,
        openedBy: 'All Location Types',
        entry: 'Branch Office',
      );

      expect(repo.listQueries.last['location_type'], 'BRANCH');
      expect(repo.listQueries.last['company_id'], 1);
    });

    testWidgets('the filter drawer switches the company being listed', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Company Location Filters'));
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
      expect(
        find.textContaining('Apex Mill', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Head Office', findRichText: true),
        findsNothing,
      );
    });

    testWidgets('a filter that matches nothing says so', (tester) async {
      await _openList(tester);

      await tester.enterText(find.byType(TextField).first, 'nothing like it');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(find.text('No Results Found'), findsOneWidget);
      expect(find.text('Create Company Location'), findsNothing);
    });

    testWidgets('tapping a card opens its details page by id', (tester) async {
      await _openList(tester);

      await tester.tap(find.textContaining('Rampura Site', findRichText: true));
      await tester.pumpAndSettle();

      expect(_opened.single.name, AppRoutes.companyLocationDetails);
      expect(_opened.single.arguments, 2);
    });

    testWidgets('the card menu has history only, and does not open details', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Edit'), findsNothing);
      expect(_opened, isEmpty);
    });

    testWidgets('without audit permission the card has no menu', (
      tester,
    ) async {
      await _openList(tester, denied: const {'audit-view'});

      expect(_menuButtons, findsNothing);
    });

    testWidgets('history is fetched for the location the menu belongs to', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
    });

    testWidgets('says so when the company has no locations', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyLocationRepository(
          locationsByCompany: {1: [], 2: []},
        ),
      );

      expect(find.text('No Company Locations Found'), findsOneWidget);
      expect(find.text('Create Company Location'), findsWidgets);
    });

    testWidgets('says so when the user has no company', (tester) async {
      final repo = await _openList(
        tester,
        repository: FakeCompanyLocationRepository(companies: []),
      );

      expect(find.text('No companies are available to you.'), findsOneWidget);
      expect(repo.listQueries, isEmpty);
      expect(find.byTooltip('Create Company Location'), findsNothing);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(
        find.textContaining('Head Office', findRichText: true),
        findsNothing,
      );
      expect(repo.utilsCalls, 0);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a list error is shown as text', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyLocationRepository()
          ..listError = apiError('Boom'),
      );

      expect(find.text('Boom'), findsOneWidget);
    });

    testWidgets('a utils error is shown as text, and no list is asked for', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        repository: FakeCompanyLocationRepository()
          ..utilsError = apiError('No filters today'),
      );

      expect(find.text('No filters today'), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });
  });

  group('list actions', () {
    testWidgets('create and model history share an expandable button', (
      tester,
    ) async {
      await _openList(tester);

      expect(find.byType(FloatingActionButton), findsOneWidget);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Create Company Location'), findsOneWidget);
      expect(find.byTooltip('View Company Location History'), findsOneWidget);
    });

    testWidgets('without create permission there is no create action', (
      tester,
    ) async {
      await _openList(tester, denied: const {'create'});

      expect(find.byTooltip('View Company Location History'), findsOneWidget);
      expect(find.byTooltip('Create Company Location'), findsNothing);
    });

    testWidgets('with neither permission there is no button', (tester) async {
      await _openList(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('a location created from the list is sent, then listed again', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        denied: const {'audit-view-model'},
        height: 4800,
      );

      await tester.tap(find.byTooltip('Create Company Location'));
      await tester.pumpAndSettle();
      await _fillMinimum(tester);
      await _submit(tester);

      expect(repo.created.single.name, 'Gulshan Branch');
      // The company the list shows is where the new location starts.
      expect(repo.created.single.companyId, 1);
      // The list asked again, from the first page.
      expect(repo.listQueries.length, 2);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });
  });

  group('details', () {
    testWidgets('shows the overview, address and audit', (tester) async {
      await _openDetails(tester);

      expect(
        find.textContaining('Head Office', findRichText: true),
        findsWidgets,
      );
      expect(find.text('TCL-HQ-001'), findsOneWidget);
      expect(find.text('Headquarters'), findsOneWidget);
      expect(find.text('101'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Apr 02, 2018'), findsOneWidget);
      // The country as a name, not its code.
      expect(find.text('Bangladesh'), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(find.text('Dhaka Division'), findsOneWidget);
      expect(find.text('1212'), findsOneWidget);
      expect(find.text('Road 1, Gulshan'), findsOneWidget);
      expect(find.text('Floor 4'), findsOneWidget);
      expect(
        find.text('Road 1, Gulshan, Floor 4, Dhaka, Bangladesh'),
        findsOneWidget,
      );
      expect(find.textContaining('Mar 14, 2025'), findsOneWidget);
      expect(find.textContaining('Apr 02, 2025'), findsOneWidget);
    });

    testWidgets('email and phone are links', (tester) async {
      await _openDetails(tester);

      expect(find.byKey(const ValueKey('location-email')), findsOneWidget);
      expect(find.byKey(const ValueKey('location-phone')), findsOneWidget);
      expect(find.text('hq@tcl.com'), findsOneWidget);
      expect(find.text('+8801700000000'), findsOneWidget);
    });

    testWidgets('an inactive location says so', (tester) async {
      await _openDetails(
        tester,
        repository: FakeCompanyLocationRepository(
          detailsById: {
            3: locationDetails(id: 3, name: 'Closed Site', isActive: false),
          },
        ),
      );

      expect(find.text('Inactive'), findsOneWidget);
      expect(find.text('Active'), findsNothing);
    });

    testWidgets('a bare record shows dashes and no second address line', (
      tester,
    ) async {
      await _openDetails(
        tester,
        id: 4,
        repository: FakeCompanyLocationRepository(
          detailsById: {
            4: locationDetails(id: 4, name: 'Bare Site', prefix: ''),
          },
        ),
      );

      expect(find.text('Bare Site'), findsWidgets);
      expect(find.text('—'), findsWidgets);
      expect(find.text('Address Line 2'), findsNothing);
      expect(find.byKey(const ValueKey('location-email')), findsNothing);
      expect(find.byKey(const ValueKey('location-phone')), findsNothing);
    });

    testWidgets('a failed load shows the backend message', (tester) async {
      await _openDetails(
        tester,
        repository: FakeCompanyLocationRepository()
          ..detailsError = apiError('No such location.', statusCode: 404),
      );

      expect(find.text('No such location.'), findsOneWidget);
    });

    testWidgets('without view permission the record is not requested', (
      tester,
    ) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('offers edit, delete and history', (tester) async {
      await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Edit Company Location'), findsOneWidget);
      expect(find.byTooltip('Delete Company Location'), findsOneWidget);
      expect(find.byTooltip('Audit History'), findsOneWidget);
    });

    testWidgets('has no actions when none is permitted', (tester) async {
      await _openDetails(
        tester,
        denied: const {'update', 'delete', 'audit-view'},
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('the form options are fetched only when an edit is possible', (
      tester,
    ) async {
      final editable = await _openDetails(tester);
      expect(editable.utilsCalls, 1);

      final readOnly = await _openDetails(
        tester,
        denied: const {'update'},
        repository: FakeCompanyLocationRepository(),
      );
      expect(readOnly.utilsCalls, 0);
    });

    testWidgets('history is fetched for this record', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'delete'},
      );

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
      expect(find.text('Company Location History'), findsOneWidget);
    });

    testWidgets('edit sends the changes and reloads the record', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
        height: 4800,
      );

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit Company Location'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Location Name'), 'Head Office');

      await tester.enterText(_field('Location Name'), 'Gulshan Office');
      await _submit(tester);

      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data.name, 'Gulshan Office');
      expect(repo.detailRequests, [3, 3]);
      expect(find.text('Gulshan Office'), findsWidgets);
      await _settleToasts(tester);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Company Location'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Company Location'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [3]);
      expect(find.byType(CompanyLocationDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('cancelling the confirmation deletes nothing', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Company Location'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repo.deleted, isEmpty);
      expect(find.byType(CompanyLocationDetailsScreen), findsOneWidget);
    });

    testWidgets('a refused delete keeps the page', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );
      repo.mutationError = apiError('Employees still work here.');

      await tester.tap(find.byTooltip('Delete Company Location'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.byType(CompanyLocationDetailsScreen), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('form', () {
    testWidgets('create offers the two sections, with submit on both', (
      tester,
    ) async {
      await _openForm(tester);

      expect(find.text('Create Company Location'), findsOneWidget);
      expect(find.text('General'), findsOneWidget);
      expect(find.text('Address & Contact'), findsOneWidget);
      expect(find.text('Create Location'), findsOneWidget);

      await _goToTab(tester, 'Address & Contact');
      expect(find.text('Create Location'), findsOneWidget);
    });

    testWidgets('starts in the preselected company, as a headquarters', (
      tester,
    ) async {
      final results = await _openForm(tester, preselectedCompanyId: 2);
      await _fillMinimum(tester);
      await _submit(tester);

      final data = results.single!;
      expect(data.companyId, 2);
      expect(data.locationType, 'HQ');
      expect(data.isActive, isTrue);
    });

    testWidgets('without a preselection it starts in the first company', (
      tester,
    ) async {
      final results = await _openForm(tester);
      await _fillMinimum(tester);
      await _submit(tester);

      expect(results.single!.companyId, 1);
    });

    testWidgets('a minimal create pops just what was entered', (tester) async {
      final results = await _openForm(tester);
      await _fillMinimum(tester);
      await _submit(tester);

      final data = results.single!;
      expect(data.name, 'Gulshan Branch');
      expect(data.locationIdPrefix, '12');
      expect(data.country, 'BD');
      expect(data.city, 'Dhaka');
      expect(data.addressLine1, 'Road 1');
      expect(data.shortName, '');
      expect(data.addressLine2, '');
      expect(data.phone, '');
      expect(data.email, '');
      expect(data.openingDate, isNull);
    });

    testWidgets('the company, type and status can be changed', (tester) async {
      final results = await _openForm(tester);
      await _pickLoaded(
        tester,
        openedBy: 'Tanvir Constructions',
        entry: 'Apex Textiles',
      );
      await _pickLoaded(tester, openedBy: 'Headquarters', entry: 'Site');
      await tester.tap(find.byKey(const ValueKey('location-is-active')));
      await tester.pumpAndSettle();
      await _fillMinimum(tester);
      await _submit(tester);

      final data = results.single!;
      expect(data.companyId, 2);
      expect(data.locationType, 'SITE');
      expect(data.isActive, isFalse);
    });

    testWidgets('other fields are carried through trimmed', (tester) async {
      final results = await _openForm(tester);
      await _fillMinimum(tester);
      await tester.enterText(_field('Address Line 2'), '  Floor 4  ');
      await tester.enterText(_field('State / Province'), ' Dhaka Division ');
      await tester.enterText(_field('Postal Code'), ' 1212 ');
      await tester.enterText(_field('Phone Number'), ' +880 1700-000000 ');
      await tester.enterText(_field('Email Address'), ' hq@tcl.com ');
      await _goToTab(tester, 'General');
      await tester.enterText(_field('Short Name'), ' GUL ');
      await _submit(tester);

      final data = results.single!;
      expect(data.addressLine2, 'Floor 4');
      expect(data.stateProvince, 'Dhaka Division');
      expect(data.postalCode, '1212');
      expect(data.phone, '+880 1700-000000');
      expect(data.email, 'hq@tcl.com');
      expect(data.shortName, 'GUL');
    });

    testWidgets('the short name stops at ten characters', (tester) async {
      await _openForm(tester);

      await tester.enterText(_field('Short Name'), 'ABCDEFGHIJKLMNOP');

      expect(_text(tester, 'Short Name'), 'ABCDEFGHIJ');
    });

    testWidgets('the ID prefix takes digits only', (tester) async {
      await _openForm(tester);

      await tester.enterText(_field('Location ID Prefix'), '1a2-3');

      expect(_text(tester, 'Location ID Prefix'), '123');
    });

    testWidgets('an opening date can be set and cleared', (tester) async {
      await _openForm(tester);
      expect(_text(tester, 'Opening Date'), '');

      await tester.tap(_field('Opening Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Opening Date'), isNotEmpty);

      await tester.tap(find.byTooltip('Clear date'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Opening Date'), '');
    });

    testWidgets(
      'a city can be typed instead, and changing the country clears it',
      (tester) async {
        final results = await _openForm(tester);
        await tester.enterText(_field('Location Name'), 'Gulshan Branch');
        await tester.enterText(_field('Location ID Prefix'), '12');
        await _goToTab(tester, 'Address & Contact');
        await _pickFromDropdown(
          tester,
          openedBy: 'Select Country',
          entry: 'Bangladesh',
        );

        await tester.tap(find.text('Type manually'));
        await tester.pumpAndSettle();
        await tester.enterText(_field('City'), 'Made-up Town');
        await tester.enterText(_field('Address Line 1'), 'Road 1');
        await _submit(tester);

        expect(results.single!.country, 'BD');
        expect(results.single!.city, 'Made-up Town');
      },
    );

    testWidgets('what a tab holds survives leaving it', (tester) async {
      await _openForm(tester);
      await _goToTab(tester, 'Address & Contact');
      await _pickFromDropdown(
        tester,
        openedBy: 'Select Country',
        entry: 'Bangladesh',
      );
      await _pickFromDropdown(
        tester,
        openedBy: 'Select or search city',
        entry: 'Dhaka',
      );
      await tester.enterText(_field('Address Line 1'), 'Road 1');

      await _goToTab(tester, 'General');
      await _goToTab(tester, 'Address & Contact');

      expect(find.text('Bangladesh'), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(_text(tester, 'Address Line 1'), 'Road 1');
    });
  });

  group('form: validation', () {
    testWidgets('a name is required', (tester) async {
      final results = await _openForm(tester);

      await _expectWarning(tester, 'Please enter a location name');

      expect(results, isEmpty);
    });

    testWidgets('a name needs at least two characters', (tester) async {
      await _openForm(tester);
      await tester.enterText(_field('Location Name'), 'A');

      await _expectWarning(
        tester,
        'Location name must be at least 2 characters',
      );
    });

    testWidgets('the ID prefix is required, and must be above zero', (
      tester,
    ) async {
      await _openForm(tester);
      await tester.enterText(_field('Location Name'), 'Gulshan Branch');

      await _expectWarning(tester, 'Please enter the location ID prefix');

      await tester.enterText(_field('Location ID Prefix'), '0');
      await _expectWarning(
        tester,
        'Location ID prefix must be a positive integer',
      );
    });

    testWidgets('a company is required when there is none to start in', (
      tester,
    ) async {
      await _openForm(tester, companies: const []);

      await _expectWarning(tester, 'Please select a company');
    });

    testWidgets('a type is required when there is none to start with', (
      tester,
    ) async {
      await _openForm(tester, locationTypes: const []);
      await tester.enterText(_field('Location Name'), 'Gulshan Branch');

      await _expectWarning(tester, 'Please select a location type');
    });

    testWidgets('a missing country sends the user to the address tab', (
      tester,
    ) async {
      await _openForm(tester);
      await tester.enterText(_field('Location Name'), 'Gulshan Branch');
      await tester.enterText(_field('Location ID Prefix'), '12');
      expect(_currentTab(tester), 0);

      await _expectWarning(tester, 'Please select a country');

      expect(_currentTab(tester), 1);
    });

    testWidgets('a city is required', (tester) async {
      await _openForm(tester);
      await tester.enterText(_field('Location Name'), 'Gulshan Branch');
      await tester.enterText(_field('Location ID Prefix'), '12');
      await _goToTab(tester, 'Address & Contact');
      await _pickFromDropdown(
        tester,
        openedBy: 'Select Country',
        entry: 'Bangladesh',
      );

      await _expectWarning(tester, 'Please enter a city');
    });

    testWidgets('address line 1 is required', (tester) async {
      await _openForm(tester);
      await _fillMinimum(tester);
      await tester.enterText(_field('Address Line 1'), '   ');

      await _expectWarning(tester, 'Please enter address line 1');
    });

    testWidgets('an invalid email is refused', (tester) async {
      await _openForm(tester);
      await _fillMinimum(tester);
      await tester.enterText(_field('Email Address'), 'not-an-email');

      await _expectWarning(tester, 'Please enter a valid email address');
    });

    testWidgets('a phone number without its country code is refused', (
      tester,
    ) async {
      final results = await _openForm(tester);
      await _fillMinimum(tester);
      await tester.enterText(_field('Phone Number'), '01700000000');

      await _expectWarning(
        tester,
        'Enter the phone number with its country code, e.g. +880 1700-000000',
      );
      expect(results, isEmpty);

      await tester.enterText(_field('Phone Number'), '+880 1700-000000');
      await _submit(tester);
      expect(results.single!.phone, '+880 1700-000000');
    });
  });

  group('form: edit', () {
    testWidgets('is seeded from the record', (tester) async {
      await _openForm(tester, initial: defaultLocationDetails());

      expect(find.text('Edit Company Location'), findsOneWidget);
      expect(find.text('Update Location'), findsOneWidget);
      expect(_text(tester, 'Location Name'), 'Head Office');
      expect(_text(tester, 'Short Name'), 'HQ');
      expect(_text(tester, 'Location ID Prefix'), '101');
      expect(_text(tester, 'Opening Date'), 'Apr 02, 2018');
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Headquarters'), findsOneWidget);

      await _goToTab(tester, 'Address & Contact');
      expect(find.text('Bangladesh'), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(_text(tester, 'Address Line 1'), 'Road 1, Gulshan');
      expect(_text(tester, 'Address Line 2'), 'Floor 4');
      expect(_text(tester, 'State / Province'), 'Dhaka Division');
      expect(_text(tester, 'Postal Code'), '1212');
      expect(_text(tester, 'Phone Number'), '+8801700000000');
      expect(_text(tester, 'Email Address'), 'hq@tcl.com');
    });

    testWidgets('an untouched edit sends back what it was given', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        initial: defaultLocationDetails(),
      );

      await _submit(tester);

      final data = results.single!;
      expect(data.companyId, 1);
      expect(data.name, 'Head Office');
      expect(data.shortName, 'HQ');
      expect(data.locationType, 'HQ');
      expect(data.locationIdPrefix, '101');
      expect(data.openingDate, DateTime(2018, 4, 2));
      expect(data.isActive, isTrue);
      expect(data.country, 'BD');
      expect(data.city, 'Dhaka');
      expect(data.addressLine1, 'Road 1, Gulshan');
      expect(data.addressLine2, 'Floor 4');
      expect(data.stateProvince, 'Dhaka Division');
      expect(data.postalCode, '1212');
      expect(data.phone, '+8801700000000');
      expect(data.email, 'hq@tcl.com');
    });

    testWidgets('an emptied field is sent empty, so the update clears it', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        initial: defaultLocationDetails(),
      );
      await _goToTab(tester, 'Address & Contact');
      await tester.enterText(_field('Address Line 2'), '');
      await tester.enterText(_field('Phone Number'), '');
      await _goToTab(tester, 'General');
      await tester.tap(find.byTooltip('Clear date'));
      await tester.pumpAndSettle();
      await _submit(tester);

      final data = results.single!;
      expect(data.addressLine2, '');
      expect(data.phone, '');
      expect(data.openingDate, isNull);
    });

    testWidgets(
      'the record\'s own company and type stay selectable when the options '
      'lack them',
      (tester) async {
        final results = await _openForm(
          tester,
          initial: defaultLocationDetails(),
          companies: const [],
          locationTypes: const [],
        );

        expect(find.text('Tanvir Constructions'), findsOneWidget);
        expect(find.text('Headquarters'), findsOneWidget);
        await _submit(tester);

        expect(results.single!.companyId, 1);
        expect(results.single!.locationType, 'HQ');
      },
    );

    testWidgets('a stored city the list lacks is kept', (tester) async {
      final results = await _openForm(
        tester,
        initial: locationDetails(
          id: 5,
          prefix: '7',
          address1: 'Somewhere',
          city: 'Made-up Town',
          country: 'BD',
        ),
      );

      await _submit(tester);

      expect(results.single!.city, 'Made-up Town');
    });
  });
}
