import 'package:nexora/routes/feature_registry.dart';
import 'package:nexora/widgets/general/permission_reload.dart';
import '../widgets/general/details_selection_area.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_setup_repository.dart';
import 'package:nexora/screens/assetManagement/asset_class_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_assignment_details_screen.dart';
import 'package:nexora/screens/procurementManagement/raised_requisition_details_screen.dart';
import 'package:nexora/screens/procurementManagement/rfq_details_screen.dart';
import 'package:nexora/screens/procurementManagement/supplier_quotation_details_screen.dart';
import 'package:nexora/screens/procurementManagement/comparative_statement_details_screen.dart';
import 'package:nexora/screens/procurementManagement/purchase_order_details_screen.dart';
import 'package:nexora/screens/procurementManagement/terms_and_conditions_details_screen.dart';
import 'package:nexora/screens/procurementManagement/vendor_adjustment_details_screen.dart';
import 'package:nexora/screens/procurementManagement/vendor_bill_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/item_category_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/item_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/item_sub_category_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/uom_conversion_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/uom_details_screen.dart';
import 'erp_record_args.dart';
import 'package:nexora/screens/assetManagement/asset_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_meter_reading_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_fuel_log_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_work_log_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_maintenance_plan_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_return_details_screen.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_return_repository.dart';
import 'package:nexora/screens/assetManagement/asset_request_details_screen.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_request_repository.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/screens/auth/reset_password_screen.dart';
import 'package:nexora/screens/auth/signup_screen.dart';
import 'package:nexora/screens/auth/verify_email_screen.dart';
import 'package:nexora/screens/employees/edit_employee_screen.dart';
import 'package:nexora/screens/employees/employee_details_screen.dart';
import 'package:nexora/models/employee/employee_details_models.dart'
    show EmployeeDetailsArgs;
import 'package:nexora/screens/employees/employee_benefits_screen.dart';
import 'package:nexora/screens/employees/hierarchy_insights_screen.dart';
import 'package:nexora/screens/employees/hierarchy_lines_screen.dart';
import 'package:nexora/screens/employees/hierarchy_org_chart_screen.dart';
import 'package:nexora/screens/employees/employee_deductions_screen.dart';
import 'package:nexora/screens/employees/employee_salary_structure_details_screen.dart';
import 'package:nexora/screens/employees/utils/employee_pay_item_utils.dart'
    show EmployeePayItemDetailsArgs;
import 'package:nexora/screens/settings_screen.dart';
import 'package:nexora/screens/notifications/notifications_screen.dart';
import 'package:nexora/screens/nexoraAi/nexora_ai_screen.dart';
import 'package:nexora/screens/pageFinder/page_finder_screen.dart';
import 'package:nexora/screens/my_profile_screen.dart';
import 'package:nexora/screens/change_password_screen.dart';
import 'package:nexora/screens/splash_screen.dart';
import 'package:nexora/screens/dashboards/dashboard_analytics_screen.dart';
import 'package:nexora/screens/not_found_screen.dart';

import '../screens/accounting/voucher_details.dart';
import '../screens/attendance/attendance_reports_screen.dart';
import '../screens/dashboards/approval_reports_screen.dart';
import '../screens/employees/employee_reports_screen.dart';
import '../screens/employees/employee_working_location_transfer_details_screen.dart';
import '../screens/employees/my_working_location_transfer_request_details_screen.dart';
import '../screens/employees/working_location_transfer_details_screen.dart'
    show WorkingLocationTransferDetailsArgs;
import '../models/offboarding/termination_models.dart'
    show TerminationDetailsArgs;
import '../screens/offboarding/employee_resignation_details_screen.dart';
import '../screens/offboarding/employee_termination_details_screen.dart';
import '../screens/offboarding/my_resignation_request_details_screen.dart';
import '../screens/offboarding/resignation_policy_details_screen.dart';
import '../screens/offboarding/termination_policy_details_screen.dart';
import '../screens/messFooding/mess_fooding_management_details_screen.dart';
import '../screens/payroll/attendance_pay_rules_screen.dart';
import '../screens/payroll/bank_advice_details_screen.dart';
import '../screens/payroll/bank_advice_template_editor_screen.dart';
import '../screens/payroll/bank_advice_templates_screen.dart';
import '../screens/payroll/pay_period_details_screen.dart';
import '../screens/payroll/payroll_disbursement_details_screen.dart';
import '../screens/payroll/payroll_reports_screen.dart';
import '../screens/payroll/payroll_run_details_screen.dart';
import '../screens/payroll/payroll_run_records_screen.dart';
import '../screens/payroll/manual_tax_screen.dart';
import '../screens/payroll/tax_brackets_screen.dart';
import '../screens/payroll/tax_summary_screen.dart';
import '../screens/salary/bonus_record_details_screen.dart';
import '../screens/salary/bonus_type_details_screen.dart';
import '../screens/salaryAppraisal/auto_salary_appraisal_details_screen.dart';
import '../screens/salaryAppraisal/hr_salary_appraisal_details_screen.dart';
import '../screens/salaryAppraisal/my_salary_increment_details_screen.dart';
import '../screens/salaryAppraisal/salary_appraisal_setting_details_screen.dart';
import '../screens/salaryAppraisal/salary_increment_management_details_screen.dart';
import '../screens/salaryAppraisal/utils/salary_increment_utils.dart'
    show SalaryIncrementDetailsArgs;
