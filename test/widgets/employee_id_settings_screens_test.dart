import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/employee_id_settings_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/employee_id_settings_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/employee_id_settings_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/businessCompanyRepositories/employee_id_settings_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/businessAndCompany/employee_id_settings_details_screen.dart';
import 'package:nexora/screens/businessAndCompany/employee_id_settings_screen.dart';
import 'package:nexora/screens/businessAndCompany/modals/employee_id_settings_modals.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/employee_id_settings_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

Widget _app({
  required FakeEmployeeIdSettingsRepository repo,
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
      Provider<EmployeeIdSettingsRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => EmployeeIdSettingsProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => EmployeeIdSettingsDetailsProvider(repository: repo),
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

Future<FakeEmployeeIdSettingsRepository> _openList(
  WidgetTester tester, {
  FakeEmployeeIdSettingsRepository? repository,
  Set<String> denied = const {},
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeEmployeeIdSettingsRepository();
  await tester.pumpWidget(
    _app(
      repo: repo,
      denied: denied,
      home: const EmployeeIdSettingsScreen(),
      onGenerateRoute: _recordRoute,
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeEmployeeIdSettingsRepository> _openDetails(
  WidgetTester tester, {
  FakeEmployeeIdSettingsRepository? repository,
  Set<String> denied = const {},
  int id = 5,
  double height = 3200,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeEmployeeIdSettingsRepository();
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
      builder: (_) => EmployeeIdSettingsDetailsScreen(settingsId: id),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Opens [EmployeeIdSettingsFormModal] in a bottom sheet over a button, and
/// collects what it pops.
Future<List<EmployeeIdSettingsFormData?>> _openForm(
  WidgetTester tester, {
  EmployeeIdSettingsDetailModel? initial,
  List<EmployeeIdCompany> companies = defaultIdCompanies,
  List<EmployeeIdChoice> idFormats = defaultIdFormats,
  List<EmployeeIdChoice> paddingTypes = defaultPaddingTypes,
  List<EmployeeIdChoice> caseFormats = defaultCaseFormats,
  int? preselectedCompanyId,
}) async {
  _tall(tester, height: 3200);

  final results = <EmployeeIdSettingsFormData?>[];
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                results.add(
                  await showModalBottomSheet<EmployeeIdSettingsFormData>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    requestFocus: false,
                    builder: (_) => EmployeeIdSettingsFormModal(
                      initial: initial,
                      companies: companies,
                      idFormats: idFormats,
                      paddingTypes: paddingTypes,
                      caseFormats: caseFormats,
                      preselectedCompanyId: preselectedCompanyId,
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
final _submitButton = find.byKey(const ValueKey('employee-id-submit'));

/// The sample ID the form (or a tool) is showing.
String _shownId(WidgetTester tester) => tester
    .widget<SelectableText>(find.byKey(const ValueKey('employee-id-value')))
    .data!;

Future<void> _submit(WidgetTester tester) async {
  await tester.ensureVisible(_submitButton);
  await tester.tap(_submitButton);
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

bool _rich(String text) =>
    find.textContaining(text, findRichText: true).evaluate().isNotEmpty;

Future<void> _openCardMenu(WidgetTester tester, String item) async {
  await tester.tap(_menuButtons.first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

void main() {
  group('list', () {
    testWidgets('shows the company\'s settings with chips and a panel', (
      tester,
    ) async {
      await _openList(tester);

      // Case style and status are one chip each.
      expect(find.text('UPPERCASE'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      // Each prefix in use is its own chip, under the name.
      expect(_rich('Prefixes:'), isTrue);
      expect(
        find.descendant(
          of: find.byType(EmployeeIdSettingsListCard),
          matching: find.byType(OutlinedChip),
        ),
        findsNWidgets(2),
      );
      expect(find.text('Company'), findsOneWidget);
      expect(find.text('Location'), findsOneWidget);
      expect(find.text('Department'), findsNothing);
      // The name, with the company's short name after it.
      expect(
        find.text('Tanvir Constructions [TCL]', findRichText: true),
        findsOneWidget,
      );
      // The panel under the header is "Title: value" rich text.
      expect(_rich('Format: Company + Location + Number'), isTrue);
      expect(_rich('Sample ID: TCL1010001'), isTrue);
      expect(_rich('Company prefix: TCL'), isTrue);
      expect(_rich('Number: 4 digits, Zero Padding, from #1'), isTrue);
      expect(_rich('Created: Mar 14, 2025'), isTrue);
    });

    testWidgets('a number-only, inactive record reads as such', (tester) async {
      await _openList(
        tester,
        repository: FakeEmployeeIdSettingsRepository(
          settingsByCompany: {
            1: [apexSettings()],
          },
        ),
      );

      expect(find.text('None'), findsOneWidget);
      expect(find.text('lowercase'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(_rich('Number: 6 digits, No Padding, from #100'), isTrue);
      expect(_rich('Company prefix:'), isFalse);
    });

    testWidgets('asks for the first company\'s first page, unfiltered', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 1);
      expect(query['search'], isNull);
      expect(query['id_format'], isNull);
      expect(query['is_active'], isNull);
      expect(query['page_size'], 20);
      expect(
        find.text('Search by company, format, case, separator...'),
        findsOneWidget,
      );
    });

    testWidgets('searching waits for a pause in typing, then asks', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.enterText(find.byType(TextField).first, 'nothing like it');
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.listQueries.length, 1);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'nothing like it');
      expect(find.text('No Results Found'), findsOneWidget);
      expect(find.text('Create Employee ID Settings'), findsNothing);
    });

    testWidgets('the filter drawer filters by status', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Employee ID Settings Filters'));
      await tester.pumpAndSettle();
      await _pickLoaded(tester, openedBy: 'All Statuses', entry: 'Inactive');

      expect(repo.listQueries.last['is_active'], false);
      expect(repo.listQueries.last['company_id'], 1);
      expect(find.text('No Results Found'), findsOneWidget);
    });

    testWidgets('the filter drawer filters by ID format', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Employee ID Settings Filters'));
      await tester.pumpAndSettle();
      await _pickLoaded(tester, openedBy: 'All Formats', entry: 'Number Only');

      expect(repo.listQueries.last['id_format'], '{id_number}');
    });

    testWidgets('the filter drawer switches the company being listed', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Employee ID Settings Filters'));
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
        find.text('Apex Textiles [APX]', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('tapping a card opens its details page by id', (tester) async {
      await _openList(tester);

      await tester.tap(
        find.text('Tanvir Constructions [TCL]', findRichText: true),
      );
      await tester.pumpAndSettle();

      expect(_opened.single.name, AppRoutes.employeeIdSettingsDetails);
      expect(_opened.single.arguments, 5);
    });

    testWidgets('the card menu holds the tools and history, not details', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Test Preview'), findsOneWidget);
      expect(find.text('Generate Employee ID'), findsOneWidget);
      expect(find.text('Analyze Sequences'), findsOneWidget);
      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
      expect(_opened, isEmpty);
    });

    testWidgets('without generate permission the menu lacks Generate', (
      tester,
    ) async {
      await _openList(tester, denied: const {'generate'});

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Generate Employee ID'), findsNothing);
      expect(find.text('Test Preview'), findsOneWidget);
    });

    testWidgets('without audit permission the menu lacks History', (
      tester,
    ) async {
      await _openList(tester, denied: const {'audit-view'});

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('View History'), findsNothing);
      expect(find.text('Analyze Sequences'), findsOneWidget);
    });

    testWidgets('history is fetched for the settings the menu belongs to', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await _openCardMenu(tester, 'View History');

      expect(repo.historyRequests, [5]);
    });

    testWidgets('says so when the company has no settings', (tester) async {
      await _openList(
        tester,
        repository: FakeEmployeeIdSettingsRepository(
          settingsByCompany: {1: [], 2: []},
        ),
      );

      expect(find.text('No Employee ID Settings Found'), findsOneWidget);
      expect(find.text('Create Employee ID Settings'), findsWidgets);
    });

    testWidgets('says so when the user has no company', (tester) async {
      final repo = await _openList(
        tester,
        repository: FakeEmployeeIdSettingsRepository(companies: []),
      );

      expect(find.text('No companies are available to you.'), findsOneWidget);
      expect(repo.listQueries, isEmpty);
      expect(find.byTooltip('Create Employee ID Settings'), findsNothing);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.utilsCalls, 0);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a list error is shown as text', (tester) async {
      await _openList(
        tester,
        repository: FakeEmployeeIdSettingsRepository()
          ..listError = apiError('Boom'),
      );

      expect(find.text('Boom'), findsOneWidget);
    });

    testWidgets('a utils error is shown, and no list is asked for', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        repository: FakeEmployeeIdSettingsRepository()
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

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Create Employee ID Settings'), findsOneWidget);
      expect(
        find.byTooltip('View Employee ID Settings History'),
        findsOneWidget,
      );
    });

    testWidgets('with neither permission there is no button', (tester) async {
      await _openList(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('settings created from the list are sent, then listed', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        denied: const {'audit-view-model'},
        height: 3200,
      );

      await tester.tap(find.byTooltip('Create Employee ID Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Create Employee ID Settings'), findsOneWidget);
      await _submit(tester);

      expect(repo.created.single.companyId, 1);
      expect(repo.created.single.idFormat, companyLocationFormat);
      expect(repo.listQueries.length, 2);
      await _settleToasts(tester);
    });

    testWidgets('Test Preview opens the tool for the first location', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await _openCardMenu(tester, 'Test Preview');
      expect(find.text('Test Employee ID Preview'), findsOneWidget);
      // Locations are offered with their codes; the first is picked.
      expect(find.text('Head Office [TCL-HQ-001]'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('employee-id-generate-button')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('employee-id-preview-button')),
      );
      await tester.pumpAndSettle();

      expect(repo.previews.single.location, 3);
      expect(repo.previews.single.setting, 5);
      expect(_shownId(tester), 'PRV-L3-D0');
      expect(_rich('Next number: #7'), isTrue);
    });

    testWidgets('Generate opens the generate tool only', (tester) async {
      final repo = await _openList(tester);

      await _openCardMenu(tester, 'Generate Employee ID');
      expect(
        find.byKey(const ValueKey('employee-id-preview-button')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('employee-id-generate-button')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(repo.generations.single.location, 3);
      expect(_shownId(tester), 'TCL1010013');
      await _settleToasts(tester);
    });

    testWidgets('the analysis lists every combination and a deep dive', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await _openCardMenu(tester, 'Analyze Sequences');

      expect(find.text('Employee ID Sequence Analysis'), findsOneWidget);
      expect(repo.analyzed, [5]);
      expect(
        find.text('Branch & Department Prefix Combinations'),
        findsOneWidget,
      );
      // The location in bold, the department muted after it (one rich text).
      expect(
        find.text('Head Office · No Department', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Rampura Site · No Department', findRichText: true),
        findsOneWidget,
      );
      // The expected prefix is a chip under it, after a "Prefix:" title.
      expect(find.text('TCL101'), findsOneWidget);
      expect(_rich('Prefix:'), isTrue);
      expect(_rich('Next: #13'), isTrue);

      await tester.ensureVisible(
        find.byKey(const ValueKey('employee-id-analyze-button')),
      );
      await tester.tap(
        find.byKey(const ValueKey('employee-id-analyze-button')),
      );
      await tester.pumpAndSettle();

      expect(repo.specificAnalyses.single.location, 3);
      expect(
        find.byKey(const ValueKey('employee-id-specific-result')),
        findsOneWidget,
      );
      expect(_rich('Next number: #13'), isTrue);
    });

    testWidgets('an analysis error offers a retry', (tester) async {
      final repo = await _openList(
        tester,
        repository: FakeEmployeeIdSettingsRepository()
          ..analyzeError = apiError('Cannot read employees'),
      );

      await _openCardMenu(tester, 'Analyze Sequences');
      expect(find.text('Cannot read employees'), findsOneWidget);

      repo.analyzeError = null;
      await tester.tap(
        find.byKey(const ValueKey('employee-id-analysis-retry')),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Head Office · No Department', findRichText: true),
        findsOneWidget,
      );
    });
  });

  group('details', () {
    testWidgets('shows the format, the numbering rules and the audit', (
      tester,
    ) async {
      await _openDetails(tester);

      expect(find.text('Employee ID Settings'), findsOneWidget);
      expect(find.text('ID Format'), findsOneWidget);
      expect(find.text('Numbering & Rules'), findsOneWidget);
      expect(find.text(companyLocationFormat), findsOneWidget);
      expect(find.text('Company + Location + Number'), findsOneWidget);
      // One chip per prefix in use.
      expect(find.byType(OutlinedChip), findsNWidgets(2));
      expect(find.text('UPPERCASE'), findsOneWidget);
      expect(find.text('4 digits'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('Zero Padding (001, 002, 003)'), findsOneWidget);
      expect(find.text('Not allowed'), findsOneWidget);
      expect(find.text('System & Audit Information'), findsOneWidget);
    });

    testWidgets('lists a sample ID per sampled location', (tester) async {
      await _openDetails(tester);

      expect(find.text('Branch Combinations Preview'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('employee-id-sample-3')),
        findsOneWidget,
      );
      expect(find.text('TCL1020014'), findsOneWidget);
      expect(find.text('Next #14'), findsOneWidget);
    });

    testWidgets('a record without samples has no such card', (tester) async {
      await _openDetails(
        tester,
        repository: FakeEmployeeIdSettingsRepository(
          detailsById: {5: settingsDetails(combinations: const [])},
        ),
      );

      expect(find.text('Branch Combinations Preview'), findsNothing);
    });

    testWidgets('without view permission the record is not requested', (
      tester,
    ) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('a load error is shown as text', (tester) async {
      await _openDetails(
        tester,
        repository: FakeEmployeeIdSettingsRepository()
          ..detailsError = apiError('Gone', statusCode: 404),
      );

      expect(find.text('Gone'), findsOneWidget);
    });

    testWidgets('the sandbox previews and generates for the picked scope', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      expect(find.text('Try It Out'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('employee-id-preview-button')),
      );
      await tester.tap(
        find.byKey(const ValueKey('employee-id-preview-button')),
      );
      await tester.pumpAndSettle();
      expect(_shownId(tester), 'PRV-L3-D0');

      await tester.tap(
        find.byKey(const ValueKey('employee-id-generate-button')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.generations.single.location, 3);
      expect(_shownId(tester), 'TCL1010013');
      // A generated ID replaces the preview.
      expect(find.byKey(const ValueKey('employee-id-previewed')), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('without generate permission the sandbox only previews', (
      tester,
    ) async {
      await _openDetails(tester, denied: const {'generate'});

      expect(
        find.byKey(const ValueKey('employee-id-preview-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('employee-id-generate-button')),
        findsNothing,
      );
    });

    testWidgets('a sandbox that cannot load its locations offers a retry', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        repository: FakeEmployeeIdSettingsRepository()
          ..optionsError = apiError('No locations'),
      );
      expect(find.text('No locations'), findsOneWidget);

      repo.optionsError = null;
      await tester.ensureVisible(
        find.byKey(const ValueKey('employee-id-options-retry')),
      );
      await tester.tap(find.byKey(const ValueKey('employee-id-options-retry')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('employee-id-preview-button')),
        findsOneWidget,
      );
    });

    testWidgets('validating shows each location\'s verdict', (tester) async {
      final repo = await _openDetails(tester);

      await tester.ensureVisible(
        find.byKey(const ValueKey('employee-id-validate-button')),
      );
      await tester.tap(
        find.byKey(const ValueKey('employee-id-validate-button')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(repo.validated, [5]);
      expect(find.text('Valid'), findsOneWidget);
      expect(find.text('Invalid'), findsOneWidget);
      expect(find.text('Location has no ID prefix'), findsOneWidget);
      expect(
        find.textContaining('1 of 2 locations failed', findRichText: true),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('syncing asks the server, then reloads the record', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      await tester.ensureVisible(
        find.byKey(const ValueKey('employee-id-sync-button')),
      );
      await tester.tap(find.byKey(const ValueKey('employee-id-sync-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(repo.synced, [5]);
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('without update permission there are no diagnostics', (
      tester,
    ) async {
      await _openDetails(tester, denied: const {'update'});

      expect(
        find.byKey(const ValueKey('employee-id-validate-button')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('employee-id-sync-button')),
        findsNothing,
      );
    });

    testWidgets('the app bar opens the sequence analysis', (tester) async {
      final repo = await _openDetails(tester);

      await tester.tap(find.byTooltip('Analyze Sequences'));
      await tester.pumpAndSettle();

      expect(repo.analyzed, [5]);
      expect(find.text('Employee ID Sequence Analysis'), findsOneWidget);
    });

    testWidgets('offers edit, delete and history', (tester) async {
      await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Edit Employee ID Settings'), findsOneWidget);
      expect(find.byTooltip('Delete Employee ID Settings'), findsOneWidget);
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
        repository: FakeEmployeeIdSettingsRepository(),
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

      expect(repo.historyRequests, [5]);
      expect(find.text('Employee ID Settings History'), findsOneWidget);
    });

    testWidgets('edit sends the changes and reloads the record', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit Employee ID Settings'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Numeric Length'), '4');

      await tester.enterText(_field('Numeric Length'), '6');
      await _submit(tester);

      expect(repo.updated.single.id, 5);
      expect(repo.updated.single.data.idLength, 6);
      expect(repo.detailRequests.length, greaterThanOrEqualTo(2));
      expect(find.text('6 digits'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Employee ID Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Employee ID Settings'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [5]);
      expect(find.byType(EmployeeIdSettingsDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the page', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );
      repo.mutationError = apiError('In use.');

      await tester.tap(find.byTooltip('Delete Employee ID Settings'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.byType(EmployeeIdSettingsDetailsScreen), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('form', () {
    testWidgets(
      'create starts from the model defaults in the preselected company',
      (tester) async {
        final results = await _openForm(tester, preselectedCompanyId: 2);
        expect(find.text('Create Employee ID Settings'), findsOneWidget);

        await _submit(tester);

        final data = results.single!;
        expect(data.companyId, 2);
        expect(data.idFormat, companyLocationFormat);
        expect(data.useCompanyPrefix, isTrue);
        expect(data.useLocationPrefix, isTrue);
        expect(data.useDepartmentPrefix, isFalse);
        expect(data.idLength, 4);
        expect(data.paddingType, '0');
        expect(data.startingNumber, 1);
        expect(data.caseFormat, 'upper');
        expect(data.separator, '');
        expect(data.analyzeExistingIds, isTrue);
        expect(data.allowDuplicates, isFalse);
        expect(data.isActive, isTrue);
      },
    );

    testWidgets('without a preselection it starts in the first company', (
      tester,
    ) async {
      final results = await _openForm(tester);
      await _submit(tester);

      expect(results.single!.companyId, 1);
    });

    testWidgets('the live sample follows the fields', (tester) async {
      await _openForm(tester);
      // The company's name stands in for its prefix; LOC for the location's.
      expect(_shownId(tester), 'TANLOC0001');

      await tester.enterText(_field('Numeric Length'), '6');
      await tester.pump();
      expect(_shownId(tester), 'TANLOC000001');

      await tester.enterText(_field('Starting Number'), '42');
      await tester.pump();
      expect(_shownId(tester), 'TANLOC000042');

      await tester.enterText(_field('Separator'), '_');
      await tester.pump();
      expect(_shownId(tester), 'TAN_LOC_000042');
    });

    testWidgets('picking a format switches the prefixes to match it', (
      tester,
    ) async {
      final results = await _openForm(tester);

      await _pickLoaded(
        tester,
        openedBy: 'Company + Location + Number',
        entry: 'All Prefixes + Number',
      );
      expect(_shownId(tester), 'TANLOCDEP0001');
      await _submit(tester);

      final data = results.single!;
      expect(
        data.idFormat,
        startsWith('{company_prefix}{location_prefix}{department_prefix}'),
      );
      expect(data.useDepartmentPrefix, isTrue);

      await _openForm(tester);
      await _pickLoaded(
        tester,
        openedBy: 'Company + Location + Number',
        entry: 'Number Only',
      );
      expect(_shownId(tester), '0001');
    });

    testWidgets(
      'a prefix switched off under a format that needs it blocks submit',
      (tester) async {
        final results = await _openForm(tester);

        await tester.ensureVisible(
          find.byKey(const ValueKey('employee-id-use-location')),
        );
        await tester.tap(
          find.byKey(const ValueKey('employee-id-use-location')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('employee-id-problems')),
          findsOneWidget,
        );
        expect(tester.widget<ElevatedButton>(_submitButton).onPressed, isNull);

        // Switching it back clears the warning.
        await tester.tap(
          find.byKey(const ValueKey('employee-id-use-location')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('employee-id-problems')),
          findsNothing,
        );
        await _submit(tester);
        expect(results.single, isNotNull);
      },
    );

    testWidgets('the numeric length must be between 1 and 10', (tester) async {
      final results = await _openForm(tester);

      await tester.enterText(_field('Numeric Length'), '11');
      await tester.ensureVisible(_submitButton);
      await tester.tap(_submitButton);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.text('Numeric length must be between 1 and 10'),
        findsOneWidget,
      );
      await _settleToasts(tester);
      expect(results, isEmpty);
    });

    testWidgets('the starting number must be at least 1', (tester) async {
      await _openForm(tester);

      await tester.enterText(_field('Starting Number'), '0');
      await tester.ensureVisible(_submitButton);
      await tester.tap(_submitButton);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Starting number must be at least 1'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('edit is seeded from the record, with the company locked', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        initial: settingsDetails(
          useDepartment: true,
          format:
              '{company_prefix}{location_prefix}{department_prefix}{id_number}',
          length: 5,
          start: 12,
          separator: '-',
          caseFormat: 'lower',
          caseDisplay: 'lowercase',
          analyze: false,
          duplicates: true,
          isActive: false,
        ),
      );
      expect(find.text('Edit Employee ID Settings'), findsOneWidget);
      expect(_text(tester, 'Numeric Length'), '5');
      expect(_text(tester, 'Starting Number'), '12');
      expect(_text(tester, 'Separator'), '-');

      await _submit(tester);

      final data = results.single!;
      expect(data.companyId, 1);
      expect(data.useDepartmentPrefix, isTrue);
      expect(data.idLength, 5);
      expect(data.startingNumber, 12);
      expect(data.separator, '-');
      expect(data.caseFormat, 'lower');
      expect(data.analyzeExistingIds, isFalse);
      expect(data.allowDuplicates, isTrue);
      expect(data.isActive, isFalse);
    });

    testWidgets('edit keeps a format the options lack selectable', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        initial: settingsDetails(
          format: '{company_prefix}-{id_number}',
          formatDisplay: 'Company-Number',
        ),
        idFormats: const [],
        paddingTypes: const [],
        caseFormats: const [],
      );

      expect(find.text('Company-Number'), findsOneWidget);
      await _submit(tester);

      expect(results.single!.idFormat, '{company_prefix}-{id_number}');
      expect(results.single!.paddingType, '0');
      expect(results.single!.caseFormat, 'upper');
    });

    testWidgets('closing the sheet pops nothing', (tester) async {
      final results = await _openForm(tester);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(results, [null]);
    });
  });
}
