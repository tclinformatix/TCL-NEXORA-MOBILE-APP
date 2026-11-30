import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:provider/provider.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

class _FakeCommonRepository extends Fake
    implements CommonPropertiesRepository {}

/// The drawer's user tile reads the signed-in user's name.
class _TestAuthProvider extends FakeAuthProvider {
  @override
  String? get userName => 'Tester';
}

const _dash = AppRoutes.dashboardsAnalytics;
const _a = '/test/a';
const _b = '/test/b';
const _sub = '/test/a/sub';
const _guarded = '/test/guarded';

Widget _shell(String route, String label) => AppShell(
  currentRoute: route,
  child: Center(child: Text(label)),
);

/// A signed-in user whose drawer lists the Permissions features.
class _PermissionsFeatureProvider extends FakePermissionsProvider {
  @override
  List<PrimaryFeatureModel> get features => [
    PrimaryFeatureModel(
      id: 1,
      key: 'permissions',
      priority: 1,
      icon: Icons.lock_outline_rounded,
      label: 'Permissions',
      hasPermission: true,
      children: [
        SecondaryFeatureModel(
          id: 2,
          priority: 1,
          name: 'role-management',
          label: 'Role Management',
          hasPermission: true,
        ),
      ],
    ),
  ];
}

Future<void> _pumpApp(
  WidgetTester tester, {
  Map<String, WidgetBuilder> extra = const {},
  PermissionsProvider? permissions,
}) async {
  AppNavigation.routeTableOverride = {
    ...extra,
    _dash: (_) => _shell(_dash, 'Dashboard'),
    _a: (_) => _shell(_a, 'Screen A'),
    _b: (_) => _shell(_b, 'Screen B'),
    _sub: (_) => _shell(_sub, 'Sub of A'),
  };
  AppNavigation.history = NavigationHistory(maxEntries: 50)
    ..reset([const HistoryEntry(_dash)]);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _TestAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: permissions ?? FakePermissionsProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              CommonPropertiesProvider(repository: _FakeCommonRepository()),
        ),
      ],
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        initialRoute: _dash,
        routes: AppNavigation.routeTableOverride!,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    AppNavigation.routeTableOverride = null;
    AppNavigation.history = NavigationHistory(maxEntries: 50);
  });

  for (final withFeatures in [false, true]) {
    testWidgets('the drawer has one header over its System entries '
        '${withFeatures ? 'with' : 'without'} Permissions features', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(500, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpApp(
        tester,
        permissions: withFeatures ? _PermissionsFeatureProvider() : null,
      );
      tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
      await tester.pumpAndSettle();

      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(find.text('System'), findsOneWidget);
      expect(top('System'), lessThan(top('Settings')));
      expect(top('Settings'), lessThan(top('About App')));
      if (withFeatures) {
        expect(top('System'), lessThan(top('Permissions')));
        expect(top('Permissions'), lessThan(top('Settings')));
      } else {
        expect(find.text('Permissions'), findsNothing);
      }
    });
  }

  testWidgets('back retraces drawer switches, then asks to exit', (
    tester,
  ) async {
    await _pumpApp(tester);
    expect(find.text('Dashboard'), findsOneWidget);

    AppNavigation.switchTo(_a);
    await tester.pumpAndSettle();
    AppNavigation.switchTo(_b);
    await tester.pumpAndSettle();
    expect(find.text('Screen B'), findsOneWidget);
    expect(AppRoutes.navigatorKey.currentState!.canPop(), isFalse);

    await _back(tester);
    expect(find.text('Screen A'), findsOneWidget);

    await _back(tester);
    expect(find.text('Dashboard'), findsOneWidget);

    await _back(tester);
    expect(find.text('Are you sure you want to exit?'), findsOneWidget);

    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Are you sure you want to exit?'), findsNothing);
  });

  testWidgets('going to the dashboard again keeps earlier pages reachable', (
    tester,
  ) async {
    await _pumpApp(tester);
    AppNavigation.switchTo(_a);
    await tester.pumpAndSettle();
    AppNavigation.switchTo(_dash);
    await tester.pumpAndSettle();

    await _back(tester);
    expect(find.text('Screen A'), findsOneWidget);
    await _back(tester);
    expect(find.text('Dashboard'), findsOneWidget);
    await _back(tester);
    expect(find.text('Are you sure you want to exit?'), findsOneWidget);
  });

  testWidgets('a screen pushed on top pops normally and leaves history', (
    tester,
  ) async {
    await _pumpApp(tester);
    AppNavigation.switchTo(_a);
    await tester.pumpAndSettle();

    AppRoutes.navigatorKey.currentState!.pushNamed(_sub);
    await tester.pumpAndSettle();
    expect(find.text('Sub of A'), findsOneWidget);

    await _back(tester);
    expect(find.text('Screen A'), findsOneWidget);
    expect(AppNavigation.history.length, 2);
    expect(find.text('Are you sure you want to exit?'), findsNothing);
  });

  testWidgets('replaceCurrent swaps the entry so back skips it', (
    tester,
  ) async {
    await _pumpApp(tester);
    AppNavigation.switchTo(_a);
    await tester.pumpAndSettle();
    AppNavigation.replaceCurrent(_b);
    await tester.pumpAndSettle();
    expect(find.text('Screen B'), findsOneWidget);

    await _back(tester);
    expect(find.text('Dashboard'), findsOneWidget);
  });

  testWidgets('back with the drawer open closes only the drawer', (
    tester,
  ) async {
    await _pumpApp(tester);
    AppNavigation.switchTo(_a);
    await tester.pumpAndSettle();

    tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
    await tester.pumpAndSettle();
    expect(
      tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
      isTrue,
    );

    await _back(tester);
    expect(
      tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
      isFalse,
    );
    expect(find.text('Screen A'), findsOneWidget);
    expect(AppNavigation.history.length, 2);
    expect(find.text('Are you sure you want to exit?'), findsNothing);
  });

  testWidgets('a screen may refuse to be left by back or the drawer', (
    tester,
  ) async {
    var allow = false;
    var asked = 0;
    await _pumpApp(
      tester,
      extra: {
        _guarded: (_) => AppShell(
          currentRoute: _guarded,
          confirmLeave: () async {
            asked++;
            return allow;
          },
          child: const Center(child: Text('Guarded')),
        ),
        AppRoutes.settings: (_) => _shell(AppRoutes.settings, 'Settings page'),
      },
    );
    AppNavigation.switchTo(_guarded);
    await tester.pumpAndSettle();

    await _back(tester);
    expect(asked, 1);
    expect(find.text('Guarded'), findsOneWidget);

    tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    expect(asked, 2);
    expect(find.text('Settings page'), findsNothing);

    allow = true;
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    expect(find.text('Settings page'), findsOneWidget);
  });

  testWidgets('launch resets the history to the dashboard', (tester) async {
    await _pumpApp(tester);
    AppNavigation.switchTo(_a);
    await tester.pumpAndSettle();

    AppNavigation.launch();
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
    expect(AppNavigation.history.length, 1);

    await _back(tester);
    expect(find.text('Are you sure you want to exit?'), findsOneWidget);
  });
}
