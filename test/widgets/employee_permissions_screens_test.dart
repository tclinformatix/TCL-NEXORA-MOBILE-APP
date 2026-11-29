import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissionProviders/employee_bulk_operations_provider.dart';
import 'package:nexora/providers/permissionProviders/employee_permissions_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/permissionRepositories/employee_permission_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/permissions/employee_access_details_screen.dart';
import 'package:nexora/screens/permissions/employee_bulk_operations_screen.dart';
import 'package:nexora/screens/permissions/employee_permissions_screen.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/employee_permission_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

final List<RouteSettings> _opened = [];

/// Pumps [home] over the app's providers; [push] puts a screen on a blank page,
/// so back has somewhere to go.
Future<FakeEmployeeRepository> _open(
  WidgetTester tester, {
  Widget? push,
  FakeEmployeeRepository? repository,
  Set<String> denied = const {},
  double height = 2400,
}) async {
  tester.view.physicalSize = Size(420, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _opened.clear();
  final repo = repository ?? FakeEmployeeRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        Provider<EmployeePermissionRepository>.value(value: repo),
        ChangeNotifierProvider(
          create: (_) => EmployeePermissionsProvider(repository: repo),
        ),
        ChangeNotifierProvider(
          create: (_) => EmployeeBulkOperationsProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: push == null
              ? const EmployeePermissionsScreen()
              : const Scaffold(),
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
  if (push != null) {
    AppRoutes.navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => push),
    );
  }
  await tester.pumpAndSettle();
  return repo;
}

Future<FakeEmployeeRepository> _openDetails(
  WidgetTester tester, {
  String id = 'E1',
  EmployeeAccessTab tab = EmployeeAccessTab.overview,
  FakeEmployeeRepository? repository,
  Set<String> denied = const {},
  double height = 2400,
}) => _open(
  tester,
  push: EmployeeAccessDetailsScreen(
    args: EmployeeAccessArgs(userId: id, tab: tab),
  ),
  repository: repository,
  denied: denied,
  height: height,
);

Finder _field(String hint) =>
    find.byWidgetPredicate((w) => w is CustomTextFormField && w.hint == hint);

int _tabIndex(WidgetTester tester) =>
    tester.widget<TabBar>(find.byType(TabBar)).controller!.index;

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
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

