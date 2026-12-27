import 'package:nexora/widgets/general/permission_reload.dart';
import '../widgets/general/details_selection_area.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/accounting/accounting_configuration.dart';
import 'package:nexora/screens/accounting/chart_of_accounts.dart';
import 'package:nexora/screens/accounting/voucher_management.dart';
import 'package:nexora/screens/accounting/voucher_type_management.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/screens/auth/reset_password_screen.dart';
import 'package:nexora/screens/auth/signup_screen.dart';
import 'package:nexora/screens/auth/verify_email_screen.dart';
import 'package:nexora/screens/employees/add_employee_screen.dart';
import 'package:nexora/screens/employees/edit_employee_screen.dart';
import 'package:nexora/screens/employees/employee_details_screen.dart';
import 'package:nexora/models/employee/employee_details_models.dart'
    show EmployeeDetailsArgs;
import 'package:nexora/screens/employees/employee_benefits_screen.dart';
import 'package:nexora/screens/employees/employee_hierarchy_screen.dart';
import 'package:nexora/screens/employees/hierarchy_insights_screen.dart';
import 'package:nexora/screens/employees/hierarchy_lines_screen.dart';
import 'package:nexora/screens/employees/hierarchy_org_chart_screen.dart';
import 'package:nexora/screens/employees/employee_deductions_screen.dart';
import 'package:nexora/screens/employees/employee_salary_structure_details_screen.dart';
import 'package:nexora/screens/employees/utils/employee_pay_item_utils.dart'
    show EmployeePayItemDetailsArgs;
import 'package:nexora/screens/employees/employee_salary_structures_screen.dart';
import 'package:nexora/screens/projectManagement/budget_items_screen.dart';
import 'package:nexora/screens/projectManagement/budget_management_screen.dart';
import 'package:nexora/screens/projectManagement/project_types_screen.dart';
import 'package:nexora/screens/projectManagement/projects_screen.dart';
import 'package:nexora/screens/settings_screen.dart';
import 'package:nexora/screens/notifications/notifications_screen.dart';
import 'package:nexora/screens/my_profile_screen.dart';
import 'package:nexora/screens/change_password_screen.dart';
import 'package:nexora/screens/splash_screen.dart';
import 'package:nexora/screens/dashboards/dashboard_analytics_screen.dart';
import 'package:nexora/screens/employees/employee_list_screen.dart';
import 'package:nexora/screens/not_found_screen.dart';

import '../screens/accounting/voucher_details.dart';
import '../screens/assetManagement/asset_category_screen.dart';
import '../screens/assetManagement/asset_fuel_log_screen.dart';
import '../screens/assetManagement/asset_meter_reading_screen.dart';
import '../screens/assetManagement/asset_work_log_screen.dart';
import '../screens/assetManagement/asset_maintenance_plan_screen.dart';
import '../screens/assetManagement/asset_subcategory_screen.dart';
import '../screens/assetManagement/asset_screen.dart';
import '../screens/attendance/attendance_reports_screen.dart';
import '../screens/dashboards/approval_reports_screen.dart';
import '../screens/employees/employee_reports_screen.dart';
import '../screens/employees/employee_working_location_transfer_details_screen.dart';
import '../screens/employees/employee_working_location_transfer_management_screen.dart';
import '../screens/employees/my_working_location_transfer_request_details_screen.dart';
import '../screens/employees/my_working_location_transfer_requests_screen.dart';
import '../screens/employees/working_location_transfer_details_screen.dart'
    show WorkingLocationTransferDetailsArgs;
import '../screens/loan/loan_calculator_screen.dart';
import '../models/offboarding/termination_models.dart'
    show TerminationDetailsArgs;
