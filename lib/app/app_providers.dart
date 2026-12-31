import 'package:nexora/providers/accounting/accounting_voucher_details_provider.dart';
import 'package:nexora/providers/accounting/accounting_voucher_management_provider.dart';
import 'package:nexora/providers/accounting/accounting_voucher_type_provider.dart';
import 'package:nexora/providers/accounting/chart_of_accounts_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/approved_requisition_list_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_list_provider.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_work_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/notificationProviders/notifications_provider.dart';
import 'package:nexora/repositories/notification_repository.dart';
import 'package:nexora/services/live_socket.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/providers/profile_provider.dart';
import 'package:nexora/providers/dashboardProviders/approval_center_provider.dart';
import 'package:nexora/providers/dashboardProviders/workspace_org_chart_provider.dart';
import 'package:nexora/providers/dashboardProviders/workspace_provider.dart';
import 'package:nexora/repositories/dashboardRepositories/workspace_repository.dart';
import 'package:nexora/repositories/profile_repository.dart';
import 'package:nexora/providers/attendanceProviders/attendance_record_provider.dart';
import 'package:nexora/providers/attendanceProviders/attendance_settings_provider.dart';
import 'package:nexora/providers/attendanceProviders/workshifts_provider.dart';
import 'package:nexora/providers/attendanceProviders/workshift_details_provider.dart';
import 'package:nexora/providers/attendanceProviders/manual_attendance_provider.dart';
import 'package:nexora/providers/attendanceProviders/employee_regularization_provider.dart';
import 'package:nexora/providers/attendanceProviders/employee_regularization_details_provider.dart';
import 'package:nexora/providers/attendanceProviders/my_regularization_request_provider.dart';
import 'package:nexora/providers/attendanceProviders/my_regularization_request_details_provider.dart';
import 'package:nexora/providers/attendanceProviders/overtime_provider.dart';
import 'package:nexora/providers/attendanceProviders/overtime_type_provider.dart';
import 'package:nexora/providers/attendanceProviders/overtime_record_provider.dart';
import 'package:nexora/providers/attendanceProviders/overtime_record_details_provider.dart';
import 'package:nexora/providers/attendanceProviders/holiday_provider.dart';
import 'package:nexora/providers/attendanceProviders/company_holiday_provider.dart';
import 'package:nexora/providers/attendanceProviders/company_holiday_details_provider.dart';
import 'package:nexora/providers/attendanceProviders/employee_specific_holiday_provider.dart';
import 'package:nexora/providers/investmentManagementProviders/employee_investment_details_provider.dart';
import 'package:nexora/providers/investmentManagementProviders/employee_investments_provider.dart';
import 'package:nexora/providers/investmentManagementProviders/my_investment_details_provider.dart';
import 'package:nexora/providers/investmentManagementProviders/my_investments_provider.dart';
import 'package:nexora/providers/loanProviders/loan_calculator_provider.dart';
import 'package:nexora/providers/loanProviders/loan_type_details_provider.dart';
import 'package:nexora/providers/loanProviders/loan_type_provider.dart';
import 'package:nexora/providers/loanProviders/loan_management_provider.dart';
import 'package:nexora/providers/loanProviders/my_loans_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/emergency_advance_payout_details_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/emergency_advance_payouts_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/employee_early_payout_details_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/employee_early_payouts_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_advances_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_early_payout_details_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_early_payouts_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_record_details_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_record_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_type_details_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_type_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_allowance_type_details_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_allowance_type_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_deduction_type_details_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_deduction_type_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_resignation_details_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_resignations_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_termination_details_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_terminations_provider.dart';
import 'package:nexora/providers/offboardingProviders/my_resignation_details_provider.dart';
import 'package:nexora/providers/offboardingProviders/my_resignations_provider.dart';
import 'package:nexora/providers/offboardingProviders/offboarding_policies_provider.dart';
import 'package:nexora/providers/offboardingProviders/offboarding_policy_details_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_collection_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_config_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_disbursement_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_header_details_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_header_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_grade_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/my_salary_increments_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_details_providers.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_list_providers.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_setting_details_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_setting_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_increment_details_providers.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_increment_management_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_structure_details_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_structure_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_leave_management_details_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_leave_management_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/leave_balance_details_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/leave_balance_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_encashment_details_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_encashment_management_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/leave_policy_details_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/leave_policy_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/my_encashment_request_details_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/my_encashment_requests_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/my_leave_balance_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/my_leave_request_details_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/my_leave_request_form_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/my_leave_requests_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/signatory_layer_details_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/signatory_layer_form_provider.dart';
import 'package:nexora/providers/leaveManagementProviders/signatory_layers_provider.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_settings_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/workshifts_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/manual_attendance_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/employee_regularization_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/my_regularization_request_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/overtime_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/holiday_repository.dart';
import 'package:nexora/repositories/investmentManagementRepositories/employee_investment_repository.dart';
import 'package:nexora/repositories/investmentManagementRepositories/my_investment_repository.dart';
import 'package:nexora/repositories/loanRepositories/loan_calculator_repository.dart';
import 'package:nexora/repositories/loanRepositories/loan_management_repository.dart';
import 'package:nexora/repositories/loanRepositories/loan_type_repository.dart';
import 'package:nexora/repositories/loanRepositories/my_loan_repository.dart';
import 'package:nexora/repositories/loanRepositories/loan_repayment_repository.dart';
import 'package:nexora/repositories/loanRepositories/loan_settlement_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_record_repository.dart';
import 'package:nexora/providers/loanProviders/loan_repayments_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_records_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/employee_early_payout_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_early_payout_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/repositories/salaryRepositories/bonus_record_repository.dart';
import 'package:nexora/repositories/salaryRepositories/bonus_type_repository.dart';
import 'package:nexora/repositories/salaryRepositories/salary_allowance_type_repository.dart';
import 'package:nexora/repositories/salaryRepositories/salary_deduction_type_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/employee_resignation_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/employee_termination_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/my_resignation_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/offboarding_policy_repository_base.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_collection_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_config_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_disbursement_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_header_repository.dart';
import 'package:nexora/repositories/salaryRepositories/salary_grade_repository.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_appraisal_setting_repository.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import 'package:nexora/repositories/salaryRepositories/salary_structure_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/employee_leave_management_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/employee_encashment_management_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/leave_balance_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/leave_policy_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/my_encashment_request_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/signatory_layer_repository.dart';
import 'package:nexora/repositories/applicationTemplateRepositories/application_template_repository.dart';
import 'package:nexora/repositories/reportRepositories/report_catalogue_repository.dart';
import 'package:nexora/providers/employeeProviders/add_employee_provider.dart';
import 'package:nexora/providers/employeeProviders/edit_employee_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_details_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_hierarchy_home_provider.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_insights_provider.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_lines_provider.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_org_chart_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_pay_item_details_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_pay_items_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_salary_structure_details_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_salary_structures_provider.dart';
import 'package:nexora/repositories/employeeRepositories/employee_details_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_hierarchy_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_pay_item_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_salary_structure_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_reports_repository.dart';
import 'package:nexora/providers/employeeProviders/employees_provider.dart';
import 'package:nexora/repositories/common/bulk_upload_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_form_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_repository.dart';
import 'package:nexora/repositories/employeeRepositories/working_location_transfer_repository.dart';
import 'package:nexora/providers/employeeProviders/employee_working_location_transfers_provider.dart';
import 'package:nexora/providers/employeeProviders/my_working_location_transfers_provider.dart';
import 'package:nexora/providers/employeeProviders/working_location_transfer_details_providers.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_from_header_provider.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_provider.dart';
import 'package:nexora/providers/projectManagementProviders/budget_management_provider.dart';
import 'package:nexora/providers/signatory_details_provider.dart';
import 'package:nexora/repositories/accountingRepositories/accounting_voucher_repository.dart';
import 'package:nexora/repositories/accountingRepositories/chart_of_accounts_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/repositories/projectManagementRepositories/budget_repository.dart';
import 'package:provider/provider.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import '../repositories/auth_repository.dart';
import '../repositories/accountingRepositories/acounting_configuration_repository.dart';
import '../repositories/businessCompanyRepositories/business_company_repository.dart';
import '../providers/businessCompanyProviders/business_company_provider.dart';
import '../providers/businessCompanyProviders/company_group_details_provider.dart';
import '../providers/businessCompanyProviders/company_group_provider.dart';
import '../providers/businessCompanyProviders/company_department_details_provider.dart';
import '../providers/businessCompanyProviders/company_department_provider.dart';
import '../providers/businessCompanyProviders/company_department_type_provider.dart';
import '../providers/businessCompanyProviders/company_designation_details_provider.dart';
import '../providers/businessCompanyProviders/company_designation_provider.dart';
import '../providers/businessCompanyProviders/company_location_details_provider.dart';
import '../providers/businessCompanyProviders/company_relationship_details_provider.dart';
import '../providers/businessCompanyProviders/company_relationship_provider.dart';
import '../providers/permissionProviders/role_access_log_provider.dart';
import '../providers/permissionProviders/default_bulk_operations_provider.dart';
import '../providers/permissionProviders/employee_bulk_operations_provider.dart';
import '../providers/permissionProviders/employee_permissions_provider.dart';
import '../providers/permissionProviders/role_bulk_operations_provider.dart';
import '../providers/permissionProviders/role_management_provider.dart';
import '../providers/businessCompanyProviders/company_location_provider.dart';
import '../providers/businessCompanyProviders/company_provider.dart';
import '../providers/businessCompanyProviders/employee_id_settings_details_provider.dart';
import '../providers/businessCompanyProviders/employee_id_settings_provider.dart';
import '../providers/businessCompanyProviders/industry_provider.dart';
import '../repositories/businessCompanyRepositories/company_group_repository.dart';
import '../repositories/businessCompanyRepositories/company_department_repository.dart';
import '../repositories/businessCompanyRepositories/company_department_type_repository.dart';
import '../repositories/businessCompanyRepositories/company_designation_repository.dart';
import '../repositories/businessCompanyRepositories/company_location_repository.dart';
import '../repositories/businessCompanyRepositories/company_relationship_repository.dart';
import '../repositories/permissionRepositories/default_permission_repository.dart';
import '../repositories/permissionRepositories/employee_permission_repository.dart';
import '../repositories/permissionRepositories/role_management_repository.dart';
import '../repositories/businessCompanyRepositories/company_repository.dart';
import '../repositories/businessCompanyRepositories/employee_id_settings_repository.dart';
import '../repositories/businessCompanyRepositories/industry_repository.dart';
import '../providers/payrollProviders/attendance_pay_rule_provider.dart';
import '../providers/payrollProviders/bank_advice_provider.dart';
import '../providers/payrollProviders/pay_period_provider.dart';
import '../providers/payrollProviders/payroll_disbursement_details_provider.dart';
import '../providers/payrollProviders/payroll_disbursement_provider.dart';
import '../providers/payrollProviders/payroll_group_provider.dart';
import '../providers/payrollProviders/payroll_disbursement_settings_provider.dart';
import '../providers/payrollProviders/payroll_run_provider.dart';
import '../providers/payrollProviders/payroll_settings_provider.dart';
import '../providers/payrollProviders/manual_tax_provider.dart';
import '../providers/payrollProviders/tax_bracket_provider.dart';
import '../providers/payrollProviders/tax_management_provider.dart';
import '../providers/payrollProviders/tax_summary_provider.dart';
import '../repositories/payrollRepositories/manual_tax_repository.dart';
import '../repositories/payrollRepositories/tax_bracket_repository.dart';
import '../repositories/payrollRepositories/tax_summary_repository.dart';
import '../repositories/payrollRepositories/attendance_pay_rule_repository.dart';
import '../repositories/payrollRepositories/bank_advice_repository.dart';
import '../repositories/payrollRepositories/pay_period_repository.dart';
import '../repositories/payrollRepositories/payroll_disbursement_repository.dart';
import '../repositories/payrollRepositories/payroll_group_repository.dart';
import '../repositories/payrollRepositories/payroll_disbursement_settings_repository.dart';
import '../repositories/payrollRepositories/payroll_cost_center_repository.dart';
import '../repositories/payrollRepositories/payroll_run_repository.dart';
import '../repositories/payrollRepositories/payroll_settings_repository.dart';
import '../services/download_manager.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../providers/projectManagementProviders/boq_header_line_items_provider.dart';
import '../providers/projectManagementProviders/boq_management_provider.dart';
import '../providers/projectManagementProviders/project_types_provider.dart';
import '../providers/projectManagementProviders/project_works_provider.dart';
import '../providers/projectManagementProviders/projects_provider.dart';
import '../repositories/projectManagementRepositories/boq_management_and_items_repository.dart';
import '../repositories/projectManagementRepositories/project_types_and_works_repository.dart';
import '../services/notification_service.dart';
import '../widgets/general/session_scope.dart';
import 'package:dio/dio.dart';
import 'package:provider/single_child_widget.dart';
import '../providers/requisitionManagementProviders/daily_site_requisition_provider.dart';
import '../providers/requisitionManagementProviders/requisition_summarizer_provider.dart';
import '../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../repositories/assetManagementRepositories/asset_assignment_repository.dart';
import '../repositories/procurementManagementRepositories/raised_requisition_repository.dart';
import '../repositories/procurementManagementRepositories/rfq_repository.dart';
import '../repositories/procurementManagementRepositories/supplier_quotation_repository.dart';
import '../repositories/procurementManagementRepositories/comparative_statement_repository.dart';
import '../repositories/procurementManagementRepositories/purchase_order_repository.dart';
import '../repositories/procurementManagementRepositories/procurement_accounting_config_repository.dart';
import '../repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';
import '../repositories/common/report_file_repository.dart';
import '../repositories/inventoryManagementRepositories/item_bulk_repository.dart';
import '../repositories/inventoryManagementRepositories/item_category_bulk_repository.dart';
import '../repositories/inventoryManagementRepositories/item_category_repository.dart';
import '../repositories/inventoryManagementRepositories/item_repository.dart';
import '../repositories/inventoryManagementRepositories/item_sub_category_bulk_repository.dart';
import '../repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import '../repositories/inventoryManagementRepositories/uom_bulk_repository.dart';
import '../repositories/inventoryManagementRepositories/uom_conversion_repository.dart';
import '../repositories/inventoryManagementRepositories/uom_repository.dart';
import '../repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import '../repositories/procurementManagementRepositories/vendor_bill_repository.dart';
import '../repositories/assetManagementRepositories/asset_return_repository.dart';
import '../repositories/assetManagementRepositories/asset_request_repository.dart';
import '../providers/pageFinderProviders/page_finder_provider.dart';
import '../services/page_visit_store.dart';
import '../providers/nexoraAiProviders/nexora_ai_provider.dart';
import '../repositories/nexoraAiRepositories/nexora_ai_repository.dart';
import '../repositories/assetManagementRepositories/asset_setup_repository.dart';