import '../screens/salary/salary_allowance_type_details_screen.dart';
import '../screens/salary/salary_deduction_type_details_screen.dart';
import '../screens/businessAndCompany/company_group_details_screen.dart';
import '../screens/businessAndCompany/company_details_screen.dart';
import '../screens/businessAndCompany/company_department_details_screen.dart';
import '../screens/businessAndCompany/company_designation_details_screen.dart';
import '../screens/businessAndCompany/company_relationship_details_screen.dart';
import '../screens/permissions/role_access_log_screen.dart';
import '../screens/permissions/default_operations_screen.dart';
import '../screens/permissions/employee_access_details_screen.dart';
import '../screens/permissions/employee_bulk_operations_screen.dart';
import '../screens/permissions/role_bulk_operations_screen.dart';
import '../screens/permissions/role_details_screen.dart';
import '../screens/businessAndCompany/employee_id_settings_details_screen.dart';
import '../screens/businessAndCompany/company_location_details_screen.dart';
import '../screens/salary/salary_structure_details_screen.dart';
import '../screens/loan/loan_details_screen.dart';
import '../screens/loan/loan_type_details_screen.dart';
import '../screens/loan/loan_reports_screen.dart';
import '../screens/loan/loan_settlement_details_screen.dart';
import '../screens/loan/my_loan_details_screen.dart';
import '../screens/loan/utils/loan_utils.dart'
    show LoanDetailsArgs, MyLoanDetailsArgs;
import '../screens/requisitionManagement/requisition_details_screen.dart';
import '../screens/procurementManagement/procurement_reports_screen.dart';
import '../screens/requisitionManagement/requisition_reports_screen.dart';
import '../screens/investmentManagement/employee_investment_details_screen.dart';
import '../screens/investmentManagement/my_investment_request_details_screen.dart';
import '../screens/salaryAdvance/emergency_advance_payout_details_screen.dart';
import '../screens/applicationTemplates/application_template_editor_screen.dart';
import '../screens/salaryAdvance/employee_early_payout_details_screen.dart';
import '../screens/salaryAdvance/my_advance_details_screen.dart';
import '../screens/salaryAdvance/my_early_payout_details_screen.dart';
import '../screens/salaryAdvance/salary_advance_details_screen.dart';
import '../screens/salaryAdvance/utils/my_advance_widgets.dart'
    show MyAdvanceDetailsArgs;
import '../screens/salaryAdvance/utils/salary_advance_utils.dart'
    show SalaryAdvanceDetailsArgs;
import '../screens/leaveManagement/employee_leave_management_details_screen.dart';
import '../screens/leaveManagement/leave_balance_details_screen.dart';
import '../screens/leaveManagement/leave_reports_screen.dart';
import '../screens/leaveManagement/employee_encashment_details_screen.dart';
import '../screens/leaveManagement/leave_policy_details_screen.dart';
import '../screens/leaveManagement/my_encashment_request_details_screen.dart';
import '../screens/leaveManagement/my_leave_request_details_screen.dart';
import '../screens/leaveManagement/signatory_layer_details_screen.dart';
import '../screens/attendance/workshift_details_screen.dart';
import '../screens/attendance/employee_regularization_details_screen.dart';
import '../screens/attendance/my_regularization_request_details_screen.dart';
import '../screens/attendance/overtime_record_details_screen.dart';
import '../screens/attendance/company_holiday_details_screen.dart';
import '../screens/salaryAdvance/salary_advance_reports_screen.dart';

/// The app routes class.
///
/// It contains the whole routing setup for the app.
class AppRoutes {
  /// Replaced when a session ends (`SessionScope.restart`), so read it where
  /// it is used rather than keeping it.
  static GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static const String splash = '/';

  // Auth Routes
  static const String login = '/login';
  static const String signup = '/signup';
  static const String verifyEmail = '/verify-email';
  static const String home = '/home';
  static const String resetPassword = '/reset-password';

  // Dashboards Routes
  static const String dashboardsAnalytics = '/dashboards/analytics';
  static const String dashboardApprovalReports = '/dashboards/approval-reports';
  static const String dashboardApprovalReport = '/dashboards/approval-report';

  // Business & Company Routes
  static const String industry = '/business-company/industry';
  static const String companyGroup = '/business-company/company-group';
  static const String companyGroupDetails =
      '/business-company/company-group/details';
  static const String company = '/business-company/company';
  static const String companyDetails = '/business-company/company/details';
  static const String companyLocation = '/business-company/company-location';
  static const String companyLocationDetails =
      '/business-company/company-location/details';
  static const String companyDepartmentType =
      '/business-company/company-department-type';
  static const String companyDepartment =
      '/business-company/company-department';
  static const String companyDepartmentDetails =
      '/business-company/company-department/details';
  static const String companyDesignation = '/business-company/designation';
  static const String companyDesignationDetails =
      '/business-company/designation/details';
  static const String employeeIdSettings =
      '/business-company/employee-id-settings';
  static const String employeeIdSettingsDetails =
      '/business-company/employee-id-settings/details';
  static const String companyRelationship =
      '/business-company/company-relationship';
  // Permissions
  static const String roleManagement = '/permissions/role-management';
  static const String roleDetails = '/permissions/role-management/details';
  static const String defaultPermissions = '/permissions/default-permissions';
  static const String defaultPermissionOperations =
      '/permissions/default-permissions/operations';
  static const String employeePermissions = '/permissions/employee-permissions';
  static const String employeePermissionDetails =
      '/permissions/employee-permissions/details';
  static const String employeeBulkOperations =
      '/permissions/employee-permissions/bulk-operations';
  static const String roleBulkOperations =
      '/permissions/role-management/bulk-operations';
  static const String roleAccessLog = '/permissions/role-management/access-log';

  static const String companyRelationshipDetails =
      '/business-company/company-relationship/details';

