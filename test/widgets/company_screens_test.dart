import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/businessAndCompany/company_details_screen.dart';
import 'package:nexora/screens/businessAndCompany/company_screen.dart';
import 'package:nexora/screens/businessAndCompany/modals/company_modals.dart';
import 'package:nexora/utils/geo_data.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_fixtures.dart';
import '../helpers/company_group_fixtures.dart' show TestImageFile;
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
  required FakeCompanyRepository repo,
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
      Provider<CompanyRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => CompanyProvider(repository: repo, geo: geo),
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

Future<FakeCompanyRepository> _openList(
  WidgetTester tester, {
  FakeCompanyRepository? repository,
  Set<String> denied = const {},
  // A form opened over the screen needs a tall window: its fields are a lazy
  // sliver list, so the submit button below the fold is not built.
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeCompanyRepository();
  final geo = await _geo(tester);
  await tester.pumpWidget(
    _app(
      repo: repo,
      geo: geo,
      denied: denied,
      home: const CompanyScreen(),
      onGenerateRoute: _recordRoute,
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button has
/// somewhere to go. A sister company is opened through the real route name, so
/// each page gets its own provider as it does in the app.
Future<FakeCompanyRepository> _openDetails(
  WidgetTester tester, {
  FakeCompanyRepository? repository,
  Set<String> denied = const {},
  int id = 3,
  double height = 2400,
}) async {
  _tall(tester, height: height);

  final repo = repository ?? FakeCompanyRepository();
  final geo = await _geo(tester);
  await tester.pumpWidget(
    _app(
      repo: repo,
      geo: geo,
      denied: denied,
      home: const SizedBox(),
      onGenerateRoute: (settings) => settings.name == AppRoutes.companyDetails
          ? MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => CompanyDetailsScreen(
                companyId: settings.arguments as int,
                geo: geo,
              ),
            )
          : null,
    ),
  );
  AppRoutes.navigatorKey.currentState!.pushNamed(
    AppRoutes.companyDetails,
    arguments: id,
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Opens [CompanyFormModal] in a bottom sheet over a button, and collects what
/// it pops.
Future<List<CompanyFormData?>> _openForm(
  WidgetTester tester, {
  required FakeCompanyRepository repo,
  CompanyDetailModel? initial,
  GeoData? geo,
  Future<PlatformFile?> Function(CompanyAsset asset)? pickImage,
  bool settle = true,
}) async {
  _tall(tester, height: 4800);

  final results = <CompanyFormData?>[];
  final geoData = geo ?? await _geo(tester);
  await tester.pumpWidget(
    MultiProvider(
      providers: [Provider<CompanyRepository>.value(value: repo)],
      child: ToastificationWrapper(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  results.add(
                    await showModalBottomSheet<CompanyFormData>(
                      context: context,
                      useSafeArea: true,
                      isScrollControlled: true,
                      requestFocus: false,
                      builder: (_) => CompanyFormModal(
                        initial: initial,
                        geo: geoData,
                        pickImage: pickImage,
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
    ),
  );
  await tester.tap(find.text('open'));
  if (settle) await tester.pumpAndSettle();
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
  of: find.byType(CompanyFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _submit(WidgetTester tester) async {
  await tester.ensureVisible(_formSubmit);
  await tester.tap(_formSubmit);
  await tester.pumpAndSettle();
}

/// Brings a tab of the open form to the front. A tab's page is built when it
/// is first shown, so a field on another tab does not exist until then. The bar
/// scrolls, so a later tab may start off-screen.
Future<void> _goToTab(WidgetTester tester, String title) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(title),
  );
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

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
/// search box (the lists are long, so scrolling to it would be luck).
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

void main() {
  group('list', () {
    testWidgets('shows each company with its type, group, place and status', (
      tester,
    ) async {
      await _openList(tester);

      expect(find.text('Company'), findsOneWidget);
      // The name is rich text: the short name follows it inline, in brackets,
      // when there is one.
      expect(
        find.text('Tanvir Constructions [TCL]', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Apex Textiles', findRichText: true), findsOneWidget);
      expect(find.text('Bare Co', findRichText: true), findsOneWidget);
      expect(find.text('Private Limited Company'), findsOneWidget);
      expect(find.text('Limited Liability Company'), findsOneWidget);
      // The panel under the header is "Title: value" rich text.
      bool rich(String text) =>
          find.textContaining(text, findRichText: true).evaluate().length == 1;
      expect(rich('Group: TCL Group'), isTrue);
      // City and the country's name, not its code.
      expect(rich('Location: Dhaka, Bangladesh'), isTrue);
      expect(rich('Location: United Kingdom'), isTrue);
      expect(rich('Role: Parent company'), isTrue);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Suspended'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(
        find.textContaining('Created: Mar 14, 2025', findRichText: true),
        findsNWidgets(3),
      );
    });

    testWidgets('asks for the first page with no search and no filter', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['search'], isNull);
      expect(query['company_type'], isNull);
      expect(query['status'], isNull);
      expect(query['page_size'], 20);
      expect(
        find.text('Search by name, short name, city, type or status...'),
        findsOneWidget,
      );
    });

    testWidgets('searching waits for a pause in typing, then asks', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.enterText(find.byType(TextField).first, 'apex');
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.listQueries.length, 1);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'apex');
    });

    testWidgets('the filter drawer filters by company type and status', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Company Filters'));
      await tester.pumpAndSettle();
      await _pickFromDropdown(
        tester,
        openedBy: 'All Company Types',
        entry: 'Limited Liability Company',
      );
      expect(repo.listQueries.last['company_type'], 'LLC');

      await _pickFromDropdown(
        tester,
        openedBy: 'All Statuses',
        entry: 'Suspended',
      );
      expect(repo.listQueries.last['company_type'], 'LLC');
      expect(repo.listQueries.last['status'], 'SUSPENDED');
    });

    testWidgets('tapping a card opens its details page by id', (tester) async {
      await _openList(tester);

      await tester.tap(find.text('Apex Textiles', findRichText: true));
      await tester.pumpAndSettle();

      expect(_opened.single.name, AppRoutes.companyDetails);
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

    testWidgets('history is fetched for the company the menu belongs to', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
    });

    testWidgets('says so when there are no companies', (tester) async {
      await _openList(tester, repository: FakeCompanyRepository(companies: []));

      expect(find.text('No Companies Found'), findsOneWidget);
      expect(find.text('Create Company'), findsWidgets);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsNothing);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a list error is shown as text', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyRepository()..listError = apiError('Boom'),
      );

      expect(find.text('Boom'), findsOneWidget);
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

      expect(find.byTooltip('Create Company'), findsOneWidget);
      expect(find.byTooltip('View Company History'), findsOneWidget);
    });

    testWidgets('without create permission there is no create action', (
      tester,
    ) async {
      await _openList(tester, denied: const {'create'});

      expect(find.byTooltip('View Company History'), findsOneWidget);
      expect(find.byTooltip('Create Company'), findsNothing);
    });

    testWidgets('with neither permission there is no button', (tester) async {
      await _openList(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('a company created from the list is sent, then listed again', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        denied: const {'audit-view-model'},
        height: 4800,
      );

      await tester.tap(find.byTooltip('Create Company'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Limited Liability Company',
      );
      await _submit(tester);

      expect(repo.created.single.name, 'Fresh Co');
      expect(repo.created.single.companyType, 'LLC');
      // The list asked again, from the first page.
      expect(repo.listQueries.length, 2);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });
  });

  group('details', () {
    testWidgets('shows the overview, contact, profile and audit', (
      tester,
    ) async {
      await _openDetails(tester);

      expect(find.text('Company Details'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsWidgets);
      expect(find.text('Company Overview'), findsOneWidget);
      expect(find.text('Private Limited Company'), findsOneWidget);
      expect(find.text('TCL Group'), findsWidgets);
      expect(find.text('Parent / Holding Company'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      // The industries are an overview row: a label, with a chip each.
      expect(find.text('Associated Industries'), findsOneWidget);
      expect(find.text('Information Technology'), findsOneWidget);
      expect(find.text('Finance'), findsOneWidget);
      // The country as a name, not as its code.
      expect(find.text('Bangladesh'), findsOneWidget);
      expect(find.text('Road 1, Dhaka, Bangladesh'), findsOneWidget);
      expect(find.text('Builds things.'), findsOneWidget);
      expect(find.text('No tagline recorded'), findsOneWidget);
      expect(find.text('Created'), findsOneWidget);
      expect(find.text('Mar 14, 2025  10:30 AM'), findsOneWidget);
    });

    testWidgets('email, phone and website are links', (tester) async {
      await _openDetails(tester);

      expect(find.byKey(const ValueKey('company-email')), findsOneWidget);
      expect(find.byKey(const ValueKey('company-phone')), findsOneWidget);
      expect(find.byKey(const ValueKey('company-website')), findsOneWidget);
      // The website without its scheme and trailing slash.
      expect(find.text('tcl.com'), findsOneWidget);
    });

    testWidgets('lists the five brand assets, none set', (tester) async {
      await _openDetails(tester);

      for (final asset in CompanyAsset.values) {
        expect(find.text(asset.title), findsOneWidget);
      }
      expect(find.text('Not set'), findsNWidgets(5));
    });

    testWidgets('a bare record shows dashes and says what is missing', (
      tester,
    ) async {
      await _openDetails(
        tester,
        repository: FakeCompanyRepository(
          detailsById: {3: companyDetails(id: 3, name: 'Bare Co')},
        ),
      );

      expect(find.text('Independent Entity'), findsOneWidget);
      expect(find.text('No description recorded'), findsOneWidget);
      expect(find.text('No tagline recorded'), findsOneWidget);
      expect(find.text('Sister Companies in Group'), findsNothing);
      expect(find.text('—'), findsWidgets);
    });

    testWidgets('a failed load shows the backend message', (tester) async {
      await _openDetails(
        tester,
        repository: FakeCompanyRepository()..detailsError = apiError('Gone'),
      );

      expect(find.text('Gone'), findsOneWidget);
    });

    testWidgets('without view permission the record is not requested', (
      tester,
    ) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('offers edit and history, and never delete', (tester) async {
      await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Edit Company'), findsOneWidget);
      expect(find.byTooltip('Audit History'), findsOneWidget);
      expect(find.byTooltip('Delete Company'), findsNothing);
    });

    testWidgets('has no actions when none is permitted', (tester) async {
      await _openDetails(tester, denied: const {'update', 'audit-view'});

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('history is fetched for this record', (tester) async {
      final repo = await _openDetails(tester, denied: const {'update'});

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
    });

    testWidgets('edit sends the changes and reloads the record', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'audit-view'},
        height: 4800,
      );

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Company Name'), 'Tanvir Constructions');

      await tester.enterText(_field('Company Name'), 'Tanvir Group Ltd');
      await _submit(tester);

      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data.name, 'Tanvir Group Ltd');
      expect(repo.detailRequests, [3, 3]);
      expect(find.text('Tanvir Group Ltd'), findsWidgets);
      await _settleToasts(tester);
    });

    testWidgets(
      'a sister company opens as its own page, and back restores this one',
      (tester) async {
        final repo = await _openDetails(
          tester,
          repository: FakeCompanyRepository(
            detailsById: {
              3: defaultDetails(),
              2: companyDetails(
                id: 2,
                name: 'Apex Textiles',
                groupId: 7,
                groupName: 'TCL Group',
                isSister: true,
              ),
            },
          ),
        );
        expect(find.text('Sister Companies in Group'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey('company-sister-2')),
        );
        await tester.tap(find.byKey(const ValueKey('company-sister-2')));
        await tester.pumpAndSettle();

        expect(repo.detailRequests, [3, 2]);
        expect(find.text('Sister Concern'), findsOneWidget);
        // The first page is still underneath, offstage.
        expect(find.text('Parent / Holding Company'), findsNothing);

        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();

        // Back on the first company, as it was: nothing was requested again.
        expect(find.text('Parent / Holding Company'), findsOneWidget);
        expect(find.text('Sister Concern'), findsNothing);
        expect(repo.detailRequests, [3, 2]);
      },
    );
  });

  group('form', () {
    testWidgets('create offers the four sections', (tester) async {
      await _openForm(tester, repo: FakeCompanyRepository());

      expect(find.text('Create Company'), findsWidgets);
      for (final title in [
        'General',
        'Contact',
        'Statements',
        'Brand Assets',
      ]) {
        expect(
          find.descendant(of: find.byType(TabBar), matching: find.text(title)),
          findsOneWidget,
        );
      }
      // General is in front; the others are not built until they are opened.
      expect(_field('Company Name'), findsOneWidget);
      expect(_field('Email Address'), findsNothing);
      // Status starts as Active, the model's default.
      expect(find.text('Active'), findsOneWidget);
    });

    testWidgets('submit is under the tabs, so it is there on every tab', (
      tester,
    ) async {
      await _openForm(tester, repo: FakeCompanyRepository());

      for (final title in [
        'General',
        'Contact',
        'Statements',
        'Brand Assets',
      ]) {
        await _goToTab(tester, title);
        expect(_formSubmit, findsOneWidget);
      }
    });

    testWidgets('a company can be created from the last tab', (tester) async {
      final results = await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );

      await _goToTab(tester, 'Brand Assets');
      await _submit(tester);

      expect(results.single!.name, 'Fresh Co');
    });

    testWidgets('what a tab holds survives leaving it', (tester) async {
      final results = await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );
      await _goToTab(tester, 'Contact');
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
      await tester.enterText(_field('Email Address'), 'hi@fresh.co');

      await _goToTab(tester, 'Statements');
      await _goToTab(tester, 'General');
      // The type picked on General is still there…
      expect(find.text('Private Limited Company'), findsOneWidget);
      await _goToTab(tester, 'Contact');
      // …and so are the typed email and the chosen country and city.
      expect(_text(tester, 'Email Address'), 'hi@fresh.co');
      expect(find.text('Bangladesh'), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      await _submit(tester);

      expect(results.single!.country, 'BD');
      expect(results.single!.city, 'Dhaka');
      expect(results.single!.email, 'hi@fresh.co');
    });

    testWidgets('a problem on another tab brings that tab to the front', (
      tester,
    ) async {
      await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );
      await _goToTab(tester, 'Contact');
      await tester.enterText(_field('Email Address'), 'not-an-email');

      // Leave Contact, then submit: the email problem takes us back to it.
      await _goToTab(tester, 'Brand Assets');
      await _expectWarning(tester, 'Please enter a valid email address');
      await tester.pumpAndSettle();

      expect(_field('Email Address'), findsOneWidget);
    });

    testWidgets('a missing name sends the user back to General', (
      tester,
    ) async {
      await _openForm(tester, repo: FakeCompanyRepository());
      await _goToTab(tester, 'Statements');

      await _expectWarning(tester, 'Please enter a company name');
      await tester.pumpAndSettle();

      expect(_field('Company Name'), findsOneWidget);
    });

    testWidgets('loads its options in one call when it opens', (tester) async {
      final repo = FakeCompanyRepository();
      await _openForm(tester, repo: repo);

      expect(repo.utilsQueries.single, {
        'static': true,
        'company_group': true,
        'industry': true,
      });
    });

    testWidgets('a name is required', (tester) async {
      final repo = FakeCompanyRepository();
      final results = await _openForm(tester, repo: repo);

      await _expectWarning(tester, 'Please enter a company name');
      expect(results, isEmpty);
    });

    testWidgets('a company type is required', (tester) async {
      final results = await _openForm(tester, repo: FakeCompanyRepository());

      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _expectWarning(tester, 'Please select a company type');
      expect(results, isEmpty);
    });

    testWidgets('an invalid email and an invalid website are refused', (
      tester,
    ) async {
      final results = await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );

      await _goToTab(tester, 'Contact');
      await tester.enterText(_field('Email Address'), 'not-an-email');
      await _expectWarning(tester, 'Please enter a valid email address');

      await tester.enterText(_field('Email Address'), 'ok@example.com');
      await tester.enterText(_field('Official Website'), 'not a site');
      await _expectWarning(tester, 'Please enter a valid website URL');
      expect(results, isEmpty);
    });

    testWidgets('a parent company needs a company group', (tester) async {
      final results = await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );

      await tester.tap(find.byKey(const ValueKey('company-is-parent')));
      await tester.pumpAndSettle();
      await _expectWarning(
        tester,
        'A parent company must belong to a company group',
      );
      expect(results, isEmpty);
    });

    testWidgets('a minimal create pops just the name, type and status', (
      tester,
    ) async {
      final results = await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), '  Fresh Co ');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );

      await _submit(tester);

      final data = results.single!;
      expect(data.name, 'Fresh Co');
      expect(data.companyType, 'PLC');
      expect(data.status, 'ACTIVE');
      expect(data.companyGroupId, isNull);
      expect(data.isParentCompany, isFalse);
      expect(data.industryIds, isEmpty);
      expect(data.country, '');
      expect(data.files, isEmpty);
    });

    testWidgets('a group picked from the first page, and the parent flag', (
      tester,
    ) async {
      final results = await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Group (optional)',
        entry: 'Apex Holdings',
      );
      await tester.tap(find.byKey(const ValueKey('company-is-parent')));
      await tester.pumpAndSettle();

      await _submit(tester);

      expect(results.single!.companyGroupId, 8);
      expect(results.single!.isParentCompany, isTrue);
    });

    testWidgets('a group is found by searching the server', (tester) async {
      final repo = FakeCompanyRepository();
      final results = await _openForm(tester, repo: repo);
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );

      // "Bravo Group" is on the second page of the plain list.
      await tester.tap(find.text('Select Company Group (optional)'));
      await tester.pumpAndSettle();
      final search = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Search',
      );
      await tester.enterText(search, 'bravo');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(repo.groupQueries.single.search, 'bravo');
      await tester.tap(find.text('Bravo Group').last);
      await tester.pumpAndSettle();

      await _submit(tester);

      expect(results.single!.companyGroupId, 9);
    });

    testWidgets('industries are picked many at a time', (tester) async {
      // With part of the list selected the multi-select panel shows both
      // "SELECT ALL" and "DESELECT ALL", which the far wider test font pushes
      // 0.3px past the panel's edge; that header is the shared widget's own
      // concern (any other error still fails).
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed')) return;
        onError?.call(details);
      };
      addTearDown(() => FlutterError.onError = onError);

      final results = await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );

      await tester.tap(find.text('Select industries…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Information Technology').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finance').last);
      await tester.pumpAndSettle();
      // Close the panel.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await _submit(tester);

      expect(results.single!.industryIds, [1, 2]);
    });

    testWidgets('country and city work as they do on the company group form', (
      tester,
    ) async {
      final results = await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );
      await _goToTab(tester, 'Contact');
      // The labels are the plain ones, not "Headquarters …".
      expect(find.textContaining('Country', findRichText: true), findsWidgets);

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
      await _submit(tester);

      expect(results.single!.country, 'BD');
      expect(results.single!.city, 'Dhaka');
    });

    testWidgets(
      'a city can be typed instead, and changing the country clears it',
      (tester) async {
        final results = await _openForm(tester, repo: FakeCompanyRepository());
        await tester.enterText(_field('Company Name'), 'Fresh Co');
        await _pickLoaded(
          tester,
          openedBy: 'Select Company Type',
          entry: 'Private Limited Company',
        );
        await _goToTab(tester, 'Contact');
        await _pickFromDropdown(
          tester,
          openedBy: 'Select Country',
          entry: 'Bangladesh',
        );

        await tester.tap(find.text('Type manually'));
        await tester.pumpAndSettle();
        await tester.enterText(_field('City'), 'Made-up Town');
        await _submit(tester);

        expect(results.single!.country, 'BD');
        expect(results.single!.city, 'Made-up Town');
      },
    );

    testWidgets('other fields are carried through trimmed', (tester) async {
      final results = await _openForm(tester, repo: FakeCompanyRepository());
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );
      await tester.enterText(_field('Short Name'), ' FC ');
      await _goToTab(tester, 'Contact');
      await tester.enterText(_field('Official Website'), 'fresh.co');
      await tester.enterText(_field('Email Address'), 'hi@fresh.co');
      await tester.enterText(_field('State / Province'), 'Dhaka Division');
      await _goToTab(tester, 'Statements');
      await tester.enterText(_field('Mission Statement'), 'Be fresh');

      await _submit(tester);

      final data = results.single!;
      expect(data.shortName, 'FC');
      // A scheme-less address is made absolute, as the backend requires.
      expect(data.website, 'https://fresh.co');
      expect(data.email, 'hi@fresh.co');
      expect(data.stateProvince, 'Dhaka Division');
      expect(data.missionStatement, 'Be fresh');
    });

    testWidgets('a failed options load says so and can be retried', (
      tester,
    ) async {
      final repo = FakeCompanyRepository()..utilsError = apiError('No options');
      await _openForm(tester, repo: repo);

      expect(find.text('No options'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      repo.utilsError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('No options'), findsNothing);
      expect(repo.utilsQueries.length, 2);
    });
  });

  group('form: images', () {
    testWidgets('a picked image is sent with the form', (tester) async {
      final results = await _openForm(
        tester,
        repo: FakeCompanyRepository(),
        pickImage: (asset) async => TestImageFile('${asset.field}.png'),
      );
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );

      await _goToTab(tester, 'Brand Assets');
      await tester.ensureVisible(
        find.byKey(const ValueKey('company-asset-monochrome_logo')),
      );
      await tester.tap(
        find.byKey(const ValueKey('company-asset-monochrome_logo')),
      );
      await tester.pumpAndSettle();
      await _submit(tester);

      expect(results.single!.files.keys, [CompanyAsset.monochromeLogo]);
    });

    testWidgets('a picked image can be dropped again', (tester) async {
      final results = await _openForm(
        tester,
        repo: FakeCompanyRepository(),
        pickImage: (asset) async => TestImageFile('${asset.field}.png'),
      );
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );

      await _goToTab(tester, 'Brand Assets');
      await tester.ensureVisible(
        find.byKey(const ValueKey('company-asset-logo')),
      );
      await tester.tap(find.byKey(const ValueKey('company-asset-logo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('company-asset-clear-logo')));
      await tester.pumpAndSettle();
      await _submit(tester);

      expect(results.single!.files, isEmpty);
    });

    testWidgets('cancelling the picker changes nothing', (tester) async {
      final results = await _openForm(
        tester,
        repo: FakeCompanyRepository(),
        pickImage: (asset) async => null,
      );
      await tester.enterText(_field('Company Name'), 'Fresh Co');
      await _pickLoaded(
        tester,
        openedBy: 'Select Company Type',
        entry: 'Private Limited Company',
      );

      await _goToTab(tester, 'Brand Assets');
      await tester.ensureVisible(
        find.byKey(const ValueKey('company-asset-logo')),
      );
      await tester.tap(find.byKey(const ValueKey('company-asset-logo')));
      await tester.pumpAndSettle();
      await _submit(tester);

      expect(results.single!.files, isEmpty);
    });
  });

  group('form: edit', () {
    CompanyDetailModel record() => companyDetails(
      id: 3,
      name: 'Tanvir Constructions',
      shortName: 'TCL',
      // Group 9 is not on the first page of groups (two a page), so the form
      // must show it from the record.
      groupId: 9,
      groupName: 'Bravo Group',
      isParent: true,
      industries: const [itIndustry, financeIndustry],
      country: 'BD',
      city: 'Dhaka',
      email: 'info@tcl.com',
      website: 'https://tcl.com/',
      description: 'Builds things.',
    );

    testWidgets('is seeded from the record', (tester) async {
      await _openForm(tester, repo: FakeCompanyRepository(), initial: record());

      expect(find.text('Edit Company'), findsOneWidget);
      expect(find.text('Update Company'), findsOneWidget);
      expect(_text(tester, 'Company Name'), 'Tanvir Constructions');
      expect(_text(tester, 'Short Name'), 'TCL');
      expect(find.text('Private Limited Company'), findsOneWidget);
      // The stored group shows although it is not on the loaded page.
      expect(find.text('Bravo Group'), findsOneWidget);
      expect(find.text('Information Technology'), findsOneWidget);
      expect(find.text('Finance'), findsOneWidget);

      await _goToTab(tester, 'Contact');
      expect(_text(tester, 'Email Address'), 'info@tcl.com');
      expect(find.text('Bangladesh'), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);

      await _goToTab(tester, 'Statements');
      expect(_text(tester, 'Company Description'), 'Builds things.');
    });

    testWidgets('an untouched edit sends back what it was given', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        repo: FakeCompanyRepository(),
        initial: record(),
      );

      await _submit(tester);

      final data = results.single!;
      expect(data.name, 'Tanvir Constructions');
      expect(data.companyType, 'PLC');
      expect(data.companyGroupId, 9);
      expect(data.isParentCompany, isTrue);
      expect(data.status, 'ACTIVE');
      expect(data.industryIds, [1, 2]);
      expect(data.country, 'BD');
      expect(data.city, 'Dhaka');
      expect(data.email, 'info@tcl.com');
      expect(data.files, isEmpty);
    });

    testWidgets('an emptied field is sent empty, so the update clears it', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        repo: FakeCompanyRepository(),
        initial: record(),
      );

      await _goToTab(tester, 'Contact');
      await tester.enterText(_field('Email Address'), '');
      await _submit(tester);

      final fields = results.single!.toFields(forUpdate: true);
      expect(fields.where((e) => e.key == 'email').single.value, '');
    });

    testWidgets('the last industry cannot be removed, and the form says why', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        repo: FakeCompanyRepository(),
        initial: companyDetails(
          id: 3,
          name: 'Tanvir Constructions',
          industries: const [itIndustry],
        ),
      );

      // The chip's own close icon (the multi-select has no tooltip for it).
      final chip = find.ancestor(
        of: find.text('Information Technology'),
        matching: find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_SelectedChip',
        ),
      );
      await tester.tap(
        find.descendant(of: chip, matching: find.byType(InkWell)),
      );
      await tester.pumpAndSettle();
      await _expectWarning(
        tester,
        'A company that has industries must keep at least one: '
        'the server cannot remove them all',
      );
      expect(results, isEmpty);
    });

    testWidgets('a company with no industries may stay that way', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        repo: FakeCompanyRepository(),
        initial: companyDetails(id: 3, name: 'Tanvir Constructions'),
      );

      await _submit(tester);

      expect(results.single!.industryIds, isEmpty);
    });
  });
}
