import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/accounting/accounting_configuration.dart';
import 'package:nexora/screens/accounting/chart_of_accounts.dart';
import 'package:nexora/screens/accounting/voucher_management.dart';
import 'package:nexora/screens/accounting/voucher_type_management.dart';
import 'package:nexora/screens/employees/add_employee_screen.dart';
import 'package:nexora/screens/employees/employee_benefits_screen.dart';
import 'package:nexora/screens/employees/employee_hierarchy_screen.dart';
import 'package:nexora/screens/employees/employee_deductions_screen.dart';
import 'package:nexora/screens/employees/employee_salary_structures_screen.dart';
import 'package:nexora/screens/projectManagement/budget_items_screen.dart';
import 'package:nexora/screens/projectManagement/budget_management_screen.dart';
import 'package:nexora/screens/projectManagement/project_types_screen.dart';
import 'package:nexora/screens/projectManagement/projects_screen.dart';
import 'package:nexora/screens/dashboards/dashboard_analytics_screen.dart';
import 'package:nexora/screens/employees/employee_list_screen.dart';
import '../screens/assetManagement/asset_category_screen.dart';
import '../screens/assetManagement/asset_fuel_log_screen.dart';
import '../screens/assetManagement/asset_meter_reading_screen.dart';
import '../screens/assetManagement/asset_work_log_screen.dart';
import '../screens/assetManagement/asset_maintenance_plan_screen.dart';
import '../screens/assetManagement/asset_subcategory_screen.dart';
import '../screens/assetManagement/asset_assignment_screen.dart';
import '../screens/assetManagement/asset_request_screens.dart';
import '../screens/assetManagement/asset_return_screens.dart';
import '../screens/assetManagement/asset_screen.dart';
import '../screens/assetManagement/asset_signatory_screen.dart';
import '../screens/attendance/attendance_reports_screen.dart';
import '../screens/dashboards/approval_reports_screen.dart';
import '../screens/employees/employee_reports_screen.dart';
import '../screens/employees/employee_working_location_transfer_management_screen.dart';
import '../screens/employees/my_working_location_transfer_requests_screen.dart';
import '../screens/employees/working_location_transfer_details_screen.dart'
    show WorkingLocationTransferDetailsArgs;
import '../screens/loan/loan_calculator_screen.dart';
import '../models/offboarding/termination_models.dart'
    show TerminationDetailsArgs;
import '../screens/offboarding/employee_resignation_management_screen.dart';
import '../screens/offboarding/employee_termination_management_screen.dart';
import '../screens/offboarding/my_resignation_requests_screen.dart';
import '../screens/offboarding/resignation_policy_screen.dart';
import '../screens/offboarding/termination_policy_screen.dart';
import '../screens/messFooding/mess_fooding_config_screen.dart';
import '../screens/messFooding/mess_fooding_management_screen.dart';
import '../screens/payroll/bank_advice_screen.dart';
import '../screens/payroll/pay_period_screen.dart';
import '../screens/payroll/payroll_disbursement_screen.dart';
import '../screens/payroll/payroll_group_screen.dart';
import '../screens/payroll/payroll_records_screen.dart';
import '../screens/payroll/payroll_reports_screen.dart';
import '../screens/payroll/payroll_run_screen.dart';
import '../screens/payroll/payroll_settings_screen.dart';
import '../screens/payroll/tax_management_screen.dart';
import '../screens/salary/bonus_records_screen.dart';
import '../screens/salary/bonus_types_screen.dart';
import '../screens/salaryAppraisal/auto_salary_appraisal_screen.dart';
import '../screens/salaryAppraisal/hr_salary_appraisal_screen.dart';
import '../screens/salaryAppraisal/my_salary_increments_screen.dart';
import '../screens/salaryAppraisal/salary_increment_management_screen.dart';
import '../screens/salaryAppraisal/utils/salary_increment_utils.dart'
    show SalaryIncrementDetailsArgs;
import '../screens/salaryAppraisal/salary_appraisal_settings_screen.dart';
import '../screens/salary/salary_allowance_types_screen.dart';
import '../screens/salary/salary_deduction_types_screen.dart';
import '../screens/businessAndCompany/company_group_screen.dart';
import '../screens/businessAndCompany/company_screen.dart';
import '../screens/businessAndCompany/company_department_screen.dart';
import '../screens/businessAndCompany/company_department_type_screen.dart';
import '../screens/businessAndCompany/company_designation_screen.dart';
import '../screens/businessAndCompany/company_relationship_screen.dart';
import '../screens/permissions/default_permissions_screen.dart';
import '../screens/permissions/employee_permissions_screen.dart';
import '../screens/permissions/role_management_screen.dart';
import '../screens/businessAndCompany/employee_id_settings_screen.dart';
import '../screens/businessAndCompany/company_location_screen.dart';
import '../screens/businessAndCompany/industry_screen.dart';
import '../screens/salary/salary_grades_screen.dart';
import '../screens/salary/salary_structures_screen.dart';
import '../screens/loan/loan_management_screen.dart';
import '../screens/loan/loan_types_screen.dart';
import '../screens/loan/loan_repayments_screen.dart';
import '../screens/loan/loan_reports_screen.dart';
import '../screens/loan/my_loans_screen.dart';
import '../screens/loan/utils/loan_utils.dart'
    show LoanDetailsArgs, MyLoanDetailsArgs;