  // Employees Routes
  static const String employeesEmployeeList = '/employees/employee-list';
  static const String employeesAddEmployee = '/employees/add-employee';
  static const String employeesEmployeeDetails = '/employees/employee-details';
  static const String employeesEditEmployee = '/employees/edit-employee';
  static const String employeeSalaryStructures =
      '/employees/employee-salary-structures';
  static const String employeeSalaryStructureDetails =
      '/employees/employee-salary-structures/details';
  static const String employeeBenefits = '/employees/employee-benefits';
  static const String employeeBenefitDetails =
      '/employees/employee-benefits/details';
  static const String employeeDeductions = '/employees/employee-deductions';
  static const String employeeDeductionDetails =
      '/employees/employee-deductions/details';
  static const String employeeHierarchy = '/employees/employee-hierarchy';
  static const String employeeHierarchyOrgChart =
      '/employees/employee-hierarchy/org-chart';
  static const String employeeHierarchyLines =
      '/employees/employee-hierarchy/reporting-lines';
  static const String employeeHierarchyInsights =
      '/employees/employee-hierarchy/analytics-integrity';
  static const String employeeReports = '/employees/employee-reports';
  static const String employeeReport = '/employees/employee-report';
  static const String employeeWorkingLocationTransferManagement =
      '/employees/employee-working-location-transfer-management';
  static const String employeeWorkingLocationTransferDetails =
      '/employees/employee-working-location-transfer-details';
  static const String myWorkingLocationTransferRequests =
      '/employees/employee-working-location-transfer-request';
  static const String myWorkingLocationTransferRequestDetails =
      '/employees/my-working-location-transfer-request-details';

  // Payroll Routes
  static const String payrollSettings = '/payroll/payroll-settings';
  static const String attendancePayRules =
      '/payroll/payroll-settings/attendance-pay-rules';
  static const String payPeriod = '/payroll/pay-period';
  static const String payPeriodDetails = '/payroll/pay-period-details';
  static const String payrollRun = '/payroll/payroll-run-management';
  static const String payrollRunDetails =
      '/payroll/payroll-run-management-details';
  static const String payrollRunRecords =
      '/payroll/payroll-run-management-records';
  static const String payrollDisbursement = '/payroll/payroll-disbursement';
  static const String payrollGroup = '/payroll/payroll-groups';
  static const String payrollRecords = '/payroll/payroll-record-management';
  static const String payrollDisbursementDetails =
      '/payroll/payroll-disbursement-details';
  static const String bankAdvice = '/payroll/bank-advice';
  static const String bankAdviceDetails = '/payroll/bank-advice-details';
  static const String bankAdviceTemplates = '/payroll/bank-advice-templates';
  static const String bankAdviceTemplateEditor =
      '/payroll/bank-advice-template-editor';
  static const String payrollReports = '/payroll/reports';
  static const String payrollReport = '/payroll/report';
  static const String taxManagement = '/payroll/tax-management';
  static const String taxSummary = '/payroll/tax-management/tax-summary';
  static const String taxBrackets = '/payroll/tax-management/tax-brackets';
  static const String manualTax = '/payroll/tax-management/manual-tax';

  // Salary Routes
  static const String salaryGrades = '/salary/salary-grades';
  static const String salaryStructures = '/salary/salary-structures';
  static const String salaryStructureDetails =
      '/salary/salary-structures/details';
  // Employee Offboarding Routes
  static const String employeeResignationManagement =
      '/offboarding/employee-resignation-management';
  static const String employeeResignationDetails =
      '/offboarding/employee-resignation-details';
  static const String myResignationRequests =
      '/offboarding/employee-resignation-request';
  static const String myResignationRequestDetails =
      '/offboarding/my-resignation-request-details';
  static const String resignationPolicy =
      '/offboarding/company-resignation-policy-settings';
  static const String resignationPolicyDetails =
      '/offboarding/resignation-policy-details';
  static const String terminationPolicy =
      '/offboarding/company-termination-policy-settings';
  static const String terminationPolicyDetails =
      '/offboarding/termination-policy-details';
  static const String employeeTerminationManagement =
      '/offboarding/employee-termination-management';
  static const String employeeTerminationDetails =
      '/offboarding/employee-termination-details';
  // Mess Fooding Routes
  static const String messFoodingConfig = '/mess-fooding/mess-fooding-config';
  static const String messFoodingManagement =
      '/mess-fooding/mess-fooding-management';
  static const String messFoodingManagementDetails =
      '/mess-fooding/mess-fooding-management/details';
  // Salary Appraisal Routes
  static const String salaryAppraisalSettings =
      '/salary-appraisal/company-salary-appraisal-settings';
  static const String salaryAppraisalSettingDetails =
      '/salary-appraisal/company-salary-appraisal-settings/details';
  static const String mySalaryIncrements =
      '/salary-appraisal/employee-salary-increment-request';
  static const String mySalaryIncrementDetails =
      '/salary-appraisal/employee-salary-increment-request/details';
  static const String salaryIncrementManagement =
      '/salary-appraisal/employee-salary-increment-management';
  static const String salaryIncrementManagementDetails =
      '/salary-appraisal/employee-salary-increment-management/details';
  static const String hrSalaryAppraisal =
      '/salary-appraisal/hr-salary-appraisal';
  static const String hrSalaryAppraisalDetails =
      '/salary-appraisal/hr-salary-appraisal/details';
  static const String autoSalaryAppraisals =
      '/salary-appraisal/auto-created-appraisals';
  static const String autoSalaryAppraisalDetails =
      '/salary-appraisal/auto-created-appraisals/details';

  static const String salaryAllowanceTypes = '/salary/salary-allowance-type';
  static const String salaryAllowanceTypeDetails =
      '/salary/salary-allowance-type/details';
  static const String salaryDeductionTypes = '/salary/salary-deduction-type';
  static const String salaryDeductionTypeDetails =
      '/salary/salary-deduction-type/details';
  static const String bonusTypes = '/salary/bonus-types';
  static const String bonusTypeDetails = '/salary/bonus-types/details';
  static const String bonusRecords = '/salary/bonus-records';
  static const String bonusRecordDetails = '/salary/bonus-records/details';

