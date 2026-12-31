// What each named page is opened with, as the app opens it, for the tests
// that open every page.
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

/// Pages that are not opened by name with arguments built here:
const notOpenedByName = {
  // The first page; pushing it again over itself duplicates its heroes.
  AppRoutes.splash,
  // Opened only from their template lists, with a catalogue; each has its own
  // tests (application_template_editor_screen_test, bank_advice_template_editor_test).
  AppRoutes.applicationTemplateEditor,
  AppRoutes.bankAdviceTemplateEditor,
};

const _sampleReport = ReportCatalogueItem(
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
final Map<String, Object?> routeArguments = {
  AppRoutes.accountingVoucherDetails: 'v-1',
  AppRoutes.assetCategoryDetails: (id: 'k-1', companyId: 'c-1'),
  AppRoutes.assetSubCategoryDetails: (id: 's-1', companyId: 'c-1'),
  AppRoutes.requisitionDetails: 'r-1',
  AppRoutes.raisedRequisitionDetails: 'r-1',
  AppRoutes.rfqDetails: 'q-1',
  AppRoutes.supplierQuotationDetails: 'sq-1',
  AppRoutes.comparativeStatementDetails: 'cs-1',
  AppRoutes.purchaseOrderDetails: 'po-1',
  AppRoutes.termsAndConditionsDetails: 'tc-1',
  AppRoutes.unitOfMeasurementDetails: 'uom-1',
  AppRoutes.uomConversionDetails: 'conv-1',
  AppRoutes.itemCategoryDetails: 'cat-1',
  AppRoutes.itemSubCategoryDetails: 'sub-1',
  AppRoutes.itemDetails: 'item-1',
  AppRoutes.employeesEmployeeDetails: const EmployeeDetailsArgs('e-1'),
  AppRoutes.employeesEditEmployee: const EmployeeEditArgs(employeeId: 'e-1'),
  AppRoutes.employeeBenefitDetails: const EmployeePayItemDetailsArgs(
    id: 1,
    companyId: 1,
  ),
  AppRoutes.employeeDeductionDetails: const EmployeePayItemDetailsArgs(
    id: 1,
    companyId: 1,
  ),
  AppRoutes.employeeSalaryStructureDetails:
      const EmployeeSalaryStructureDetailsArgs(id: 1, companyId: 1),
  AppRoutes.employeeWorkingLocationTransferDetails:
      const WorkingLocationTransferDetailsArgs(transferId: 1),
  AppRoutes.loanManagementDetails: const LoanDetailsArgs(loanId: 1),
  AppRoutes.myLoanDetails: const MyLoanDetailsArgs(loanId: 1),
  AppRoutes.employeeTerminationDetails: const TerminationDetailsArgs(
    terminationId: 1,
  ),
  AppRoutes.employeePermissionDetails: const EmployeeAccessArgs(userId: 'u-1'),
  AppRoutes.roleDetails: const RoleDetailsArgs(roleId: 1),
  AppRoutes.myAdvanceDetails: const MyAdvanceDetailsArgs(advanceId: 1),
  AppRoutes.salaryAdvanceManagementDetails: const SalaryAdvanceDetailsArgs(
    advanceId: 1,
  ),
  AppRoutes.salaryIncrementManagementDetails: const SalaryIncrementDetailsArgs(
    requestId: 1,
  ),
  AppRoutes.mySalaryIncrementDetails: const SalaryIncrementDetailsArgs(
    requestId: 1,
  ),
  AppRoutes.bonusRecordDetails: const BonusRecordDetailsArgs(
    id: 1,
    companyId: 1,
  ),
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
    AppRoutes.requisitionReport,
    AppRoutes.procurementReport,
  ])
    r: _sampleReport,
};

/// The argument [route] is opened with: its own, or a record's numeric id.
Object? argumentsFor(String route) =>
    routeArguments.containsKey(route) ? routeArguments[route] : 1;