void main() {
  group('list', () {
    testWidgets('shows everyone with their roles and direct access', (
      tester,
    ) async {
      await _open(tester);

      expect(find.text('Ayesha Rahman'), findsOneWidget);
      expect(find.text('Finance Manager'), findsOneWidget);
      expect(find.text('+2 direct'), findsOneWidget);
      expect(find.text('1 denied'), findsOneWidget);
      expect(find.text('No login'), findsOneWidget);
      expect(find.text('No roles'), findsNWidgets(2));
      expect(find.byType(PaginationNavigationWidget), findsOneWidget);
    });

    testWidgets('a total narrows the list', (tester) async {
      await _open(tester);

      await tester.tap(find.text('With a role'));
      await tester.pumpAndSettle();

      expect(find.text('Ayesha Rahman'), findsOneWidget);
      expect(find.text('Bashir Khan'), findsNothing);
    });

    testWidgets('the drawer filters by company', (tester) async {
      await _open(tester);

      await tester.tap(find.byTooltip('Employee Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All Companies'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Globex').last);
      await tester.pumpAndSettle();

      expect(find.text('Bashir Khan'), findsOneWidget);
      expect(find.text('Ayesha Rahman'), findsNothing);
    });

    testWidgets('a card opens the person', (tester) async {
      await _open(tester);

      await tester.tap(find.text('Bashir Khan'));
      await tester.pumpAndSettle();

      expect(_opened.single.name, AppRoutes.employeePermissionDetails);
      expect((_opened.single.arguments! as EmployeeAccessArgs).userId, 'E2');
    });

    testWidgets('roles are assigned to picked people', (tester) async {
      _ignoreRenderOverflow();
      final repo = await _open(tester);

      await tester.longPress(find.text('Bashir Khan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Roles'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Auditor'));
      await tester.pump();
      expect(find.textContaining('will gain Auditor'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Assign roles'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('roles [E2] +[2] -[]'));
      await _settleToasts(tester);
    });

    testWidgets('picked people can be granted everything', (tester) async {
      _ignoreRenderOverflow();
      final repo = await _open(tester);

      await tester.longPress(find.text('Bashir Khan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Grant all'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('preview grant [E2]'));
      expect(find.textContaining('46 new direct grants'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Grant all').last);
      await tester.pumpAndSettle();

      expect(repo.calls, contains('bulk grant ""'));
      await _settleToasts(tester);
    });

    testWidgets('without view there is only the notice', (tester) async {
      final repo = await _open(tester, denied: {PermissionAction.view});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.calls, isEmpty);
    });
  });

  group('details', () {
    testWidgets('the overview comes first and leads to the tabs', (
      tester,
    ) async {
      await _openDetails(tester);

      expect(_tabIndex(tester), EmployeeAccessTab.overview.index);
      expect(find.textContaining('holds 2 of 4 permissions'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Finance Manager'), findsOneWidget);

      await tester.tap(find.text('Edit overrides'));
      await tester.pumpAndSettle();
      expect(_tabIndex(tester), EmployeeAccessTab.overrides.index);
    });

    testWidgets('the summary narrows by source under a fixed search', (
      tester,
    ) async {
      await _openDetails(tester, tab: EmployeeAccessTab.summary);
      await tester.tap(find.text('Payroll'));
      await tester.pumpAndSettle();
      expect(find.text('View'), findsOneWidget);
      expect(find.text('Approve'), findsOneWidget);

      await tester.tap(find.byTooltip('Filter by source'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Denied only').last);
      await tester.pumpAndSettle();

      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('View'), findsNothing);
      expect(_field('Search feature or action…'), findsOneWidget);
    });

    testWidgets('history opens from the summary', (tester) async {
      await _openDetails(tester, tab: EmployeeAccessTab.summary);

      await tester.tap(find.byTooltip('View Access History'));
      await tester.pumpAndSettle();

      expect(find.text('Access History'), findsOneWidget);
    });

    testWidgets('roles are staged and applied', (tester) async {
      final repo = await _openDetails(tester, tab: EmployeeAccessTab.roles);

      await tester.tap(find.text('Auditor'));
      await tester.tap(find.text('Finance Manager'));
      await tester.pumpAndSettle();
      expect(find.text('2 unsaved changes'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Apply'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply changes'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('roles [E1] +[2] -[1]'));
      await _settleToasts(tester);
    });

    testWidgets('a cell is denied from its menu, with a reason', (
      tester,
    ) async {
      final repo = await _openDetails(tester, tab: EmployeeAccessTab.overrides);

      // What a role gives can only be denied.
      await tester.tap(find.byTooltip('View of Payroll Run'));
      await tester.pumpAndSettle();
      expect(find.text('Grant directly'), findsNothing);
      await tester.tap(find.text('Deny'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Approve of Payroll Run'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lift deny'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Apply'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Audit finding');
      await tester.tap(find.text('Apply changes'));
      await tester.pumpAndSettle();

      expect(
        repo.calls,
        contains('matrix + - deny:view undeny:approve "Audit finding"'),
      );
      await _settleToasts(tester);
    });

    testWidgets('leaving with unsaved changes asks first', (tester) async {
      await _openDetails(tester, tab: EmployeeAccessTab.roles);
      await tester.tap(find.text('Auditor'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Discard unsaved changes?'), findsOneWidget);
    });

    testWidgets('the working company stays in the data scope', (tester) async {
      await _openDetails(tester, tab: EmployeeAccessTab.scope);

      CheckboxListTile tile(String title) => tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, title),
      );
      expect(find.text('Working company'), findsOneWidget);
      expect(tile('Acme').onChanged, isNull);
      expect(tile('Globex').onChanged, isNotNull);
    });

    testWidgets('someone without a login has nothing to manage', (
      tester,
    ) async {
      final repo = await _openDetails(tester, id: 'E3');

      expect(find.textContaining('has no login'), findsOneWidget);
      expect(find.byTooltip('Grant all'), findsNothing);
      expect(repo.calls, isNot(contains('effective E3')));

      await tester.tap(find.text('Roles'));
      await tester.pumpAndSettle();
      expect(find.textContaining('no access to manage'), findsOneWidget);
    });

    testWidgets('someone outside the directory says so', (tester) async {
      await _openDetails(tester, id: 'E99');

      expect(find.textContaining('does not exist'), findsOneWidget);
    });
  });

  group('bulk operations', () {
    testWidgets('lists the runs on employees and undoes one', (tester) async {
      final repo = await _open(
        tester,
        push: const EmployeeBulkOperationsScreen(),
      );

      expect(find.text('#5'), findsOneWidget);
      expect(find.text('2 employees'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Undo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Undo'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('undo 5'));
      await _settleToasts(tester);
    });
  });
}