  // Salary Advance Routes
  static const String salaryAdvanceSettings =
      '/salary-advance/salary-advance-settings';
  static const String earlyPayoutSettings =
      '/salary-advance/payroll-payment-collection-settings';
  static const String salaryAdvanceSignatoryLayer =
      '/salary-advance/salary-advance-signatory-layer';
  static const String salaryAdvanceApproval =
      '/salary-advance/salary-advance-approval';
  static const String salaryAdvanceManagement =
      '/salary-advance/salary-advance-management';
  static const String salaryAdvanceManagementDetails =
      '/salary-advance/salary-advance-management-details';
  static const String salaryAdvanceReports =
      '/salary-advance/salary-advance-reports';
  static const String salaryAdvanceReport =
      '/salary-advance/salary-advance-report';
  static const String myAdvances = '/salary-advance/my-advances';
  static const String myAdvanceDetails = '/salary-advance/my-advance-details';
  static const String myEarlyPayouts =
      '/salary-advance/my-payroll-payment-collection';
  static const String myEarlyPayoutDetails =
      '/salary-advance/my-early-payout-details';
  static const String employeeEarlyPayouts =
      '/salary-advance/employee-payroll-payment-collection-request';
  static const String employeeEarlyPayoutDetails =
      '/salary-advance/employee-early-payout-details';
  static const String emergencyAdvancePayoutReports =
      '/salary-advance/emergency-advance-payout-reports';
  static const String emergencyAdvancePayoutReport =
      '/salary-advance/emergency-advance-payout-report';
  static const String emergencyAdvancePayouts =
      '/salary-advance/emergency-advance-payout';
  static const String emergencyAdvancePayoutDetails =
      '/salary-advance/emergency-advance-payout-details';

  // Loan Routes
  static const String loanSettings = '/loan/loan-settings';
  static const String loanReports = '/loan/loan-reports';
  static const String loanReport = 'loan/loan-report';
  static const String loanCalculator = '/loan/loan-calculator';
  static const String loanTypes = '/loan/loan-types';
  static const String loanRepayments = '/loan/loan-repayments';
  static const String loanTypeDetails = '/loan/loan-types/details';
  static const String loanManagement = '/loan/loan-management';
  static const String loanManagementDetails = '/loan/loan-management-details';
  static const String myLoans = '/loan/my-loans';
  static const String myLoanDetails = '/loan/my-loan-details';
  static const String loanSettlementDetails = '/loan/loan-settlement-details';
  static const String myLoanSettlementDetails =
      '/loan/my-loan-settlement-details';

  // Application Templates (shared by Loan, Salary Advance and Early Payout
  // settings). Pushed from their template lists, never from the sidebar.
  static const String applicationTemplateEditor =
      '/application-templates/template-editor';

  // Investment Routes
  static const String myInvestmentRequests =
      '/investment-management/employee-investment-request';
  static const String myInvestmentRequestDetails =
      '/investment-management/my-investment-request-details';
  static const String employeeInvestmentManagement =
      '/investment-management/employee-investment-management';
  static const String employeeInvestmentDetails =
      '/investment-management/employee-investment-details';

  // Leave Management Routes
  static const String employeeLeaveManagement =
      '/leave-management/employee-leave-management';
  static const String employeeLeaveManagementDetails =
      '/leave-management/employee-leave-management-details';
  static const String myLeaveRequests = '/leave-management/my-leave-requests';
  static const String myLeaveRequestDetails =
      '/leave-management/my-leave-request-details';
  static const String myEncashmentRequests =
      '/leave-management/employee-encashment';
  static const String myEncashmentRequestDetails =
      '/leave-management/my-encashment-request-details';
  static const String employeeEncashmentManagement =
      '/leave-management/hr-encashment';
  static const String employeeEncashmentDetails =
      '/leave-management/employee-encashment-details';
  static const String leavePolicy = '/leave-management/leave-policy';
  static const String leavePolicyDetails =
      '/leave-management/leave-policy-details';
  static const String leaveBalance = '/leave-management/leave-balance';
  static const String leaveBalanceDetails =
      '/leave-management/leave-balance-details';
  static const String leaveReports = '/leave-management/leave-reports';
  static const String leaveReport = '/leave-management/leave-reports/report';
  static const String signatoryLayers = '/leave-management/signatory-layers';
  static const String signatoryLayerDetails =
      '/leave-management/signatory-layer-details';

  // Accounting Routes
  static const String accountingConfiguration =
      '/accounting/accounting-configuration';
  static const String accountingChartOfAccounts =
      '/accounting/chart-of-accounts';
  static const String accountingVoucherTypeManagement =
      '/accounting/voucher-type-management';
  static const String accountingVoucherManagement =
      '/accounting/voucher-management';
  static const String accountingVoucherDetails = '/accounting/voucher-details';

  // Project Management Routes
  static const String projectTypes = 'project-management/project-types';
  static const String project = 'project-management/project';
  static const String projectWorks = 'project-management/project-works';
  static const String boqManagement = 'project-management/boq-management';
  static const String boqItems = 'project-management/boq-items';
  static const String budgetManagement = 'project-management/budget-management';
  static const String budgetItems = 'project-management/budget-items';

  // Attendance Routes
  static const String attendanceSettings = '/attendance/attendance-settings';
  static const String attendanceWorkshifts = '/attendance/workshifts';
  static const String attendanceWorkshiftDetails =
      '/attendance/workshift-details';
  static const String attendanceRecords = '/attendance/record-attendance';
  static const String attendanceManualAttendance =
      '/attendance/manual-attendance';
  static const String attendanceEmployeeRegularization =
      '/attendance/employee-regularization';
  static const String attendanceEmployeeRegularizationDetails =
      '/attendance/employee-regularization-details';
  static const String attendanceMyRegularizationRequest =
      '/attendance/my-regularization-request';
  static const String attendanceMyRegularizationRequestDetails =
      '/attendance/my-regularization-request-details';
  static const String attendanceOvertime = '/attendance/overtime';
  static const String attendanceOvertimeRecordDetails =
      '/attendance/overtime-record-details';
  static const String attendanceHoliday = '/attendance/holiday';
  static const String attendanceCompanyHolidayDetails =
      '/attendance/company-holiday-details';
  static const String attendanceReports = '/attendance/attendance-reports';
  static const String attendanceReport =
      '/attendance/attendance-reports/report';

