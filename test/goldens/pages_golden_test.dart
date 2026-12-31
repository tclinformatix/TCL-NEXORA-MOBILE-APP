// Pictures of the main pages with sample data, in both themes at three widths.
// After an intended change: flutter test --update-goldens test/goldens
@TestOn('linux')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_server.dart';
import '../helpers/route_arguments.dart';
import '../helpers/sample_backend.dart';
import '../helpers/temp_folders.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

const _sizes = {
  'phone': Size(390, 844),
  'tablet': Size(820, 1180),
  'desktop': Size(1280, 800),
};

/// No page here may draw today's date.
const _pages = [
  AppRoutes.company,
  AppRoutes.companyLocation,
  AppRoutes.companyDepartment,
  AppRoutes.companyDesignation,
  AppRoutes.roleManagement,
  AppRoutes.roleDetails,
  AppRoutes.employeePermissions,
  AppRoutes.employeesEmployeeList,
  AppRoutes.employeeBenefits,
  AppRoutes.employeeBenefitDetails,
  AppRoutes.payrollRun,
  AppRoutes.payrollGroup,
  AppRoutes.payrollDisbursement,
  AppRoutes.payrollRecords,
  AppRoutes.bankAdvice,
  AppRoutes.bankAdviceDetails,
  AppRoutes.taxBrackets,
  AppRoutes.manualTax,
  AppRoutes.salaryStructures,
  AppRoutes.bonusRecords,
  AppRoutes.hrSalaryAppraisal,
  AppRoutes.hrSalaryAppraisalDetails,
  AppRoutes.loanManagement,
  AppRoutes.loanManagementDetails,
  AppRoutes.loanRepayments,
  AppRoutes.salaryAdvanceManagement,
  AppRoutes.leavePolicy,
  AppRoutes.leaveBalance,
  AppRoutes.employeeLeaveManagement,
  AppRoutes.attendanceWorkshifts,
  AppRoutes.attendanceHoliday,
  AppRoutes.accountingConfiguration,
  AppRoutes.accountingVoucherManagement,
  AppRoutes.accountingVoucherDetails,
  AppRoutes.project,
  AppRoutes.budgetItems,
  AppRoutes.asset,
  AppRoutes.requisitionList,
  AppRoutes.raisedRequisitions,
  AppRoutes.raisedRequisitionDetails,
  AppRoutes.requestForQuotations,
  AppRoutes.rfqDetails,
  AppRoutes.supplierQuotations,
  AppRoutes.supplierQuotationDetails,
  AppRoutes.comparativeStatements,
  AppRoutes.comparativeStatementDetails,
  AppRoutes.purchaseOrders,
  AppRoutes.purchaseOrderDetails,
  AppRoutes.termsAndConditions,
  AppRoutes.termsAndConditionsDetails,
  AppRoutes.unitOfMeasurement,
  AppRoutes.unitOfMeasurementDetails,
  AppRoutes.uomConversion,
  AppRoutes.uomConversionDetails,
  AppRoutes.itemCategory,
  AppRoutes.itemCategoryDetails,
  AppRoutes.itemSubCategory,
  AppRoutes.itemSubCategoryDetails,
  AppRoutes.item,
  AppRoutes.itemDetails,
  AppRoutes.procurementAccountingConfig,
  AppRoutes.vendorBills,
  AppRoutes.vendorBillDetails,
  AppRoutes.vendorAdjustments,
  AppRoutes.vendorAdjustmentDetails,
  AppRoutes.employeeEncashmentManagement,
  AppRoutes.settings,
];

void main() {
  // The sidebar on the wide sizes draws the company logo through the image
  // cache, which keeps its files in path_provider's folders.
  late Directory folders;
  setUpAll(() {
    folders = Directory.systemTemp.createTempSync('goldens');
    PathProviderPlatform.instance = TempFolders(folders.path);
  });
  tearDownAll(() => folders.deleteSync(recursive: true));

  for (final name in _pages) {
    final file = name.replaceAll('/', '_').replaceFirst(RegExp('^_'), '');
    for (final dark in [false, true]) {
      testWidgets('$name ${dark ? 'dark' : 'light'}', (tester) async {
        FlutterSecureStorage.setMockInitialValues({
          'theme_mode': dark ? 'dark' : 'light',
          'access_token': 'access',
          'refresh_token': 'refresh',
          'user_data': jsonEncode({
            'id': 'u-1',
            'employee_id': 'e-1',
            'company_id': 1,
            'username': 'rahim',
            'email': 'rahim@example.com',
            'is_staff': true,
            'is_active': true,
            'is_verified': true,
            'super_user': false,
            'date_joined': '2024-01-01T00:00:00Z',
          }),
        });
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = _sizes['phone']!;
        addTearDown(tester.view.reset);
        // The test font is wider than the app's.
        final onError = FlutterError.onError;
        FlutterError.onError = (details) {
          if (details.exceptionAsString().contains('overflowed')) return;
          onError?.call(details);
        };
        addTearDown(() => FlutterError.onError = onError);

        final server = FakeServer();
        serveSampleData(server);
        server
          ..on('POST', ApiEndpoints.checkBulkPermissions, (r) {
            final checks = ((r.body as Map)['checks'] as List).cast<Map>();
            return FakeResponse(200, {
              'results': [
                for (final c in checks)
                  {
                    'feature': c['feature_name'],
                    'action': c['action_name'],
                    'has_permission': true,
                  },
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
        final notifications = QuietNotificationService();
        await tester.pumpWidget(
          buildApp(
            themeProvider: ThemeProvider(),
            notificationService: notifications,
            pushService: PushService(
              transport: OffPushTransport(),
              notifications: notifications,
            ),
            dio: server.dio(),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        AppRoutes.navigatorKey.currentState!.pushNamed(
          name,
          arguments: argumentsFor(name),
        );

        for (final size in _sizes.entries) {
          tester.view.physicalSize = size.value;
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 300));
          }
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              'goldens/pages/${file}_${size.key}_${dark ? 'dark' : 'light'}.png',
            ),
          );
        }

        AppRoutes.navigatorKey.currentState!.popUntil((r) => r.isFirst);
        await tester.pump(const Duration(seconds: 12));
      });
    }
  }
}
