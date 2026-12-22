import 'package:flutter/gestures.dart' show kBackMouseButton, PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/app/nexora_app.dart' show ClearFocusObserver;
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/screens/shell/shell_nav_state.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/details_selection_area.dart';
import 'package:provider/provider.dart';

import '../helpers/form_factors.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

class _FakeCommonRepository extends Fake implements CommonPropertiesRepository {}

class _TestAuthProvider extends FakeAuthProvider {
  @override
  String? get userName => 'Tester';
}

const _dash = AppRoutes.dashboardsAnalytics;
const _a = '/test/a';
const _b = '/test/b';
const _sub = '/test/a/sub';
const _details = '/test/details';
const _plain = '/test/plain';

const _exitPrompt = 'Are you sure you want to exit?';

/// A list screen wired like the pilots: search, refresh, new.
class _ListScreen extends StatefulWidget {
  const _ListScreen();
  @override
  State<_ListScreen> createState() => _ListScreenState();
}

int _refreshes = 0;
int _news = 0;

class _ListScreenState extends State<_ListScreen> {
  final _search = TextEditingController(text: 'old query');
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScreenActions(
    onRefresh: () => _refreshes++,
    onNew: () => _news++,
    searchFocusNode: _searchFocus,
    searchController: _search,
    child: Column(
      children: [
        TextField(
          key: const Key('search'),
          controller: _search,
          focusNode: _searchFocus,
          decoration: InputDecoration(
            suffixIcon: Builder(
              builder: (context) => IconButton(
                tooltip: 'Filters',
                onPressed: () => Scaffold.of(context).openEndDrawer(),
                icon: const Icon(Icons.filter_alt_rounded),
              ),
            ),
          ),
        ),
        const TextField(key: Key('other')),
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppDialog<void>(
              context: context,
              builder: (_) => const AlertDialog(content: Text('An alert')),
            ),
            child: const Text('open alert'),
          ),
        ),
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppSheet<void>(
              context: context,
              builder: (_) => const SizedBox(height: 200, child: Text('A sheet')),
            ),
            child: const Text('open sheet'),
          ),
        ),
      ],
    ),
  );
}

Widget _shell(String route, Widget child, {Widget? endDrawer}) =>
    AppShell(currentRoute: route, endDrawer: endDrawer, child: child);

