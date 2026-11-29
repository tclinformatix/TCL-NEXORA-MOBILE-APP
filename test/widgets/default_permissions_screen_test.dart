import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissionProviders/default_bulk_operations_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/permissionRepositories/default_permission_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/permissions/default_operations_screen.dart';
import 'package:nexora/screens/permissions/default_permissions_screen.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/default_permission_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

final List<RouteSettings> _opened = [];

Future<FakeDefaultRepository> _open(
  WidgetTester tester, {
  Widget home = const DefaultPermissionsScreen(),
  FakeDefaultRepository? repository,
  Set<String> denied = const {},
  double height = 2400,
}) async {
  tester.view.physicalSize = Size(420, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _opened.clear();
  final repo = repository ?? FakeDefaultRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        Provider<DefaultPermissionRepository>.value(value: repo),
        ChangeNotifierProvider(
          create: (_) => DefaultBulkOperationsProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: home,
          onGenerateRoute: (settings) {
            _opened.add(settings);
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => Scaffold(body: Text('opened ${settings.name}')),
            );
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Finder _field(String hint) =>
    find.byWidgetPredicate((w) => w is CustomTextFormField && w.hint == hint);

int _tabIndex(WidgetTester tester) =>
    tester.widget<TabBar>(find.byType(TabBar)).controller!.index;

Future<void> _openTab(WidgetTester tester, DefaultPermissionsTab tab) async {
  tester.widget<TabBar>(find.byType(TabBar)).controller!.index = tab.index;
  await tester.pumpAndSettle();
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('opens on the overview with coverage and the grid share', (
    tester,
  ) async {
    await _open(tester);

    expect(_tabIndex(tester), DefaultPermissionsTab.overview.index);
    expect(find.text('General Employee · System role'), findsOneWidget);
    expect(find.text('Covered'), findsOneWidget);
    expect(find.text('Missing'), findsOneWidget);
    expect(
      find.textContaining('The default role grants 1 of 5'),
      findsOneWidget,
    );
    expect(find.text('Edit permissions'), findsOneWidget);
    expect(find.byTooltip('Apply to missing'), findsOneWidget);

    await tester.tap(find.text('Edit permissions'));
    await tester.pumpAndSettle();
    expect(_tabIndex(tester), DefaultPermissionsTab.permissions.index);
  });

  testWidgets('the missing total opens coverage, which searches', (
    tester,
  ) async {
    await _open(tester);

    await tester.tap(find.text('Missing'));
    await tester.pumpAndSettle();
    expect(_tabIndex(tester), DefaultPermissionsTab.coverage.index);
    expect(find.text('Farid Hasan'), findsOneWidget);
    expect(find.text('ID: E8 · Sales · Acme'), findsOneWidget);

    await tester.enterText(_field('Search by name, ID or department…'), 'gita');
    await tester.pumpAndSettle();
    expect(find.text('Farid Hasan'), findsNothing);
    expect(find.text('Gita Sen'), findsOneWidget);
  });

  testWidgets('applying to the missing asks for a reason and refreshes', (
    tester,
  ) async {
    final repository = await _open(tester);
    await _openTab(tester, DefaultPermissionsTab.coverage);

    await tester.tap(find.text('Apply to all 2'));
    await tester.pumpAndSettle();
    expect(
      find.text('Give them to 2 active employees who do not have them.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).last, 'Back-fill');
    await tester.tap(find.text('Apply defaults'));
    await _settleToasts(tester);
    await tester.pumpAndSettle();

    expect(repository.calls, contains('apply "Back-fill"'));
    expect(
      find.text('Every active employee holds the default permissions.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Apply to missing'), findsNothing);
  });

  testWidgets('the summary lists what is granted under a search', (
    tester,
  ) async {
    await _open(tester);
    await _openTab(tester, DefaultPermissionsTab.summary);

    expect(_field('Search module, feature or action…'), findsOneWidget);
    expect(find.text('1 feature · 1 of 3 permissions'), findsOneWidget);
    expect(find.text('Payroll'), findsOneWidget);
    expect(find.text('No access in 1 other module'), findsOneWidget);
  });

  testWidgets('staged changes survive back, then apply to the default role', (
    tester,
  ) async {
    final repository = await _open(tester);
    await _openTab(tester, DefaultPermissionsTab.permissions);

    await tester.tap(find.text('Leave Management'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve').first);
    await tester.pumpAndSettle();
    expect(find.text('1 unsaved change'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard unsaved changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('1 unsaved change'), findsOneWidget);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply changes'));
    await _settleToasts(tester);
    await tester.pumpAndSettle();
    expect(repository.calls, contains('set +leave:approve -'));
    expect(find.text('1 unsaved change'), findsNothing);
    // The overview's counts are read again.
    expect(repository.calls.where((c) => c == 'summary'), hasLength(2));
  });

  testWidgets('without update nothing can be changed', (tester) async {
    await _open(tester, denied: {'update'});

    expect(find.text('Edit permissions'), findsNothing);
    expect(find.byTooltip('Apply to missing'), findsNothing);
    await _openTab(tester, DefaultPermissionsTab.coverage);
    expect(find.text('Farid Hasan'), findsOneWidget);
    expect(find.text('Apply to all 2'), findsNothing);
  });

  testWidgets('a server without the role says so and reads no grid', (
    tester,
  ) async {
    final repository = await _open(
      tester,
      repository: FakeDefaultRepository()
        ..coverage = coverageJson(hasRole: false),
    );

    expect(find.textContaining('has not been set up yet'), findsOneWidget);
    expect(find.byTooltip('Apply to missing'), findsNothing);
    expect(repository.calls, ['summary']);
    await _openTab(tester, DefaultPermissionsTab.permissions);
    expect(
      find.text('The default employee role has not been set up yet.'),
      findsOneWidget,
    );
  });

  testWidgets('a failed load can be retried', (tester) async {
    final repository = FakeDefaultRepository()
      ..readError = ApiException(message: 'Server unavailable');
    await _open(tester, repository: repository);
    expect(find.text('Server unavailable'), findsOneWidget);

    repository.readError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('General Employee · System role'), findsOneWidget);
  });

  testWidgets('without view the page is refused', (tester) async {
    final repository = await _open(tester, denied: {'view'});

    expect(find.byType(NoPermissionDialog), findsOneWidget);
    expect(repository.calls, isEmpty);
  });

  testWidgets('operations open as their own page', (tester) async {
    await _open(tester);

    await tester.tap(find.byTooltip('Operations'));
    await tester.pumpAndSettle();
    expect(_opened.single.name, AppRoutes.defaultPermissionOperations);
  });

  testWidgets('operations count what each changed and can be undone', (
    tester,
  ) async {
    final repository = await _open(
      tester,
      home: const DefaultOperationsScreen(),
    );

    expect(find.text('3 employees'), findsOneWidget);
    expect(find.text('1 role'), findsOneWidget);
    expect(find.text('Undo'), findsNWidgets(2));

    await tester.tap(find.text('Undo').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Undo'));
    await _settleToasts(tester);
    await tester.pumpAndSettle();
    expect(repository.calls, contains('undo 5'));
  });

  testWidgets('operations are read-only without update', (tester) async {
    await _open(
      tester,
      home: const DefaultOperationsScreen(),
      denied: {'update'},
    );

    expect(find.text('3 employees'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
  });
}