  // Requisition Management Routes
  static const String requisitionList =
      '/requisition-management/requisition-list';
  static const String requisitionDetails =
      '/requisition-management/requisition-details';
  static const String approvedRequisitionList =
      '/requisition-management/approved-requisitions';
  static const String dailySiteRequisitions =
      '/requisition-management/daily-site-requisitions';
  static const String requisitionSummarizer =
      '/requisition-management/requisition-summarizer';
  static const String requisitionReports =
      '/requisition-management/requisition-reports';
  static const String requisitionReport =
      '/requisition-management/requisition-reports/report';

  // Asset Management Routes
  static const String unitOfMeasurement =
      '/inventory-management/unit-of-measurement';
  static const String unitOfMeasurementDetails =
      '/inventory-management/unit-of-measurement/details';
  static const String uomConversion = '/inventory-management/uom-conversion';
  static const String uomConversionDetails =
      '/inventory-management/uom-conversion/details';
  static const String itemCategory = '/inventory-management/item-category';
  static const String itemCategoryDetails =
      '/inventory-management/item-category/details';
  static const String itemSubCategory =
      '/inventory-management/item-sub-category';
  static const String itemSubCategoryDetails =
      '/inventory-management/item-sub-category/details';
  static const String item = '/inventory-management/item';
  static const String itemDetails = '/inventory-management/item/details';
  static const String assetCategory = '/asset-management/asset-category';
  static const String assetSubCategory = '/asset-management/asset-sub-category';
  static const String assetCategoryDetails =
      '/asset-management/asset-category/details';
  static const String assetSubCategoryDetails =
      '/asset-management/asset-sub-category/details';
  static const String assetSubCategorySignatory =
      '/asset-management/asset-sub-category-signatory';
  static const String asset = '/asset-management/asset';
  static const String assetDetails = '/asset-management/asset/details';
  static const String assetMeterReading =
      '/asset-management/asset-meter-reading';
  static const String assetFuelLog = '/asset-management/asset-fuel-log';
  static const String assetWorkLog = '/asset-management/asset-work-log';
  static const String assetMaintenancePlan =
      '/asset-management/asset-maintenance-plan';
  static const String myAssetRequests = '/asset-management/my-asset-requests';
  static const String allAssetRequests = '/asset-management/all-asset-requests';
  static const String myAssetRequestDetails =
      '/asset-management/my-asset-requests/details';
  static const String allAssetRequestDetails =
      '/asset-management/all-asset-requests/details';
  static const String myAssetReturns =
      '/asset-management/my-asset-return-requests';
  static const String allAssetReturns =
      '/asset-management/asset-return-request';
  static const String myAssetReturnDetails =
      '/asset-management/my-asset-return-requests/details';
  static const String allAssetReturnDetails =
      '/asset-management/asset-return-request/details';
  static const String raisedRequisitions =
      '/procurement-management/raised-requisitions-for-purchase';
  static const String raisedRequisitionDetails =
      '/procurement-management/raised-requisitions-for-purchase/details';
  static const String requestForQuotations =
      '/procurement-management/request-for-quotation';
  static const String rfqDetails =
      '/procurement-management/request-for-quotation/details';
  static const String supplierQuotations =
      '/procurement-management/supplier-quotation';
  static const String supplierQuotationDetails =
      '/procurement-management/supplier-quotation/details';
  static const String comparativeStatements =
      '/procurement-management/comparative-statement';
  static const String comparativeStatementDetails =
      '/procurement-management/comparative-statement/details';
  static const String purchaseOrders = '/procurement-management/purchase-order';
  static const String purchaseOrderDetails =
      '/procurement-management/purchase-order/details';
  static const String termsAndConditions =
      '/procurement-management/terms-and-conditions';
  static const String termsAndConditionsDetails =
      '/procurement-management/terms-and-conditions/details';
  static const String procurementAccountingConfig =
      '/procurement-management/procurement-accounting-config';
  static const String vendorBills = '/procurement-management/vendor-bill';
  static const String vendorBillDetails =
      '/procurement-management/vendor-bill/details';
  static const String vendorAdjustments =
      '/procurement-management/vendor-adjustment';
  static const String vendorAdjustmentDetails =
      '/procurement-management/vendor-adjustment/details';
  static const String procurementReports =
      '/procurement-management/procurement-reports';
  static const String procurementReport =
      '/procurement-management/procurement-reports/report';
  static const String assetAssignments = '/asset-management/asset-assignment';
  static const String assetAssignmentDetails =
      '/asset-management/asset-assignment/details';
  static const String assetMeterReadingDetails =
      '/asset-management/asset-meter-reading/details';
  static const String assetFuelLogDetails =
      '/asset-management/asset-fuel-log/details';
  static const String assetWorkLogDetails =
      '/asset-management/asset-work-log/details';
  static const String assetMaintenancePlanDetails =
      '/asset-management/asset-maintenance-plan/details';

  // General
  static const String settings = '/settings';
  static const String notifications = '/notifications';

  /// Nexora AI chat, pushed over the current page from the drawer.
  static const String nexoraAi = '/nexora-ai';

  /// The page finder, pushed over the current page from the drawer. Not a
  /// destination: it returns the page picked and the caller switches to it.
  static const String pageFinder = '/page-finder';
  static const String myProfile = '/my-profile';
  static const String changePassword = '/change-password';

  /// Change Password as the step between signing in on the default password and
  /// the app.
  static const String requiredPasswordChange = '/set-new-password';

  /// The not-found screen, for a page the app was asked for and does not have
  /// (a notification's link, say). Deliberately not in [routes]: it is built by
  /// [onGenerateRoute] like any other unknown route.
  static const String notFound = '/not-found';

  static String featureRoute({required String groupKey, String? featureName}) {
    return '$groupKey/${featureName ?? ''}';
  }

  static bool isUnknownRoute(String route) {
    return !AppRoutes.routes.containsKey(route);
  }

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    final name = settings.name;
    if (name == null || name.isEmpty) return null;

