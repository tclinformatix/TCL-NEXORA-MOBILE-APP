import 'package:nexora/app/app_shortcuts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart'
    show AttendanceRecordType;
import 'package:nexora/providers/employeeProviders/add_employee_provider.dart';
import 'package:nexora/providers/employeeProviders/edit_employee_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_details_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_hierarchy_home_provider.dart';
import 'package:nexora/providers/employeeProviders/employees_provider.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_insights_provider.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_lines_provider.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_org_chart_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/employeeRepositories/employee_bulk_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_details_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_form_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_hierarchy_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_reports_repository.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'employee_fixtures.dart';
import 'hierarchy_fixtures.dart';
import 'my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

/// Denies by action (like [FakePermissionsProvider]) and, to tell the features
/// Employee List spans apart, by `feature|action`.
class EmployeePermissions extends FakePermissionsProvider {
  final Set<String> deniedPairs;

  EmployeePermissions({super.denied, this.deniedPairs = const {}});

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async => [
    for (final request in requests)
      PermissionResult(
        feature: request.feature,
        action: request.action,
        allowed:
            !denied.contains(request.action) &&
            !deniedPairs.contains('${request.feature}|${request.action}'),
        details: PermissionResultDetails(source: 'test'),
      ),
  ];
}

class _FakeCommonRepository extends Fake
    implements CommonPropertiesRepository {}

/// The desktop sidebar also names the account.
class _DrawerAuthProvider extends FakeAuthProvider {
  @override
  String? get userName => null;
}

/// One fake per employee repository, and the routes the app was asked to open.
class EmployeeFakes {
  final FakeEmployeeRepository employees;
  final FakeEmployeeFormRepository form;
  final FakeEmployeeBulkRepository bulk;
  final FakeEmployeeDetailsRepository details;
  final FakeEmployeeReportsRepository reports;
  final FakeEmployeeHierarchyRepository hierarchy;
  final List<RouteSettings> pushed = [];

  EmployeeFakes({
    FakeEmployeeRepository? employees,
    FakeEmployeeFormRepository? form,
    FakeEmployeeBulkRepository? bulk,
    FakeEmployeeDetailsRepository? details,
    FakeEmployeeReportsRepository? reports,
    FakeEmployeeHierarchyRepository? hierarchy,
  }) : employees = employees ?? FakeEmployeeRepository(),
       form = form ?? FakeEmployeeFormRepository(),
       bulk = bulk ?? FakeEmployeeBulkRepository(),
       details = details ?? FakeEmployeeDetailsRepository(),
       reports = reports ?? FakeEmployeeReportsRepository(),
       hierarchy = hierarchy ?? FakeEmployeeHierarchyRepository();
}

/// The attendance reports as the employee router serves them: it records what
/// was asked and answers every download with a file.
class FakeEmployeeReportsRepository extends Fake
    implements EmployeeReportsRepository {
  final List<({AttendanceRecordType type, int companyId, String employeeId})>
  downloads = [];

  @override
  Future<DownloadResult?> downloadAttendanceReport({
    required AttendanceRecordType type,
    required int companyId,
    required String employeeId,
    DateTime? attendanceReportDate,
    DateTime? attendanceReportDateFrom,
    DateTime? attendanceReportDateTo,
  }) async {
    downloads.add((type: type, companyId: companyId, employeeId: employeeId));
    return const DownloadResult(fileName: 'report.pdf', savedPath: null);
  }
}

Widget employeeApp(
  EmployeeFakes fakes, {
  required Widget home,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
  ThemeData? theme,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: _DrawerAuthProvider()),
      // The shell's sidebar (desktop sizes) reads it.
      ChangeNotifierProvider(
        create: (_) =>
            CommonPropertiesProvider(repository: _FakeCommonRepository()),
      ),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: EmployeePermissions(denied: denied, deniedPairs: deniedPairs),
      ),
      Provider<EmployeeRepository>.value(value: fakes.employees),
      Provider<EmployeeFormRepository>.value(value: fakes.form),
      Provider<EmployeeBulkRepository>.value(value: fakes.bulk),
      Provider<EmployeeDetailsRepository>.value(value: fakes.details),
      Provider<EmployeeReportsRepository>.value(value: fakes.reports),
      Provider<EmployeeHierarchyRepository>.value(value: fakes.hierarchy),
      ChangeNotifierProvider(create: (_) => EmployeeHierarchyHomeProvider()),
      ChangeNotifierProvider(
        create: (_) => HierarchyLinesProvider(repository: fakes.hierarchy),
      ),
      ChangeNotifierProvider(
        create: (_) => HierarchyOrgChartProvider(repository: fakes.hierarchy),
      ),
      ChangeNotifierProvider(
        create: (_) => HierarchyInsightsProvider(repository: fakes.hierarchy),
      ),
      ChangeNotifierProvider(
        create: (_) => EmployeesProvider(repository: fakes.employees),
      ),
      ChangeNotifierProvider(
        create: (_) => AddEmployeeProvider(
          formRepository: fakes.form,
          employeeRepository: fakes.employees,
        ),
      ),
      ChangeNotifierProvider(
        create: (_) => EditEmployeeProvider(
          detailsRepository: fakes.details,
          formRepository: fakes.form,
          employeeRepository: fakes.employees,
        ),
      ),
      ChangeNotifierProvider(
        create: (_) => EmployeeDetailsProvider(repository: fakes.details),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        theme: theme,
        navigatorKey: AppRoutes.navigatorKey,
        builder: (context, child) => AppShortcuts(child: child!),
        home: home,
        onGenerateRoute: (settings) {
          fakes.pushed.add(settings);
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('opened')),
          );
        },
      ),
    ),
  );
}

/// A phone-width, very tall view, so a whole list or form is on screen at once
/// (a lazy list builds only what is on screen, and the rest cannot be tapped).
void sizeForEmployees(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Pumps [home] and lets it load. [denied] / [deniedPairs] withhold permissions.
Future<EmployeeFakes> openEmployees(
  WidgetTester tester,
  Widget home, {
  EmployeeFakes? fakes,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) async {
  sizeForEmployees(tester);
  final f = fakes ?? EmployeeFakes();
  await tester.pumpWidget(
    employeeApp(f, home: home, denied: denied, deniedPairs: deniedPairs),
  );
  await tester.pumpAndSettle();
  return f;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> settleEmployeeToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Finder employeeField(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

/// Opens the dropdown showing [hint] and picks [option].
Future<void> pickEmployee(
  WidgetTester tester,
  String hint,
  String option,
) async {
  // The sheet is on top of the page, whose own text may repeat the hint.
  await tester.tap(find.text(hint).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// Opens the actions menu: the FAB is the widget's corner button, not its centre
/// (the widget spans the whole expanded menu).
Future<void> expandEmployeeFab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ExpandableFab),
      matching: find.byType(FloatingActionButton),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openEmployeeFilters(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Employee Filters'));
  await tester.pumpAndSettle();
}