import '../screens/procurementManagement/raised_requisition_screen.dart';
import '../screens/procurementManagement/rfq_screen.dart';
import '../screens/procurementManagement/supplier_quotation_screen.dart';
import '../screens/procurementManagement/comparative_statement_screen.dart';
import '../screens/procurementManagement/purchase_order_screen.dart';
import '../screens/procurementManagement/procurement_accounting_config_screen.dart';
import '../screens/procurementManagement/terms_and_conditions_screen.dart';
import '../screens/procurementManagement/vendor_adjustment_screen.dart';
import '../screens/procurementManagement/vendor_bill_screen.dart';
import '../screens/inventoryManagement/item_category_screen.dart';
import '../screens/inventoryManagement/item_screen.dart';
import '../screens/inventoryManagement/item_sub_category_screen.dart';
import '../screens/inventoryManagement/uom_conversion_screen.dart';
import '../screens/inventoryManagement/uom_screen.dart';
import '../screens/requisitionManagement/approved_requisition_list_screen.dart';
import '../screens/requisitionManagement/daily_site_requisition_screen.dart';
import '../screens/requisitionManagement/requisition_list_screen.dart';
import '../screens/procurementManagement/procurement_reports_screen.dart';
import '../screens/requisitionManagement/requisition_reports_screen.dart';
import '../screens/requisitionManagement/requisition_summarizer_screen.dart';
import '../screens/projectManagement/boq_header_line_items_screen.dart';
import '../screens/projectManagement/boq_management_screen.dart';
import '../screens/projectManagement/project_works_screen.dart';
import '../screens/investmentManagement/employee_investment_management_screen.dart';
import '../screens/investmentManagement/my_investment_requests_screen.dart';
import '../screens/salaryAdvance/emergency_advance_payouts_screen.dart';
import '../screens/loan/loan_settings_screen.dart';
import '../screens/salaryAdvance/early_payout_settings_screen.dart';
import '../screens/salaryAdvance/employee_early_payouts_screen.dart';
import '../screens/salaryAdvance/my_advances_screen.dart';
import '../screens/salaryAdvance/my_early_payouts_screen.dart';
import '../screens/salaryAdvance/salary_advance_management.dart';
import '../screens/salaryAdvance/salary_advance_settings_screen.dart';
import '../screens/salaryAdvance/utils/early_payout_prefill.dart';
import '../screens/salaryAdvance/utils/my_advance_widgets.dart'
    show MyAdvanceDetailsArgs;
import '../screens/salaryAdvance/utils/salary_advance_utils.dart'
    show SalaryAdvanceDetailsArgs;
import '../screens/leaveManagement/employee_leave_management_screen.dart';
import '../screens/leaveManagement/leave_balance_screen.dart';
import '../screens/leaveManagement/leave_reports_screen.dart';
import '../screens/leaveManagement/employee_encashment_management_screen.dart';
import '../screens/leaveManagement/leave_policy_screen.dart';
import '../screens/leaveManagement/my_encashment_requests_screen.dart';
import '../screens/leaveManagement/my_leave_requests_screen.dart';
import '../screens/leaveManagement/signatory_layers_screen.dart';
import '../screens/attendance/attendance_settings_screen.dart';
import '../screens/attendance/workshifts_screen.dart';
import '../screens/attendance/attendance_records_screen.dart';
import '../screens/attendance/manual_attendance_screen.dart';
import '../screens/attendance/employee_regularization_screen.dart';
import '../screens/attendance/my_regularization_request_screen.dart';
import '../screens/attendance/overtime_screen.dart';
import '../screens/attendance/holiday_screen.dart';
import '../screens/salaryAdvance/salary_advance_reports_screen.dart';
import '../models/offboarding/termination_models.dart';
import '../screens/employees/working_location_transfer_details_screen.dart';
import '../screens/loan/utils/loan_utils.dart';
import '../screens/salaryAdvance/utils/my_advance_widgets.dart';
import '../screens/salaryAdvance/utils/salary_advance_utils.dart';
import '../screens/salaryAppraisal/utils/salary_increment_utils.dart';
import 'app_routes.dart';
import 'package:nexora/routes/feature_registry.dart';

/// What `?early_payout_run=` on a My Early Payouts link pre-fills.
Object? _earlyPayoutPrefill(Map<String, String> query) {
  final runId = int.tryParse(query['early_payout_run'] ?? '');
  return runId == null ? null : EarlyPayoutPrefill(payrollRunId: runId);
}