import '../screens/offboarding/employee_resignation_details_screen.dart';
import '../screens/offboarding/employee_resignation_management_screen.dart';
import '../screens/offboarding/employee_termination_details_screen.dart';
import '../screens/offboarding/employee_termination_management_screen.dart';
import '../screens/offboarding/my_resignation_request_details_screen.dart';
import '../screens/offboarding/my_resignation_requests_screen.dart';
import '../screens/offboarding/resignation_policy_details_screen.dart';
import '../screens/offboarding/resignation_policy_screen.dart';
import '../screens/offboarding/termination_policy_details_screen.dart';
import '../screens/offboarding/termination_policy_screen.dart';
import '../screens/messFooding/mess_fooding_config_screen.dart';
import '../screens/messFooding/mess_fooding_management_details_screen.dart';
import '../screens/messFooding/mess_fooding_management_screen.dart';
import '../screens/payroll/attendance_pay_rules_screen.dart';
import '../screens/payroll/bank_advice_details_screen.dart';
import '../screens/payroll/bank_advice_screen.dart';
import '../screens/payroll/bank_advice_template_editor_screen.dart';
import '../screens/payroll/bank_advice_templates_screen.dart';
import '../screens/payroll/pay_period_details_screen.dart';
import '../screens/payroll/pay_period_screen.dart';
import '../screens/payroll/payroll_disbursement_details_screen.dart';
import '../screens/payroll/payroll_disbursement_screen.dart';
import '../screens/payroll/payroll_group_screen.dart';
import '../screens/payroll/payroll_records_screen.dart';
import '../screens/payroll/payroll_reports_screen.dart';
import '../screens/payroll/payroll_run_details_screen.dart';
import '../screens/payroll/payroll_run_records_screen.dart';
import '../screens/payroll/payroll_run_screen.dart';
import '../screens/payroll/payroll_settings_screen.dart';
import '../screens/payroll/manual_tax_screen.dart';
import '../screens/payroll/tax_brackets_screen.dart';
import '../screens/payroll/tax_management_screen.dart';
import '../screens/payroll/tax_summary_screen.dart';
import '../screens/salary/bonus_record_details_screen.dart';
import '../screens/salary/bonus_records_screen.dart';
import '../screens/salary/bonus_type_details_screen.dart';
import '../screens/salary/bonus_types_screen.dart';
import '../screens/salaryAppraisal/auto_salary_appraisal_details_screen.dart';
import '../screens/salaryAppraisal/auto_salary_appraisal_screen.dart';
import '../screens/salaryAppraisal/hr_salary_appraisal_details_screen.dart';
import '../screens/salaryAppraisal/hr_salary_appraisal_screen.dart';
import '../screens/salaryAppraisal/my_salary_increment_details_screen.dart';
import '../screens/salaryAppraisal/my_salary_increments_screen.dart';
import '../screens/salaryAppraisal/salary_appraisal_setting_details_screen.dart';
import '../screens/salaryAppraisal/salary_increment_management_details_screen.dart';
import '../screens/salaryAppraisal/salary_increment_management_screen.dart';
import '../screens/salaryAppraisal/utils/salary_increment_utils.dart'
    show SalaryIncrementDetailsArgs;
import '../screens/salaryAppraisal/salary_appraisal_settings_screen.dart';
import '../screens/salary/salary_allowance_type_details_screen.dart';
import '../screens/salary/salary_allowance_types_screen.dart';
import '../screens/salary/salary_deduction_type_details_screen.dart';
import '../screens/salary/salary_deduction_types_screen.dart';
import '../screens/businessAndCompany/company_group_details_screen.dart';
import '../screens/businessAndCompany/company_group_screen.dart';
import '../screens/businessAndCompany/company_details_screen.dart';
import '../screens/businessAndCompany/company_screen.dart';
import '../screens/businessAndCompany/company_department_details_screen.dart';
import '../screens/businessAndCompany/company_department_screen.dart';
import '../screens/businessAndCompany/company_department_type_screen.dart';
import '../screens/businessAndCompany/company_designation_details_screen.dart';
import '../screens/businessAndCompany/company_designation_screen.dart';
import '../screens/businessAndCompany/company_relationship_details_screen.dart';
import '../screens/businessAndCompany/company_relationship_screen.dart';
import '../screens/permissions/role_access_log_screen.dart';
import '../screens/permissions/default_operations_screen.dart';
import '../screens/permissions/default_permissions_screen.dart';
import '../screens/permissions/employee_access_details_screen.dart';
import '../screens/permissions/employee_bulk_operations_screen.dart';
import '../screens/permissions/employee_permissions_screen.dart';
import '../screens/permissions/role_bulk_operations_screen.dart';
import '../screens/permissions/role_details_screen.dart';
import '../screens/permissions/role_management_screen.dart';
import '../screens/businessAndCompany/employee_id_settings_details_screen.dart';
import '../screens/businessAndCompany/employee_id_settings_screen.dart';
import '../screens/businessAndCompany/company_location_details_screen.dart';
import '../screens/businessAndCompany/company_location_screen.dart';
import '../screens/businessAndCompany/industry_screen.dart';
import '../screens/salary/salary_grades_screen.dart';
import '../screens/salary/salary_structure_details_screen.dart';
import '../screens/salary/salary_structures_screen.dart';
import '../screens/loan/loan_details_screen.dart';
import '../screens/loan/loan_management_screen.dart';
import '../screens/loan/loan_type_details_screen.dart';
import '../screens/loan/loan_types_screen.dart';
import '../screens/loan/loan_repayments_screen.dart';
import '../screens/loan/loan_reports_screen.dart';
import '../screens/loan/loan_settlement_details_screen.dart';
import '../screens/loan/my_loan_details_screen.dart';
import '../screens/loan/my_loans_screen.dart';
import '../screens/loan/utils/loan_utils.dart'
    show LoanDetailsArgs, MyLoanDetailsArgs;
