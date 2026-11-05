import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_relationship_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_relationship_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_relationship_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_relationship_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/businessAndCompany/company_relationship_details_screen.dart';
import 'package:nexora/screens/businessAndCompany/company_relationship_screen.dart';
import 'package:nexora/screens/businessAndCompany/modals/company_relationship_modals.dart';
import 'package:nexora/screens/businessAndCompany/utils/company_hierarchy_canvas.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_relationship_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

/// [FakePermissionsProvider] answers by action only; this one also refuses the
/// `company` feature, to see the details page without a way into companies.
class _NoCompanyAccess extends FakePermissionsProvider {
  _NoCompanyAccess({super.denied});

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async {
    final results = await super.bulkCheckPermissions(
      requests: requests,
      userId: userId,
      companyId: companyId,
      forceRefresh: forceRefresh,
    );
    return [
      for (final r in results)
        r.feature == PermissionFeature.company
            ? PermissionResult(
                feature: r.feature,
                action: r.action,
                allowed: false,
                details: r.details,
              )
            : r,
    ];
  }
}

Widget _app({
  required FakeCompanyRelationshipRepository repo,
  Set<String> denied = const {},
  bool companyAccess = true,
  required Widget home,
  RouteFactory? onGenerateRoute,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: companyAccess
            ? FakePermissionsProvider(denied: denied)
            : _NoCompanyAccess(denied: denied),
      ),
      Provider<CompanyRelationshipRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => CompanyRelationshipProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => CompanyRelationshipDetailsProvider(repository: repo),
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

Future<FakeCompanyRelationshipRepository> _openList(
  WidgetTester tester, {
  FakeCompanyRelationshipRepository? repository,
  Set<String> denied = const {},
  // A form opened over the screen needs a tall window: its fields are a lazy
  // list, so the submit button below the fold is not built.
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeCompanyRelationshipRepository();
  await tester.pumpWidget(
    _app(
      repo: repo,
      denied: denied,
      home: const CompanyRelationshipScreen(),
      onGenerateRoute: _recordRoute,
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeCompanyRelationshipRepository> _openDetails(
  WidgetTester tester, {
  FakeCompanyRelationshipRepository? repository,
  Set<String> denied = const {},
  bool companyAccess = true,
  int id = 3,
  double height = 2400,
}) async {
  _tall(tester, height: height);
  _opened.clear();

  final repo = repository ?? FakeCompanyRelationshipRepository();
  await tester.pumpWidget(
    _app(
      repo: repo,
      denied: denied,
      companyAccess: companyAccess,
      home: const SizedBox(),
      onGenerateRoute: _recordRoute,
    ),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => CompanyRelationshipDetailsScreen(relationshipId: id),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Opens [CompanyRelationshipFormModal] in a bottom sheet over a button, and
/// collects what it pops.
Future<List<CompanyRelationshipFormData?>> _openForm(
  WidgetTester tester, {
  CompanyRelationshipDetailModel? initial,
  List<CompanyRelationshipCompany> companies = defaultRelationshipCompanies,
  List<CompanyRelationshipChoice> relationshipTypes = defaultRelationshipTypes,
  int? preselectedCompanyId,
}) async {
  _tall(tester, height: 4000);

  final results = <CompanyRelationshipFormData?>[];
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                results.add(
                  await showModalBottomSheet<CompanyRelationshipFormData>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    requestFocus: false,
                    builder: (_) => CompanyRelationshipFormModal(
                      initial: initial,
                      companies: companies,
                      relationshipTypes: relationshipTypes,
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
  of: find.byType(CompanyRelationshipFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _submit(WidgetTester tester) async {
  await tester.ensureVisible(_formSubmit);
  await tester.tap(_formSubmit);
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

/// Picks an entry that is already in the open panel (no typing).
Future<void> _pickLoaded(
  WidgetTester tester, {
  required String openedBy,
  required String entry,
}) async {
  await tester.tap(find.text(openedBy).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry).last);
  await tester.pumpAndSettle();
}

/// "Title: value" panel rows are rich text.
bool _rich(String text) =>
    find.textContaining(text, findRichText: true).evaluate().length == 1;

void main() {
  group('list', () {
    testWidgets('shows each relationship with its type, companies and status', (
      tester,
    ) async {
      await _openList(tester);

      // Company 1's three relationships, newest first.
      expect(find.text('Subsidiary'), findsOneWidget);
      expect(find.text('Business Partner'), findsOneWidget);
      expect(find.text('Vendor'), findsOneWidget);
      expect(find.text('Apex Textiles'), findsOneWidget);
      expect(find.text('Delta Logistics'), findsNWidgets(2));
      // The app bar's subtitle is the listed company, and it is either end.
      expect(find.text('Tanvir Constructions'), findsNWidgets(4));
      expect(find.text('Active'), findsNWidgets(2));
      expect(find.text('Expired'), findsOneWidget);
      expect(_rich('Ownership: 51%'), isTrue);
      expect(_rich('Period: Jan 15, 2020 – Ongoing'), isTrue);
      expect(_rich('Period: Mar 01, 2022 – Mar 01, 2023'), isTrue);
      expect(_rich('Notes: Majority holding'), isTrue);
      expect(
        find.textContaining('Created: Mar 14, 2025', findRichText: true),
        findsNWidgets(3),
      );
    });

    testWidgets('a card puts the two companies side by side with an arrow '
        'between them, and the rest plain underneath', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository(
          relationships: [
            relationship(
              id: 3,
              stake: 51,
              start: DateTime(2020, 1, 15),
              description: 'Majority holding',
            ),
          ],
        ),
      );

      final from = find.byKey(const ValueKey('card-from'));
      final to = find.byKey(const ValueKey('card-to'));
      final arrow = find.byIcon(Icons.arrow_forward_rounded);
      expect(from, findsOneWidget);
      expect(to, findsOneWidget);
      expect(arrow, findsOneWidget);

      final fromRect = tester.getRect(from);
      final toRect = tester.getRect(to);
      expect(fromRect.top, toRect.top);
      expect(fromRect.height, toRect.height);
      expect(fromRect.right, lessThan(toRect.left));
      final arrowX = tester.getCenter(arrow).dx;
      expect(arrowX, greaterThan(fromRect.right));
      expect(arrowX, lessThan(toRect.left));

      // Each company is in a translucent blue-grey box.
      for (final box in [from, to]) {
        final decoration =
            tester
                    .widget<Container>(
                      find.descendant(
                        of: box,
                        matching: find.byType(Container),
                      ),
                    )
                    .decoration
                as ShapeDecoration;
        expect(decoration.color, Colors.blueGrey.withAlpha(40));
      }
      expect(
        find.descendant(of: from, matching: find.text('Tanvir Constructions')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: to, matching: find.text('Apex Textiles')),
        findsOneWidget,
      );

      // The details are above the companies and are not in a box.
      final details = find.textContaining('Ownership:', findRichText: true);
      expect(tester.getBottomLeft(details).dy, lessThanOrEqualTo(fromRect.top));
      expect(
        find.ancestor(
          of: details,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is ShapeDecoration &&
                (w.decoration as ShapeDecoration).color ==
                    Colors.blueGrey.withAlpha(40),
          ),
        ),
        findsNothing,
      );
    });

    testWidgets('a relationship with no stake, dates or notes shows none of '
        'those rows', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository(
          relationships: [
            relationship(id: 1, type: 'VENDOR', typeDisplay: 'Vendor'),
          ],
        ),
      );

      expect(
        find.textContaining('Ownership:', findRichText: true),
        findsNothing,
      );
      expect(find.textContaining('Period:', findRichText: true), findsNothing);
      expect(find.textContaining('Notes:', findRichText: true), findsNothing);
      expect(
        find.textContaining('Created:', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets("asks for the first company's first page, unfiltered", (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 1);
      expect(query['search'], isNull);
      expect(query['relationship_type'], isNull);
      expect(query['is_active'], isNull);
      expect(query['page_size'], 20);
      expect(find.text('Search by company, type, notes...'), findsOneWidget);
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
      expect(find.text('Subsidiary'), findsOneWidget);
      expect(find.text('Vendor'), findsNothing);
    });

    testWidgets('the filter drawer filters by relationship type', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Company Relationship Filters'));
      await tester.pumpAndSettle();
      await _pickLoaded(
        tester,
        openedBy: 'All Relationship Types',
        entry: 'Vendor',
      );

      expect(repo.listQueries.last['relationship_type'], 'VENDOR');
      expect(repo.listQueries.last['company_id'], 1);
    });

    testWidgets('the filter drawer filters by validity', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Company Relationship Filters'));
      await tester.pumpAndSettle();
      await _pickLoaded(tester, openedBy: 'All Statuses', entry: 'Expired');

      expect(repo.listQueries.last['is_active'], isFalse);
    });

    testWidgets('the filter drawer switches the company being listed', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Company Relationship Filters'));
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
      expect(find.text('Vendor'), findsNothing);
      expect(find.text('Subsidiary'), findsOneWidget);
    });

    testWidgets(
      'reset in the drawer clears the filters but keeps the company',
      (tester) async {
        final repo = await _openList(tester);

        await tester.tap(find.byTooltip('Company Relationship Filters'));
        await tester.pumpAndSettle();
        await _pickLoaded(tester, openedBy: 'All Statuses', entry: 'Expired');
        await tester.tap(find.text('Reset Filters'));
        await tester.pumpAndSettle();

        expect(repo.listQueries.last['is_active'], isNull);
        expect(repo.listQueries.last['company_id'], 1);
      },
    );

    testWidgets('a filter that matches nothing says so', (tester) async {
      await _openList(tester);

      await tester.enterText(find.byType(TextField).first, 'nothing like it');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(find.text('No Results Found'), findsOneWidget);
      expect(find.text('Create Company Relationship'), findsNothing);
    });

    testWidgets('tapping a card opens its details page by id', (tester) async {
      await _openList(tester);

      await tester.tap(find.text('Vendor'));
      await tester.pumpAndSettle();

      expect(_opened.single.name, AppRoutes.companyRelationshipDetails);
      expect(_opened.single.arguments, 1);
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

    testWidgets('history is fetched for the relationship the menu belongs to', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
    });

    testWidgets('says so when the company has no relationships', (
      tester,
    ) async {
      await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository(relationships: []),
      );

      expect(find.text('No Company Relationships Found'), findsOneWidget);
      expect(find.text('Create Company Relationship'), findsWidgets);
    });

    testWidgets('says so when the user has no company', (tester) async {
      final repo = await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository(companies: []),
      );

      expect(find.text('No companies are available to you.'), findsOneWidget);
      expect(repo.listQueries, isEmpty);
      expect(find.byTooltip('Create Company Relationship'), findsNothing);
      expect(
        find.byType(SegmentedButton<CompanyRelationshipViewMode>),
        findsNothing,
      );
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Subsidiary'), findsNothing);
      expect(repo.utilsCalls, 0);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a list error is shown as text', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository()
          ..listError = apiError('Boom'),
      );

      expect(find.text('Boom'), findsOneWidget);
    });

    testWidgets('a utils error is shown as text, and no list is asked for', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository()
          ..utilsError = apiError('No filters today'),
      );

      expect(find.text('No filters today'), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });
  });

  Finder tabTitle(String title) =>
      find.descendant(of: find.byType(TabBar), matching: find.text(title));

  // The tab bar scrolls, so a tab may be off screen until it is brought in.
  Future<void> tapTab(
    WidgetTester tester,
    String title, {
    bool settle = true,
  }) async {
    final width = tester.view.physicalSize.width;
    final x = tester.getCenter(tabTitle(title)).dx;
    if (x < 24 || x > width - 24) {
      await tester.drag(find.byType(TabBar), Offset(x < 24 ? 600 : -600, 0));
      await tester.pumpAndSettle();
    }
    await tester.tap(tabTitle(title));
    if (settle) await tester.pumpAndSettle();
  }

  // A card is tapped through the canvas's double-tap window.
  Future<void> tapCard(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  double widthOf(WidgetTester tester, Finder finder) =>
      tester.getTopRight(finder).dx - tester.getTopLeft(finder).dx;

  Future<void> toHierarchy(WidgetTester tester) async {
    await tapTab(tester, 'Corporate Hierarchy & Network');
    await tester.pumpAndSettle();
  }

  group('tabs', () {
    testWidgets('the tab bar holds both tabs, with the search field under it '
        'on the list tab only', (tester) async {
      await _openList(tester);

      expect(tabTitle('Inter-Company Relationships'), findsOneWidget);
      expect(tabTitle('Corporate Hierarchy & Network'), findsOneWidget);
      expect(find.text('Search by company, type, notes...'), findsOneWidget);
      expect(find.byTooltip('Company Relationship Filters'), findsOneWidget);
      expect(find.byTooltip('Hierarchy Filters'), findsNothing);

      await toHierarchy(tester);

      expect(find.text('Search by company, type, notes...'), findsNothing);
      expect(find.byTooltip('Company Relationship Filters'), findsNothing);
      expect(find.byTooltip('Hierarchy Filters'), findsOneWidget);
    });

    testWidgets('the search field stays in the app bar when the list scrolls', (
      tester,
    ) async {
      await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository(
          relationships: [
            for (var i = 30; i >= 1; i--) relationship(id: i, toId: 2),
          ],
        ),
        height: 800,
      );
      expect(find.text('Search by company, type, notes...'), findsOneWidget);

      await tester.drag(
        find.byType(CompanyRelationshipListCard).first,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();

      expect(find.text('Search by company, type, notes...'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Search by company, type, notes...')).dy,
        greaterThanOrEqualTo(0),
      );
    });

    testWidgets('the hierarchy is not asked for until its tab is opened', (
      tester,
    ) async {
      final repo = await _openList(tester);
      expect(repo.hierarchyRequests, isEmpty);

      await toHierarchy(tester);

      expect(repo.hierarchyRequests, [1]);
    });

    testWidgets('swiping to the other tab works as tapping it', (tester) async {
      final repo = await _openList(tester);

      await tester.fling(
        find.byType(CompanyRelationshipListCard).first,
        const Offset(-300, 0),
        1000,
      );
      await tester.pumpAndSettle();

      expect(repo.hierarchyRequests, [1]);
      expect(find.byTooltip('Hierarchy Filters'), findsOneWidget);
    });

    testWidgets('going back shows the cards and the search again', (
      tester,
    ) async {
      await _openList(tester);
      await toHierarchy(tester);

      await tapTab(tester, 'Inter-Company Relationships');
      await tester.pumpAndSettle();

      expect(find.text('Vendor'), findsOneWidget);
      expect(find.text('Search by company, type, notes...'), findsOneWidget);
    });

    testWidgets('pagination belongs to the list tab', (tester) async {
      await _openList(tester);
      expect(find.byType(PaginationNavigationWidget), findsOneWidget);

      await toHierarchy(tester);

      expect(find.byType(PaginationNavigationWidget), findsNothing);
    });
  });

  group('hierarchy tab', () {
    testWidgets('draws the selected company with what it holds and who stands '
        'beside it', (tester) async {
      final repo = await _openList(tester);

      await toHierarchy(tester);

      expect(repo.hierarchyRequests, [1]);
      expect(find.byKey(const ValueKey('hierarchy-root')), findsOneWidget);
      expect(find.text('Current focus'), findsOneWidget);
      expect(find.text('Parents / Holdings: 0'), findsOneWidget);
      expect(find.text('Subsidiaries: 1'), findsOneWidget);
      expect(find.text('Sister Concerns: 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('subsidiary-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('sister-3')), findsOneWidget);
      expect(find.text('51% equity stake'), findsOneWidget);
      expect(find.text('Majority'), findsOneWidget);
      expect(find.byKey(const ValueKey('parent-1')), findsNothing);
    });

    testWidgets('has no header, refresh button or root picker of its own', (
      tester,
    ) async {
      await _openList(tester);
      await toHierarchy(tester);

      expect(find.byTooltip('Refresh hierarchy'), findsNothing);
      // Only the tab itself carries this title.
      expect(find.text('Corporate Hierarchy & Network'), findsOneWidget);
      expect(find.text('Root Company'), findsNothing);
    });

    testWidgets('the canvas offers zoom, fit and full screen', (tester) async {
      await _openList(tester);
      await toHierarchy(tester);

      expect(find.byTooltip('Zoom in'), findsOneWidget);
      expect(find.byTooltip('Zoom out'), findsOneWidget);
      expect(find.byTooltip('Fit the hierarchy on screen'), findsOneWidget);
      expect(find.byTooltip('Open full screen'), findsOneWidget);
      expect(find.text('Holds (ownership)'), findsOneWidget);
      expect(find.text('Sister concerns'), findsOneWidget);
    });

    testWidgets('the buttons zoom the drawing and fit puts it back', (
      tester,
    ) async {
      await _openList(tester);
      await toHierarchy(tester);
      final root = find.byKey(const ValueKey('hierarchy-root'));
      final fitted = widthOf(tester, root);

      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pumpAndSettle();
      expect(widthOf(tester, root), greaterThan(fitted));

      await tester.tap(find.byTooltip('Zoom out'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Zoom out'));
      await tester.pumpAndSettle();
      expect(widthOf(tester, root), lessThan(fitted));

      await tester.tap(find.byTooltip('Fit the hierarchy on screen'));
      await tester.pumpAndSettle();
      expect(widthOf(tester, root), closeTo(fitted, 1.5));
    });

    testWidgets('the drawing can be panned with a finger', (tester) async {
      await _openList(tester);
      await toHierarchy(tester);
      final root = find.byKey(const ValueKey('hierarchy-root'));
      final before = tester.getCenter(root);

      // A pan only moves the drawing once it has been accepted, so it takes
      // several small moves (and the touch is let through a frame first).
      final finger = await tester.startGesture(before);
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(-6, 3));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.pumpAndSettle();

      final after = tester.getCenter(root);
      expect(after.dx, lessThan(before.dx));
      expect(after.dy, greaterThan(before.dy));
    });

    testWidgets('a finger on the canvas does not swipe to the other tab', (
      tester,
    ) async {
      await _openList(tester);
      await toHierarchy(tester);

      await tester.fling(
        find.byKey(const ValueKey('hierarchy-root')),
        const Offset(300, 0),
        1500,
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Hierarchy Filters'), findsOneWidget);
    });

    testWidgets('full screen shows the same drawing with its zoom readout', (
      tester,
    ) async {
      await _openList(tester);
      await toHierarchy(tester);

      await tester.tap(find.byTooltip('Open full screen'));
      await tester.pumpAndSettle();

      expect(find.byType(CompanyHierarchyFullScreenPage), findsOneWidget);
      expect(find.byKey(const ValueKey('hierarchy-root')), findsOneWidget);
      final label = find.byWidgetPredicate(
        (w) => w is Text && RegExp(r'^\d+%$').hasMatch(w.data ?? ''),
      );
      final before = tester.widget<Text>(label).data;
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(label).data, isNot(before));

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(CompanyHierarchyFullScreenPage), findsNothing);
    });

    testWidgets('tapping a company makes it the root, and the list follows on '
        'the way back', (tester) async {
      final repo = await _openList(tester);
      await toHierarchy(tester);

      await tapCard(tester, const ValueKey('subsidiary-2'));

      expect(repo.hierarchyRequests, [1, 2]);
      expect(find.byKey(const ValueKey('parent-1')), findsOneWidget);
      expect(find.text('51% controlling stake'), findsOneWidget);
      expect(find.text('Parents / Holdings: 1'), findsOneWidget);

      await tapTab(tester, 'Inter-Company Relationships');
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['company_id'], 2);
      expect(find.text('Subsidiary'), findsOneWidget);
      expect(find.text('Vendor'), findsNothing);
    });

    testWidgets('the root company is changed from the end drawer', (
      tester,
    ) async {
      final repo = await _openList(tester);
      await toHierarchy(tester);

      await tester.tap(find.byTooltip('Hierarchy Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Relationship Type'), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Tanvir Constructions'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delta Logistics').last);
      await tester.pumpAndSettle();

      expect(repo.hierarchyRequests, [1, 3]);
    });

    testWidgets('a company with nothing around it says so', (tester) async {
      final repo = await _openList(tester);
      await toHierarchy(tester);
      await tapCard(tester, const ValueKey('sister-3'));

      expect(repo.hierarchyRequests, [1, 3]);
      expect(
        find.text(
          'No associated corporate relationships recorded for this company.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('an error is shown as text, and retry asks again', (
      tester,
    ) async {
      final repo = await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository()
          ..hierarchyError = apiError('Hierarchy broke'),
      );
      await toHierarchy(tester);
      expect(find.text('Hierarchy broke'), findsOneWidget);

      repo.hierarchyError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Hierarchy broke'), findsNothing);
      expect(find.byKey(const ValueKey('hierarchy-root')), findsOneWidget);
      expect(repo.hierarchyRequests, [1, 1]);
    });

    testWidgets('pulling the strip of counts down refreshes it', (
      tester,
    ) async {
      final repo = await _openList(tester);
      await toHierarchy(tester);
      expect(repo.hierarchyRequests, [1]);
      // The indicator wants a pull of a quarter of the page, and this window is
      // tall.

      final finger = await tester.startGesture(
        tester.getCenter(find.text('Parents / Holdings: 0')),
      );
      for (var i = 0; i < 160; i++) {
        await finger.moveBy(const Offset(0, 12));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();

      expect(repo.hierarchyRequests, [1, 1]);
    });

    testWidgets('pulling the cards down refreshes the list', (tester) async {
      final repo = await _openList(tester);
      expect(repo.listQueries, hasLength(1));

      final finger = await tester.startGesture(
        tester.getCenter(find.byType(CompanyRelationshipListCard).first),
      );
      for (var i = 0; i < 160; i++) {
        await finger.moveBy(const Offset(0, 12));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.pumpAndSettle();

      expect(repo.listQueries, hasLength(2));
    });

    testWidgets('a pull that begins while the app bar is collapsed does not '
        'refresh', (tester) async {
      final repo = await _openList(tester);
      final bar = tester.getTopLeft(find.byType(TabBarView)).dy;

      // Scroll up a little: the app bar collapses, the list is still at its
      // top.
      await tester.drag(
        find.byType(CompanyRelationshipListCard).first,
        const Offset(0, -40),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(TabBarView)).dy, lessThan(bar));

      // A long pull down from there brings the app bar back and carries on.
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(CompanyRelationshipListCard).first),
      );
      for (var i = 0; i < 160; i++) {
        await finger.moveBy(const Offset(0, 12));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(RefreshProgressIndicator), findsNothing);
      await finger.up();
      await tester.pumpAndSettle();

      expect(repo.listQueries, hasLength(1));
    });
  });

  group('tab switching', () {
    // Where the app bar ends (its bottom, with the search field when shown): the
    // pages begin under it.
    double pagesTop(WidgetTester tester) =>
        tester.getBottomLeft(find.byType(AppBar)).dy;

    testWidgets('the search field grows into view and shrinks away with the '
        'tab switch', (tester) async {
      await _openList(tester);
      final listTop = pagesTop(tester);

      await tapTab(tester, 'Corporate Hierarchy & Network', settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final midway = pagesTop(tester);
      await tester.pumpAndSettle();
      final hierarchyTop = pagesTop(tester);

      // Half way through, the app bar's bottom is between its two heights.
      expect(hierarchyTop, lessThan(listTop));
      expect(midway, lessThan(listTop));
      expect(midway, greaterThan(hierarchyTop));
      expect(find.text('Search by company, type, notes...'), findsNothing);

      // And back: it grows again.
      await tapTab(tester, 'Inter-Company Relationships');
      expect(pagesTop(tester), listTop);
      expect(find.text('Search by company, type, notes...'), findsOneWidget);
    });

    testWidgets('the search field fades with the swipe', (tester) async {
      await _openList(tester);

      await tapTab(tester, 'Corporate Hierarchy & Network', settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      final opacity = tester
          .widgetList<Opacity>(find.byType(Opacity))
          .map((o) => o.opacity)
          .where((o) => o > 0 && o < 1);
      expect(opacity, isNotEmpty);
      await tester.pumpAndSettle();
    });

    testWidgets('what was typed is still there when the list tab returns', (
      tester,
    ) async {
      await _openList(tester);
      await tester.enterText(find.byType(TextField).first, 'apex');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      await toHierarchy(tester);
      await tapTab(tester, 'Inter-Company Relationships');

      expect(find.text('apex'), findsOneWidget);
    });

    testWidgets('the hierarchy tab does not scroll, however it is dragged', (
      tester,
    ) async {
      await _openList(tester);
      await toHierarchy(tester);
      final title = find.text('Company Relationship');
      final strip = find.text('Parents / Holdings: 0');
      final titleAt = tester.getTopLeft(title);
      final stripAt = tester.getTopLeft(strip);
      final canvasAt = tester.getTopLeft(find.byType(CompanyHierarchyPanel));

      // Up on the strip of counts, up on an empty part of the canvas, and a
      // fling up from the middle of the page.
      await tester.drag(strip, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(CompanyHierarchyPanel),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      await tester.fling(strip, const Offset(0, -400), 2000);
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(title), titleAt);
      expect(tester.getTopLeft(strip), stripAt);
      expect(tester.getTopLeft(find.byType(CompanyHierarchyPanel)), canvasAt);
    });

    testWidgets('a swipe on the app bar itself moves nothing', (tester) async {
      await _openList(tester, height: 800);
      await toHierarchy(tester);
      final title = find.text('Company Relationship');
      final strip = find.text('Parents / Holdings: 0');
      final tabs = find.byType(TabBar);
      final titleAt = tester.getTopLeft(title);
      final stripAt = tester.getTopLeft(strip);
      final tabsAt = tester.getTopLeft(tabs);
      final panelAt = tester.getTopLeft(find.byType(CompanyHierarchyPanel));

      for (final target in [title, tabs]) {
        await tester.drag(target, const Offset(0, -150));
        await tester.pumpAndSettle();
        await tester.fling(target, const Offset(0, -300), 2000);
        await tester.pumpAndSettle();
      }

      expect(tester.getTopLeft(title), titleAt);
      expect(tester.getTopLeft(tabs), tabsAt);
      expect(tester.getTopLeft(strip), stripAt);
      expect(tester.getTopLeft(find.byType(CompanyHierarchyPanel)), panelAt);
    });

    testWidgets('both tabs begin right under the app bar', (tester) async {
      await _openList(tester, height: 800);
      final barBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
      final card = tester.getTopLeft(
        find.byType(CompanyRelationshipListCard).first,
      );
      // The list's padding, not a gap the size of the bar.
      expect(card.dy - barBottom, inInclusiveRange(0, 24));

      await toHierarchy(tester);
      final strip = tester.getTopLeft(find.text('Parents / Holdings: 0'));
      expect(
        strip.dy - tester.getBottomLeft(find.byType(AppBar)).dy,
        inInclusiveRange(0, 24),
      );
    });

    testWidgets('going back to the list lets the app bar collapse again', (
      tester,
    ) async {
      await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository(
          relationships: [
            for (var i = 30; i >= 1; i--) relationship(id: i, toId: 2),
          ],
        ),
        height: 800,
      );
      final title = find.text('Company Relationship');
      final expanded = tester.getTopLeft(title);

      await toHierarchy(tester);
      await tapTab(tester, 'Inter-Company Relationships');
      await tester.drag(
        find.byType(CompanyRelationshipListCard).first,
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(title).dy, lessThan(expanded.dy));
    });

    testWidgets('a vertical swipe on the canvas pans it and moves nothing '
        'else', (tester) async {
      await _openList(tester);
      await toHierarchy(tester);
      final title = find.text('Company Relationship');
      final strip = find.text('Parents / Holdings: 0');
      final root = find.byKey(const ValueKey('hierarchy-root'));
      final titleAt = tester.getTopLeft(title);
      final stripAt = tester.getTopLeft(strip);
      final panelAt = tester.getTopLeft(find.byType(CompanyHierarchyPanel));
      final rootAt = tester.getCenter(root);

      // One quick drag, as a flick of the thumb is.
      await tester.drag(root, const Offset(0, -120));
      await tester.pumpAndSettle();

      expect(tester.getCenter(root).dy, lessThan(rootAt.dy));
      expect(tester.getTopLeft(title), titleAt);
      expect(tester.getTopLeft(strip), stripAt);
      expect(tester.getTopLeft(find.byType(CompanyHierarchyPanel)), panelAt);

      // And the other way, a little at a time.
      final before = tester.getCenter(root);
      final finger = await tester.startGesture(before);
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(0, 8));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.getCenter(root).dy, greaterThan(before.dy));
      expect(tester.getTopLeft(title), titleAt);
    });

    testWidgets('the canvas keeps the room under the strip whatever the '
        'window', (tester) async {
      await _openList(tester, height: 800);
      await toHierarchy(tester);

      final panel = tester.getRect(find.byType(CompanyHierarchyPanel));
      final page = tester.getRect(find.byType(TabBarView));
      // The panel ends at the page's bottom edge (less its margin) and starts
      // below the strip.
      expect(panel.bottom, lessThanOrEqualTo(page.bottom));
      expect(panel.top, greaterThan(page.top));
    });

    testWidgets('opening the hierarchy tab brings a collapsed app bar back', (
      tester,
    ) async {
      await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository(
          relationships: [
            for (var i = 30; i >= 1; i--) relationship(id: i, toId: 2),
          ],
        ),
        height: 800,
      );
      final title = find.text('Company Relationship');
      final expanded = tester.getTopLeft(title);

      await tester.drag(
        find.byType(CompanyRelationshipListCard).first,
        const Offset(0, -500),
      );
      await tester.pumpAndSettle();
      // The list scrolled, so the app bar went up.
      expect(tester.getTopLeft(title).dy, lessThan(expanded.dy));

      await toHierarchy(tester);

      expect(tester.getTopLeft(title).dy, closeTo(expanded.dy, 3));
    });

    testWidgets('the list tab still collapses the app bar as it scrolls', (
      tester,
    ) async {
      await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository(
          relationships: [
            for (var i = 30; i >= 1; i--) relationship(id: i, toId: 2),
          ],
        ),
        height: 800,
      );
      final title = find.text('Company Relationship');
      final before = tester.getTopLeft(title);

      await tester.drag(
        find.byType(CompanyRelationshipListCard).first,
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(title).dy, lessThan(before.dy));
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

      expect(find.byTooltip('Create Company Relationship'), findsOneWidget);
      expect(
        find.byTooltip('View Company Relationship History'),
        findsOneWidget,
      );
    });

    testWidgets('without create permission there is no create action', (
      tester,
    ) async {
      await _openList(tester, denied: const {'create'});

      expect(
        find.byTooltip('View Company Relationship History'),
        findsOneWidget,
      );
      expect(find.byTooltip('Create Company Relationship'), findsNothing);
    });

    testWidgets('with neither permission there is no button', (tester) async {
      await _openList(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('one company cannot be related to another, so there is no '
        'create action', (tester) async {
      await _openList(
        tester,
        repository: FakeCompanyRelationshipRepository(
          companies: [defaultRelationshipCompanies.first],
        ),
        denied: const {'audit-view-model'},
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('a relationship created from the list is sent, then listed '
        'again', (tester) async {
      final repo = await _openList(
        tester,
        denied: const {'audit-view-model'},
        height: 4000,
      );

      await tester.tap(find.byTooltip('Create Company Relationship'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Ownership Percentage (%)'), '40');
      await _submit(tester);

      final data = repo.created.single;
      expect(data.fromCompanyId, 1);
      expect(data.toCompanyId, 2);
      expect(data.relationshipType, 'SUBSIDIARY');
      expect(data.ownershipPercentage, 40);
      expect(repo.listQueries.length, 2);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });
  });

  group('details', () {
    testWidgets('shows the mapping, the specifications and the audit times', (
      tester,
    ) async {
      await _openDetails(tester);

      expect(find.text('Inter-Company Relationship Mapping'), findsOneWidget);
      expect(find.text('Source company (from)'), findsOneWidget);
      expect(find.text('Target company (to)'), findsOneWidget);
      expect(find.text('51% stake'), findsOneWidget);
      expect(find.text('Effective: Jan 15, 2020'), findsOneWidget);
      expect(find.text('Relationship Specifications'), findsOneWidget);
      expect(find.text('Majority Ownership'), findsOneWidget);
      expect(find.text('Jan 15, 2020'), findsOneWidget);
      expect(find.text('Ongoing (no expiry)'), findsOneWidget);
      expect(find.text('Majority holding'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('System & Audit Information'), findsOneWidget);
      expect(find.text('Mar 14, 2025  10:30 AM'), findsOneWidget);
    });

    testWidgets('an expired relationship with no stake says so', (
      tester,
    ) async {
      await _openDetails(
        tester,
        id: 2,
        repository: FakeCompanyRelationshipRepository(
          detailsById: {
            2: relationshipDetails(
              id: 2,
              type: 'PARTNER',
              typeDisplay: 'Business Partner',
              start: DateTime(2022, 3, 1),
              end: DateTime(2023, 3, 1),
              isActive: false,
            ),
          },
        ),
      );

      expect(find.text('Expired'), findsOneWidget);
      expect(find.text('Mar 01, 2023'), findsOneWidget);
      expect(find.text('Majority Ownership'), findsNothing);
      expect(find.text('No additional notes provided.'), findsOneWidget);
      expect(find.text('Ongoing (no expiry)'), findsNothing);
      // The stake row has a dash, and the flow has no stake chip.
      expect(find.textContaining('stake'), findsNothing);
    });

    testWidgets('a stake of 50 or less is not a majority', (tester) async {
      await _openDetails(
        tester,
        repository: FakeCompanyRelationshipRepository(
          detailsById: {3: relationshipDetails(id: 3, stake: 25.5)},
        ),
      );

      expect(find.text('25.5% stake'), findsOneWidget);
      expect(find.text('Majority Ownership'), findsNothing);
    });

    testWidgets('lists the network of both companies', (tester) async {
      final repo = await _openDetails(tester);

      expect(repo.hierarchyRequests, unorderedEquals([1, 2]));
      expect(
        find.text('Corporate Hierarchy & Related Network'),
        findsOneWidget,
      );
      expect(find.text('Tanvir Constructions Network'), findsOneWidget);
      expect(find.text('Apex Textiles Network'), findsOneWidget);
      // Apex is held 51% by Tanvir; Tanvir holds Apex and stands beside Delta.
      expect(find.text('Apex Textiles (51%)'), findsOneWidget);
      expect(find.text('Tanvir Constructions (51%)'), findsOneWidget);
      expect(find.text('Delta Logistics'), findsOneWidget);
      expect(find.text('None (top-level entity)'), findsOneWidget);
    });

    testWidgets('a hierarchy that cannot be loaded is unavailable, not an '
        'error', (tester) async {
      await _openDetails(
        tester,
        repository: FakeCompanyRelationshipRepository()
          ..hierarchyError = apiError('No hierarchy'),
      );

      expect(find.text('Hierarchy data unavailable'), findsNWidgets(2));
      expect(find.text('Relationship Specifications'), findsOneWidget);
    });

    testWidgets('the two companies open their own pages', (tester) async {
      await _openDetails(tester);

      await tester.tap(find.byKey(const ValueKey('relationship-from-company')));
      await tester.pumpAndSettle();
      expect(_opened.last.name, AppRoutes.companyDetails);
      expect(_opened.last.arguments, 1);

      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('relationship-to-company')));
      await tester.pumpAndSettle();
      expect(_opened.last.arguments, 2);

      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('flow-to')));
      await tester.pumpAndSettle();
      expect(_opened.last.arguments, 2);
    });

    testWidgets('without access to companies they are plain text', (
      tester,
    ) async {
      await _openDetails(tester, companyAccess: false);

      expect(
        find.byKey(const ValueKey('relationship-from-company')),
        findsNothing,
      );
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      await tester.tap(find.byKey(const ValueKey('flow-from')));
      await tester.pumpAndSettle();
      expect(_opened, isEmpty);
      // The name is still there.
      expect(find.text('Source Company'), findsOneWidget);
    });

    testWidgets('a record that cannot be loaded says why', (tester) async {
      await _openDetails(
        tester,
        repository: FakeCompanyRelationshipRepository()
          ..detailsError = apiError('Gone', statusCode: 404),
      );

      expect(find.text('Gone'), findsOneWidget);
      expect(find.text('Relationship Specifications'), findsNothing);
    });

    testWidgets('without view permission the record is not requested', (
      tester,
    ) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
      expect(repo.hierarchyRequests, isEmpty);
    });

    testWidgets('offers edit, delete and history', (tester) async {
      await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Edit Company Relationship'), findsOneWidget);
      expect(find.byTooltip('Delete Company Relationship'), findsOneWidget);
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
        repository: FakeCompanyRelationshipRepository(),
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
      expect(find.text('Company Relationship History'), findsOneWidget);
    });

    testWidgets('edit sends the changes and reloads the record', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
        height: 4000,
      );

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit Company Relationship'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Ownership Percentage (%)'), '51');

      await tester.enterText(_field('Ownership Percentage (%)'), '60.5');
      await _submit(tester);

      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data.ownershipPercentage, 60.5);
      expect(repo.detailRequests, [3, 3]);
      expect(find.text('60.5% stake'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Company Relationship'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Company Relationship'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [3]);
      expect(find.byType(CompanyRelationshipDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('cancelling the confirmation deletes nothing', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Company Relationship'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repo.deleted, isEmpty);
      expect(find.byType(CompanyRelationshipDetailsScreen), findsOneWidget);
    });

    testWidgets('a refused delete keeps the page', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );
      repo.mutationError = apiError('Cannot delete.');

      await tester.tap(find.byTooltip('Delete Company Relationship'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.byType(CompanyRelationshipDetailsScreen), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('form', () {
    testWidgets('create offers both companies, the type, the stake, the dates '
        'and the notes', (tester) async {
      await _openForm(tester);

      expect(find.text('Create Company Relationship'), findsOneWidget);
      expect(
        find.textContaining('From Company', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('To Company', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Relationship Type', findRichText: true),
        findsOneWidget,
      );
      expect(_field('Ownership Percentage (%)'), findsOneWidget);
      expect(_field('Start Date'), findsOneWidget);
      expect(_field('End Date'), findsOneWidget);
      expect(_field('Relationship Notes / Agreement Details'), findsOneWidget);
      expect(find.text('Create Relationship'), findsOneWidget);
    });

    testWidgets('starts from the preselected company, to the first other one, '
        'as a subsidiary', (tester) async {
      final results = await _openForm(tester, preselectedCompanyId: 2);
      await _submit(tester);

      final data = results.single!;
      expect(data.fromCompanyId, 2);
      expect(data.toCompanyId, 1);
      expect(data.relationshipType, 'SUBSIDIARY');
      expect(data.ownershipPercentage, isNull);
      expect(data.startDate, isNull);
      expect(data.endDate, isNull);
      expect(data.description, '');
    });

    testWidgets('without a preselection it starts from the first company', (
      tester,
    ) async {
      final results = await _openForm(tester);
      await _submit(tester);

      expect(results.single!.fromCompanyId, 1);
      expect(results.single!.toCompanyId, 2);
    });

    testWidgets('the banner follows what is chosen', (tester) async {
      await _openForm(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('flow-from')),
          matching: find.textContaining(
            'Tanvir Constructions',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('Subsidiary'), findsWidgets);
      expect(find.textContaining('stake'), findsNothing);

      await tester.enterText(_field('Ownership Percentage (%)'), '35.5');
      await tester.pump();

      expect(find.text('35.5% stake'), findsOneWidget);
    });

    testWidgets('a company is not offered as its own target', (tester) async {
      await _openForm(tester);

      await tester.tap(find.text('Apex Textiles').last);
      await tester.pumpAndSettle();

      // The source is Tanvir, so the target's choices are Apex and Delta.
      expect(find.text('Delta Logistics'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('Tanvir Constructions'),
        ),
        findsNothing,
      );
    });

    testWidgets('a typed ownership percentage and notes are sent', (
      tester,
    ) async {
      final results = await _openForm(tester);
      await tester.enterText(_field('Ownership Percentage (%)'), '51.25');
      await tester.enterText(
        _field('Relationship Notes / Agreement Details'),
        '  Held through the trust  ',
      );
      await _submit(tester);

      final data = results.single!;
      expect(data.ownershipPercentage, 51.25);
      expect(data.description, 'Held through the trust');
    });

    testWidgets('the stake cannot take more than two decimals', (tester) async {
      await _openForm(tester);

      await tester.enterText(_field('Ownership Percentage (%)'), '12.345');
      expect(_text(tester, 'Ownership Percentage (%)'), isNot('12.345'));
    });

    testWidgets('picking another type is sent', (tester) async {
      final results = await _openForm(tester);

      await _pickLoaded(
        tester,
        openedBy: 'Subsidiary',
        entry: 'Business Partner',
      );
      await _submit(tester);

      expect(results.single!.relationshipType, 'PARTNER');
    });

    testWidgets('a date is picked from the calendar and can be cleared', (
      tester,
    ) async {
      final results = await _openForm(tester);

      await tester.tap(_field('Start Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final today = DateTime.now();
      final start = DateTime(today.year, today.month, today.day);
      expect(_text(tester, 'Start Date'), isNotEmpty);

      await tester.tap(find.byTooltip('Clear start date'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Start Date'), isEmpty);

      await tester.tap(_field('Start Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await _submit(tester);

      expect(results.single!.startDate, start);
    });

    testWidgets('a source company is required when there is none to start '
        'from', (tester) async {
      await _openForm(tester, companies: const []);

      await _expectWarning(tester, 'Please select the source company');
    });

    testWidgets('a target company is required when there is only one company', (
      tester,
    ) async {
      await _openForm(tester, companies: [defaultRelationshipCompanies.first]);

      await _expectWarning(tester, 'Please select the target company');
    });

    testWidgets('a type is required when there is none to start with', (
      tester,
    ) async {
      await _openForm(tester, relationshipTypes: const []);

      await _expectWarning(tester, 'Please select a relationship type');
    });

    testWidgets('a stake above 100 is refused', (tester) async {
      final results = await _openForm(tester);
      await tester.enterText(_field('Ownership Percentage (%)'), '150');

      await _expectWarning(
        tester,
        'Ownership percentage must be between 0 and 100',
      );

      expect(results, isEmpty);
    });

    testWidgets('an end date before the start date is refused', (tester) async {
      final results = await _openForm(
        tester,
        initial: relationshipDetails(
          id: 3,
          start: DateTime(2025, 12, 20),
          end: DateTime(2025, 12, 31),
        ),
      );

      await tester.tap(_field('End Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'End Date'), 'Dec 05, 2025');

      await _expectWarning(
        tester,
        'End date cannot be earlier than the start date',
      );

      expect(results, isEmpty);
    });
  });

  group('form: edit', () {
    testWidgets('shows the companies without letting them change', (
      tester,
    ) async {
      await _openForm(tester, initial: defaultRelationshipDetails());

      expect(find.text('Edit Company Relationship'), findsOneWidget);
      expect(
        find.textContaining('From Company', findRichText: true),
        findsNothing,
      );
      expect(
        find.textContaining('To Company', findRichText: true),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('flow-from')),
          matching: find.textContaining(
            'Tanvir Constructions',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('flow-to')),
          matching: find.textContaining('Apex Textiles', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(find.text('Save Changes'), findsOneWidget);
    });

    testWidgets('starts from the record', (tester) async {
      await _openForm(
        tester,
        initial: relationshipDetails(
          id: 3,
          stake: 51.5,
          start: DateTime(2020, 1, 15),
          end: DateTime(2030, 6, 30),
          description: 'Terms',
        ),
      );

      expect(_text(tester, 'Ownership Percentage (%)'), '51.5');
      expect(_text(tester, 'Start Date'), 'Jan 15, 2020');
      expect(_text(tester, 'End Date'), 'Jun 30, 2030');
      expect(_text(tester, 'Relationship Notes / Agreement Details'), 'Terms');
    });

    testWidgets('sends the record\'s companies along unchanged', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        initial: defaultRelationshipDetails(),
      );
      await _submit(tester);

      final data = results.single!;
      expect(data.fromCompanyId, 1);
      expect(data.toCompanyId, 2);
      expect(data.relationshipType, 'SUBSIDIARY');
      expect(data.ownershipPercentage, 51);
      expect(data.startDate, DateTime(2020, 1, 15));
    });

    testWidgets('an emptied stake, notes and cleared dates are sent so they '
        'clear', (tester) async {
      final results = await _openForm(
        tester,
        initial: relationshipDetails(
          id: 3,
          stake: 51,
          start: DateTime(2020, 1, 15),
          end: DateTime(2030, 6, 30),
          description: 'Terms',
        ),
      );

      await tester.enterText(_field('Ownership Percentage (%)'), '');
      await tester.enterText(
        _field('Relationship Notes / Agreement Details'),
        '',
      );
      await tester.tap(find.byTooltip('Clear start date'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear end date'));
      await tester.pumpAndSettle();
      await _submit(tester);

      final data = results.single!;
      expect(data.ownershipPercentage, isNull);
      expect(data.startDate, isNull);
      expect(data.endDate, isNull);
      expect(data.description, '');
    });

    testWidgets('keeps its own type when the options are missing', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        initial: relationshipDetails(
          id: 3,
          type: 'COMPETITOR',
          typeDisplay: 'Competitor',
        ),
        relationshipTypes: const [],
      );

      expect(find.text('Competitor'), findsWidgets);
      await _submit(tester);

      expect(results.single!.relationshipType, 'COMPETITOR');
    });
  });
}