/// Every feature of the app, in the order the drawer shows them: **the one place
/// a feature is described.** Adding a page to the app is one more entry here.
List<FeatureGroupSpec> buildFeatureCatalog() => [
  FeatureGroupSpec(
    key: 'dashboards',
    label: 'Dashboards',
    icon: Icons.speed_rounded,
    features: [
      FeatureSpec(
        'analytics',
        'Employee Workspace',
        useLocalLabel: true,
        screen: (context) => const DashboardAnalyticsScreen(),
      ),
      FeatureSpec(
        'approval-reports',
        'Approval Reports',
        screen: (context) => const DashboardApprovalReportsScreen(),
      ),
      FeatureSpec(
        'approval-report',
        'Approval Report',
        route: AppRoutes.dashboardApprovalReport,
        listed: false,
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'business-company',
    label: 'Business & Company',
    icon: Icons.apartment_outlined,
    features: [
      FeatureSpec(
        'industry',
        'Industry',
        screen: (context) => const IndustryScreen(),
      ),
      FeatureSpec(
        'company-group',
        'Company Group',
        screen: (context) => const CompanyGroupScreen(),
      ),
      FeatureSpec(
        'company',
        'Company',
        screen: (context) => const CompanyScreen(),
      ),
      FeatureSpec(
        'company-location',
        'Company Location',
        screen: (context) => const CompanyLocationScreen(),
      ),
      FeatureSpec(
        'company-department-type',
        'Company Department Type',
        screen: (context) => const CompanyDepartmentTypeScreen(),
      ),
      FeatureSpec(
        'company-department',
        'Company Department',
        screen: (context) => const CompanyDepartmentScreen(),
      ),
      FeatureSpec(
        'designation',
        'Designation',
        screen: (context) => const CompanyDesignationScreen(),
      ),
      FeatureSpec(
        'employee-id-settings',
        'Employee ID Settings',
        screen: (context) => const EmployeeIdSettingsScreen(),
      ),
      FeatureSpec(
        'company-relationship',
        'Company Relationship',
        screen: (context) => const CompanyRelationshipScreen(),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'employees',
    label: 'Employees',
    icon: Icons.groups_rounded,
    features: [
      FeatureSpec(
        'employee-list',
        'Employee List',
        // The server's key is `employee` (the web menu's, labelled "Employee");
        // `employee-list` is for older servers.
        aliases: ['employee'],
        useLocalLabel: true,
        screen: (context) => const EmployeeListScreen(),
      ),
      FeatureSpec(
        'add-employee',
        'Add Employee',
        screen: (context) => const AddEmployeeScreen(),
      ),
      FeatureSpec(
        'employee-salary-structures',
        'Employee Salary Structures',
        screen: (context) => const EmployeeSalaryStructuresScreen(),
      ),
      FeatureSpec(
        'employee-hierarchy',
        'Employee Hierarchy',
        screen: (context) => const EmployeeHierarchyScreen(),
      ),
      FeatureSpec(
        'employee-reports',
        'Employee Reports',
        screen: (context) => const EmployeeReportsScreen(),
      ),
      FeatureSpec(
        'employee-working-location-transfer-management',
        'Employee Working Location Transfer Management',
        screen: (context) =>
            const EmployeeWorkingLocationTransferManagementScreen(),
        record: RecordLink(
          AppRoutes.employeeWorkingLocationTransferDetails,
          args: (id, companyId) => WorkingLocationTransferDetailsArgs(
            transferId: id,
            companyId: companyId,
          ),
        ),
      ),
      FeatureSpec(
        'employee-working-location-transfer-request',
        'My Working Location Transfer Requests',
        screen: (context) => const MyWorkingLocationTransferRequestsScreen(),
        web: ['working-location-transfer-requests'],
        record: RecordLink(AppRoutes.myWorkingLocationTransferRequestDetails),
      ),
      FeatureSpec(
        'employee-allowances',
        'Employee Benefits',
        route: AppRoutes.employeeBenefits,
        screen: (context) => const EmployeeBenefitsScreen(),
      ),
      FeatureSpec(
        'employee-deductions',
        'Employee Deductions',
        screen: (context) => const EmployeeDeductionsScreen(),
      ),
      FeatureSpec(
        'employee-report',
        'Employee Report',
        route: AppRoutes.employeeReport,
        listed: false,
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'attendance',
    label: 'Attendance',
    icon: Icons.access_time_rounded,
    features: [
      FeatureSpec(
        'attendance-settings',
        'Attendance Settings',
        screen: (context) => const AttendanceSettingsScreen(),
      ),
      FeatureSpec(
        'workshifts',
        'Workshifts',
        screen: (context) => const WorkshiftsScreen(),
      ),
      FeatureSpec(
        'record-attendance',
        'Attendance Records',
        screen: (context) => const AttendanceRecordsScreen(),
      ),
      FeatureSpec(
        'manual-attendance',
        'Manual Attendance',
        screen: (context) => const ManualAttendanceScreen(),
      ),
      FeatureSpec(
        'attendance-regularization',
        'Employee Regularization',
        route: AppRoutes.attendanceEmployeeRegularization,
        screen: (context) => const EmployeeRegularizationScreen(),
        web: ['employee-regularization'],
        record: RecordLink(AppRoutes.attendanceEmployeeRegularizationDetails),
      ),
      FeatureSpec(
        'attendance-regularization-request',
        'My Regularization Request',
        route: AppRoutes.attendanceMyRegularizationRequest,
        screen: (context) => const MyRegularizationRequestScreen(),
        web: ['my-regularization-request'],
        record: RecordLink(AppRoutes.attendanceMyRegularizationRequestDetails),
      ),
      FeatureSpec(
        'overtime',
        'Overtime',
        screen: (context) => const OvertimeScreen(),
      ),
      FeatureSpec(
        'holiday',
        'Holiday',
        screen: (context) => const HolidayScreen(),
      ),
      FeatureSpec(
        'attendance-reports',
        'Attendance Reports',
        screen: (context) => const AttendanceReportsScreen(),
      ),
      FeatureSpec(
        'employee-regularization',
        'Employee Regularization',
        route: AppRoutes.attendanceEmployeeRegularization,
        listed: false,
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'leave-management',
    label: 'Leave Management',
    icon: Icons.event_available_outlined,
    features: [
      FeatureSpec(
        'employee-leave-management',
        'Employee Leave Management',
        screen: (context) => const EmployeeLeaveManagementScreen(),
        record: RecordLink(AppRoutes.employeeLeaveManagementDetails),
      ),
      FeatureSpec(
        'leave-policy',
        'Leave Policies',
        screen: (context) => const LeavePolicyScreen(),
      ),
      FeatureSpec(
        'leave-balance',
        'Leave Balances',
        screen: (context) => const LeaveBalanceScreen(),
      ),
      FeatureSpec(
        'signatory-layers',
        'Signatory Layers',
        screen: (context) => const SignatoryLayersScreen(),
      ),
      FeatureSpec(
        'my-leave-requests',
        'My Leave Requests',
        screen: (context) => const MyLeaveRequestsScreen(),
        record: RecordLink(AppRoutes.myLeaveRequestDetails),
      ),
      FeatureSpec(
        'employee-encashment',
        'My Encashment Requests',
        screen: (context) => const MyEncashmentRequestsScreen(),
        web: ['my-encashment-requests'],
        record: RecordLink(AppRoutes.myEncashmentRequestDetails),
      ),
      FeatureSpec(
        'hr-encashment',
        'Employee Encashment Management',
        screen: (context) => const EmployeeEncashmentManagementScreen(),
        web: ['employee-encashment'],
        record: RecordLink(AppRoutes.employeeEncashmentDetails),
      ),
      FeatureSpec(
        'leave-reports',
        'Leave Reports',
        screen: (context) => const LeaveReportsScreen(),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'offboarding',
    label: 'Employee Offboarding',
    icon: Icons.person_remove_alt_1_outlined,
    features: [
      FeatureSpec(
        'employee-resignation-management',
        'Employee Resignation Management',
        screen: (context) => const EmployeeResignationManagementScreen(),
        record: RecordLink(AppRoutes.employeeResignationDetails),
      ),
      FeatureSpec(
        'employee-resignation-request',
        'My Resignation Requests',
        screen: (context) => const MyResignationRequestsScreen(),
        web: ['my-resignation-requests'],
        record: RecordLink(AppRoutes.myResignationRequestDetails),
      ),
      FeatureSpec(
        'company-resignation-policy-settings',
        'Resignation Policy',
        screen: (context) => const ResignationPolicyScreen(),
      ),
      FeatureSpec(
        'company-termination-policy-settings',
        'Termination Policy',
        screen: (context) => const TerminationPolicyScreen(),
      ),
      FeatureSpec(
        'employee-termination-management',
        'Employee Termination Management',
        screen: (context) => const EmployeeTerminationManagementScreen(),
        record: RecordLink(
          AppRoutes.employeeTerminationDetails,
          args: (id, companyId) =>
              TerminationDetailsArgs(terminationId: id, companyId: companyId),
        ),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'mess-fooding',
    label: 'Mess Fooding',
    icon: Icons.restaurant_menu_rounded,
    features: [
      FeatureSpec(
        'mess-fooding-config',
        'Mess Fooding Config',
        screen: (context) => const MessFoodingConfigScreen(),
      ),
      FeatureSpec(
        'mess-fooding-management',
        'Mess Fooding Management',
        screen: (context) => const MessFoodingManagementScreen(),
        record: RecordLink(AppRoutes.messFoodingManagementDetails),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'payroll',
    label: 'Payroll',
    icon: Icons.payment_rounded,
    features: [
      FeatureSpec(
        'payroll-settings',
        'Payroll Settings',
        screen: (context) => const PayrollSettingsScreen(),
      ),
      FeatureSpec(
        'pay-period',
        'Pay Period',
        screen: (context) => const PayPeriodScreen(),
      ),
      FeatureSpec(
        'payroll-group',
        'Payroll Groups',
        route: AppRoutes.payrollGroup,
        screen: (context) => const PayrollGroupScreen(),
      ),
      FeatureSpec(
        'payroll-run-management',
        'Payroll Run Management',
        screen: (context) => const PayrollRunScreen(),
        record: RecordLink(AppRoutes.payrollRunDetails),
      ),
      FeatureSpec(
        'payroll-disbursement',
        'Payroll Disbursement',
        screen: (context) => const PayrollDisbursementScreen(),
      ),
      FeatureSpec(
        'payroll-record-management',
        'Payroll Record Management',
        route: AppRoutes.payrollRecords,
        screen: (context) => const PayrollRecordsScreen(),
      ),
      FeatureSpec(
        'bank-advice',
        'Bank Advice',
        screen: (context) => const BankAdviceScreen(),
      ),
      FeatureSpec(
        'payroll-reports',
        'Payroll Reports',
        route: AppRoutes.payrollReports,
        screen: (context) => const PayrollReportsScreen(),
      ),
      FeatureSpec(
        'tax-management',
        'Tax Management',
        screen: (context) => const TaxManagementScreen(),
      ),
      FeatureSpec(
        'payroll-report',
        'Payroll Report',
        route: AppRoutes.payrollReport,
        listed: false,
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'salary',
    label: 'Salary',
    icon: Icons.payments_outlined,
    features: [
      FeatureSpec(
        'salary-grade',
        'Salary Grades',
        route: AppRoutes.salaryGrades,
        screen: (context) => const SalaryGradesScreen(),
      ),
      FeatureSpec(
        'salary-structures',
        'Salary Structures',
        screen: (context) => const SalaryStructuresScreen(),
      ),
      FeatureSpec(
        'salary-allowance-type',
        'Salary Allowance Type',
        screen: (context) => const SalaryAllowanceTypesScreen(),
      ),
      FeatureSpec(
        'salary-deduction-type',
        'Salary Deduction Type',
        screen: (context) => const SalaryDeductionTypesScreen(),
      ),
      FeatureSpec(
        'bonus-types',
        'Bonus Types',
        screen: (context) => const BonusTypesScreen(),
      ),
      FeatureSpec(
        'bonus-records',
        'Bonus Records',
        screen: (context) => const BonusRecordsScreen(),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'salary-appraisal',
    label: 'Promotion and Appraisal',
    icon: Icons.money,
    features: [
      FeatureSpec(
        'company-salary-appraisal-settings',
        'Company Salary Appraisal Settings',
        screen: (context) => const SalaryAppraisalSettingsScreen(),
      ),
      FeatureSpec(
        'employee-salary-increment-request',
        'Employee Salary Increment Request',
        screen: (context) => const MySalaryIncrementsScreen(),
        web: ['my-salary-increments', 'employee-salary-increment-request'],
        record: RecordLink(
          AppRoutes.mySalaryIncrementDetails,
          args: (id, companyId) =>
              SalaryIncrementDetailsArgs(requestId: id, companyId: companyId),
          web: ['employee-salary-increment-request'],
        ),
      ),
      FeatureSpec(
        'employee-salary-increment-management',
        'Employee Salary Increment Management',
        screen: (context) => const SalaryIncrementManagementScreen(),
        web: [
          'employee-salary-increment-management',
          'salary-increment-management',
        ],
        record: RecordLink(
          AppRoutes.salaryIncrementManagementDetails,
          args: (id, companyId) =>
              SalaryIncrementDetailsArgs(requestId: id, companyId: companyId),
        ),
      ),
      FeatureSpec(
        'hr-salary-appraisal',
        'Employee Promotion and Appraisals',
        screen: (context) => const HrSalaryAppraisalScreen(),
        record: RecordLink(AppRoutes.hrSalaryAppraisalDetails),
      ),
      FeatureSpec(
        'auto-created-appraisals',
        'Automated Salary Appraisals',
        screen: (context) => const AutoSalaryAppraisalScreen(),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'investment-management',
    label: 'Investment Management',
    icon: Icons.trending_up_rounded,
    features: [
      FeatureSpec(
        'employee-investment-management',
        'Employee Investment Management',
        screen: (context) => const EmployeeInvestmentManagementScreen(),
        record: RecordLink(AppRoutes.employeeInvestmentDetails),
      ),
      FeatureSpec(
        'employee-investment-request',
        'My Investment Requests',
        screen: (context) => const MyInvestmentRequestsScreen(),
        web: ['my-investment-requests'],
        record: RecordLink(AppRoutes.myInvestmentRequestDetails),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'loan',
    label: 'Loan',
    icon: Icons.handshake_outlined,
    features: [
      FeatureSpec(
        'loan-management',
        'Loan Management',
        screen: (context) => const LoanManagementScreen(),
        record: RecordLink(
          AppRoutes.loanManagementDetails,
          args: (id, companyId) =>
              LoanDetailsArgs(loanId: id, companyId: companyId),
          web: ['loan-management', 'employee-loan-request'],
        ),
      ),
      FeatureSpec(
        'loan-repayments',
        'Loan Repayments',
        route: AppRoutes.loanRepayments,
        screen: (context) => const LoanRepaymentsScreen(),
      ),
      FeatureSpec(
        'loan-types',
        'Loan Types',
        screen: (context) => const LoanTypesScreen(),
      ),
      FeatureSpec(
        'loan-calculator',
        'Loan Calculator',
        screen: (context) => const LoanCalculatorScreen(),
      ),
      FeatureSpec(
        'my-loans',
        'My Loans',
        screen: (context) => const MyLoansScreen(),
        record: RecordLink(
          AppRoutes.myLoanDetails,
          args: (id, companyId) =>
              MyLoanDetailsArgs(loanId: id, companyId: companyId),
        ),
      ),
      FeatureSpec(
        'loan-reports',
        'Loan Reports',
        screen: (context) => const LoanReportsScreen(),
      ),
      FeatureSpec(
        'loan-settings',
        'Loan Settings',
        screen: (context) => const LoanSettingsScreen(),
      ),
      FeatureSpec(
        'loan-report',
        'Loan Report',
        route: AppRoutes.loanReport,
        listed: false,
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'salary-advance',
    label: 'Salary Advance',
    icon: Icons.attach_money_rounded,
    features: [
      FeatureSpec(
        'salary-advance-management',
        'Salary Advance Management',
        screen: (context) => const SalaryAdvanceManagement(),
        record: RecordLink(
          AppRoutes.salaryAdvanceManagementDetails,
          args: (id, companyId) =>
              SalaryAdvanceDetailsArgs(advanceId: id, companyId: companyId),
        ),
      ),
      FeatureSpec(
        'my-advances',
        'My Advances',
        screen: (context) => const MyAdvancesScreen(),
        record: RecordLink(
          AppRoutes.myAdvanceDetails,
          args: (id, companyId) =>
              MyAdvanceDetailsArgs(advanceId: id, companyId: companyId),
        ),
      ),
      FeatureSpec(
        'salary-advance-reports',
        'Salary Advance Reports',
        screen: (context) => const SalaryAdvanceReportsScreen(),
      ),
      FeatureSpec(
        'salary-advance-settings',
        'Salary Advance Settings',
        screen: (context) => const SalaryAdvanceSettingsScreen(),
      ),
      FeatureSpec(
        'payroll-payment-collection-settings',
        'Early Payout Settings',
        screen: (context) => const EarlyPayoutSettingsScreen(),
      ),
      FeatureSpec(
        'my-payroll-payment-collection',
        'My Early Payouts',
        screen: (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          return MyEarlyPayoutsScreen(
            prefill: args is EarlyPayoutPrefill ? args : null,
          );
        },
        web: ['my-early-payouts'],
        record: RecordLink(AppRoutes.myEarlyPayoutDetails),
        listArguments: _earlyPayoutPrefill,
      ),
      FeatureSpec(
        'employee-payroll-payment-collection-request',
        'Employee Early Payouts',
        screen: (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          return EmployeeEarlyPayoutsScreen(
            prefill: args is EarlyPayoutPrefill ? args : null,
          );
        },
        web: ['employee-early-payouts'],
        record: RecordLink(AppRoutes.employeeEarlyPayoutDetails),
      ),
      FeatureSpec(
        'emergency-advance-payout',
        'Emergency Advance & Early Payouts',
        screen: (context) => EmergencyAdvancePayoutsScreen(
          args:
              ModalRoute.of(context)?.settings.arguments
                  is EmergencyAdvancePayoutsArgs
              ? ModalRoute.of(context)!.settings.arguments
                    as EmergencyAdvancePayoutsArgs
              : null,
        ),
        web: ['emergency-advance-payouts'],
        record: RecordLink(AppRoutes.emergencyAdvancePayoutDetails),
      ),
      FeatureSpec(
        'salary-advance-report',
        'Salary Advance Report',
        route: AppRoutes.salaryAdvanceReport,
        listed: false,
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'permissions',
    label: 'Permissions',
    icon: Icons.lock_outline_rounded,
    section: DrawerSection.system,
    features: [
      FeatureSpec(
        'role-management',
        'Role Management',
        screen: (context) => const RoleManagementScreen(),
      ),
      FeatureSpec(
        'employee-permissions',
        'Employee Permissions',
        screen: (context) => const EmployeePermissionsScreen(),
      ),
      FeatureSpec(
        'default-permissions',
        'Default Permissions',
        screen: (context) => const DefaultPermissionsScreen(),
      ),
      FeatureSpec(
        'role-permissions',
        'Role Permissions',
        route: AppRoutes.roleManagement,
        listed: false,
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'accounting',
    label: 'Accounting',
    icon: Icons.account_balance_wallet_outlined,
    section: DrawerSection.erp,
    listed: false,
    features: [
      FeatureSpec(
        'accounting-configuration',
        'Accounting Configuration',
        screen: (context) => const AccountingConfiguration(),
      ),
      FeatureSpec(
        'chart-of-accounts',
        'Chart Of Accounts',
        screen: (context) => const ChartOfAccounts(),
      ),
      FeatureSpec(
        'voucher-type-management',
        'Voucher Type Management',
        screen: (context) => const VoucherTypeManagement(),
      ),
      FeatureSpec(
        'voucher-management',
        'Voucher Management',
        screen: (context) => const VoucherManagement(),
        record: RecordLink(
          AppRoutes.accountingVoucherDetails,
          web: ['voucher-details'],
          stringId: true,
        ),
      ),
      FeatureSpec(
        'voucher-details',
        'Voucher Details',
        route: AppRoutes.accountingVoucherDetails,
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'project-management',
    label: 'Project Management',
    icon: Icons.maps_home_work_outlined,
    section: DrawerSection.erp,
    listed: false,
    features: [
      FeatureSpec(
        'project-types',
        'Project Types',
        route: AppRoutes.projectTypes,
        screen: (context) => const ProjectTypesScreen(),
      ),
      FeatureSpec(
        'project',
        'Project',
        route: AppRoutes.project,
        screen: (context) => const ProjectsScreen(),
        web: ['project'],
      ),
      FeatureSpec(
        'boq-management',
        'BOQ Management',
        route: AppRoutes.boqManagement,
        screen: (context) => const BoqManagementScreen(),
        web: ['boq-management'],
      ),
      FeatureSpec(
        'boq-items',
        'BOQ Items',
        route: AppRoutes.boqItems,
        screen: (context) => const BoqHeaderLineItemsScreen(),
      ),
      FeatureSpec(
        'budget-management',
        'Budget Management',
        route: AppRoutes.budgetManagement,
        screen: (context) => const BudgetManagementScreen(),
        web: ['budget-management'],
      ),
      FeatureSpec(
        'budget-items',
        'Budget Items',
        route: AppRoutes.budgetItems,
        screen: (context) => const BudgetItemsScreen(),
      ),
      FeatureSpec(
        'project-works',
        'Project Works',
        route: AppRoutes.projectWorks,
        screen: (context) {
          final args =
              ModalRoute.of(context)?.settings.arguments
                  as Map<String, dynamic>;
          return ProjectWorksScreen(
            projectCode: args['projectCode'] as String,
            companyId: args['companyId'] as String,
          );
        },
        web: ['project-works'],
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'requisition-management',
    label: 'Requisition Management',
    icon: Icons.request_page_outlined,
    section: DrawerSection.erp,
    features: [
      FeatureSpec(
        'requisition-list',
        'Requisition List',
        screen: (context) => const RequisitionListScreen(),
        web: ['requisition-list'],
        record: RecordLink(
          AppRoutes.requisitionDetails,
          web: ['requisition-details'],
          stringId: true,
        ),
      ),
      FeatureSpec(
        'approved-requisitions',
        'Approved Requisitions',
        screen: (context) => const ApprovedRequisitionListScreen(),
      ),
      FeatureSpec(
        'daily-site-requisitions',
        'Daily Site Requisitions',
        screen: (context) => const DailySiteRequisitionScreen(),
      ),
      FeatureSpec(
        'requisition-summarizer',
        'Requisition Summarizer',
        screen: (context) => const RequisitionSummarizerScreen(),
        web: ['requisition-summarizer', 'top-sheet'],
      ),
      FeatureSpec(
        'requisition-reports',
        'Requisition Reports',
        screen: (context) => const RequisitionReportsScreen(),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'procurement-management',
    label: 'Procurement Management',
    icon: Icons.shopping_cart_checkout_rounded,
    section: DrawerSection.erp,
    // Only the rebuilt pages are listed, the first step of procure-to-pay.
    features: [
      FeatureSpec(
        'raised-requisitions-for-purchase',
        'Raised Requisitions For Purchase',
        screen: (context) => const RaisedRequisitionScreen(),
        record: RecordLink(AppRoutes.raisedRequisitionDetails, stringId: true),
      ),
      FeatureSpec(
        'request-for-quotation',
        'Request For Quotation',
        screen: (context) => const RfqScreen(),
        record: RecordLink(AppRoutes.rfqDetails, stringId: true),
      ),
      FeatureSpec(
        'supplier-quotation',
        'Supplier Quotation',
        screen: (context) => const SupplierQuotationScreen(),
        record: RecordLink(AppRoutes.supplierQuotationDetails, stringId: true),
      ),
      FeatureSpec(
        'comparative-statement',
        'Comparative Statement',
        screen: (context) => const ComparativeStatementScreen(),
        record: RecordLink(
          AppRoutes.comparativeStatementDetails,
          stringId: true,
        ),
      ),
      FeatureSpec(
        'purchase-order',
        'Purchase Order',
        screen: (context) => const PurchaseOrderScreen(),
        record: RecordLink(AppRoutes.purchaseOrderDetails, stringId: true),
      ),
      FeatureSpec(
        'terms-and-conditions',
        'Terms & Conditions',
        screen: (context) => const TermsAndConditionsScreen(),
        record: RecordLink(AppRoutes.termsAndConditionsDetails, stringId: true),
      ),
      FeatureSpec(
        'procurement-accounting-config',
        'Procurement Accounting Config',
        screen: (context) => const ProcurementAccountingConfigScreen(),
      ),
      FeatureSpec(
        'vendor-bill',
        'Vendor Bill',
        screen: (context) => const VendorBillScreen(),
        record: RecordLink(AppRoutes.vendorBillDetails, stringId: true),
      ),
      FeatureSpec(
        'vendor-adjustment',
        'Vendor Adjustment',
        screen: (context) => const VendorAdjustmentScreen(),
        record: RecordLink(AppRoutes.vendorAdjustmentDetails, stringId: true),
      ),
      FeatureSpec(
        'procurement-reports',
        'Procurement Reports',
        screen: (context) => const ProcurementReportsScreen(),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'inventory-management',
    label: 'Inventory Management',
    icon: Icons.warehouse_outlined,
    section: DrawerSection.erp,
    // Only the built pages are listed, in the web menu's order.
    features: [
      FeatureSpec(
        'unit-of-measurement',
        'Unit of Measurement',
        screen: (context) => const UomScreen(),
        record: RecordLink(AppRoutes.unitOfMeasurementDetails, stringId: true),
      ),
      FeatureSpec(
        'uom-conversion',
        'UoM Conversion',
        screen: (context) => const UomConversionScreen(),
        record: RecordLink(AppRoutes.uomConversionDetails, stringId: true),
      ),
      FeatureSpec(
        'item-category',
        'Item Category',
        screen: (context) => const ItemCategoryScreen(),
        record: RecordLink(AppRoutes.itemCategoryDetails, stringId: true),
      ),
      FeatureSpec(
        'item-sub-category',
        'Item Sub Category',
        screen: (context) => const ItemSubCategoryScreen(),
        record: RecordLink(AppRoutes.itemSubCategoryDetails, stringId: true),
      ),
      FeatureSpec(
        'item',
        'Item',
        screen: (context) => const ItemScreen(),
        record: RecordLink(AppRoutes.itemDetails, stringId: true),
      ),
    ],
  ),
  FeatureGroupSpec(
    key: 'asset-management',
    label: 'Asset Management',
    icon: Icons.inventory_2_outlined,
    section: DrawerSection.erp,
    // Only the rebuilt pages are listed; the rest still call the old API.
    features: [
      FeatureSpec(
        'asset-category',
        'Asset Category',
        screen: (context) => const AssetCategoryScreen(),
      ),
      FeatureSpec(
        'asset-sub-category',
        'Asset Sub Category',
        screen: (context) => const AssetSubCategoryScreen(),
      ),
      FeatureSpec(
        'asset-subcategory-signatory',
        'Asset Sub Category Signatory',
        route: AppRoutes.assetSubCategorySignatory,
        screen: (context) => const AssetSignatoryScreen(),
      ),
      FeatureSpec(
        'asset',
        'Assets',
        screen: (context) => const AssetScreen(),
        record: RecordLink(AppRoutes.assetDetails, stringId: true),
      ),
      FeatureSpec(
        'my-asset-requests',
        'My Asset Requests',
        screen: (context) => const MyAssetRequestScreen(),
        // The server's notifications also call it `asset-request`.
        web: ['my-asset-requests', 'asset-request'],
        record: RecordLink(AppRoutes.myAssetRequestDetails, stringId: true),
      ),
      FeatureSpec(
        'all-asset-requests',
        'All Asset Requests',
        screen: (context) => const AllAssetRequestScreen(),
        record: RecordLink(AppRoutes.allAssetRequestDetails, stringId: true),
      ),
      FeatureSpec(
        'asset-assignment',
        'Asset Assignments',
        screen: (context) => const AssetAssignmentScreen(),
        record: RecordLink(AppRoutes.assetAssignmentDetails, stringId: true),
      ),
      FeatureSpec(
        'my-asset-return-requests',
        'My Return Requests',
        screen: (context) => const MyAssetReturnScreen(),
        record: RecordLink(AppRoutes.myAssetReturnDetails, stringId: true),
      ),
      FeatureSpec(
        // The permission's name; the web calls the page something else.
        'asset-return-request',
        'All Return Requests',
        screen: (context) => const AllAssetReturnScreen(),
        web: ['all-asset-return-requests', 'asset-return-request'],
        record: RecordLink(AppRoutes.allAssetReturnDetails, stringId: true),
      ),
      FeatureSpec(
        'asset-meter-reading',
        'Asset Meter Readings',
        screen: (context) => const AssetMeterReadingScreen(),
        record: RecordLink(AppRoutes.assetMeterReadingDetails, stringId: true),
      ),
      FeatureSpec(
        'asset-fuel-log',
        'Asset Fuel Logs',
        screen: (context) => const AssetFuelLogScreen(),
        record: RecordLink(AppRoutes.assetFuelLogDetails, stringId: true),
      ),
      FeatureSpec(
        'asset-work-log',
        'Asset Work Logs',
        screen: (context) => const AssetWorkLogScreen(),
        record: RecordLink(AppRoutes.assetWorkLogDetails, stringId: true),
      ),
      FeatureSpec(
        'asset-maintenance-plan',
        'Asset Maintenance Plans',
        screen: (context) => const AssetMaintenancePlanScreen(),
        record: RecordLink(
          AppRoutes.assetMaintenancePlanDetails,
          stringId: true,
        ),
      ),
    ],
  ),
];
