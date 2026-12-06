@Tags(['smoke'])
library;

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/models/employee/employee_details_models.dart';
import 'package:nexora/models/offboarding/termination_models.dart';
import 'package:nexora/models/reports/report_catalogue_models.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/edit_employee_screen.dart';
import 'package:nexora/screens/employees/employee_salary_structure_details_screen.dart';
import 'package:nexora/screens/employees/utils/employee_pay_item_utils.dart';
import 'package:nexora/screens/employees/working_location_transfer_details_screen.dart';
import 'package:nexora/screens/loan/utils/loan_utils.dart';
import 'package:nexora/screens/permissions/employee_access_details_screen.dart';
import 'package:nexora/screens/permissions/role_details_screen.dart';
import 'package:nexora/screens/salary/bonus_record_details_screen.dart';
import 'package:nexora/screens/salaryAdvance/utils/my_advance_widgets.dart';
import 'package:nexora/screens/salaryAdvance/utils/salary_advance_utils.dart';
import 'package:nexora/screens/salaryAppraisal/utils/salary_increment_utils.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:toastification/toastification.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_server.dart';

/// Pages that are not opened by name with arguments built here:
const _notOpenedHere = {
  // The first page; pushing it again over itself duplicates its heroes.
  AppRoutes.splash,
  // Opened only from their template lists, with a catalogue; each has its own
  // tests (application_template_editor_screen_test, bank_advice_template_editor_test).
  AppRoutes.applicationTemplateEditor,
  AppRoutes.bankAdviceTemplateEditor,
};

const _report = ReportCatalogueItem(
  slug: 'summary',
  group: 'general',
  title: 'Summary',
  subtitle: '',
  description: '',
  icon: null,
  orientation: 'portrait',
  filters: [],
);

/// What each page is opened with, as the app opens it. Pages not listed take a
/// record's numeric id.
final Map<String, Object?> _arguments = {
  AppRoutes.accountingVoucherDetails: 'v-1',
  AppRoutes.requisitionDetails: 'r-1',
  AppRoutes.employeesEmployeeDetails: const EmployeeDetailsArgs('e-1'),
  AppRoutes.employeesEditEmployee: const EmployeeEditArgs(employeeId: 'e-1'),
  AppRoutes.employeeBenefitDetails: const EmployeePayItemDetailsArgs(id: 1, companyId: 1),
  AppRoutes.employeeDeductionDetails: const EmployeePayItemDetailsArgs(id: 1, companyId: 1),
  AppRoutes.employeeSalaryStructureDetails: const EmployeeSalaryStructureDetailsArgs(id: 1, companyId: 1),
  AppRoutes.employeeWorkingLocationTransferDetails: const WorkingLocationTransferDetailsArgs(transferId: 1),
  AppRoutes.loanManagementDetails: const LoanDetailsArgs(loanId: 1),
  AppRoutes.myLoanDetails: const MyLoanDetailsArgs(loanId: 1),
  AppRoutes.employeeTerminationDetails: const TerminationDetailsArgs(terminationId: 1),
  AppRoutes.employeePermissionDetails: const EmployeeAccessArgs(userId: 'u-1'),
  AppRoutes.roleDetails: const RoleDetailsArgs(roleId: 1),
  AppRoutes.myAdvanceDetails: const MyAdvanceDetailsArgs(advanceId: 1),
  AppRoutes.salaryAdvanceManagementDetails: const SalaryAdvanceDetailsArgs(advanceId: 1),
  AppRoutes.salaryIncrementManagementDetails: const SalaryIncrementDetailsArgs(requestId: 1),
  AppRoutes.mySalaryIncrementDetails: const SalaryIncrementDetailsArgs(requestId: 1),
  AppRoutes.bonusRecordDetails: const BonusRecordDetailsArgs(id: 1, companyId: 1),
  AppRoutes.project: null,
  AppRoutes.boqItems: null,
  AppRoutes.projectWorks: const {'projectCode': 'P-1', 'companyId': 'c-1'},
  for (final r in [
    AppRoutes.attendanceReport,
    AppRoutes.dashboardApprovalReport,
    AppRoutes.employeeReport,
    AppRoutes.leaveReport,
    AppRoutes.loanReport,
    AppRoutes.payrollReport,
    AppRoutes.salaryAdvanceReport,
    AppRoutes.emergencyAdvancePayoutReport,
  ])
    r: _report,
};