/// Every provider of a signed-in session, in dependency order: a provider
/// reads only those above it. Rebuilt from scratch on sign-out (see
/// [SessionScope]); the three device-wide services are made outside and
/// handed in, so they outlive the session. [dio] replaces the app's own HTTP
/// client, for every repository at once: tests pass one that fakes the server.
/// [openFile] replaces opening a saved file in another app; tests pass a fake, or
/// a real viewer starts on the machine running them.
List<SingleChildWidget> appProviders({
  required ThemeProvider themeProvider,
  required NotificationService notificationService,
  required PushService pushService,
  Dio? dio,
  FileOpener? openFile,
}) => [
  ChangeNotifierProvider.value(value: themeProvider),
  Provider(create: (_) => AuthStorage()),
  Provider.value(value: notificationService),
  Provider.value(value: pushService),
  Provider(
    create: (context) => ApiService(
      authStorage: context.read<AuthStorage>(),
      device: context.read<PushService>(),
      dio: dio,
    ),
    dispose: (_, apiService) => apiService.dispose(),
  ),
  Provider(
    create: (context) => DownloadManager(
      dio: context.read<ApiService>().dio,
      notifications: context.read<NotificationService>(),
      openFile: openFile,
    ),
  ),
  Provider(
    create: (context) => AuthRepository(
      apiService: context.read<ApiService>(),
      authStorage: context.read<AuthStorage>(),
      device: context.read<PushService>(),
    ),
  ),
  Provider(
    create: (context) =>
        CommonPropertiesRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => ReportCatalogueRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  // Shared by the Loan, Salary Advance and Early Payout settings screens
  // and the template editor; their providers are page-scoped.
  Provider(
    create: (context) => ApplicationTemplateRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        ProfileRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => EmployeeRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        EmployeeFormRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => EmployeeDetailsRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => EmployeeSalaryStructureRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) => MyWorkingLocationTransferRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) => EmployeeWorkingLocationTransferRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) => EmployeeReportsRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => BulkUploadRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => EmployeeBenefitBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => EmployeeDeductionBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => MessFoodingCollectionBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => PayrollRecordBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        EmployeeBenefitRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        EmployeeDeductionRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        EmployeeHierarchyRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        BusinessCompanyRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        PermissionsRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => AcountingConfigurationRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) =>
        AccountingVoucherRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        ChartOfAccountsRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => AttendanceRecordRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        AttendanceSettingsRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        WorkshiftsRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => ManualAttendanceRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => EmployeeRegularizationRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) => MyRegularizationRequestRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) =>
        OvertimeRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        HolidayRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        SalaryGradeRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        IndustryRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        CompanyGroupRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        CompanyRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        CompanyLocationRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        EmployeeIdSettingsRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        CompanyRelationshipRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        PayrollSettingsRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => PayrollDisbursementSettingsRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) =>
        PayrollDisbursementRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        PayrollGroupRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => BankAdviceRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => PayrollRunRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        PayrollCostCenterRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AttendancePayRuleRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => TaxSummaryRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        TaxBracketRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        PayPeriodRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        ManualTaxRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        CompanyDepartmentTypeRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        CompanyDepartmentRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => CompanyDepartmentBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        RoleManagementRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        DefaultPermissionRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        EmployeePermissionRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        CompanyDesignationRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => CompanyDesignationBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        MyResignationRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        EmployeeResignationRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        ResignationPolicyRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        TerminationPolicyRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        EmployeeTerminationRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        MessFoodingConfigRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => MessFoodingHeaderRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => MessFoodingDisbursementRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) =>
        MessFoodingCollectionRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        SalaryStructureRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => SalaryAppraisalSettingRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) => SalaryIncrementManagementRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) =>
        MySalaryIncrementRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => HrSalaryAppraisalRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        AutoSalaryAppraisalRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        SalaryAllowanceTypeRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        SalaryDeductionTypeRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        BonusTypeRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        BonusRecordRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => SalaryAdvanceManagementRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => MyAdvanceRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => LoanManagementRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => LoanCalculatorRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        LoanTypeRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        LoanRepaymentRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => LoanSettlementRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        PayrollRecordRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => MyLoanRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => MyEarlyPayoutRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => EmployeeEarlyPayoutRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => EmergencyAdvancePayoutRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        MyInvestmentRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        EmployeeInvestmentRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => EmployeeLeaveManagementRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => MyLeaveRequestRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        MyEncashmentRequestRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => EmployeeEncashmentManagementRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) =>
        LeavePolicyRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        LeaveBalanceRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        SignatoryLayerRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        ErpSignatoryApprovalsRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        ProjectTypesAndWorksRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        BoqManagementRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        BudgetRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        ErpSignatoryApprovalsRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AssetSetupRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AssetRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AssetRequestRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AssetAssignmentRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        RaisedRequisitionRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => RfqRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        SupplierQuotationRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        ComparativeStatementRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        PurchaseOrderRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        TermsAndConditionsRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => UomRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        UomConversionRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        ItemCategoryRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => ItemCategoryBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) =>
        ItemSubCategoryRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => ItemSubCategoryBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => ItemRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) => ItemBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => UomBulkRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => ReportFileRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => ProcurementAccountingConfigRepository(
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider(
    create: (context) =>
        VendorBillRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        VendorAdjustmentRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AssetReturnRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AssetMeterReadingRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AssetFuelLogRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AssetWorkLogRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        AssetMaintenancePlanRepository(apiService: context.read<ApiService>()),
  ),
  Provider(
    create: (context) =>
        RequisitionRepository(apiService: context.read<ApiService>()),
  ),
  ChangeNotifierProvider(
    create: (context) => AuthProvider(
      authRepository: context.read<AuthRepository>(),
      apiService: context.read<ApiService>(),
    ),
  ),
  Provider<LiveSocket>(
    create: (context) => LiveSocket.of(context.read<ApiService>()),
    dispose: (_, socket) => socket.dispose(),
  ),
  Provider(
    create: (context) => NotificationRepository(
      apiService: context.read<ApiService>(),
      live: context.read<LiveSocket>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => NotificationsProvider(
      repository: context.read<NotificationRepository>(),
      pushes: context.read<PushService>().onReceived,
      live: context.read<LiveSocket>().messages,
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => CommonPropertiesProvider(
      repository: context.read<CommonPropertiesRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        ProfileProvider(repository: context.read<ProfileRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        PermissionsProvider(repository: context.read<PermissionsRepository>()),
  ),
  // Listening to every page switch from the start (the finder's recent
  // and frequent pages), hence not lazy.
  ChangeNotifierProvider(
    lazy: false,
    create: (context) {
      final auth = context.read<AuthProvider>();
      return PageFinderProvider(
        store: const SecurePageVisitStore(),
        userId: () => auth.currentUser?.id,
      );
    },
  ),
  ChangeNotifierProvider(
    create: (context) =>
        EmployeesProvider(repository: context.read<EmployeeRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => AddEmployeeProvider(
      formRepository: context.read<EmployeeFormRepository>(),
      employeeRepository: context.read<EmployeeRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EditEmployeeProvider(
      detailsRepository: context.read<EmployeeDetailsRepository>(),
      formRepository: context.read<EmployeeFormRepository>(),
      employeeRepository: context.read<EmployeeRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeDetailsProvider(
      repository: context.read<EmployeeDetailsRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeSalaryStructuresProvider(
      repository: context.read<EmployeeSalaryStructureRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeSalaryStructureDetailsProvider(
      repository: context.read<EmployeeSalaryStructureRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeBenefitsProvider(
      repository: context.read<EmployeeBenefitRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeBenefitDetailsProvider(
      repository: context.read<EmployeeBenefitRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeDeductionsProvider(
      repository: context.read<EmployeeDeductionRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeDeductionDetailsProvider(
      repository: context.read<EmployeeDeductionRepository>(),
    ),
  ),
  ChangeNotifierProvider(create: (_) => EmployeeHierarchyHomeProvider()),
  ChangeNotifierProvider(
    create: (context) => HierarchyLinesProvider(
      repository: context.read<EmployeeHierarchyRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => HierarchyOrgChartProvider(
      repository: context.read<EmployeeHierarchyRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => HierarchyInsightsProvider(
      repository: context.read<EmployeeHierarchyRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyWorkingLocationTransfersProvider(
      repository: context.read<MyWorkingLocationTransferRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyWorkingLocationTransferDetailsProvider(
      repository: context.read<MyWorkingLocationTransferRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeWorkingLocationTransfersProvider(
      repository: context.read<EmployeeWorkingLocationTransferRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeWorkingLocationTransferDetailsProvider(
      repository: context.read<EmployeeWorkingLocationTransferRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => BusinessCompanyProvider(
      repository: context.read<BusinessCompanyRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => AttendanceRecordProvider(
      attendanceRecordRepository: context.read<AttendanceRecordRepository>(),
      manualAttendanceRepository: context.read<ManualAttendanceRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => AttendanceSettingsProvider(
      repository: context.read<AttendanceSettingsRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        WorkshiftsProvider(repository: context.read<WorkshiftsRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => WorkshiftDetailsProvider(
      repository: context.read<WorkshiftsRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => ManualAttendanceProvider(
      repository: context.read<ManualAttendanceRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeRegularizationProvider(
      repository: context.read<EmployeeRegularizationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeRegularizationDetailsProvider(
      repository: context.read<EmployeeRegularizationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyRegularizationRequestProvider(
      repository: context.read<MyRegularizationRequestRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyRegularizationRequestDetailsProvider(
      repository: context.read<MyRegularizationRequestRepository>(),
    ),
  ),
  ChangeNotifierProvider(create: (context) => OvertimeProvider()),
  ChangeNotifierProvider(
    create: (context) =>
        OvertimeTypeProvider(repository: context.read<OvertimeRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        OvertimeRecordProvider(repository: context.read<OvertimeRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => OvertimeRecordDetailsProvider(
      repository: context.read<OvertimeRepository>(),
    ),
  ),
  ChangeNotifierProvider(create: (context) => HolidayProvider()),
  ChangeNotifierProvider(
    create: (context) =>
        CompanyHolidayProvider(repository: context.read<HolidayRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyHolidayDetailsProvider(
      repository: context.read<HolidayRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeSpecificHolidayProvider(
      repository: context.read<HolidayRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        SalaryGradeProvider(repository: context.read<SalaryGradeRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        IndustryProvider(repository: context.read<IndustryRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyGroupProvider(
      repository: context.read<CompanyGroupRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyGroupDetailsProvider(
      repository: context.read<CompanyGroupRepository>(),
    ),
  ),
  // The company details provider is not registered here: it is created
  // per details route (see `CompanyDetailsScreen`).
  ChangeNotifierProvider(
    create: (context) =>
        CompanyProvider(repository: context.read<CompanyRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyLocationProvider(
      repository: context.read<CompanyLocationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyLocationDetailsProvider(
      repository: context.read<CompanyLocationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeIdSettingsProvider(
      repository: context.read<EmployeeIdSettingsRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeIdSettingsDetailsProvider(
      repository: context.read<EmployeeIdSettingsRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyRelationshipProvider(
      repository: context.read<CompanyRelationshipRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyRelationshipDetailsProvider(
      repository: context.read<CompanyRelationshipRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => PayrollSettingsProvider(
      repository: context.read<PayrollSettingsRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => PayrollDisbursementSettingsProvider(
      repository: context.read<PayrollDisbursementSettingsRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => PayrollDisbursementProvider(
      repository: context.read<PayrollDisbursementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => PayrollDisbursementDetailsProvider(
      repository: context.read<PayrollDisbursementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => PayrollGroupProvider(
      repository: context.read<PayrollGroupRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        BankAdviceProvider(repository: context.read<BankAdviceRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => PayrollRunProvider(
      repository: context.read<PayrollRunRepository>(),
      costCenterRepository: context.read<PayrollCostCenterRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => AttendancePayRuleProvider(
      repository: context.read<AttendancePayRuleRepository>(),
    ),
  ),
  ChangeNotifierProvider(create: (context) => TaxManagementProvider()),
  ChangeNotifierProvider(
    create: (context) =>
        TaxSummaryProvider(repository: context.read<TaxSummaryRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        TaxBracketProvider(repository: context.read<TaxBracketRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        PayPeriodProvider(repository: context.read<PayPeriodRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        ManualTaxProvider(repository: context.read<ManualTaxRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyDepartmentTypeProvider(
      repository: context.read<CompanyDepartmentTypeRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyDepartmentProvider(
      repository: context.read<CompanyDepartmentRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyDepartmentDetailsProvider(
      repository: context.read<CompanyDepartmentRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => RoleManagementProvider(
      repository: context.read<RoleManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => RoleBulkOperationsProvider(
      repository: context.read<RoleManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => RoleAccessLogProvider(
      repository: context.read<RoleManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeePermissionsProvider(
      repository: context.read<EmployeePermissionRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => DefaultBulkOperationsProvider(
      repository: context.read<DefaultPermissionRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeBulkOperationsProvider(
      repository: context.read<EmployeePermissionRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyDesignationProvider(
      repository: context.read<CompanyDesignationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => CompanyDesignationDetailsProvider(
      repository: context.read<CompanyDesignationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyResignationsProvider(
      repository: context.read<MyResignationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyResignationDetailsProvider(
      repository: context.read<MyResignationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeResignationsProvider(
      repository: context.read<EmployeeResignationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeResignationDetailsProvider(
      repository: context.read<EmployeeResignationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => ResignationPoliciesProvider(
      repository: context.read<ResignationPolicyRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => ResignationPolicyDetailsProvider(
      repository: context.read<ResignationPolicyRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => TerminationPoliciesProvider(
      repository: context.read<TerminationPolicyRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => TerminationPolicyDetailsProvider(
      repository: context.read<TerminationPolicyRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeTerminationsProvider(
      repository: context.read<EmployeeTerminationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeTerminationDetailsProvider(
      repository: context.read<EmployeeTerminationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MessFoodingConfigProvider(
      repository: context.read<MessFoodingConfigRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MessFoodingHeaderProvider(
      repository: context.read<MessFoodingHeaderRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MessFoodingHeaderDetailsProvider(
      repository: context.read<MessFoodingHeaderRepository>(),
      collectionRepository: context.read<MessFoodingCollectionRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MessFoodingDisbursementProvider(
      repository: context.read<MessFoodingDisbursementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MessFoodingCollectionProvider(
      repository: context.read<MessFoodingCollectionRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryStructureProvider(
      repository: context.read<SalaryStructureRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryStructureDetailsProvider(
      repository: context.read<SalaryStructureRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryAppraisalSettingProvider(
      repository: context.read<SalaryAppraisalSettingRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryAppraisalSettingDetailsProvider(
      repository: context.read<SalaryAppraisalSettingRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryIncrementManagementProvider(
      repository: context.read<SalaryIncrementManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryIncrementManagementDetailsProvider(
      repository: context.read<SalaryIncrementManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MySalaryIncrementsProvider(
      repository: context.read<MySalaryIncrementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MySalaryIncrementDetailsProvider(
      repository: context.read<MySalaryIncrementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => HrSalaryAppraisalProvider(
      repository: context.read<HrSalaryAppraisalRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => HrSalaryAppraisalDetailsProvider(
      repository: context.read<HrSalaryAppraisalRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => AutoSalaryAppraisalProvider(
      repository: context.read<AutoSalaryAppraisalRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => AutoSalaryAppraisalDetailsProvider(
      repository: context.read<AutoSalaryAppraisalRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryAllowanceTypeProvider(
      repository: context.read<SalaryAllowanceTypeRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryAllowanceTypeDetailsProvider(
      repository: context.read<SalaryAllowanceTypeRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryDeductionTypeProvider(
      repository: context.read<SalaryDeductionTypeRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryDeductionTypeDetailsProvider(
      repository: context.read<SalaryDeductionTypeRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        BonusTypeProvider(repository: context.read<BonusTypeRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => BonusTypeDetailsProvider(
      repository: context.read<BonusTypeRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        BonusRecordProvider(repository: context.read<BonusRecordRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => BonusRecordDetailsProvider(
      repository: context.read<BonusRecordRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SalaryAdvanceManagementProvider(
      repository: context.read<SalaryAdvanceManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        MyAdvancesProvider(repository: context.read<MyAdvanceRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => LoanManagementProvider(
      repository: context.read<LoanManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => LoanCalculatorProvider(
      repository: context.read<LoanCalculatorRepository>(),
      loanRepository: context.read<LoanManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        LoanTypeProvider(repository: context.read<LoanTypeRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        LoanTypeDetailsProvider(repository: context.read<LoanTypeRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        MyLoansProvider(repository: context.read<MyLoanRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => LoanRepaymentsProvider(
      repository: context.read<LoanRepaymentRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => PayrollRecordsProvider(
      repository: context.read<PayrollRecordRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyEarlyPayoutsProvider(
      repository: context.read<MyEarlyPayoutRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyEarlyPayoutDetailsProvider(
      repository: context.read<MyEarlyPayoutRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeEarlyPayoutsProvider(
      repository: context.read<EmployeeEarlyPayoutRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeEarlyPayoutDetailsProvider(
      repository: context.read<EmployeeEarlyPayoutRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmergencyAdvancePayoutsProvider(
      repository: context.read<EmergencyAdvancePayoutRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmergencyAdvancePayoutDetailsProvider(
      repository: context.read<EmergencyAdvancePayoutRepository>(),
      advanceRepository: context.read<SalaryAdvanceManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyInvestmentsProvider(
      repository: context.read<MyInvestmentRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyInvestmentDetailsProvider(
      repository: context.read<MyInvestmentRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeInvestmentsProvider(
      repository: context.read<EmployeeInvestmentRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeInvestmentDetailsProvider(
      repository: context.read<EmployeeInvestmentRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeLeaveManagementProvider(
      repository: context.read<EmployeeLeaveManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeLeaveManagementDetailsProvider(
      repository: context.read<EmployeeLeaveManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyLeaveRequestsProvider(
      repository: context.read<MyLeaveRequestRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyLeaveRequestDetailsProvider(
      repository: context.read<MyLeaveRequestRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyEncashmentRequestsProvider(
      repository: context.read<MyEncashmentRequestRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyEncashmentRequestDetailsProvider(
      repository: context.read<MyEncashmentRequestRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeEncashmentManagementProvider(
      repository: context.read<EmployeeEncashmentManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => EmployeeEncashmentDetailsProvider(
      repository: context.read<EmployeeEncashmentManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyLeaveBalanceProvider(
      repository: context.read<MyLeaveRequestRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => MyLeaveRequestFormProvider(
      repository: context.read<MyLeaveRequestRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        LeavePolicyProvider(repository: context.read<LeavePolicyRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => LeavePolicyDetailsProvider(
      repository: context.read<LeavePolicyRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => LeaveBalanceProvider(
      repository: context.read<LeaveBalanceRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => LeaveBalanceDetailsProvider(
      repository: context.read<LeaveBalanceRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SignatoryLayersProvider(
      repository: context.read<SignatoryLayerRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SignatoryLayerDetailsProvider(
      repository: context.read<SignatoryLayerRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SignatoryLayerFormProvider(
      repository: context.read<SignatoryLayerRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => AccountingConfigurationProvider(
      repository: context.read<AcountingConfigurationRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => AccountingVoucherTypeProvider(
      repository: context.read<AccountingVoucherRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => ChartOfAccountsProvider(
      repository: context.read<ChartOfAccountsRepository>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => AccountingVoucherManagementProvider(
      repository: context.read<AccountingVoucherRepository>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => AccountingVoucherDetailsProvider(
      repository: context.read<AccountingVoucherRepository>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => ProjectTypesProvider(
      repository: context.read<ProjectTypesAndWorksRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => ProjectsProvider(
      repository: context.read<ProjectTypesAndWorksRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => ProjectWorksProvider(
      repository: context.read<ProjectTypesAndWorksRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => BoqManagementProvider(
      repository: context.read<BoqManagementRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => BoqHeaderLineItemsProvider(
      repository: context.read<BoqManagementRepository>(),
      budgetRepository: context.read<BudgetRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        BudgetManagementProvider(repository: context.read<BudgetRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        BudgetItemsProvider(repository: context.read<BudgetRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => BudgetItemsFromHeaderProvider(
      repository: context.read<BudgetRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => SignatoryDetailsProvider(
      repository: context.read<ErpSignatoryApprovalsRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => RequisitionListProvider(
      repository: context.read<RequisitionRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => ApprovedRequisitionListProvider(
      repository: context.read<RequisitionRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => DailySiteRequisitionProvider(
      repository: context.read<RequisitionRepository>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => RequisitionSummarizerProvider(
      repository: context.read<RequisitionRepository>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  Provider(
    create: (context) => WorkspaceRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => WorkspaceProvider(
      repository: context.read<WorkspaceRepository>(),
      leaveRepository: context.read<MyLeaveRequestRepository>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        ApprovalCenterProvider(repository: context.read<WorkspaceRepository>()),
  ),
  ChangeNotifierProvider(
    create: (context) => WorkspaceOrgChartProvider(
      apiService: context.read<ApiService>(),
      workspaceRepository: context.read<WorkspaceRepository>(),
    ),
  ),
  Provider(
    create: (context) => NexoraAiRepository(
      apiService: context.read<ApiService>(),
      downloadManager: context.read<DownloadManager>(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) =>
        NexoraAiProvider(repository: context.read<NexoraAiRepository>()),
  ),
];
