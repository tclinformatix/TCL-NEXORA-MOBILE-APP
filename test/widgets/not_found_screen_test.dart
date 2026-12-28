import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/screens/not_found_screen.dart';
import 'package:provider/provider.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

class _FakeCommonRepository extends Fake
    implements CommonPropertiesRepository {}

const _dash = AppRoutes.dashboardsAnalytics;
const _list = '/test/list';
const _missing = '/test/missing';

Map<String, WidgetBuilder> _screens() => {
  _dash: (_) => const Scaffold(body: Text('Dashboard')),
  _list: (_) => const Scaffold(body: Text('List')),
  _missing: (_) =>
      const NotFoundScreen(currentRoute: _missing, title: 'Payslips'),
};

/// Shows the not-found screen with [before] as the pages visited ahead of it.
Future<void> _open(
  WidgetTester tester, {
  List<String> before = const [],
  Size screen = const Size(400, 800),
}) async {
  tester.view.physicalSize = screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  AppNavigation.routeTableOverride = _screens();
  AppNavigation.history = NavigationHistory(maxEntries: 50)
    ..reset([for (final route in before) HistoryEntry(route)]);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              CommonPropertiesProvider(repository: _FakeCommonRepository()),
        ),
      ],
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        routes: _screens(),
        home: const Scaffold(body: Text('Start')),
      ),
    ),
  );
  AppNavigation.switchTo(_missing);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

String? get _current => AppNavigation.history.current?.route;

void main() {
  tearDown(() {
    AppNavigation.routeTableOverride = null;
    AppNavigation.history = NavigationHistory(maxEntries: 50);
  });

  testWidgets('names the page that was asked for', (tester) async {
    await _open(tester, before: [_dash]);

    expect(find.text('Payslips'), findsOneWidget);
    expect(find.text('404'), findsOneWidget);
    expect(find.text('NOT FOUND'), findsOneWidget);
  });

  testWidgets('Go Back returns to the previous page', (tester) async {
    await _open(tester, before: [_dash, _list]);

    await _tap(tester, 'Go Back');

    expect(find.text('List'), findsOneWidget);
    expect(_current, _list);
  });

  testWidgets('Go Back with no previous page goes Home', (tester) async {
    await _open(tester);

    await _tap(tester, 'Go Back');

    expect(find.text('Dashboard'), findsOneWidget);
    expect(_current, _dash);
    expect(AppNavigation.history.canGoBack, isFalse);
  });

  testWidgets('Back to Home leaves no way back to the missing page', (
    tester,
  ) async {
    await _open(tester, before: [_dash, _list]);

    await _tap(tester, 'Back to Home');

    expect(find.text('Dashboard'), findsOneWidget);
    expect(_current, _dash);
    expect(AppNavigation.goBack(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('List'), findsOneWidget);
  });

  testWidgets('a short screen scrolls to the buttons without overflowing', (
    tester,
  ) async {
    await _open(tester, before: [_dash], screen: const Size(320, 400));

    expect(tester.takeException(), isNull);
    // Dragged as a user would: the app bar is pinned over the top of the page.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await _tap(tester, 'Back to Home');
    expect(find.text('Dashboard'), findsOneWidget);
  });
}
