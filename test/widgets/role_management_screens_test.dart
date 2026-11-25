import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/permissions/role_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissionProviders/role_management_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/permissionRepositories/role_management_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/permissions/role_details_screen.dart';
import 'package:nexora/screens/permissions/role_management_screen.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/timeline_entry.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/role_management_fixtures.dart';

final List<RouteSettings> _opened = [];

Widget _app({
  required FakeRoleRepository repo,
  required Set<String> denied,
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      Provider<RoleManagementRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => RoleManagementProvider(repository: repo),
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
  );
}

void _window(WidgetTester tester, {double width = 420, double height = 2400}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<FakeRoleRepository> _openList(
  WidgetTester tester, {
  FakeRoleRepository? repository,
  Set<String> denied = const {},
}) async {
  _window(tester);
  _opened.clear();
  final repo = repository ?? FakeRoleRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const RoleManagementScreen()),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Pushed over a blank page so that back and the pop after a delete have
/// somewhere to go.
Future<FakeRoleRepository> _openDetails(
  WidgetTester tester, {
  FakeRoleRepository? repository,
  Set<String> denied = const {},
  int id = 1,
  RoleDetailsTab tab = RoleDetailsTab.summary,
}) async {
  _window(tester);
  final repo = repository ?? FakeRoleRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const Scaffold()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => RoleDetailsScreen(
        args: RoleDetailsArgs(roleId: id, tab: tab),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The shared `SelectionModeBar` is too wide in the test font.
void _ignoreRenderOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('list', () {
    testWidgets('shows the totals and each role', (tester) async {
      await _openList(tester);

      expect(find.text('All roles'), findsOneWidget);
      expect(find.text('11'), findsOneWidget);
      expect(find.text('Finance Manager'), findsOneWidget);
      expect(find.text('General Employee'), findsOneWidget);
      expect(find.text('9 members'), findsOneWidget);
    });

    testWidgets('a total narrows the list', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.text('System').first);
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['type'], 'system');
    });

    testWidgets('a card opens the role', (tester) async {
      await _openList(tester);

      await tester.tap(find.text('Finance Manager'));
      await tester.pumpAndSettle();

      expect(_opened.single.name, AppRoutes.roleDetails);
      expect((_opened.single.arguments! as RoleDetailsArgs).roleId, 1);
    });

    testWidgets('a system role offers history only', (tester) async {
      await _openList(tester);

      await tester.tap(find.byTooltip('Role actions').last);
      await tester.pumpAndSettle();

      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('creating a role opens its permissions', (tester) async {
      final repo = await _openList(
        tester,
        denied: {PermissionAction.auditViewModel},
      );

      await tester.tap(find.byTooltip('Create Role'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(1), 'Auditor');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Role'));
      await tester.pumpAndSettle();

      expect(repo.calls, ['create Auditor']);
      final args = _opened.single.arguments! as RoleDetailsArgs;
      expect(args.roleId, 3);
      expect(args.tab, RoleDetailsTab.permissions);
      await _settleToasts(tester);
    });

    testWidgets('deleting asks for the name when someone loses access', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Role actions').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      final button = find.widgetWithText(ElevatedButton, 'Delete role');
      expect(tester.widget<ElevatedButton>(button).onPressed, isNull);

      await tester.enterText(
        find.byType(TextFormField).last,
        'Finance Manager',
      );
      await tester.pump();
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(repo.calls, ['delete 1']);
      expect(find.text('Finance Manager'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('picked roles can be granted everything', (tester) async {
      _ignoreRenderOverflow();
      final repo = await _openList(tester);

      await tester.longPress(find.text('Finance Manager'));
      await tester.pumpAndSettle();
      expect(find.text('1 Selected'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Grant all'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['preview grant [1]']);
      expect(find.textContaining('46 new'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Grant all').last);
      await tester.pumpAndSettle();
      expect(repo.calls, contains('bulk grant "" ""'));
      await _settleToasts(tester);
    });

    testWidgets('the operations log undoes a change', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Access actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bulk Operations'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Undo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Undo'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('undo 7'));

      // Closing the sheet re-reads the list behind it.
      final reads = repo.listQueries.length;
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(repo.listQueries.length, reads + 1);
      await _settleToasts(tester);
    });

    testWidgets('the access log lists changes', (tester) async {
      final repo = await _openList(tester);

      await tester.tap(find.byTooltip('Access actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Access Change Log'));
      await tester.pumpAndSettle();

      expect(find.textContaining("Granted 'view'"), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Revoked'));
      await tester.pumpAndSettle();
      expect(repo.calls.last, 'log 1 REVOKE');
    });

    testWidgets('without view there is only the notice', (tester) async {
      final repo = await _openList(tester, denied: {PermissionAction.view});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });
  });

  group('details', () {
    testWidgets('the summary lists what the role grants', (tester) async {
      await _openDetails(tester);

      expect(find.textContaining('grants 1 of 5 permissions'), findsOneWidget);
      expect(find.text('No access in 1 other module'), findsOneWidget);
      expect(find.byType(ExpandableFab), findsOneWidget);
    });

    testWidgets('a system role cannot be edited from here', (tester) async {
      await _openDetails(tester, id: 2);

      expect(find.textContaining('This is a system role'), findsOneWidget);
      expect(find.byType(ExpandableFab), findsNothing);
    });

    testWidgets('a role that is gone says so', (tester) async {
      await _openDetails(tester, id: 99);

      expect(find.textContaining('no longer exists'), findsOneWidget);
    });

    testWidgets('permission changes are staged, confirmed and applied', (
      tester,
    ) async {
      final repo = await _openDetails(tester, tab: RoleDetailsTab.permissions);

      await tester.tap(find.text('Payroll'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Grant all of Payroll Run'));
      await tester.pumpAndSettle();
      expect(find.text('1 unsaved change'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Apply'));
      await tester.pumpAndSettle();
      expect(find.text('payroll-run: create'), findsOneWidget);
      await tester.tap(find.text('Apply changes'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('apply +payroll-run:create -'));
      expect(find.text('1 unsaved change'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('leaving with unsaved changes asks first', (tester) async {
      await _openDetails(tester, tab: RoleDetailsTab.permissions);
      await tester.tap(find.text('Leave Management'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Grant all of Leave'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);

      await tester.tap(find.text('Discard').last);
      await tester.pumpAndSettle();
      expect(find.byType(RoleDetailsScreen), findsNothing);
    });

    testWidgets('without edit rights the toggles are inert', (tester) async {
      await _openDetails(
        tester,
        tab: RoleDetailsTab.permissions,
        denied: {PermissionAction.create, PermissionAction.update},
      );
      await tester.tap(find.text('Payroll'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Grant all of Payroll Run'), findsNothing);
      await tester.tap(find.text('Create'));
      await tester.pump();
      expect(find.text('1 unsaved change'), findsNothing);
    });

    testWidgets('members are added from their tab', (tester) async {
      final repo = await _openDetails(tester, tab: RoleDetailsTab.members);

      await tester.tap(find.text('Bashir Khan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Apply'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply changes'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('add E2'));
      await _settleToasts(tester);
    });

    testWidgets('data scope is changed from its tab', (tester) async {
      final repo = await _openDetails(tester, tab: RoleDetailsTab.scope);

      await tester.tap(find.text('Globex'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sylhet Office'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Apply'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply changes'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('assign [2] [20]'));
      await _settleToasts(tester);
    });

    testWidgets('history is read when its tab opens', (tester) async {
      await _openDetails(tester, tab: RoleDetailsTab.history);

      // The shared timeline keeps an entry's headline behind a tap.
      await tester.tap(find.byType(TimelineEntry));
      await tester.pumpAndSettle();
      expect(find.text('Role created'), findsOneWidget);
    });

    testWidgets('an inactive role keeps its scope read-only', (tester) async {
      final repo = FakeRoleRepository()
        ..roles = <RoleModel>[role(active: false)];
      await _openDetails(tester, repository: repo, tab: RoleDetailsTab.scope);

      expect(find.textContaining('cannot be changed'), findsOneWidget);
      await tester.tap(find.text('Globex'));
      await tester.pump();
      expect(find.widgetWithText(ElevatedButton, 'Apply'), findsNothing);
    });
  });
}