    if (isUnknownRoute(name)) {
      String? title;
      final args = settings.arguments;
      if (args is Map && args['title'] is String) {
        title = args['title'] as String;
      }

      return MaterialPageRoute(
        settings: settings,
        builder: (context) => NotFoundScreen(
          currentRoute: name,
          title: title ?? _titleFromDynamicRoute(name),
        ),
      );
    }

    return null;
  }

  /// The route the feature [featureName] of the group [groupKey] opens, as the
  /// feature registry (`feature_registry.dart`) says; for one it does not know,
  /// a path no screen answers.
  static String resolveRoute(String groupKey, String featureName) =>
      FeatureRegistry.routeFor(groupKey, featureName);

  static String _titleFromDynamicRoute(String route) {
    final trimmed = route.startsWith('/') ? route.substring(1) : route;
    final parts = trimmed.split('/');
    if (parts.length >= 3) {
      final feature = parts[2];
      return feature
          .split('-')
          .where((p) => p.isNotEmpty)
          .map(
            (p) => p.length == 1
                ? p.toUpperCase()
                : '${p[0].toUpperCase()}${p.substring(1)}',
          )
          .join(' ');
    }
    return 'Feature';
  }

  /// Pages that are reached signed out and ask about no permissions.
  static const Set<String> _signedOutRoutes = {
    splash,
    login,
    signup,
    verifyEmail,
    resetPassword,
    requiredPasswordChange,
  };

  /// A details page: the last path segment is `details` or ends `-details`.
  static bool isDetailsRoute(String route) => _detailsRoute.hasMatch(route);
  static final RegExp _detailsRoute = RegExp(r'[/-]details$');

  static Widget _assetRequestDetails(
    BuildContext context,
    AssetRequestScope scope,
  ) => AssetRequestDetailsScreen(
    scope: scope,
    id: '${ModalRoute.of(context)?.settings.arguments}',
  );

  static Widget _assetReturnDetails(
    BuildContext context,
    AssetReturnScope scope,
  ) => AssetReturnDetailsScreen(
    scope: scope,
    id: '${ModalRoute.of(context)?.settings.arguments}',
  );

  static Widget _assetClassDetails(BuildContext context, AssetClassKind kind) {
    final record =
        ModalRoute.of(context)?.settings.arguments
            as ({String id, String companyId});
    return AssetClassDetailsScreen(
      kind: kind,
      id: record.id,
      companyId: record.companyId,
    );
  }

  /// Every named route. A signed-in screen is wrapped so that it is rebuilt
  /// when a permission it asked about changes while it is open, and a details
  /// page so that its text can be selected with a mouse on desktop.
  static Map<String, WidgetBuilder> get routes => {
    for (final entry in {..._screens, ...FeatureRegistry.screens}.entries)
      entry.key: _signedOutRoutes.contains(entry.key)
          ? entry.value
          : isDetailsRoute(entry.key)
          ? (context) => DetailsSelectionArea(
              child: PermissionReload(builder: entry.value),
            )
          : (context) => PermissionReload(builder: entry.value),
  };

  static Map<String, WidgetBuilder> get _screens => {
    splash: (context) => const SplashScreen(),
    login: (context) => const LoginScreen(),
    signup: (context) => const SignupScreen(),
    verifyEmail: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return VerifyEmailScreen(userId: args is String ? args : null);
    },
    resetPassword: (context) => const ResetPasswordScreen(),

    home: (context) => const DashboardAnalyticsScreen(),
    companyGroupDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyGroupDetailsScreen(companyGroupId: args);
    },
    companyDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyDetailsScreen(companyId: args);
    },
    companyLocationDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyLocationDetailsScreen(locationId: args);
    },
    companyDepartmentDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyDepartmentDetailsScreen(departmentId: args);
    },
    companyDesignationDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyDesignationDetailsScreen(designationId: args);
    },
    employeeIdSettingsDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeIdSettingsDetailsScreen(settingsId: args);
    },
    companyRelationshipDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyRelationshipDetailsScreen(relationshipId: args);
    },
    roleBulkOperations: (context) => const RoleBulkOperationsScreen(),
    defaultPermissionOperations: (context) => const DefaultOperationsScreen(),
    employeeBulkOperations: (context) => const EmployeeBulkOperationsScreen(),
    employeePermissionDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as EmployeeAccessArgs;
      return EmployeeAccessDetailsScreen(args: args);
    },
    roleAccessLog: (context) => const RoleAccessLogScreen(),
    roleDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as RoleDetailsArgs;
      return RoleDetailsScreen(args: args);
    },
    dashboardApprovalReport: (context) => const DashboardApprovalReportScreen(),

    employeesEmployeeDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      // A bare employee ID opens on the first section; the args name another.
      if (args is EmployeeDetailsArgs) {
        return EmployeeDetailsScreen(
          employeeId: args.employeeId,
          initialSection: args.section,
        );
      }
      return EmployeeDetailsScreen(employeeId: args as String);
    },
    employeesEditEmployee: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as EmployeeEditArgs;
      return EditEmployeeScreen(args: args);
    },
    employeeSalaryStructureDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as EmployeeSalaryStructureDetailsArgs;
      return EmployeeSalaryStructureDetailsScreen(args: args);
    },
    employeeBenefitDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as EmployeePayItemDetailsArgs;
      return EmployeeBenefitDetailsScreen(args: args);
    },
    employeeDeductionDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as EmployeePayItemDetailsArgs;
      return EmployeeDeductionDetailsScreen(args: args);
    },
    employeeHierarchyOrgChart: (context) => const HierarchyOrgChartScreen(),
    employeeHierarchyLines: (context) => const HierarchyLinesScreen(),
    employeeHierarchyInsights: (context) => const HierarchyInsightsScreen(),
    employeeReport: (context) => const EmployeeReportScreen(),
    employeeWorkingLocationTransferDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as WorkingLocationTransferDetailsArgs;
      return EmployeeWorkingLocationTransferDetailsScreen(args: args);
    },
    myWorkingLocationTransferRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyWorkingLocationTransferRequestDetailsScreen(transferId: args);
    },

    attendancePayRules: (context) {
      // The company the settings screen was on (null when opened directly).
      final args = ModalRoute.of(context)?.settings.arguments;
      return AttendancePayRulesScreen(
        initialCompanyId: args is int ? args : null,
      );
    },
    payPeriodDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return PayPeriodDetailsScreen(periodId: args);
    },
    payrollRunDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return PayrollRunDetailsScreen(runId: args);
    },
    payrollRunRecords: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return PayrollRunRecordsScreen(runId: args);
    },
    payrollDisbursementDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return PayrollDisbursementDetailsScreen(runId: args);
    },
    bankAdviceDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return BankAdviceDetailsScreen(adviceId: args);
    },
    bankAdviceTemplates: (context) => const BankAdviceTemplatesScreen(),
    bankAdviceTemplateEditor: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as BankAdviceTemplateEditorArgs;
      return BankAdviceTemplateEditorScreen(args: args);
    },
    payrollReport: (context) => const PayrollReportScreen(),
    taxSummary: (context) => const TaxSummaryScreen(),
    taxBrackets: (context) => const TaxBracketsScreen(),
    manualTax: (context) => const ManualTaxScreen(),

    salaryStructureDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SalaryStructureDetailsScreen(structureId: args);
    },
    employeeResignationDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeResignationDetailsScreen(resignationId: args);
    },
    myResignationRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyResignationRequestDetailsScreen(resignationId: args);
    },
    resignationPolicyDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return ResignationPolicyDetailsScreen(policyId: args);
    },
    terminationPolicyDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return TerminationPolicyDetailsScreen(policyId: args);
    },
    employeeTerminationDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as TerminationDetailsArgs;
      return EmployeeTerminationDetailsScreen(
        terminationId: args.terminationId,
        companyId: args.companyId,
      );
    },
    messFoodingManagementDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MessFoodingManagementDetailsScreen(headerId: args);
    },
    salaryAppraisalSettingDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SalaryAppraisalSettingDetailsScreen(settingId: args);
    },
    mySalaryIncrementDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as SalaryIncrementDetailsArgs;
      return MySalaryIncrementDetailsScreen(args: args);
    },
    salaryIncrementManagementDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as SalaryIncrementDetailsArgs;
      return SalaryIncrementManagementDetailsScreen(args: args);
    },
    hrSalaryAppraisalDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return HrSalaryAppraisalDetailsScreen(recordId: args);
    },
    autoSalaryAppraisalDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return AutoSalaryAppraisalDetailsScreen(recordId: args);
    },
    salaryAllowanceTypeDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SalaryAllowanceTypeDetailsScreen(allowanceTypeId: args);
    },
    salaryDeductionTypeDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SalaryDeductionTypeDetailsScreen(deductionTypeId: args);
    },
    bonusTypeDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return BonusTypeDetailsScreen(bonusTypeId: args);
    },
    bonusRecordDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as BonusRecordDetailsArgs;
      return BonusRecordDetailsScreen(args: args);
    },

    loanReport: (context) => const LoanReportScreen(),
    loanTypeDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return LoanTypeDetailsScreen(loanTypeId: args);
    },
    loanManagementDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as LoanDetailsArgs;
      return LoanDetailsScreen(args: args);
    },
    myLoanDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as MyLoanDetailsArgs;
      return MyLoanDetailsScreen(args: args);
    },
    loanSettlementDetails: (context) => LoanSettlementDetailsScreen(
      settlementId: ModalRoute.of(context)?.settings.arguments as int,
      own: false,
    ),
    myLoanSettlementDetails: (context) => LoanSettlementDetailsScreen(
      settlementId: ModalRoute.of(context)?.settings.arguments as int,
      own: true,
    ),
    applicationTemplateEditor: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as ApplicationTemplateEditorArgs;
      return ApplicationTemplateEditorScreen(args: args);
    },
    salaryAdvanceManagementDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as SalaryAdvanceDetailsArgs;
      return SalaryAdvanceDetailsScreen(args: args);
    },
    myAdvanceDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as MyAdvanceDetailsArgs;
      return MyAdvanceDetailsScreen(args: args);
    },
    salaryAdvanceReport: (context) => const SalaryAdvanceReportScreen(),
    emergencyAdvancePayoutReports: (context) =>
        const EmergencyPayoutReportsScreen(),
    emergencyAdvancePayoutReport: (context) =>
        const EmergencyPayoutReportScreen(),
    myEarlyPayoutDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyEarlyPayoutDetailsScreen(requestId: args);
    },
    employeeEarlyPayoutDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeEarlyPayoutDetailsScreen(requestId: args);
    },
    emergencyAdvancePayoutDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is EmergencyAdvancePayoutDetailsArgs) {
        return EmergencyAdvancePayoutDetailsScreen(
          recordId: args.recordId,
          openStep: args.openStep,
        );
      }
      return EmergencyAdvancePayoutDetailsScreen(recordId: args as int);
    },
    myInvestmentRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyInvestmentRequestDetailsScreen(investmentId: args);
    },
    employeeInvestmentDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeInvestmentDetailsScreen(investmentId: args);
    },
    employeeLeaveManagementDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeLeaveManagementDetailsScreen(leaveRequestId: args);
    },
    myLeaveRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyLeaveRequestDetailsScreen(leaveRequestId: args);
    },
    myEncashmentRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyEncashmentRequestDetailsScreen(requestId: args);
    },
    employeeEncashmentDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeEncashmentDetailsScreen(requestId: args);
    },
    leavePolicyDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return LeavePolicyDetailsScreen(leavePolicyId: args);
    },
    leaveReport: (context) => const LeaveReportScreen(),
    requisitionReport: (context) => const RequisitionReportScreen(),
    procurementReport: (context) => const ProcurementReportScreen(),
    leaveBalanceDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return LeaveBalanceDetailsScreen(leaveBalanceId: args);
    },
    signatoryLayerDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SignatoryLayerDetailsScreen(signatoryLayerId: args);
    },

    accountingVoucherDetails: (context) {
      String args = ModalRoute.of(context)?.settings.arguments as String;
      return VoucherDetails(voucherUuid: args);
    },

    attendanceWorkshiftDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return WorkshiftDetailsScreen(workshiftId: args);
    },
    attendanceEmployeeRegularizationDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeRegularizationDetailsScreen(regularizationId: args);
    },
    attendanceMyRegularizationRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyRegularizationRequestDetailsScreen(requestId: args);
    },
    attendanceOvertimeRecordDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return OvertimeRecordDetailsScreen(recordId: args);
    },
    attendanceCompanyHolidayDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyHolidayDetailsScreen(holidayId: args);
    },
    attendanceReport: (context) => const AttendanceReportScreen(),

    // A web link gives the id as a number, the app as text.
    assetDetails: (context) =>
        AssetDetailsScreen(id: '${ModalRoute.of(context)?.settings.arguments}'),
    myAssetRequestDetails: (context) =>
        _assetRequestDetails(context, AssetRequestScope.mine),
    allAssetRequestDetails: (context) =>
        _assetRequestDetails(context, AssetRequestScope.all),
    assetAssignmentDetails: (context) => AssetAssignmentDetailsScreen(
      id: '${ModalRoute.of(context)?.settings.arguments}',
    ),
    raisedRequisitionDetails: (context) {
      final (:id, :companyId) = erpRecordArgs(
        ModalRoute.of(context)?.settings.arguments,
      );
      return RaisedRequisitionDetailsScreen(id: id, companyId: companyId);
    },
    rfqDetails: (context) {
      final (:id, :companyId) = erpRecordArgs(
        ModalRoute.of(context)?.settings.arguments,
      );
      return RfqDetailsScreen(id: id, companyId: companyId);
    },
    supplierQuotationDetails: (context) {
      final (:id, :companyId) = erpRecordArgs(
        ModalRoute.of(context)?.settings.arguments,
      );
      return SupplierQuotationDetailsScreen(id: id, companyId: companyId);
    },
    comparativeStatementDetails: (context) {
      final (:id, :companyId) = erpRecordArgs(
        ModalRoute.of(context)?.settings.arguments,
      );
      return ComparativeStatementDetailsScreen(id: id, companyId: companyId);
    },
    purchaseOrderDetails: (context) {
      final (:id, :companyId) = erpRecordArgs(
        ModalRoute.of(context)?.settings.arguments,
      );
      return PurchaseOrderDetailsScreen(id: id, companyId: companyId);
    },
    termsAndConditionsDetails: (context) {
      final (:id, :companyId) = erpRecordArgs(
        ModalRoute.of(context)?.settings.arguments,
      );
      return TermsAndConditionsDetailsScreen(id: id, companyId: companyId);
    },
    // The bill says which company it is of, so the company is not needed.
    vendorBillDetails: (context) => VendorBillDetailsScreen(
      id: erpRecordArgs(ModalRoute.of(context)?.settings.arguments).id,
    ),
    // Likewise: the adjustment carries its company.
    vendorAdjustmentDetails: (context) => VendorAdjustmentDetailsScreen(
      id: erpRecordArgs(ModalRoute.of(context)?.settings.arguments).id,
    ),
    unitOfMeasurementDetails: (context) => UomDetailsScreen(
      id: erpRecordArgs(ModalRoute.of(context)?.settings.arguments).id,
    ),
    uomConversionDetails: (context) => UomConversionDetailsScreen(
      id: erpRecordArgs(ModalRoute.of(context)?.settings.arguments).id,
    ),
    itemCategoryDetails: (context) => ItemCategoryDetailsScreen(
      id: erpRecordArgs(ModalRoute.of(context)?.settings.arguments).id,
    ),
    itemSubCategoryDetails: (context) => ItemSubCategoryDetailsScreen(
      id: erpRecordArgs(ModalRoute.of(context)?.settings.arguments).id,
    ),
    itemDetails: (context) => ItemDetailsScreen(
      id: erpRecordArgs(ModalRoute.of(context)?.settings.arguments).id,
    ),
    assetMeterReadingDetails: (context) => AssetMeterReadingDetailsScreen(
      id: '${ModalRoute.of(context)?.settings.arguments}',
    ),
    assetFuelLogDetails: (context) => AssetFuelLogDetailsScreen(
      id: '${ModalRoute.of(context)?.settings.arguments}',
    ),
    assetWorkLogDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return args is Map
          ? AssetWorkLogDetailsScreen(
              id: '${args['id']}',
              companyId: args['companyId'] as String?,
            )
          : AssetWorkLogDetailsScreen(id: '$args');
    },
    assetMaintenancePlanDetails: (context) => AssetMaintenancePlanDetailsScreen(
      id: '${ModalRoute.of(context)?.settings.arguments}',
    ),
    myAssetReturnDetails: (context) =>
        _assetReturnDetails(context, AssetReturnScope.mine),
    allAssetReturnDetails: (context) =>
        _assetReturnDetails(context, AssetReturnScope.all),
    assetCategoryDetails: (context) =>
        _assetClassDetails(context, AssetClassKind.category),
    assetSubCategoryDetails: (context) =>
        _assetClassDetails(context, AssetClassKind.subCategory),

    requisitionDetails: (context) {
      String args = ModalRoute.of(context)?.settings.arguments as String;
      return RequisitionDetailsScreen(requisitionId: args);
    },

    settings: (context) => const SettingsScreen(),
    notifications: (context) => const NotificationsScreen(),
    nexoraAi: (context) => const NexoraAiScreen(),
    pageFinder: (context) => const PageFinderScreen(),
    myProfile: (context) => const MyProfileScreen(),
    changePassword: (context) => const ChangePasswordScreen(),
    requiredPasswordChange: (context) =>
        const ChangePasswordScreen(mustChange: true),
  };
}
