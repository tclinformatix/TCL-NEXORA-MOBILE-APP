import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/screens/shell/app_nav_rail.dart';
import 'package:nexora/screens/shell/nav_destinations.dart';
import 'package:nexora/screens/shell/shell_nav_state.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:provider/provider.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../helpers/form_factors.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

class _FakeCommonRepository extends Fake
    implements CommonPropertiesRepository {}

/// The drawer's user tile reads the signed-in user's name.
class _TestAuthProvider extends FakeAuthProvider {
  /// A superuser, so the sidebar offers Nexora AI too.
  @override
  User get currentUser => User.fromJson({
    'id': '1',
    'username': 'tester',
    'super_user': true,
    'date_joined': '2026-01-01T00:00:00Z',
  });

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
  Size size = const Size(390, 844),
}) async {
  // A phone unless a test says otherwise: only a compact window has a drawer.
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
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
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  tearDown(() {
    AppNavigation.routeTableOverride = null;
    AppNavigation.history = NavigationHistory(maxEntries: 50);
    ShellNavState.instance.resetForTest();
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

  group('wide windows', () {
    final roleRoute = AppRoutes.resolveRoute('permissions', 'role-management');
    final extra = <String, WidgetBuilder>{
      roleRoute: (_) => _shell(roleRoute, 'Roles page'),
      AppRoutes.settings: (_) => _shell(AppRoutes.settings, 'Settings page'),
    };

    Future<void> pump(WidgetTester tester, Size size) => _pumpApp(
      tester,
      size: size,
      extra: extra,
      permissions: _MixedFeatureProvider(),
    );

    bool hasDrawer(WidgetTester tester) =>
        tester.state<ScaffoldState>(find.byType(Scaffold).first).hasDrawer;

    testWidgets('a phone has the drawer and nothing beside the page', (
      tester,
    ) async {
      await pump(tester, FormFactor.phone.size);
      expect(hasDrawer(tester), isTrue);
      expect(find.byType(AppNavRail), findsNothing);
      expect(find.byType(AppDrawer), findsNothing);
    });

    for (final factor in [FormFactor.tablet, FormFactor.narrowDesktop]) {
      testWidgets('${factor.name}: a rail, no drawer; a group opens a flyout '
          'whose screen opens at once', (tester) async {
        await pump(tester, factor.size);
        expect(hasDrawer(tester), isFalse);
        expect(find.byType(AppNavRail), findsOneWidget);

        await tester.tap(find.descendant(
          of: find.byType(AppNavRail),
          matching: find.text('Permissions'),
        ));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Role Management'));
        // No fade beside a permanent menu.
        await tester.pump();
        await tester.pump();
        expect(find.text('Roles page'), findsOneWidget);
        expect(find.text('Dashboard'), findsNothing);
      });
    }

    testWidgets('tablet: the rail menu button opens the whole menu over the '
        'page, and the current screen just closes it', (tester) async {
      await pump(tester, FormFactor.tablet.size);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsOneWidget);

      AppNavigation.switchTo(AppRoutes.settings);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsNothing);
      expect(find.text('Settings page'), findsOneWidget);
    });

    testWidgets('desktop: a sidebar that folds to a rail and back, '
        'remembered', (tester) async {
      await pump(tester, FormFactor.desktop.size);
      expect(hasDrawer(tester), isFalse);
      expect(find.byType(AppDrawer), findsOneWidget);
      expect(find.byType(Drawer), findsNothing);

      await tester.tap(find.byTooltip('Collapse menu'));
      await tester.pumpAndSettle();
      expect(find.byType(AppDrawer), findsNothing);
      expect(find.byType(AppNavRail), findsOneWidget);
      expect(
        await const FlutterSecureStorage().read(key: ShellNavState.storageKey),
        'true',
      );

      await tester.tap(find.byTooltip('Expand menu'));
      await tester.pumpAndSettle();
      expect(find.byType(AppDrawer), findsOneWidget);
    });

    testWidgets('desktop: picking the current screen in the sidebar leaves '
        'it in place', (tester) async {
      await pump(tester, FormFactor.desktop.size);
      AppNavigation.switchTo(AppRoutes.settings);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      expect(find.text('Settings page'), findsOneWidget);
      expect(AppNavigation.history.length, 2);
    });

    testWidgets('desktop: the sidebar keeps its open groups across screens', (
      tester,
    ) async {
      await pump(tester, FormFactor.desktop.size);
      await tester.tap(find.text('Employees'));
      await tester.pumpAndSettle();
      expect(find.text('Employee List'), findsOneWidget);
      AppNavigation.switchTo(AppRoutes.settings);
      await tester.pumpAndSettle();
      expect(find.text('Employee List'), findsOneWidget);
    });

    testWidgets('the rail and the drawer list the same permitted screens', (
      tester,
    ) async {
      final groups = buildNavDestinations(_MixedFeatureProvider().features);
      expect(groups.map((g) => g.key), ['employees', 'permissions']);
      expect(groups.first.children.map((c) => c.label), ['Employee List']);

      await pump(tester, FormFactor.phone.size);
      tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
      await tester.pumpAndSettle();
      expect(find.text('Payroll'), findsNothing);
      expect(find.text('Employees'), findsOneWidget);
    });

    testWidgets('desktop: a top-level screen with history leads with a back '
        'arrow that runs the shell back', (tester) async {
      await pump(tester, FormFactor.desktop.size);
      AppNavigation.routeTableOverride![_b] = (_) => const AppShell(
        currentRoute: _b,
        child: CustomScrollView(
          slivers: [CustomSliverAppBar(title: 'Screen B title')],
        ),
      );
      AppNavigation.switchTo(_b);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Dashboard'), findsOneWidget);
    });

    // The drawer closes itself before opening these; a sidebar has nothing to
    // close, and popping there would take the page instead.
    for (final (tooltip, route) in [
      ('Find a page', AppRoutes.pageFinder),
      ('Nexora AI', AppRoutes.nexoraAi),
    ]) {
      testWidgets('desktop: $tooltip in the sidebar opens over the page, '
          'which is still there on the way back', (tester) async {
        extra[route] = (_) => Scaffold(body: Text('$tooltip page'));
        addTearDown(() => extra.remove(route));
        await pump(tester, FormFactor.desktop.size);

        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();
        expect(find.text('$tooltip page'), findsOneWidget);

        AppRoutes.navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
        expect(find.text('Dashboard'), findsOneWidget);
      });
    }

    testWidgets('phone: no back arrow on a top-level screen', (tester) async {
      await pump(tester, FormFactor.phone.size);
      AppNavigation.routeTableOverride![_b] = (_) => const AppShell(
        currentRoute: _b,
        child: CustomScrollView(
          slivers: [CustomSliverAppBar(title: 'Screen B title')],
        ),
      );
      AppNavigation.switchTo(_b);
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsNothing);
      expect(find.byType(DrawerButton), findsOneWidget);
    });
  });
}

/// Two permitted groups, one screen in Employees withheld, and a Payroll group
/// with no permitted screen at all.
class _MixedFeatureProvider extends FakePermissionsProvider {
  @override
  List<PrimaryFeatureModel> get features => [
    PrimaryFeatureModel(
      id: 10,
      key: 'employees',
      priority: 1,
      icon: Icons.people_outline,
      label: 'Employees',
      hasPermission: true,
      children: [
        SecondaryFeatureModel(
          id: 11,
          priority: 1,
          name: 'employee-list',
          label: 'Employee List',
          hasPermission: true,
        ),
        SecondaryFeatureModel(
          id: 12,
          priority: 2,
          name: 'employee-transfer',
          label: 'Transfers',
          hasPermission: false,
        ),
      ],
    ),
    PrimaryFeatureModel(
      id: 20,
      key: 'payroll',
      priority: 2,
      icon: Icons.payments_outlined,
      label: 'Payroll',
      hasPermission: true,
      children: [
        SecondaryFeatureModel(
          id: 21,
          priority: 1,
          name: 'payroll-run',
          label: 'Payroll Run',
          hasPermission: false,
        ),
      ],
    ),
    ..._PermissionsFeatureProvider().features,
  ];
}