Future<void> _pumpApp(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
  TargetPlatform? platform,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  AppNavigation.routeTableOverride = {
    _dash: (_) => _shell(_dash, const Center(child: Text('Dashboard'))),
    _a: (_) => _shell(_a, const _ListScreen(), endDrawer: const Text('Filters panel')),
    _b: (_) => _shell(_b, const Center(child: Text('Screen B'))),
    _sub: (_) => _shell(_sub, const Center(child: Text('Sub of A'))),
    _details: (_) => _shell(
      _details,
      const DetailsSelectionArea(
        child: ScreenActionsProbe(child: Center(child: Text('Some detail text'))),
      ),
    ),
    _plain: (_) => const Scaffold(body: Center(child: Text('Plain page'))),
  };
  AppNavigation.history = NavigationHistory(maxEntries: 50)
    ..reset([const HistoryEntry(_dash)]);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _TestAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(value: FakePermissionsProvider()),
        ChangeNotifierProvider(
          create: (_) => CommonPropertiesProvider(repository: _FakeCommonRepository()),
        ),
      ],
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        initialRoute: _dash,
        routes: AppNavigation.routeTableOverride!,
        // As the app: it unfocuses on every navigation.
        navigatorObservers: [ClearFocusObserver()],
        builder: (context, child) => AppShortcuts(platform: platform, child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A screen with only a refresh handler, for the details page.
class ScreenActionsProbe extends StatelessWidget {
  final Widget child;
  const ScreenActionsProbe({super.key, required this.child});
  @override
  Widget build(BuildContext context) =>
      ScreenActions(onRefresh: () => _refreshes++, child: child);
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key, {LogicalKeyboardKey? hold}) async {
  if (hold != null) await tester.sendKeyDownEvent(hold);
  await tester.sendKeyEvent(key);
  if (hold != null) await tester.sendKeyUpEvent(hold);
  await tester.pumpAndSettle();
}

Future<void> _esc(WidgetTester tester) => _key(tester, LogicalKeyboardKey.escape);
Future<void> _altLeft(WidgetTester tester) =>
    _key(tester, LogicalKeyboardKey.arrowLeft, hold: LogicalKeyboardKey.altLeft);
Future<void> _ctrl(WidgetTester tester, LogicalKeyboardKey key) =>
    _key(tester, key, hold: LogicalKeyboardKey.controlLeft);

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    _refreshes = 0;
    _news = 0;
  });
  tearDown(() {
    AppNavigation.routeTableOverride = null;
    AppNavigation.history = NavigationHistory(maxEntries: 50);
    ShellNavState.instance.resetForTest();
    AppShortcutTargets.resetForTest();
  });

  group('Esc', () {
    testWidgets('on a top-level page does nothing, never the exit prompt', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_b);
      await tester.pumpAndSettle();
      await _esc(tester);
      expect(find.text('Screen B'), findsOneWidget);
      expect(find.text(_exitPrompt), findsNothing);
    });

    testWidgets('pops a page pushed on top, then stops', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      AppRoutes.navigatorKey.currentState!.pushNamed(_sub);
      await tester.pumpAndSettle();
      expect(find.text('Sub of A'), findsOneWidget);

      await _esc(tester);
      expect(find.text('Sub of A'), findsNothing);
      expect(find.byType(_ListScreen), findsOneWidget);
      await _esc(tester);
      expect(find.byType(_ListScreen), findsOneWidget);
      expect(find.text(_exitPrompt), findsNothing);
    });

    testWidgets('pops a pushed page with no shell', (tester) async {
      await _pumpApp(tester);
      AppRoutes.navigatorKey.currentState!.pushNamed(_plain);
      await tester.pumpAndSettle();
      await _esc(tester);
      expect(find.text('Plain page'), findsNothing);
      expect(find.text('Dashboard'), findsOneWidget);
    });

    testWidgets('closes the end drawer', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      tester.state<ScaffoldState>(find.byType(Scaffold).last).openEndDrawer();
      await tester.pumpAndSettle();
      expect(find.text('Filters panel'), findsOneWidget);
      await _esc(tester);
      expect(find.text('Filters panel'), findsNothing);
      expect(find.byType(_ListScreen), findsOneWidget);
    });

    testWidgets('closes the end drawer opened by a click', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filters'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.text('Filters panel'), findsOneWidget);
      await _esc(tester);
      expect(find.text('Filters panel'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('keep working after many pushes and pops', (tester) async {
      // Each navigation unfocuses; unfocusing a scope climbs to its parent,
      // and at the root scope no Shortcuts hear any key.
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        AppRoutes.navigatorKey.currentState!.pushNamed(_sub);
        await tester.pumpAndSettle();
        await _esc(tester);
        expect(find.text('Sub of A'), findsNothing, reason: 'pop $i');
      }
      expect(FocusManager.instance.primaryFocus, isNot(FocusManager.instance.rootScope));
      await _ctrl(tester, LogicalKeyboardKey.keyR);
      expect(_refreshes, 1);
    });

    testWidgets('closes the end drawer after details, a new page and back', (tester) async {
      // The Linux run that found the root-scope focus loss, step for step.
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      AppRoutes.navigatorKey.currentState!.pushNamed(_details);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Some detail text'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await _esc(tester);
      AppRoutes.navigatorKey.currentState!.pushNamed(_sub);
      await tester.pumpAndSettle();
      await _esc(tester);
      expect(find.text('Sub of A'), findsNothing);
      await tester.tap(find.byTooltip('Filters'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await _esc(tester);
      expect(find.text('Filters panel'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('closes the phone drawer', (tester) async {
      await _pumpApp(tester, size: FormFactor.phone.size);
      tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
      await tester.pumpAndSettle();
      final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold).first);
      expect(scaffold.isDrawerOpen, isTrue);
      await _esc(tester);
      expect(scaffold.isDrawerOpen, isFalse);
      expect(find.text(_exitPrompt), findsNothing);
    });

    for (final (label, opener, body) in [
      ('an alert dialog', 'open alert', 'An alert'),
      ('a sheet shown as a dialog', 'open sheet', 'A sheet'),
    ]) {
      testWidgets('closes $label and leaves the page', (tester) async {
        await _pumpApp(tester);
        AppNavigation.switchTo(_a);
        await tester.pumpAndSettle();
        await tester.tap(find.text(opener));
        await tester.pumpAndSettle();
        expect(find.text(body), findsOneWidget);
        await _esc(tester);
        expect(find.text(body), findsNothing);
        expect(find.byType(_ListScreen), findsOneWidget);
      });
    }

    testWidgets('closes a dialog after its selectable text was clicked', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      showDialog<void>(
        context: AppRoutes.navigatorKey.currentContext!,
        builder: (_) => const Dialog(
          child: DetailsSelectionArea(child: Text('Selectable in dialog')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selectable in dialog'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await _esc(tester);
      expect(find.text('Selectable in dialog'), findsNothing);
      expect(find.byType(_ListScreen), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('closes a phone bottom sheet', (tester) async {
      await _pumpApp(tester, size: FormFactor.phone.size);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await _esc(tester);
      expect(find.text('A sheet'), findsNothing);
    });
  });

  group('back', () {
    testWidgets('Alt+Left retraces history and never asks to exit', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      AppNavigation.switchTo(_b);
      await tester.pumpAndSettle();

      await _altLeft(tester);
      expect(find.byType(_ListScreen), findsOneWidget);
      await _altLeft(tester);
      expect(find.text('Dashboard'), findsOneWidget);
      await _altLeft(tester);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text(_exitPrompt), findsNothing);
    });

    testWidgets('Alt+Left pops a pushed page', (tester) async {
      await _pumpApp(tester);
      AppRoutes.navigatorKey.currentState!.pushNamed(_sub);
      await tester.pumpAndSettle();
      await _altLeft(tester);
      expect(find.text('Sub of A'), findsNothing);
      expect(find.text('Dashboard'), findsOneWidget);
    });

    testWidgets('Cmd+[ is back on macOS', (tester) async {
      await _pumpApp(tester, platform: TargetPlatform.macOS);
      AppNavigation.switchTo(_b);
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.bracketLeft, hold: LogicalKeyboardKey.metaLeft);
      expect(find.text('Dashboard'), findsOneWidget);
    });

    testWidgets('the mouse back button retraces history', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_b);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Screen B')),
        kind: PointerDeviceKind.mouse,
        buttons: kBackMouseButton,
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Dashboard'), findsOneWidget);
    });
  });

  group('screen shortcuts', () {
    for (final size in [const Size(1440, 900), FormFactor.phone.size]) {
      testWidgets('Ctrl+F, Ctrl+R, F5 and Ctrl+N reach the screen at $size', (tester) async {
        await _pumpApp(tester, size: size);
        AppNavigation.switchTo(_a);
        await tester.pumpAndSettle();
        // Straight after a route switch: nothing has been clicked.

        await _ctrl(tester, LogicalKeyboardKey.keyR);
        await _key(tester, LogicalKeyboardKey.f5);
        expect(_refreshes, 2);

        await _ctrl(tester, LogicalKeyboardKey.keyF);
        final search = tester.widget<TextField>(find.byKey(const Key('search')));
        expect(search.focusNode!.hasFocus, isTrue);
        expect(search.controller!.selection, const TextSelection(baseOffset: 0, extentOffset: 9));

        await _ctrl(tester, LogicalKeyboardKey.keyN);
        expect(_news, 1);
      });
    }

    testWidgets('Ctrl+N in a text field runs New and types nothing', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('other')));
      await tester.pumpAndSettle();
      await _ctrl(tester, LogicalKeyboardKey.keyN);
      expect(_news, 1);
      final other = tester.widget<TextField>(find.byKey(const Key('other')));
      expect(other.controller?.text ?? '', isEmpty);
    });

    testWidgets('are off while a dialog is over the screen', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      await tester.tap(find.text('open alert'));
      await tester.pumpAndSettle();
      await _ctrl(tester, LogicalKeyboardKey.keyR);
      await _ctrl(tester, LogicalKeyboardKey.keyN);
      expect((_refreshes, _news), (0, 0));
    });

    testWidgets('a screen without them leaves the keys alone', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_b);
      await tester.pumpAndSettle();
      await _ctrl(tester, LogicalKeyboardKey.keyR);
      expect(_refreshes, 0);
    });

    testWidgets('work on a details page after its text was clicked', (tester) async {
      await _pumpApp(tester);
      AppNavigation.switchTo(_a);
      await tester.pumpAndSettle();
      AppRoutes.navigatorKey.currentState!.pushNamed(_details);
      await tester.pumpAndSettle();
      // A mouse click, as on desktop: it focuses the SelectableRegion,
      // whose own DismissIntent action must not swallow Esc.
      await tester.tap(find.text('Some detail text'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<SelectableRegion>(),
        isNotNull,
      );

      await _ctrl(tester, LogicalKeyboardKey.keyR);
      expect(_refreshes, 1);
      await _esc(tester);
      expect(find.text('Some detail text'), findsNothing);
      expect(find.byType(_ListScreen), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });
}
