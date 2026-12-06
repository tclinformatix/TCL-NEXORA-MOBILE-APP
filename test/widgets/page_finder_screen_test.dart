import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/models/pageFinder/page_finder_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/providers/pageFinderProviders/page_finder_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/screens/pageFinder/page_finder_screen.dart';
import 'package:nexora/services/page_visit_store.dart';
import 'package:provider/provider.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

class _FakeCommonRepository extends Fake
    implements CommonPropertiesRepository {}

class _TestAuthProvider extends FakeAuthProvider {
  @override
  String? get userName => 'Tester';
}

/// Held in a field: the screen rebuilds its index only when the list it is
/// given is replaced, as the real provider's is.
class _Features extends FakePermissionsProvider {
  final List<PrimaryFeatureModel> _features = [
    PrimaryFeatureModel(
      id: 0,
      key: 'dashboards',
      priority: 0,
      icon: Icons.speed_rounded,
      label: 'Dashboards',
      hasPermission: true,
      children: [
        SecondaryFeatureModel(
          id: 0,
          priority: 1,
          name: 'analytics',
          label: 'Employee Workspace',
          hasPermission: true,
        ),
      ],
    ),
    PrimaryFeatureModel(
      id: 1,
      key: 'payroll',
      priority: 1,
      icon: Icons.payment_rounded,
      label: 'Payroll',
      hasPermission: true,
      children: [
        SecondaryFeatureModel(
          id: 1,
          priority: 1,
          name: 'payroll-settings',
          label: 'Payroll Settings',
          hasPermission: true,
        ),
        SecondaryFeatureModel(
          id: 2,
          priority: 2,
          name: 'bank-advice',
          label: 'Bank Advice',
          hasPermission: true,
        ),
        SecondaryFeatureModel(
          id: 3,
          priority: 3,
          name: 'no-such-feature',
          label: 'Not Built Yet',
          hasPermission: true,
        ),
      ],
    ),
    PrimaryFeatureModel(
      id: 2,
      key: 'leave-management',
      priority: 2,
      icon: Icons.event_available_outlined,
      label: 'Leave Management',
      hasPermission: true,
      children: [
        SecondaryFeatureModel(
          id: 4,
          priority: 1,
          name: 'my-leave-requests',
          label: 'My Leave Requests',
          hasPermission: true,
        ),
      ],
    ),
  ];

  @override
  List<PrimaryFeatureModel> get features => _features;
}

class _MemoryStore implements PageVisitStore {
  final Map<String, Map<String, PageVisit>> saved = {};

  @override
  Future<Map<String, PageVisit>> read(String userId) async =>
      Map.of(saved[userId] ?? {});

  @override
  Future<void> write(String userId, Map<String, PageVisit> visits) async =>
      saved[userId] = Map.of(visits);

  @override
  Future<void> clear(String userId) async => saved.remove(userId);
}

const _dash = AppRoutes.dashboardsAnalytics;

Widget _shell(String route, String label, {Future<bool> Function()? confirm}) =>
    AppShell(
      currentRoute: route,
      confirmLeave: confirm,
      child: Center(child: Text(label)),
    );

class _Env {
  _Env(this.finder);
  final PageFinderProvider finder;
}

Future<_Env> _pump(
  WidgetTester tester, {
  Future<bool> Function()? confirmLeave,
  Map<String, PageVisit> seeded = const {},
}) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final store = _MemoryStore()..saved['u-1'] = Map.of(seeded);
  final finder = PageFinderProvider(
    store: store,
    userId: () => 'u-1',
    clock: () => DateTime(2026, 12, 6, 12),
  );
  addTearDown(finder.dispose);

  AppNavigation.routeTableOverride = {
    _dash: (_) => _shell(_dash, 'Dashboard', confirm: confirmLeave),
    AppRoutes.bankAdvice: (_) =>
        _shell(AppRoutes.bankAdvice, 'Bank Advice Screen'),
    AppRoutes.payrollSettings: (_) =>
        _shell(AppRoutes.payrollSettings, 'Payroll Settings Screen'),
  };
  AppNavigation.history = NavigationHistory(maxEntries: 50)
    ..reset([const HistoryEntry(_dash)]);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _TestAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(value: _Features()),
        ChangeNotifierProvider(
          create: (_) =>
              CommonPropertiesProvider(repository: _FakeCommonRepository()),
        ),
        ChangeNotifierProvider<PageFinderProvider>.value(value: finder),
      ],
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        initialRoute: _dash,
        routes: {
          ...AppNavigation.routeTableOverride!,
          AppRoutes.pageFinder: (_) => const PageFinderScreen(),
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Env(finder);
}

