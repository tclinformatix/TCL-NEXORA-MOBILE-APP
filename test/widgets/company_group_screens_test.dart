import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_group_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_group_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_group_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/businessAndCompany/company_group_details_screen.dart';
import 'package:nexora/screens/businessAndCompany/company_group_screen.dart';
import 'package:nexora/screens/businessAndCompany/modals/company_group_modals.dart';
import 'package:nexora/utils/geo_data.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_group_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

/// The countries the tests pick or seed, loaded up front: asset reads are real
/// I/O, which a widget test's fake clock would never complete on its own.
Future<GeoData> _geo(WidgetTester tester) async {
  final geo = GeoData();
  await tester.runAsync(() async {
    await geo.countries();
    for (final code in ['BD', 'GB', 'AQ']) {
      await geo.citiesOf(code);
    }
  });
  return geo;
}

Widget _app({
  required FakeCompanyGroupRepository repo,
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
      ChangeNotifierProvider(
        create: (_) => CompanyGroupProvider(repository: repo, geo: geo),
      ),
      ChangeNotifierProvider(
        create: (_) => CompanyGroupDetailsProvider(repository: repo, geo: geo),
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

Future<FakeCompanyGroupRepository> _openList(
  WidgetTester tester, {
  FakeCompanyGroupRepository? repository,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _opened.clear();

  final repo = repository ?? FakeCompanyGroupRepository();
  final geo = await _geo(tester);
  await tester.pumpWidget(
    _app(
      repo: repo,
      geo: geo,
      denied: denied,
      home: const CompanyGroupScreen(),
      onGenerateRoute: _recordRoute,
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and
/// the pop after a delete have somewhere to go.
Future<FakeCompanyGroupRepository> _openDetails(
  WidgetTester tester, {
  FakeCompanyGroupRepository? repository,
  Set<String> denied = const {},
  int id = 3,
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  _opened.clear();
  final repo = repository ?? FakeCompanyGroupRepository();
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
      builder: (_) => CompanyGroupDetailsScreen(companyGroupId: id),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Opens [CompanyGroupFormModal] in a bottom sheet over a button, and collects
/// what it pops.
Future<List<CompanyGroupFormData?>> _openForm(
  WidgetTester tester, {
  CompanyGroupDetailModel? initial,
  GeoData? geo,
  Future<PlatformFile?> Function(CompanyGroupAsset asset)? pickImage,
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final results = <CompanyGroupFormData?>[];
  final geoData = geo ?? await _geo(tester);
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                results.add(
                  await showModalBottomSheet<CompanyGroupFormData>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    requestFocus: false,
                    builder: (_) => CompanyGroupFormModal(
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

/// Opens the menu of the card showing [name] and picks [entry].
Future<void> _pickFromMenu(
  WidgetTester tester,
  String name,
  String entry,
) async {
  final card = find.ancestor(
    of: find.text(name),
    matching: find.byType(CompanyGroupListCard),
  );
  await tester.tap(
    find.descendant(
      of: card,
      matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

final _formSubmit = find.descendant(
  of: find.byType(CompanyGroupFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

/// Picks [entry] from the open dropdown panel by typing it into the panel's
/// search box (the lists are long, so scrolling to it would be luck).
Future<void> _pickFromDropdown(
  WidgetTester tester, {
  required String openedBy,
  required String entry,
}) async {
  await tester.tap(find.text(openedBy));
  await tester.pumpAndSettle();
  // The panel's own search box is the only field with this hint.
  final search = find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.hintText == 'Search',
  );
  await tester.enterText(search, entry);
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry).last);
  await tester.pumpAndSettle();
}

void main() {
  group('list', () {
    testWidgets('shows each group with where it is and how big it is', (
      tester,
    ) async {
      await _openList(tester);

      expect(find.text('Company Group'), findsOneWidget);
      expect(find.text('TCL Group'), findsOneWidget);
      expect(find.text('Apex Holdings'), findsOneWidget);
      expect(find.text('Bare Group'), findsOneWidget);
      // City and the country's name, not its code.
      expect(find.text('Dhaka, Bangladesh'), findsOneWidget);
      expect(find.text('United Kingdom'), findsOneWidget);
      expect(find.text('tclgroup.com'), findsOneWidget);
      expect(find.text('2 companies'), findsOneWidget);
      expect(find.text('1 company'), findsOneWidget);
      // A group with no companies shows no count at all.
      expect(find.text('0 companies'), findsNothing);
      expect(find.text('Created Mar 14, 2025'), findsNWidgets(3));
    });

    testWidgets('asks for the first page with no search', (tester) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['search'], isNull);
      expect(query['page_size'], 30);
    });

    testWidgets('has no filter control, only the search box', (tester) async {
      await _openList(tester);

      expect(find.byTooltip('Company Group Filters'), findsNothing);
      expect(find.byIcon(Icons.filter_alt_rounded), findsNothing);
      expect(find.text('Search by group name or website...'), findsOneWidget);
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

    testWidgets('tapping a card opens its details page by id', (tester) async {
      await _openList(tester);

      await tester.tap(find.text('Apex Holdings'));
      await tester.pumpAndSettle();

      expect(_opened.single.name, AppRoutes.companyGroupDetails);
      expect(_opened.single.arguments, 2);
    });

    testWidgets('the card menu does not also open the details', (tester) async {
      await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(_opened, isEmpty);
    });

    testWidgets('says so when there are no groups', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyGroupRepository(groups: []),
      );

      expect(find.text('No Company Groups Found'), findsOneWidget);
      expect(find.text('Create Company Group'), findsWidgets);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('TCL Group'), findsNothing);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a list error is shown as text', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyGroupRepository()..listError = apiError('Boom'),
      );

      expect(find.text('Boom'), findsOneWidget);
    });
  });

  group('card menu', () {
    testWidgets('offers delete and history, never edit', (tester) async {
      await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('keeps only the actions that are permitted', (tester) async {
      await _openList(tester, denied: const {'audit-view'});

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('View History'), findsNothing);
    });

    testWidgets('is absent when neither is permitted', (tester) async {
      await _openList(tester, denied: const {'delete', 'audit-view'});

      expect(_menuButtons, findsNothing);
    });

    testWidgets('View History asks for that record\'s trail', (tester) async {
      final repo = await _openList(tester);

      await _pickFromMenu(tester, 'Apex Holdings', 'View History');

      expect(repo.historyRequests, [2]);
      expect(find.text('Company Group History'), findsOneWidget);
    });
  });

  group('delete', () {
    testWidgets('confirms, deletes and reloads', (tester) async {
      final repo = await _openList(tester);

      await _pickFromMenu(tester, 'TCL Group', 'Delete');
      expect(find.text('Delete Company Group'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [3]);
      expect(find.text('TCL Group'), findsNothing);
      expect(find.text('Apex Holdings'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the group', (tester) async {
      final repo = await _openList(tester);
      repo.mutationError = apiError('It still has a company.');

      await _pickFromMenu(tester, 'TCL Group', 'Delete');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.text('TCL Group'), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('create', () {
    // Only create is permitted among the FAB's actions, so it is a plain FAB.
    const onlyCreate = {'audit-view-model'};

    testWidgets('sends the typed group, country code and city', (tester) async {
      final repo = await _openList(tester, denied: onlyCreate);

      await tester.tap(find.byTooltip('Create Company Group'));
      await tester.pumpAndSettle();
      expect(find.byType(CompanyGroupFormModal), findsOneWidget);

      await tester.enterText(_field('Company Group Name'), '  New Holdings ');
      await tester.enterText(_field('Website'), 'newholdings.com');
      await tester.enterText(_field('Description'), '  A holding. ');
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
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      final sent = repo.created.single;
      expect(sent.name, 'New Holdings');
      expect(sent.website, 'https://newholdings.com');
      expect(sent.description, 'A holding.');
      expect(sent.headquartersCountry, 'BD');
      expect(sent.headquartersCity, 'Dhaka');
      expect(sent.foundedDate, isNull);
      expect(sent.files, isEmpty);
      expect(find.byType(CompanyGroupFormModal), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a missing name stays in the form', (tester) async {
      final repo = await _openList(tester, denied: onlyCreate);

      await tester.tap(find.byTooltip('Create Company Group'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await _showToast(tester);

      expect(find.text('Please enter a company group name'), findsOneWidget);
      expect(find.byType(CompanyGroupFormModal), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('is not offered without the create permission', (tester) async {
      await _openList(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byTooltip('Create Company Group'), findsNothing);
    });

    testWidgets('the model history is offered with its permission', (
      tester,
    ) async {
      await _openList(tester, denied: const {'create'});

      expect(find.byTooltip('View Company Group History'), findsOneWidget);
    });
  });

  group('form', () {
    testWidgets('a create asks for the name, with every other field optional', (
      tester,
    ) async {
      final results = await _openForm(tester);

      expect(find.text('Create Company Group'), findsWidgets);
      await tester.enterText(_field('Company Group Name'), 'Solo');
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      final data = results.single!;
      expect(data.toFields(forUpdate: false), {'name': 'Solo'});
    });

    testWidgets('a website that is not an address stays in the form', (
      tester,
    ) async {
      final results = await _openForm(tester);

      await tester.enterText(_field('Company Group Name'), 'Solo');
      await tester.enterText(_field('Website'), 'not a url');
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await _showToast(tester);

      expect(find.text('Please enter a valid website URL'), findsOneWidget);
      expect(results, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('city is typed until a country with cities is chosen', (
      tester,
    ) async {
      await _openForm(tester);

      expect(
        find.text('Select a country first, or type a city'),
        findsOneWidget,
      );
      expect(find.text('Type manually'), findsNothing);
    });

    testWidgets('picking a country offers its cities, and a manual switch', (
      tester,
    ) async {
      await _openForm(tester);

      await _pickFromDropdown(
        tester,
        openedBy: 'Select Country',
        entry: 'Bangladesh',
      );

      expect(find.text('Select or search city'), findsOneWidget);
      expect(find.text('Type manually'), findsOneWidget);

      await tester.tap(find.text('Type manually'));
      await tester.pumpAndSettle();

      expect(_field('Headquarters City'), findsOneWidget);
      expect(find.text('Select from list'), findsOneWidget);

      await tester.tap(find.text('Select from list'));
      await tester.pumpAndSettle();

      expect(find.text('Select or search city'), findsOneWidget);
    });

    testWidgets('a typed city not in the list is kept', (tester) async {
      final results = await _openForm(tester);

      await tester.enterText(_field('Company Group Name'), 'Solo');
      await _pickFromDropdown(
        tester,
        openedBy: 'Select Country',
        entry: 'Bangladesh',
      );
      await tester.tap(find.text('Type manually'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Headquarters City'), '  Made-up Town ');
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(results.single!.headquartersCountry, 'BD');
      expect(results.single!.headquartersCity, 'Made-up Town');
    });

    testWidgets('changing the country clears the city', (tester) async {
      final results = await _openForm(tester);

      await tester.enterText(_field('Company Group Name'), 'Solo');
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
      await _pickFromDropdown(
        tester,
        openedBy: 'Bangladesh',
        entry: 'United Kingdom',
      );

      // The old city is gone and the new country's list is offered.
      expect(find.text('Dhaka'), findsNothing);
      expect(find.text('Select or search city'), findsOneWidget);
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(results.single!.headquartersCountry, 'GB');
      expect(results.single!.headquartersCity, '');
    });

    testWidgets('a country with no cities falls back to typing the city', (
      tester,
    ) async {
      final results = await _openForm(tester);

      await tester.enterText(_field('Company Group Name'), 'Polar');
      await _pickFromDropdown(
        tester,
        openedBy: 'Select Country',
        entry: 'Antarctica',
      );

      expect(_field('Headquarters City'), findsOneWidget);
      expect(find.text('Type manually'), findsNothing);
      await tester.enterText(_field('Headquarters City'), 'McMurdo');
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(results.single!.headquartersCountry, 'AQ');
      expect(results.single!.headquartersCity, 'McMurdo');
    });

    testWidgets('the country can be cleared again', (tester) async {
      final results = await _openForm(
        tester,
        initial: companyGroupDetails(id: 3, country: 'BD', city: 'Dhaka'),
      );

      // The country's own "Clear" comes first; the city has one too.
      await tester.tap(find.byTooltip('Clear').first);
      await tester.pumpAndSettle();

      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(results.single!.headquartersCountry, '');
      expect(results.single!.headquartersCity, '');
    });

    testWidgets('an unreadable country list is reported, not fatal', (
      tester,
    ) async {
      final geo = GeoData(
        bundle: FailingAssetBundle(fallback: rootBundle, failures: 100),
      );
      final results = await _openForm(tester, geo: geo);

      expect(
        find.text('The country list could not be loaded.'),
        findsOneWidget,
      );
      // Everything else still works, the city being typed.
      await tester.enterText(_field('Company Group Name'), 'Offline');
      await tester.enterText(_field('Headquarters City'), 'Dhaka');
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(results.single!.headquartersCountry, '');
      expect(results.single!.headquartersCity, 'Dhaka');
    });

    testWidgets('founded date can be picked and cleared', (tester) async {
      final results = await _openForm(
        tester,
        initial: companyGroupDetails(id: 3, foundedDate: DateTime(2018, 4, 2)),
      );

      expect(_text(tester, 'Founded Date'), 'Apr 02, 2018');
      await tester.tap(find.byTooltip('Clear date'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Founded Date'), '');

      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(results.single!.foundedDate, isNull);
      expect(results.single!.toFields(forUpdate: true)['founded_date'], '');
    });

    testWidgets('a picked image is sent with the form', (tester) async {
      final results = await _openForm(
        tester,
        pickImage: (asset) async => TestImageFile('${asset.field}.png'),
      );

      await tester.enterText(_field('Company Group Name'), 'Branded');
      await tester.ensureVisible(
        find.byKey(const ValueKey('company-group-asset-logo')),
      );
      await tester.tap(find.byKey(const ValueKey('company-group-asset-logo')));
      await tester.pumpAndSettle();

      expect(find.text('logo.png'), findsOneWidget);
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      final files = results.single!.files;
      expect(files.keys, [CompanyGroupAsset.logo]);
      expect(files[CompanyGroupAsset.logo]!.name, 'logo.png');
    });

    testWidgets('a picked image can be dropped again', (tester) async {
      final results = await _openForm(
        tester,
        pickImage: (asset) async => TestImageFile('${asset.field}.png'),
      );

      await tester.enterText(_field('Company Group Name'), 'Branded');
      await tester.ensureVisible(
        find.byKey(const ValueKey('company-group-asset-favicon')),
      );
      await tester.tap(
        find.byKey(const ValueKey('company-group-asset-favicon')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('company-group-asset-clear-favicon')),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(results.single!.files, isEmpty);
    });

    testWidgets('cancelling the picker changes nothing', (tester) async {
      final results = await _openForm(tester, pickImage: (_) async => null);

      await tester.enterText(_field('Company Group Name'), 'Branded');
      await tester.ensureVisible(
        find.byKey(const ValueKey('company-group-asset-logo')),
      );
      await tester.tap(find.byKey(const ValueKey('company-group-asset-logo')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle();

      expect(results.single!.files, isEmpty);
    });

    group('edit', () {
      final seeded = companyGroupDetails(
        id: 3,
        name: 'TCL Group',
        description: 'Holding group',
        website: 'https://tclgroup.com',
        foundedDate: DateTime(2018, 4, 2),
        country: 'BD',
        city: 'Dhaka',
      );

      testWidgets('is seeded from the record', (tester) async {
        await _openForm(tester, initial: seeded);

        expect(find.text('Edit Company Group'), findsOneWidget);
        expect(_text(tester, 'Company Group Name'), 'TCL Group');
        expect(_text(tester, 'Website'), 'https://tclgroup.com');
        expect(_text(tester, 'Description'), 'Holding group');
        expect(_text(tester, 'Founded Date'), 'Apr 02, 2018');
        expect(find.text('Bangladesh'), findsOneWidget);
        expect(find.text('Dhaka'), findsOneWidget);
      });

      testWidgets('an update sends every field and no untouched image', (
        tester,
      ) async {
        final results = await _openForm(tester, initial: seeded);

        await tester.enterText(_field('Company Group Name'), 'TCL Holdings');
        await tester.ensureVisible(_formSubmit);
        await tester.tap(_formSubmit);
        await tester.pumpAndSettle();

        final data = results.single!;
        expect(data.toFields(forUpdate: true), {
          'name': 'TCL Holdings',
          'description': 'Holding group',
          'website': 'https://tclgroup.com',
          'founded_date': '2018-04-02',
          'headquarters_country': 'BD',
          'headquarters_city': 'Dhaka',
        });
        expect(data.files, isEmpty);
      });

      testWidgets('an emptied field is sent empty so it is cleared', (
        tester,
      ) async {
        final results = await _openForm(tester, initial: seeded);

        await tester.enterText(_field('Website'), '');
        await tester.enterText(_field('Description'), '');
        await tester.ensureVisible(_formSubmit);
        await tester.tap(_formSubmit);
        await tester.pumpAndSettle();

        final fields = results.single!.toFields(forUpdate: true);
        expect(fields['website'], '');
        expect(fields['description'], '');
      });

      testWidgets('a stored city the list lacks is kept and shown', (
        tester,
      ) async {
        final results = await _openForm(
          tester,
          initial: companyGroupDetails(
            id: 3,
            country: 'BD',
            city: 'Gulshan Avenue',
          ),
        );

        expect(find.text('Gulshan Avenue'), findsOneWidget);
        await tester.ensureVisible(_formSubmit);
        await tester.tap(_formSubmit);
        await tester.pumpAndSettle();

        expect(results.single!.headquartersCity, 'Gulshan Avenue');
      });

      testWidgets('a stored country the dataset lacks is kept and shown', (
        tester,
      ) async {
        final results = await _openForm(
          tester,
          initial: companyGroupDetails(id: 3, country: 'ZZ', city: 'Nowhere'),
        );

        // Shown as the code it was stored with, never silently dropped.
        expect(find.text('ZZ'), findsOneWidget);
        await tester.ensureVisible(_formSubmit);
        await tester.tap(_formSubmit);
        await tester.pumpAndSettle();

        expect(results.single!.headquartersCountry, 'ZZ');
        expect(results.single!.headquartersCity, 'Nowhere');
      });

      testWidgets('a lower-case stored country is read as its code', (
        tester,
      ) async {
        final results = await _openForm(
          tester,
          initial: companyGroupDetails(id: 3, country: 'bd'),
        );

        expect(find.text('Bangladesh'), findsOneWidget);
        await tester.ensureVisible(_formSubmit);
        await tester.tap(_formSubmit);
        await tester.pumpAndSettle();

        expect(results.single!.headquartersCountry, 'BD');
      });
    });
  });

  group('details', () {
    testWidgets('shows the overview, description, companies and audit', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      expect(repo.detailRequests, [3]);
      expect(find.text('Company Group Details'), findsOneWidget);
      expect(find.text('Company Group Overview'), findsOneWidget);
      expect(find.text('TCL Group'), findsWidgets);
      expect(find.text('Dhaka, Bangladesh'), findsOneWidget);
      expect(find.text('Apr 02, 2018'), findsOneWidget);
      expect(find.text('tclgroup.com'), findsOneWidget);
      expect(find.text('A diversified holding group.'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Tanvir Textiles'), findsOneWidget);
      expect(find.text('Mar 14, 2025  10:30 AM'), findsOneWidget);
      expect(find.text('Apr 02, 2025  09:05 AM'), findsOneWidget);
    });

    testWidgets('an affiliated company opens its own page by id', (
      tester,
    ) async {
      await _openDetails(tester);

      await tester.tap(find.byKey(const ValueKey('company-group-company-11')));
      await tester.pumpAndSettle();

      expect(_opened.single.name, AppRoutes.companyDetails);
      expect(_opened.single.arguments, 11);
    });

    testWidgets('lists the four brand assets, none set', (tester) async {
      await _openDetails(tester);

      expect(find.text('Brand & Logo Assets'), findsOneWidget);
      for (final title in [
        'Main Logo',
        'Banner Logo',
        'Small Icon',
        'Favicon',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('Not set'), findsNWidgets(4));
    });

    testWidgets('a bare record shows dashes and says what is missing', (
      tester,
    ) async {
      final repo = FakeCompanyGroupRepository(
        details: companyGroupDetails(id: 1, name: 'Bare Group'),
      );
      await _openDetails(tester, repository: repo, id: 1);

      expect(find.text('No description provided.'), findsOneWidget);
      expect(
        find.text(
          'No affiliated companies associated with this company group.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('company-group-website')), findsNothing);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      final repo = FakeCompanyGroupRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      await _openDetails(tester, repository: repo);

      expect(find.text('Not found'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('without view permission the record is not requested', (
      tester,
    ) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('offers edit, delete and history when all are permitted', (
      tester,
    ) async {
      await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Edit Company Group'), findsOneWidget);
      expect(find.byTooltip('Delete Company Group'), findsOneWidget);
      expect(find.byTooltip('Audit History'), findsOneWidget);
    });

    testWidgets('has no actions when none is permitted', (tester) async {
      await _openDetails(
        tester,
        denied: const {'update', 'delete', 'audit-view'},
      );

      expect(find.text('Company Group Overview'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('edit sends the changes and reloads the record', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Edit Company Group'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Company Group Name'), 'TCL Group');
      await tester.enterText(_field('Company Group Name'), 'TCL Holdings');
      await tester.ensureVisible(_formSubmit);
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data.name, 'TCL Holdings');
      expect(repo.updated.single.data.headquartersCountry, 'BD');
      expect(repo.detailRequests, [3, 3]);
      expect(find.text('TCL Holdings'), findsWidgets);
      // The list is refreshed too, since the two providers share no state.
      expect(repo.listQueries, isNotEmpty);
      await _settleToasts(tester);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Company Group'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Company Group'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [3]);
      expect(find.byType(CompanyGroupDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the page', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );
      repo.mutationError = apiError('It still has companies.');

      await tester.tap(find.byTooltip('Delete Company Group'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.byType(CompanyGroupDetailsScreen), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('history is fetched for this record', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'delete'},
      );

      await tester.tap(find.byTooltip('Audit History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
      expect(find.text('Company Group History'), findsOneWidget);
    });
  });
}