import '../screens/requisitionManagement/approved_requisition_list_screen.dart';
import '../screens/requisitionManagement/requisition_list_screen.dart';
import '../screens/projectManagement/boq_header_line_items_screen.dart';
import '../screens/projectManagement/boq_management_screen.dart';
import '../screens/projectManagement/project_works_screen.dart';
import '../screens/requisitionManagement/requisition_details_screen.dart';
import '../screens/investmentManagement/employee_investment_details_screen.dart';
import '../screens/investmentManagement/employee_investment_management_screen.dart';
import '../screens/investmentManagement/my_investment_request_details_screen.dart';
import '../screens/investmentManagement/my_investment_requests_screen.dart';
import '../screens/salaryAdvance/emergency_advance_payout_details_screen.dart';
import '../screens/salaryAdvance/emergency_advance_payouts_screen.dart';
import '../screens/applicationTemplates/application_template_editor_screen.dart';
import '../screens/loan/loan_settings_screen.dart';
import '../screens/salaryAdvance/early_payout_settings_screen.dart';
import '../screens/salaryAdvance/employee_early_payout_details_screen.dart';
import '../screens/salaryAdvance/employee_early_payouts_screen.dart';
import '../screens/salaryAdvance/my_advance_details_screen.dart';
import '../screens/salaryAdvance/my_advances_screen.dart';
import '../screens/salaryAdvance/my_early_payout_details_screen.dart';
import '../screens/salaryAdvance/my_early_payouts_screen.dart';
import '../screens/salaryAdvance/salary_advance_details_screen.dart';
import '../screens/salaryAdvance/salary_advance_management.dart';
import '../screens/salaryAdvance/salary_advance_settings_screen.dart';
import '../screens/salaryAdvance/utils/early_payout_prefill.dart';
import '../screens/salaryAdvance/utils/my_advance_widgets.dart'
    show MyAdvanceDetailsArgs;
import '../screens/salaryAdvance/utils/salary_advance_utils.dart'
    show SalaryAdvanceDetailsArgs;