/// How the fake server answers data requests; permission checks are granted
/// unless the mode says otherwise.
enum _Server {
  /// Permission checks are refused too, so every page shows what it shows
  /// someone without access.
  deniesAccess,

  /// Every data request is refused.
  refuses,

  /// Every request succeeds with an empty JSON object: no field the page
  /// expects is there.
  answersEmpty,

  /// The connection fails.
  unreachable,
}

void main() {
  for (final mode in _Server.values) {
    testWidgets('every page opens and closes when the server ${mode.name}', (tester) async {
      // Signed in, as anyone reaching these pages is.
      FlutterSecureStorage.setMockInitialValues({
        'access_token': 'access',
        'refresh_token': 'refresh',
        'user_data': jsonEncode({
          'id': 'u-1',
          'employee_id': 'e-1',
          'company_id': 1,
          'username': 'rahim',
          'email': 'rahim@example.com',
          'is_staff': true,
          'is_employee': true,
          'is_active': true,
          'is_verified': true,
          'super_user': false,
          'date_joined': '2024-01-01T00:00:00Z',
          'last_login': '2026-12-01T00:00:00Z',
        }),
      });
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final server = FakeServer()
        ..handle(
          (_) => switch (mode) {
            _Server.deniesAccess || _Server.refuses => const FakeResponse(403, {'detail': 'You do not have permission.'}),
            _Server.answersEmpty => const FakeResponse(200, <String, dynamic>{}),
            _Server.unreachable => throw StateError('connection refused'),
          },
        );
      if (mode != _Server.deniesAccess) {
        // Every action is allowed, so pages go on to load their data.
        server
          ..on('POST', ApiEndpoints.checkBulkPermissions, (r) {
            final checks = ((r.body as Map)['checks'] as List).cast<Map>();
            return FakeResponse(200, {
              'results': [
                for (final c in checks)
                  {'feature': c['feature_name'], 'action': c['action_name'], 'has_permission': true},
              ],
            });
          })
          ..on('POST', ApiEndpoints.checkSpecificPermission, (r) {
            final body = r.body as Map;
            return FakeResponse(200, {
              'feature': body['feature_name'],
              'action': body['action_name'],
              'has_permission': true,
            });
          });
      }
      final notifications = QuietNotificationService();
      await tester.pumpWidget(
        buildApp(
          themeProvider: ThemeProvider(),
          notificationService: notifications,
          pushService: PushService(transport: OffPushTransport(), notifications: notifications),
          dio: server.dio(),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      // The test font is far wider than the app's, so text that fits on a
      // phone overflows here; layout has its own screen tests. Any other error
      // still fails.
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed')) return;
        onError?.call(details);
      };
      addTearDown(() => FlutterError.onError = onError);

      final failures = <String, Set<String>>{};
      void collect(String route) {
        final e = tester.takeException();
        if (e != null) {
          (failures[route] ??= {}).add(e.toString().split('\n').first);
        }
      }

      final names = AppRoutes.routes.keys.where((n) => !_notOpenedHere.contains(n)).toList()..sort();
      for (final name in names) {
        final navigator = AppRoutes.navigatorKey.currentState!;
        navigator.pushNamed(name, arguments: _arguments.containsKey(name) ? _arguments[name] : 1);
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          collect(name);
        }
        navigator.popUntil((r) => r.isFirst);
        await tester.pump(const Duration(seconds: 1));
        collect(name);
      }

      // Let every toast the pages raised expire.
      toastification.dismissAll();
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 2));

      expect(
        failures.entries.map((e) => '${e.key}: ${e.value.join(' | ')}').toList(),
        isEmpty,
        reason: 'pages that threw while open',
      );
      expect(names.length, greaterThan(190));
      // ignore: avoid_print
      print('MODE ${mode.name}: ${server.requests.length} requests, ${server.requests.map((r) => r.path).toSet().length} paths, '
          'bulk=${server.requests.where((r) => r.path.endsWith(ApiEndpoints.checkBulkPermissions)).length}');
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