/// Opens the finder as a user does: from the drawer's search action.
Future<void> _openFinder(WidgetTester tester) async {
  tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Find a page'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pumpAndSettle();
}

/// The tiles of [route], in any section unless [section] says which.
Finder _tile(String route, {String? section}) => find.byWidgetPredicate((w) {
  final key = w.key;
  if (w is! ListTile || key is! ValueKey<String>) return false;
  return section == null
      ? key.value.endsWith('|$route')
      : key.value == '$section|$route';
});

Finder _rich(String text) => find.text(text, findRichText: true);

PageVisit _visit(int count, {int minutesAgo = 5}) => PageVisit(
  count: count,
  lastVisited: DateTime(
    2026,
    12,
    6,
    12,
  ).subtract(Duration(minutes: minutesAgo)),
);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  tearDown(() {
    AppNavigation.routeTableOverride = null;
    AppNavigation.history = NavigationHistory(maxEntries: 50);
    AppNavigation.destinationObserver = null;
  });

  group('with nothing typed', () {
    testWidgets('a new user is told what it is for', (tester) async {
      await _pump(tester);
      await _openFinder(tester);

      expect(find.byType(PageFinderScreen), findsOneWidget);
      expect(find.text('Type to find any page you can open.'), findsOneWidget);
      expect(find.text('Recent'), findsNothing);
    });

    testWidgets('lists the recent and the frequently used pages', (
      tester,
    ) async {
      await _pump(
        tester,
        seeded: {
          AppRoutes.bankAdvice: _visit(1, minutesAgo: 1),
          AppRoutes.payrollSettings: _visit(4, minutesAgo: 30),
        },
      );
      await _openFinder(tester);

      expect(find.text('Recent'), findsOneWidget);
      expect(find.text('Frequently used'), findsOneWidget);
      // Both are recent; only the one opened more than once is frequent.
      expect(_tile(AppRoutes.bankAdvice), findsOneWidget);
      expect(_tile(AppRoutes.payrollSettings), findsNWidgets(2));
    });

    testWidgets('leaves out a page the user can no longer open', (
      tester,
    ) async {
      await _pump(
        tester,
        seeded: {
          '/removed/long/ago': _visit(9),
          AppRoutes.bankAdvice: _visit(1),
        },
      );
      await _openFinder(tester);

      expect(_tile('/removed/long/ago'), findsNothing);
      expect(_tile(AppRoutes.bankAdvice), findsOneWidget);
    });

    testWidgets('Clear forgets the history', (tester) async {
      final env = await _pump(
        tester,
        seeded: {AppRoutes.bankAdvice: _visit(3)},
      );
      await _openFinder(tester);

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      expect(env.finder.hasHistory, isFalse);
      expect(find.text('Recent'), findsNothing);
      expect(find.text('Type to find any page you can open.'), findsOneWidget);
    });
  });

  group('typing', () {
    testWidgets('shows what matches, under its drawer group', (tester) async {
      await _pump(tester);
      await _openFinder(tester);

      await _type(tester, 'bank');

      expect(_tile(AppRoutes.bankAdvice), findsOneWidget);
      expect(_rich('Bank Advice'), findsOneWidget);
      expect(find.text('Payroll'), findsWidgets);
      expect(_tile(AppRoutes.payrollSettings), findsNothing);
    });

    testWidgets('switches from lists that share pages to the results', (
      tester,
    ) async {
      // Two pages are both recent and frequent, so they are on screen twice;
      // the swap to results used to trip on the duplicate key.
      await _pump(
        tester,
        seeded: {
          AppRoutes.bankAdvice: _visit(1, minutesAgo: 1),
          AppRoutes.payrollSettings: _visit(6, minutesAgo: 120),
          AppRoutes.myLeaveRequests: _visit(2, minutesAgo: 4000),
        },
      );
      await _openFinder(tester);
      expect(_tile(AppRoutes.payrollSettings), findsNWidgets(2));
      expect(_tile(AppRoutes.myLeaveRequests), findsNWidgets(2));

      await _type(tester, 'pay');
      expect(
        _tile(AppRoutes.payrollSettings, section: 'result'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(_tile(AppRoutes.payrollSettings), findsNWidgets(2));
    });

    testWidgets('finds a page by its group', (tester) async {
      await _pump(tester);
      await _openFinder(tester);

      await _type(tester, 'payroll');

      expect(_tile(AppRoutes.payrollSettings), findsOneWidget);
      expect(_tile(AppRoutes.bankAdvice), findsOneWidget);
    });

    testWidgets('never offers a feature the app has no screen for', (
      tester,
    ) async {
      await _pump(tester);
      await _openFinder(tester);

      await _type(tester, 'built');

      expect(find.text('Not Built Yet'), findsNothing);
      expect(find.textContaining('No page matches'), findsOneWidget);
    });

    testWidgets('says so when nothing matches', (tester) async {
      await _pump(tester);
      await _openFinder(tester);

      await _type(tester, 'zzz');

      expect(find.text('No page matches “zzz”.'), findsOneWidget);
    });

    testWidgets(
      'the clear button empties the field and brings back the lists',
      (tester) async {
        await _pump(tester, seeded: {AppRoutes.bankAdvice: _visit(1)});
        await _openFinder(tester);
        await _type(tester, 'leave');
        expect(find.text('Recent'), findsNothing);

        await tester.tap(find.byTooltip('Clear search'));
        await tester.pumpAndSettle();

        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '',
        );
        expect(find.text('Recent'), findsOneWidget);
      },
    );
  });

  group('choosing a page', () {
    testWidgets('opens it as a drawer tap would, and remembers it', (
      tester,
    ) async {
      final env = await _pump(tester);
      AppNavigation.destinationObserver = env.finder.record;
      await _openFinder(tester);
      await _type(tester, 'bank');

      await tester.tap(_tile(AppRoutes.bankAdvice));
      await tester.pumpAndSettle();

      expect(find.text('Bank Advice Screen'), findsOneWidget);
      expect(find.byType(PageFinderScreen), findsNothing);
      expect(AppNavigation.history.current?.route, AppRoutes.bankAdvice);
      expect(env.finder.recentRoutes(), [AppRoutes.bankAdvice]);
    });

    testWidgets('the keyboard\'s submit opens the best match', (tester) async {
      await _pump(tester);
      await _openFinder(tester);
      await tester.enterText(find.byType(TextField), 'payroll settings');

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('Payroll Settings Screen'), findsOneWidget);
    });

    testWidgets('a page from the recent list opens too', (tester) async {
      await _pump(tester, seeded: {AppRoutes.bankAdvice: _visit(1)});
      await _openFinder(tester);

      await tester.tap(_tile(AppRoutes.bankAdvice));
      await tester.pumpAndSettle();

      expect(find.text('Bank Advice Screen'), findsOneWidget);
    });

    testWidgets('backing out leaves the page it was opened over', (
      tester,
    ) async {
      await _pump(tester);
      await _openFinder(tester);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.byType(PageFinderScreen), findsNothing);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(AppNavigation.history.length, 1);
    });

    testWidgets('choosing the page already shown only closes the finder', (
      tester,
    ) async {
      var asked = 0;
      await _pump(
        tester,
        confirmLeave: () async {
          asked++;
          return true;
        },
      );
      await _openFinder(tester);
      await _type(tester, 'workspace');

      await tester.tap(_tile(_dash));
      await tester.pumpAndSettle();

      expect(find.byType(PageFinderScreen), findsNothing);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(AppNavigation.history.length, 1);
      expect(asked, 0);
    });

    testWidgets('asks about unsaved changes first, and stays if refused', (
      tester,
    ) async {
      var asked = 0;
      await _pump(
        tester,
        confirmLeave: () async {
          asked++;
          return false;
        },
      );
      await _openFinder(tester);
      await _type(tester, 'bank');

      await tester.tap(_tile(AppRoutes.bankAdvice));
      await tester.pumpAndSettle();

      expect(asked, 1);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(AppNavigation.history.current?.route, _dash);
    });

    testWidgets('goes ahead when leaving is confirmed', (tester) async {
      await _pump(tester, confirmLeave: () async => true);
      await _openFinder(tester);
      await _type(tester, 'bank');

      await tester.tap(_tile(AppRoutes.bankAdvice));
      await tester.pumpAndSettle();

      expect(find.text('Bank Advice Screen'), findsOneWidget);
    });
  });
}
