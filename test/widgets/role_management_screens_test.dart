import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/permissions/role_access_models.dart';
import 'package:nexora/models/permissions/role_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissionProviders/role_access_log_provider.dart';
import 'package:nexora/providers/permissionProviders/role_bulk_operations_provider.dart';
import 'package:nexora/providers/permissionProviders/role_management_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/permissionRepositories/role_management_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/permissions/role_access_log_screen.dart';
import 'package:nexora/screens/permissions/role_bulk_operations_screen.dart';
import 'package:nexora/screens/permissions/role_details_screen.dart';
import 'package:nexora/screens/permissions/role_management_screen.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/filters/entity_filter_dropdown.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/audit_history_timeline_list.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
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
      ChangeNotifierProvider(
        create: (_) => RoleBulkOperationsProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => RoleAccessLogProvider(repository: repo),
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
  RoleDetailsTab tab = RoleDetailsTab.overview,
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

/// One of the pushed log screens, over a blank page so back has somewhere to go.
Future<FakeRoleRepository> _openScreen(
  WidgetTester tester,
  Widget screen, {
  FakeRoleRepository? repository,
  Set<String> denied = const {},
}) async {
  _window(tester);
  final repo = repository ?? FakeRoleRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const Scaffold()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(builder: (_) => screen),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The field a hint belongs to.
Finder _field(String hint) =>
    find.byWidgetPredicate((w) => w is CustomTextFormField && w.hint == hint);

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

    testWidgets('the logs are screens of their own', (tester) async {
      final repo = await _openList(tester);

      for (final (label, route) in [
        ('Bulk Operations', AppRoutes.roleBulkOperations),
        ('Access Change Log', AppRoutes.roleAccessLog),
      ]) {
        _opened.clear();
        final reads = repo.listQueries.length;
        await tester.tap(find.byTooltip('Access actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(_opened.single.name, route);
        AppRoutes.navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
        // Only an undo can change the roles behind.
        expect(
          repo.listQueries.length,
          route == AppRoutes.roleBulkOperations ? reads + 1 : reads,
        );
      }
    });

    testWidgets('without view there is only the notice', (tester) async {
      final repo = await _openList(tester, denied: {PermissionAction.view});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });
  });

  group('details', () {
    testWidgets('the overview comes first and leads to the grid', (
      tester,
    ) async {
      await _openDetails(tester);

      expect(
        tester.widget<TabBar>(find.byType(TabBar)).controller!.index,
        RoleDetailsTab.overview.index,
      );
      expect(RoleDetailsTab.overview.index, 0);
      expect(find.textContaining('grants 1 of 5 permissions'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('No access in 1 other module'), findsNothing);

      await tester.tap(find.text('Edit permissions'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TabBar>(find.byType(TabBar)).controller!.index,
        RoleDetailsTab.permissions.index,
      );
    });

    testWidgets('the summary lists what the role grants', (tester) async {
      await _openDetails(tester, tab: RoleDetailsTab.summary);

      expect(find.text('Payroll'), findsOneWidget);
      expect(find.text('No access in 1 other module'), findsOneWidget);
      expect(find.textContaining('grants 1 of 5'), findsNothing);
      expect(find.byType(ExpandableFab), findsOneWidget);
    });

    testWidgets('the summary search stays at the top of its tab', (
      tester,
    ) async {
      await _openDetails(tester, tab: RoleDetailsTab.summary);
      tester.view.physicalSize = const Size(420, 360);
      await tester.pumpAndSettle();

      final field = _field('Search module, feature or action…');
      final before = tester.getTopLeft(field).dy;
      final cardBefore = tester.getTopLeft(find.text('Payroll')).dy;
      await tester.tap(find.text('Payroll'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Payroll'), const Offset(0, -60));
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(find.text('Payroll')).dy, lessThan(cardBefore));
      expect(tester.getTopLeft(field).dy, before);
    });

    testWidgets('a system role cannot be edited from here', (tester) async {
      await _openDetails(tester, id: 2);
      expect(find.textContaining('This is a system role'), findsOneWidget);

      await tester.tap(find.text('Summary'));
      await tester.pumpAndSettle();
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('View Role History'), findsOneWidget);
      expect(find.byTooltip('Edit Role'), findsNothing);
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

    testWidgets('history opens in a sheet from the summary', (tester) async {
      await _openDetails(tester, tab: RoleDetailsTab.summary);
      expect(
        find.descendant(
          of: find.byType(TabBar),
          matching: find.text('History'),
        ),
        findsNothing,
      );

      // The expandable FAB: open it, then take the history action.
      await tester.tap(find.byType(FloatingActionButton).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('View Role History'));
      await tester.pumpAndSettle();

      expect(find.text('Role History'), findsOneWidget);
      // The shared timeline keeps an entry's headline behind a tap.
      await tester.tap(find.byType(TimelineEntry));
      await tester.pumpAndSettle();
      expect(find.text('Role created'), findsOneWidget);
    });

    testWidgets('the app bar has no refresh and a green grant all', (
      tester,
    ) async {
      await _openDetails(tester);

      expect(find.byTooltip('Refresh'), findsNothing);
      final grant = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.verified_user_outlined),
      );
      expect(grant.color, Colors.green);
    });

    for (final (tab, hint, row) in [
      (RoleDetailsTab.members, 'Search by name, ID or department…', 'Person 4'),
      (RoleDetailsTab.scope, 'Search companies and locations…', 'Company 4'),
    ]) {
      testWidgets('the ${tab.label} list scrolls under a fixed search field', (
        tester,
      ) async {
        final repo = FakeRoleRepository()
          ..directory = [
            for (var i = 0; i < 60; i++) employee('E$i', 'Person $i'),
          ]
          ..scopeOptions = ScopeOptions(
            companies: [
              for (var i = 0; i < 60; i++)
                ScopeCompany(id: i, name: 'Company $i'),
            ],
          );
        // From a scrolled overview too: nothing may carry over to the header.
        await _openDetails(tester, repository: repo);
        tester.view.physicalSize = const Size(420, 600);
        await tester.pumpAndSettle();
        await tester.drag(find.text('Created'), const Offset(0, -300));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.descendant(
            of: find.byType(TabBar),
            matching: find.text(tab.label),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(TabBar),
            matching: find.text(tab.label),
          ),
        );
        await tester.pumpAndSettle();

        final field = _field(hint);
        final before = tester.getTopLeft(field).dy;
        final tabsBottom = tester.getBottomLeft(find.byType(TabBar)).dy;
        expect(before, greaterThanOrEqualTo(tabsBottom));

        await tester.drag(find.text(row), const Offset(0, -500));
        await tester.pumpAndSettle();

        expect(find.text(row), findsNothing);
        expect(tester.getTopLeft(field).dy, before);
      });
    }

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

  group('bulk operations screen', () {
    testWidgets('lists the runs with the pagination bar and undoes one', (
      tester,
    ) async {
      final repo = await _openScreen(tester, const RoleBulkOperationsScreen());

      expect(find.text('#7'), findsOneWidget);
      expect(find.text('Reason: Cleanup'), findsOneWidget);
      expect(find.byType(PaginationNavigationWidget), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Undo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Undo'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('undo 7'));
      await _settleToasts(tester);
    });

    testWidgets('a conflicting undo can be forced', (tester) async {
      final repo = FakeRoleRepository()
        ..undoConflict = ApiException(
          statusCode: 409,
          message: 'Later changes',
          details: {
            'conflicts': [
              {'id': 8, 'operation': 'GRANT_ALL'},
            ],
          },
        );
      await _openScreen(
        tester,
        const RoleBulkOperationsScreen(),
        repository: repo,
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'Undo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Undo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('#8 grant all'), findsOneWidget);
      await tester.tap(find.text('Force undo'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('undo 7 force'));
      await _settleToasts(tester);
    });

    testWidgets('without a bulk permission there is only the notice', (
      tester,
    ) async {
      final repo = await _openScreen(
        tester,
        const RoleBulkOperationsScreen(),
        denied: {PermissionAction.grantAll, PermissionAction.revokeAll},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.calls, isEmpty);
    });
  });

  group('access log screen', () {
    testWidgets('a card opens its changes as audit history shows them', (
      tester,
    ) async {
      await _openScreen(tester, const RoleAccessLogScreen());

      expect(find.textContaining("Granted 'view'"), findsOneWidget);
      expect(find.byType(PaginationNavigationWidget), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(AuditHistoryChangesTable), findsNothing);

      await tester.tap(find.textContaining("Granted 'view'"));
      await tester.pumpAndSettle();

      expect(find.byType(AuditHistoryChangesTable), findsOneWidget);
      for (final text in ['Field: ', 'Old Value: ', 'New Value: ']) {
        expect(
          find.textContaining(text, findRichText: true),
          findsWidgets,
          reason: text,
        );
      }
    });

    testWidgets('action and changed-by are filtered in the drawer', (
      tester,
    ) async {
      final repo = await _openScreen(tester, const RoleAccessLogScreen());

      await tester.tap(find.byTooltip('Access Log Filters'));
      await tester.pumpAndSettle();
      expect(find.byType(EntityFilterDropdown<String>), findsOneWidget);

      await tester.tap(find.text('All Actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revoked').last);
      await tester.pumpAndSettle();
      expect(repo.logQueries.last['action'], 'REVOKE');

      await tester.enterText(
        find.descendant(
          of: _field('Name of who changed it...'),
          matching: find.byType(TextField),
        ),
        'Admin',
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(repo.logQueries.last['actor'], 'Admin');
      expect(repo.logQueries.last['action'], 'REVOKE');
    });

    testWidgets('the search bar searches the log', (tester) async {
      final repo = await _openScreen(tester, const RoleAccessLogScreen());

      await tester.enterText(find.byType(TextField).first, 'payroll');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(repo.logQueries.last['search'], 'payroll');
    });

    testWidgets('without audit view there is only the notice', (tester) async {
      final repo = await _openScreen(
        tester,
        const RoleAccessLogScreen(),
        denied: {PermissionAction.auditViewModel},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.logQueries, isEmpty);
    });
  });
}