import '../screens/leaveManagement/employee_leave_management_details_screen.dart';
import '../screens/leaveManagement/employee_leave_management_screen.dart';
import '../screens/leaveManagement/leave_balance_details_screen.dart';
import '../screens/leaveManagement/leave_balance_screen.dart';
import '../screens/leaveManagement/leave_reports_screen.dart';
import '../screens/leaveManagement/employee_encashment_details_screen.dart';
import '../screens/leaveManagement/employee_encashment_management_screen.dart';
import '../screens/leaveManagement/leave_policy_details_screen.dart';
import '../screens/leaveManagement/leave_policy_screen.dart';
import '../screens/leaveManagement/my_encashment_request_details_screen.dart';
import '../screens/leaveManagement/my_encashment_requests_screen.dart';
import '../screens/leaveManagement/my_leave_request_details_screen.dart';
import '../screens/leaveManagement/my_leave_requests_screen.dart';
import '../screens/leaveManagement/signatory_layer_details_screen.dart';
import '../screens/leaveManagement/signatory_layers_screen.dart';
import '../screens/attendance/attendance_settings_screen.dart';
import '../screens/attendance/workshifts_screen.dart';
import '../screens/attendance/workshift_details_screen.dart';
import '../screens/attendance/attendance_records_screen.dart';
import '../screens/attendance/manual_attendance_screen.dart';
import '../screens/attendance/employee_regularization_screen.dart';
import '../screens/attendance/employee_regularization_details_screen.dart';
import '../screens/attendance/my_regularization_request_screen.dart';
import '../screens/attendance/my_regularization_request_details_screen.dart';
import '../screens/attendance/overtime_screen.dart';
import '../screens/attendance/overtime_record_details_screen.dart';
import '../screens/attendance/holiday_screen.dart';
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
  static const String defaultPermissions =
      '/permissions/default-permissions';
  static const String defaultPermissionOperations =
      '/permissions/default-permissions/operations';
  static const String employeePermissions =
      '/permissions/employee-permissions';
  static const String employeePermissionDetails =
      '/permissions/employee-permissions/details';
  static const String employeeBulkOperations =
      '/permissions/employee-permissions/bulk-operations';
  static const String roleBulkOperations =
      '/permissions/role-management/bulk-operations';
  static const String roleAccessLog =
      '/permissions/role-management/access-log';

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

  // Asset Management Routes
  static const String assetCategory = '/asset-management/asset-category';
  static const String assetSubCategory = '/asset-management/asset-sub-category';
  static const String assetSubCategorySignatory =
      '/asset-management/asset-sub-category-signatory';
  static const String asset = '/asset-management/asset';
  static const String assetMeterReading =
      '/asset-management/asset-meter-reading';
  static const String assetFuelLog = '/asset-management/asset-fuel-log';
  static const String assetWorkLog = '/asset-management/asset-work-log';
  static const String assetMaintenancePlan =
      '/asset-management/asset-maintenance-plan';
  static const String assetRequests = '/asset-management/asset-requests';

  // General
  static const String settings = '/settings';
  static const String notifications = '/notifications';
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

  static String resolveRoute(String groupKey, String featureName) {
    if (groupKey == 'dashboards') {
      return switch (featureName) {
        'analytics' => AppRoutes.dashboardsAnalytics,
        'approval-reports' => AppRoutes.dashboardApprovalReports,
        'approval-report' => AppRoutes.dashboardApprovalReport,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'business-company') {
      return switch (featureName) {
        'industry' => AppRoutes.industry,
        'company-group' => AppRoutes.companyGroup,
        'company' => AppRoutes.company,
        'company-location' => AppRoutes.companyLocation,
        'company-department-type' => AppRoutes.companyDepartmentType,
        'company-department' => AppRoutes.companyDepartment,
        'designation' => AppRoutes.companyDesignation,
        'employee-id-settings' => AppRoutes.employeeIdSettings,
        'company-relationship' => AppRoutes.companyRelationship,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'permissions') {
      return switch (featureName) {
        // A role's permissions live on its page, as on the web, so both
        // entries open the role list.
        'role-management' || 'role-permissions' => AppRoutes.roleManagement,
        'employee-permissions' => AppRoutes.employeePermissions,
        'default-permissions' => AppRoutes.defaultPermissions,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'employees') {
      return switch (featureName) {
        'employee' || 'employee-list' => AppRoutes.employeesEmployeeList,
        'add-employee' => AppRoutes.employeesAddEmployee,
        'employee-salary-structures' => AppRoutes.employeeSalaryStructures,
        // The backend's feature key is `employee-allowances`; the web's page
        // (and so the route) is `employee-benefits`.
        'employee-allowances' => AppRoutes.employeeBenefits,
        'employee-deductions' => AppRoutes.employeeDeductions,
        'employee-hierarchy' => AppRoutes.employeeHierarchy,
        'employee-reports' => AppRoutes.employeeReports,
        'employee-report' => AppRoutes.employeeReport,
        'employee-working-location-transfer-management' =>
          AppRoutes.employeeWorkingLocationTransferManagement,
        'employee-working-location-transfer-request' =>
          AppRoutes.myWorkingLocationTransferRequests,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'payroll') {
      return switch (featureName) {
        'payroll-settings' => AppRoutes.payrollSettings,
        'pay-period' => AppRoutes.payPeriod,
        'payroll-run-management' => AppRoutes.payrollRun,
        'payroll-disbursement' => AppRoutes.payrollDisbursement,
        'payroll-group' => AppRoutes.payrollGroup,
        'payroll-record-management' => AppRoutes.payrollRecords,
        'bank-advice' => AppRoutes.bankAdvice,
        'payroll-reports' => AppRoutes.payrollReports,
        'payroll-report' => AppRoutes.payrollReport,
        'tax-management' => AppRoutes.taxManagement,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'salary') {
      return switch (featureName) {
        'salary-grade' => AppRoutes.salaryGrades,
        'salary-structures' => AppRoutes.salaryStructures,
        'salary-allowance-type' => AppRoutes.salaryAllowanceTypes,
        'salary-deduction-type' => AppRoutes.salaryDeductionTypes,
        'bonus-types' => AppRoutes.bonusTypes,
        'bonus-records' => AppRoutes.bonusRecords,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'offboarding') {
      return switch (featureName) {
        'employee-resignation-management' =>
          AppRoutes.employeeResignationManagement,
        'employee-resignation-request' => AppRoutes.myResignationRequests,
        'company-resignation-policy-settings' => AppRoutes.resignationPolicy,
        'company-termination-policy-settings' => AppRoutes.terminationPolicy,
        'employee-termination-management' =>
          AppRoutes.employeeTerminationManagement,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'mess-fooding') {
      return switch (featureName) {
        'mess-fooding-config' => AppRoutes.messFoodingConfig,
        'mess-fooding-management' => AppRoutes.messFoodingManagement,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'salary-appraisal') {
      return switch (featureName) {
        'company-salary-appraisal-settings' =>
          AppRoutes.salaryAppraisalSettings,
        'employee-salary-increment-request' => AppRoutes.mySalaryIncrements,
        'employee-salary-increment-management' =>
          AppRoutes.salaryIncrementManagement,
        'hr-salary-appraisal' => AppRoutes.hrSalaryAppraisal,
        'auto-created-appraisals' => AppRoutes.autoSalaryAppraisals,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'salary-advance') {
      return switch (featureName) {
        'salary-advance-management' => AppRoutes.salaryAdvanceManagement,
        'salary-advance-settings' => AppRoutes.salaryAdvanceSettings,
        'payroll-payment-collection-settings' => AppRoutes.earlyPayoutSettings,
        'my-advances' => AppRoutes.myAdvances,
        'salary-advance-reports' => AppRoutes.salaryAdvanceReports,
        'salary-advance-report' => AppRoutes.salaryAdvanceReport,
        'my-payroll-payment-collection' => AppRoutes.myEarlyPayouts,
        'employee-payroll-payment-collection-request' =>
          AppRoutes.employeeEarlyPayouts,
        'emergency-advance-payout' => AppRoutes.emergencyAdvancePayouts,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'loan') {
      return switch (featureName) {
        'loan-settings' => AppRoutes.loanSettings,
        'loan-reports' => AppRoutes.loanReports,
        'loan-report' => AppRoutes.loanReport,
        'loan-calculator' => AppRoutes.loanCalculator,
        'loan-types' => AppRoutes.loanTypes,
        'loan-repayments' => AppRoutes.loanRepayments,
        'loan-management' => AppRoutes.loanManagement,
        'my-loans' => AppRoutes.myLoans,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'investment-management') {
      return switch (featureName) {
        'employee-investment-request' => AppRoutes.myInvestmentRequests,
        'employee-investment-management' =>
          AppRoutes.employeeInvestmentManagement,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'leave-management') {
      return switch (featureName) {
        'employee-leave-management' => AppRoutes.employeeLeaveManagement,
        'leave-policy' => AppRoutes.leavePolicy,
        'leave-balance' => AppRoutes.leaveBalance,
        'leave-reports' => AppRoutes.leaveReports,
        'signatory-layers' => AppRoutes.signatoryLayers,
        'my-leave-requests' => AppRoutes.myLeaveRequests,
        'employee-encashment' => AppRoutes.myEncashmentRequests,
        'hr-encashment' => AppRoutes.employeeEncashmentManagement,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'accounting') {
      return switch (featureName) {
        'accounting-configuration' => AppRoutes.accountingConfiguration,
        'chart-of-accounts' => AppRoutes.accountingChartOfAccounts,
        'voucher-type-management' => AppRoutes.accountingVoucherTypeManagement,
        'voucher-management' => AppRoutes.accountingVoucherManagement,
        'voucher-details' => AppRoutes.accountingVoucherDetails,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'project-management') {
      return switch (featureName) {
        'project-types' => AppRoutes.projectTypes,
        'project' => AppRoutes.project,
        'boq-management' => AppRoutes.boqManagement,
        'boq-items' => AppRoutes.boqItems,
        'budget-management' => AppRoutes.budgetManagement,
        'budget-items' => AppRoutes.budgetItems,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'attendance') {
      return switch (featureName) {
        'attendance-settings' => AppRoutes.attendanceSettings,
        'workshifts' => AppRoutes.attendanceWorkshifts,
        'record-attendance' => AppRoutes.attendanceRecords,
        'manual-attendance' => AppRoutes.attendanceManualAttendance,
        'attendance-regularization' =>
          AppRoutes.attendanceEmployeeRegularization,
        'employee-regularization' => AppRoutes.attendanceEmployeeRegularization,
        'attendance-regularization-request' =>
          AppRoutes.attendanceMyRegularizationRequest,
        'overtime' => AppRoutes.attendanceOvertime,
        'holiday' => AppRoutes.attendanceHoliday,
        'attendance-reports' => AppRoutes.attendanceReports,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'requisition-management') {
      return switch (featureName) {
        'requisition-list' => AppRoutes.requisitionList,
        'approved-requisitions' => AppRoutes.approvedRequisitionList,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }
    if (groupKey == 'asset-management') {
      return switch (featureName) {
        'asset-category' => AppRoutes.assetCategory,
        'asset-sub-category' => AppRoutes.assetSubCategory,
        'asset-sub-category-signatory' => AppRoutes.assetSubCategorySignatory,
        'asset' => AppRoutes.asset,
        'asset-meter-reading' => AppRoutes.assetMeterReading,
        'asset-fuel-log' => AppRoutes.assetFuelLog,
        'asset-work-log' => AppRoutes.assetWorkLog,
        'asset-maintenance-plan' => AppRoutes.assetMaintenancePlan,
        'asset-requests' => AppRoutes.assetRequests,
        _ => featureRoute(groupKey: groupKey, featureName: featureName),
      };
    }

    return featureRoute(groupKey: groupKey, featureName: featureName);
  }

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

  /// Every named route. A signed-in screen is wrapped so that it is rebuilt
  /// when a permission it asked about changes while it is open, and a details
  /// page so that its text can be selected with a mouse on desktop.
  static Map<String, WidgetBuilder> get routes => {
    for (final entry in _screens.entries)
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
    dashboardsAnalytics: (context) => const DashboardAnalyticsScreen(),
    industry: (context) => const IndustryScreen(),
    companyGroup: (context) => const CompanyGroupScreen(),
    companyGroupDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyGroupDetailsScreen(companyGroupId: args);
    },
    company: (context) => const CompanyScreen(),
    companyDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyDetailsScreen(companyId: args);
    },
    companyLocation: (context) => const CompanyLocationScreen(),
    companyLocationDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyLocationDetailsScreen(locationId: args);
    },
    companyDepartmentType: (context) => const CompanyDepartmentTypeScreen(),
    companyDepartment: (context) => const CompanyDepartmentScreen(),
    companyDepartmentDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyDepartmentDetailsScreen(departmentId: args);
    },
    companyDesignation: (context) => const CompanyDesignationScreen(),
    companyDesignationDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyDesignationDetailsScreen(designationId: args);
    },
    employeeIdSettings: (context) => const EmployeeIdSettingsScreen(),
    employeeIdSettingsDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeIdSettingsDetailsScreen(settingsId: args);
    },
    companyRelationship: (context) => const CompanyRelationshipScreen(),
    companyRelationshipDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyRelationshipDetailsScreen(relationshipId: args);
    },
    roleManagement: (context) => const RoleManagementScreen(),
    roleBulkOperations: (context) => const RoleBulkOperationsScreen(),
    defaultPermissions: (context) => const DefaultPermissionsScreen(),
    defaultPermissionOperations: (context) =>
        const DefaultOperationsScreen(),
    employeePermissions: (context) => const EmployeePermissionsScreen(),
    employeeBulkOperations: (context) =>
        const EmployeeBulkOperationsScreen(),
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
    dashboardApprovalReports: (context) =>
        const DashboardApprovalReportsScreen(),
    dashboardApprovalReport: (context) => const DashboardApprovalReportScreen(),

    employeesEmployeeList: (context) => const EmployeeListScreen(),
    employeesAddEmployee: (context) => const AddEmployeeScreen(),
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
    employeeSalaryStructures: (context) =>
        const EmployeeSalaryStructuresScreen(),
    employeeSalaryStructureDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as EmployeeSalaryStructureDetailsArgs;
      return EmployeeSalaryStructureDetailsScreen(args: args);
    },
    employeeBenefits: (context) => const EmployeeBenefitsScreen(),
    employeeBenefitDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as EmployeePayItemDetailsArgs;
      return EmployeeBenefitDetailsScreen(args: args);
    },
    employeeDeductions: (context) => const EmployeeDeductionsScreen(),
    employeeDeductionDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as EmployeePayItemDetailsArgs;
      return EmployeeDeductionDetailsScreen(args: args);
    },
    employeeHierarchy: (context) => const EmployeeHierarchyScreen(),
    employeeHierarchyOrgChart: (context) => const HierarchyOrgChartScreen(),
    employeeHierarchyLines: (context) => const HierarchyLinesScreen(),
    employeeHierarchyInsights: (context) => const HierarchyInsightsScreen(),
    employeeReports: (context) => const EmployeeReportsScreen(),
    employeeReport: (context) => const EmployeeReportScreen(),
    employeeWorkingLocationTransferManagement: (context) =>
        const EmployeeWorkingLocationTransferManagementScreen(),
    employeeWorkingLocationTransferDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as WorkingLocationTransferDetailsArgs;
      return EmployeeWorkingLocationTransferDetailsScreen(args: args);
    },
    myWorkingLocationTransferRequests: (context) =>
        const MyWorkingLocationTransferRequestsScreen(),
    myWorkingLocationTransferRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyWorkingLocationTransferRequestDetailsScreen(transferId: args);
    },

    payrollSettings: (context) => const PayrollSettingsScreen(),
    attendancePayRules: (context) {
      // The company the settings screen was on (null when opened directly).
      final args = ModalRoute.of(context)?.settings.arguments;
      return AttendancePayRulesScreen(
        initialCompanyId: args is int ? args : null,
      );
    },
    payPeriod: (context) => const PayPeriodScreen(),
    payPeriodDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return PayPeriodDetailsScreen(periodId: args);
    },
    payrollRun: (context) => const PayrollRunScreen(),
    payrollRunDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return PayrollRunDetailsScreen(runId: args);
    },
    payrollRunRecords: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return PayrollRunRecordsScreen(runId: args);
    },
    payrollDisbursement: (context) => const PayrollDisbursementScreen(),
    payrollGroup: (context) => const PayrollGroupScreen(),
    payrollRecords: (context) => const PayrollRecordsScreen(),
    payrollDisbursementDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return PayrollDisbursementDetailsScreen(runId: args);
    },
    bankAdvice: (context) => const BankAdviceScreen(),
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
    payrollReports: (context) => const PayrollReportsScreen(),
    payrollReport: (context) => const PayrollReportScreen(),
    taxManagement: (context) => const TaxManagementScreen(),
    taxSummary: (context) => const TaxSummaryScreen(),
    taxBrackets: (context) => const TaxBracketsScreen(),
    manualTax: (context) => const ManualTaxScreen(),

    salaryGrades: (context) => const SalaryGradesScreen(),
    salaryStructures: (context) => const SalaryStructuresScreen(),
    salaryStructureDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SalaryStructureDetailsScreen(structureId: args);
    },
    employeeResignationManagement: (context) =>
        const EmployeeResignationManagementScreen(),
    employeeResignationDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeResignationDetailsScreen(resignationId: args);
    },
    myResignationRequests: (context) => const MyResignationRequestsScreen(),
    myResignationRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyResignationRequestDetailsScreen(resignationId: args);
    },
    resignationPolicy: (context) => const ResignationPolicyScreen(),
    resignationPolicyDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return ResignationPolicyDetailsScreen(policyId: args);
    },
    terminationPolicy: (context) => const TerminationPolicyScreen(),
    terminationPolicyDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return TerminationPolicyDetailsScreen(policyId: args);
    },
    employeeTerminationManagement: (context) =>
        const EmployeeTerminationManagementScreen(),
    employeeTerminationDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as TerminationDetailsArgs;
      return EmployeeTerminationDetailsScreen(
        terminationId: args.terminationId,
        companyId: args.companyId,
      );
    },
    messFoodingConfig: (context) => const MessFoodingConfigScreen(),
    messFoodingManagement: (context) => const MessFoodingManagementScreen(),
    messFoodingManagementDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MessFoodingManagementDetailsScreen(headerId: args);
    },
    salaryAppraisalSettings: (context) => const SalaryAppraisalSettingsScreen(),
    salaryAppraisalSettingDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SalaryAppraisalSettingDetailsScreen(settingId: args);
    },
    mySalaryIncrements: (context) => const MySalaryIncrementsScreen(),
    mySalaryIncrementDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as SalaryIncrementDetailsArgs;
      return MySalaryIncrementDetailsScreen(args: args);
    },
    salaryIncrementManagement: (context) =>
        const SalaryIncrementManagementScreen(),
    salaryIncrementManagementDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments
              as SalaryIncrementDetailsArgs;
      return SalaryIncrementManagementDetailsScreen(args: args);
    },
    hrSalaryAppraisal: (context) => const HrSalaryAppraisalScreen(),
    hrSalaryAppraisalDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return HrSalaryAppraisalDetailsScreen(recordId: args);
    },
    autoSalaryAppraisals: (context) => const AutoSalaryAppraisalScreen(),
    autoSalaryAppraisalDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return AutoSalaryAppraisalDetailsScreen(recordId: args);
    },
    salaryAllowanceTypes: (context) => const SalaryAllowanceTypesScreen(),
    salaryAllowanceTypeDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SalaryAllowanceTypeDetailsScreen(allowanceTypeId: args);
    },
    salaryDeductionTypes: (context) => const SalaryDeductionTypesScreen(),
    salaryDeductionTypeDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SalaryDeductionTypeDetailsScreen(deductionTypeId: args);
    },
    bonusTypes: (context) => const BonusTypesScreen(),
    bonusTypeDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return BonusTypeDetailsScreen(bonusTypeId: args);
    },
    bonusRecords: (context) => const BonusRecordsScreen(),
    bonusRecordDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as BonusRecordDetailsArgs;
      return BonusRecordDetailsScreen(args: args);
    },

    salaryAdvanceManagement: (context) => const SalaryAdvanceManagement(),
    salaryAdvanceSettings: (context) => const SalaryAdvanceSettingsScreen(),
    earlyPayoutSettings: (context) => const EarlyPayoutSettingsScreen(),
    loanSettings: (context) => const LoanSettingsScreen(),
    loanReports: (context) => const LoanReportsScreen(),
    loanReport: (context) => const LoanReportScreen(),
    loanCalculator: (context) => const LoanCalculatorScreen(),
    loanTypes: (context) => const LoanTypesScreen(),
    loanRepayments: (context) => const LoanRepaymentsScreen(),
    loanTypeDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return LoanTypeDetailsScreen(loanTypeId: args);
    },
    loanManagement: (context) => const LoanManagementScreen(),
    loanManagementDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as LoanDetailsArgs;
      return LoanDetailsScreen(args: args);
    },
    myLoans: (context) => const MyLoansScreen(),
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
    myAdvances: (context) => const MyAdvancesScreen(),
    myAdvanceDetails: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as MyAdvanceDetailsArgs;
      return MyAdvanceDetailsScreen(args: args);
    },
    salaryAdvanceReports: (context) => const SalaryAdvanceReportsScreen(),
    salaryAdvanceReport: (context) => const SalaryAdvanceReportScreen(),
    emergencyAdvancePayoutReports: (context) =>
        const EmergencyPayoutReportsScreen(),
    emergencyAdvancePayoutReport: (context) =>
        const EmergencyPayoutReportScreen(),
    myEarlyPayouts: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return MyEarlyPayoutsScreen(
        prefill: args is EarlyPayoutPrefill ? args : null,
      );
    },
    myEarlyPayoutDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyEarlyPayoutDetailsScreen(requestId: args);
    },
    employeeEarlyPayouts: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return EmployeeEarlyPayoutsScreen(
        prefill: args is EarlyPayoutPrefill ? args : null,
      );
    },
    employeeEarlyPayoutDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeEarlyPayoutDetailsScreen(requestId: args);
    },
    emergencyAdvancePayouts: (context) => EmergencyAdvancePayoutsScreen(
      args: ModalRoute.of(context)?.settings.arguments
          is EmergencyAdvancePayoutsArgs
          ? ModalRoute.of(context)!.settings.arguments
                as EmergencyAdvancePayoutsArgs
          : null,
    ),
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
    myInvestmentRequests: (context) => const MyInvestmentRequestsScreen(),
    myInvestmentRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyInvestmentRequestDetailsScreen(investmentId: args);
    },
    employeeInvestmentManagement: (context) =>
        const EmployeeInvestmentManagementScreen(),
    employeeInvestmentDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeInvestmentDetailsScreen(investmentId: args);
    },
    employeeLeaveManagement: (context) => const EmployeeLeaveManagementScreen(),
    employeeLeaveManagementDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeLeaveManagementDetailsScreen(leaveRequestId: args);
    },
    myLeaveRequests: (context) => const MyLeaveRequestsScreen(),
    myLeaveRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyLeaveRequestDetailsScreen(leaveRequestId: args);
    },
    myEncashmentRequests: (context) => const MyEncashmentRequestsScreen(),
    myEncashmentRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyEncashmentRequestDetailsScreen(requestId: args);
    },
    employeeEncashmentManagement: (context) =>
        const EmployeeEncashmentManagementScreen(),
    employeeEncashmentDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeEncashmentDetailsScreen(requestId: args);
    },
    leavePolicy: (context) => const LeavePolicyScreen(),
    leavePolicyDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return LeavePolicyDetailsScreen(leavePolicyId: args);
    },
    leaveBalance: (context) => const LeaveBalanceScreen(),
    leaveReports: (context) => const LeaveReportsScreen(),
    leaveReport: (context) => const LeaveReportScreen(),
    leaveBalanceDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return LeaveBalanceDetailsScreen(leaveBalanceId: args);
    },
    signatoryLayers: (context) => const SignatoryLayersScreen(),
    signatoryLayerDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return SignatoryLayerDetailsScreen(signatoryLayerId: args);
    },

    accountingConfiguration: (context) => const AccountingConfiguration(),
    accountingChartOfAccounts: (context) => const ChartOfAccounts(),
    accountingVoucherTypeManagement: (context) => const VoucherTypeManagement(),
    accountingVoucherManagement: (context) => const VoucherManagement(),
    accountingVoucherDetails: (context) {
      String args = ModalRoute.of(context)?.settings.arguments as String;
      return VoucherDetails(voucherUuid: args);
    },

    projectTypes: (context) => const ProjectTypesScreen(),
    project: (context) => const ProjectsScreen(),
    projectWorks: (context) {
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>;
      return ProjectWorksScreen(
        projectCode: args['projectCode'] as String,
        companyId: args['companyId'] as String,
      );
    },
    boqManagement: (context) => const BoqManagementScreen(),
    boqItems: (context) => const BoqHeaderLineItemsScreen(),
    budgetManagement: (context) => const BudgetManagementScreen(),
    budgetItems: (context) => const BudgetItemsScreen(),

    assetCategory: (context) => const AssetCategoryScreen(),
    assetSubCategory: (context) => const AssetSubCategoryScreen(),
    // assetSubCategorySignatory: (context) => const AssetSubCategorySignatoryScreen(),
    asset: (context) => const AssetScreen(),
    assetMeterReading: (context) => const AssetMeterReadingScreen(),
    assetFuelLog: (context) => const AssetFuelLogScreen(),
    assetWorkLog: (context) => const AssetWorkLogScreen(),
    assetMaintenancePlan: (context) => const AssetMaintenancePlanScreen(),

    // assetRequests: (context) => const AssetRequestsScreen(),
    attendanceSettings: (context) => const AttendanceSettingsScreen(),
    attendanceWorkshifts: (context) => const WorkshiftsScreen(),
    attendanceWorkshiftDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return WorkshiftDetailsScreen(workshiftId: args);
    },
    attendanceRecords: (context) => const AttendanceRecordsScreen(),
    attendanceManualAttendance: (context) => const ManualAttendanceScreen(),
    attendanceEmployeeRegularization: (context) =>
        const EmployeeRegularizationScreen(),
    attendanceEmployeeRegularizationDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return EmployeeRegularizationDetailsScreen(regularizationId: args);
    },
    attendanceMyRegularizationRequest: (context) =>
        const MyRegularizationRequestScreen(),
    attendanceMyRegularizationRequestDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return MyRegularizationRequestDetailsScreen(requestId: args);
    },
    attendanceOvertime: (context) => const OvertimeScreen(),
    attendanceOvertimeRecordDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return OvertimeRecordDetailsScreen(recordId: args);
    },
    attendanceHoliday: (context) => const HolidayScreen(),
    attendanceCompanyHolidayDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments as int;
      return CompanyHolidayDetailsScreen(holidayId: args);
    },
    attendanceReports: (context) => const AttendanceReportsScreen(),
    attendanceReport: (context) => const AttendanceReportScreen(),

    requisitionList: (context) => const RequisitionListScreen(),
    requisitionDetails: (context) {
      String args = ModalRoute.of(context)?.settings.arguments as String;
      return RequisitionDetailsScreen(requisitionId: args);
    },
    approvedRequisitionList: (context) => const ApprovedRequisitionListScreen(),

    settings: (context) => const SettingsScreen(),
    notifications: (context) => const NotificationsScreen(),
    myProfile: (context) => const MyProfileScreen(),
    changePassword: (context) => const ChangePasswordScreen(),
    requiredPasswordChange: (context) =>
        const ChangePasswordScreen(mustChange: true),
  };
}
