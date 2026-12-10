import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/accounting/accounting_voucher_details_provider.dart';
import 'package:nexora/providers/accounting/accounting_voucher_management_provider.dart';
import 'package:nexora/providers/accounting/accounting_voucher_type_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_category_details_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_category_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_subcategory_details_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_subcategory_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_details_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_meter_reading_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_fuel_log_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_work_log_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_maintenance_plan_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/approved_requisition_list_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/daily_site_requisition_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_list_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_summarizer_provider.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_work_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/providers/pageFinderProviders/page_finder_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/services/page_visit_store.dart';
import 'package:nexora/widgets/general/live_sync.dart';
import 'package:nexora/widgets/general/push_sync.dart';
import 'package:nexora/providers/notificationProviders/notifications_provider.dart';
import 'package:nexora/repositories/notification_repository.dart';
import 'package:nexora/providers/nexoraAiProviders/nexora_ai_provider.dart';
import 'package:nexora/repositories/nexoraAiRepositories/nexora_ai_repository.dart';
import 'package:nexora/services/live_socket.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/services/push/push_transport.dart';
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
import 'package:nexora/repositories/employeeRepositories/employee_bulk_repository.dart';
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
import 'package:nexora/repositories/assetManagementRepositories/asset_category_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_subcategory_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/repositories/projectManagementRepositories/budget_repository.dart';
import 'package:provider/provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:toastification/toastification.dart';
import 'repositories/auth_repository.dart';
import 'repositories/accountingRepositories/acounting_configuration_repository.dart';
import 'repositories/businessCompanyRepositories/business_company_repository.dart';
import 'providers/businessCompanyProviders/business_company_provider.dart';
import 'providers/businessCompanyProviders/company_group_details_provider.dart';
import 'providers/businessCompanyProviders/company_group_provider.dart';
import 'providers/businessCompanyProviders/company_department_details_provider.dart';
import 'providers/businessCompanyProviders/company_department_provider.dart';
import 'providers/businessCompanyProviders/company_department_type_provider.dart';
import 'providers/businessCompanyProviders/company_designation_details_provider.dart';
import 'providers/businessCompanyProviders/company_designation_provider.dart';
import 'providers/businessCompanyProviders/company_location_details_provider.dart';
import 'providers/businessCompanyProviders/company_relationship_details_provider.dart';
import 'providers/businessCompanyProviders/company_relationship_provider.dart';
import 'providers/permissionProviders/role_access_log_provider.dart';
import 'providers/permissionProviders/default_bulk_operations_provider.dart';
import 'providers/permissionProviders/employee_bulk_operations_provider.dart';
import 'providers/permissionProviders/employee_permissions_provider.dart';
import 'providers/permissionProviders/role_bulk_operations_provider.dart';
import 'providers/permissionProviders/role_management_provider.dart';
import 'providers/businessCompanyProviders/company_location_provider.dart';
import 'providers/businessCompanyProviders/company_provider.dart';
import 'providers/businessCompanyProviders/employee_id_settings_details_provider.dart';
import 'providers/businessCompanyProviders/employee_id_settings_provider.dart';
import 'providers/businessCompanyProviders/industry_provider.dart';
import 'repositories/businessCompanyRepositories/company_group_repository.dart';
import 'repositories/businessCompanyRepositories/company_department_repository.dart';
import 'repositories/businessCompanyRepositories/company_department_type_repository.dart';
import 'repositories/businessCompanyRepositories/company_designation_repository.dart';
import 'repositories/businessCompanyRepositories/company_location_repository.dart';
import 'repositories/businessCompanyRepositories/company_relationship_repository.dart';
import 'repositories/permissionRepositories/default_permission_repository.dart';
import 'repositories/permissionRepositories/employee_permission_repository.dart';
import 'repositories/permissionRepositories/role_management_repository.dart';
import 'repositories/businessCompanyRepositories/company_repository.dart';
import 'repositories/businessCompanyRepositories/employee_id_settings_repository.dart';
import 'repositories/businessCompanyRepositories/industry_repository.dart';
import 'providers/payrollProviders/attendance_pay_rule_provider.dart';
import 'providers/payrollProviders/bank_advice_provider.dart';
import 'providers/payrollProviders/pay_period_provider.dart';
import 'providers/payrollProviders/payroll_disbursement_details_provider.dart';
import 'providers/payrollProviders/payroll_disbursement_provider.dart';
import 'providers/payrollProviders/payroll_group_provider.dart';
import 'providers/payrollProviders/payroll_disbursement_settings_provider.dart';
import 'providers/payrollProviders/payroll_run_provider.dart';
import 'providers/payrollProviders/payroll_settings_provider.dart';
import 'providers/payrollProviders/manual_tax_provider.dart';
import 'providers/payrollProviders/tax_bracket_provider.dart';
import 'providers/payrollProviders/tax_management_provider.dart';
import 'providers/payrollProviders/tax_summary_provider.dart';
import 'repositories/payrollRepositories/manual_tax_repository.dart';
import 'repositories/payrollRepositories/tax_bracket_repository.dart';
import 'repositories/payrollRepositories/tax_summary_repository.dart';
import 'repositories/payrollRepositories/attendance_pay_rule_repository.dart';
import 'repositories/payrollRepositories/bank_advice_repository.dart';
import 'repositories/payrollRepositories/pay_period_repository.dart';
import 'repositories/payrollRepositories/payroll_disbursement_repository.dart';
import 'repositories/payrollRepositories/payroll_group_repository.dart';
import 'repositories/payrollRepositories/payroll_disbursement_settings_repository.dart';
import 'repositories/payrollRepositories/payroll_cost_center_repository.dart';
import 'repositories/payrollRepositories/payroll_run_repository.dart';
import 'repositories/payrollRepositories/payroll_settings_repository.dart';
import 'services/download_manager.dart';
import 'services/api_service.dart';
import 'services/auth_storage.dart';
import 'providers/projectManagementProviders/boq_header_line_items_provider.dart';
import 'providers/projectManagementProviders/boq_management_provider.dart';
import 'providers/projectManagementProviders/project_types_provider.dart';
import 'providers/projectManagementProviders/project_works_provider.dart';
import 'providers/projectManagementProviders/projects_provider.dart';
import 'repositories/projectManagementRepositories/boq_management_and_items_repository.dart';
import 'repositories/projectManagementRepositories/project_types_and_works_repository.dart';
import 'services/notification_service.dart';
import 'widgets/general/session_scope.dart';
import 'widgets/general/force_update_gate.dart';
import 'utils/geo_data_licenses.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await BackendConfig.initialize();

  // The bundled country / city data (ODbL) must show its credits and licence.
  registerGeoDataLicenses();

  final notificationService = NotificationService();
  try {
    await notificationService.initialize();
  } catch (e) {
    debugPrint('NotificationService failed to initialize: $e');
  }
  await notificationService.requestPermissions();

  // Push notifications belong to the device, so, like the theme, the service is
  // made here and outlives every session. With no Firebase project behind the
  // build it stays off and the rest of the app is unaffected.
  final pushService = PushService(
    transport: FirebasePushTransport(),
    notifications: notificationService,
  );
  try {
    await pushService.initialize();
  } catch (e) {
    debugPrint('PushService failed to initialize: $e');
  }

  // A device preference, so it is made here, outside the session: signing out
  // must not reload it.
  final themeProvider = ThemeProvider();

  runApp(
    // Everything below is rebuilt on sign-out (see SessionScope).
    SessionScope(child: MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        Provider(create: (_) => AuthStorage()),
        Provider.value(value: notificationService),
        Provider.value(value: pushService),
        Provider(
          create: (context) => ApiService(
            authStorage: context.read<AuthStorage>(),
            device: context.read<PushService>(),
          ),
          dispose: (_, apiService) => apiService.dispose(),
        ),
        Provider(
          create: (context) => DownloadManager(
            dio: context.read<ApiService>().dio,
            notifications: context.read<NotificationService>(),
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
          create: (context) => CommonPropertiesRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => EmployeeBulkRepository(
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
          create: (context) => EmployeeDeductionRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => EmployeeHierarchyRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => AccountingVoucherRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => AttendanceRecordRepository(
            apiService: context.read<ApiService>(),
            downloadManager: context.read<DownloadManager>(),
          ),
        ),
        Provider(
          create: (context) => AttendanceSettingsRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => CompanyLocationRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => EmployeeIdSettingsRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => CompanyRelationshipRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => PayrollDisbursementRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => PayrollCostCenterRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => AttendancePayRuleRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => CompanyDepartmentTypeRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => CompanyDepartmentRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => CompanyDepartmentBulkRepository(
            apiService: context.read<ApiService>(),
            downloadManager: context.read<DownloadManager>(),
          ),
        ),
        Provider(
          create: (context) => RoleManagementRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => DefaultPermissionRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => EmployeePermissionRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => CompanyDesignationRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => EmployeeResignationRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => ResignationPolicyRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => TerminationPolicyRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => EmployeeTerminationRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => MessFoodingConfigRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => MessFoodingCollectionRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => MySalaryIncrementRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => HrSalaryAppraisalRepository(
            apiService: context.read<ApiService>(),
            downloadManager: context.read<DownloadManager>(),
          ),
        ),
        Provider(
          create: (context) => AutoSalaryAppraisalRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => SalaryAllowanceTypeRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => SalaryDeductionTypeRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => EmployeeInvestmentRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => MyEncashmentRequestRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => ErpSignatoryApprovalsRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) => ProjectTypesAndWorksRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => ErpSignatoryApprovalsRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) =>
              AssetCategoryRepository(apiService: context.read<ApiService>()),
        ),
        Provider(
          create: (context) => AssetSubCategoryRepository(
            apiService: context.read<ApiService>(),
          ),
        ),
        Provider(
          create: (context) =>
              AssetRepository(apiService: context.read<ApiService>()),
        ),
        Provider(
          create: (context) => AssetMeterReadingRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => AssetMaintenancePlanRepository(
            apiService: context.read<ApiService>(),
          ),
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
          create: (context) => PermissionsProvider(
            repository: context.read<PermissionsRepository>(),
          ),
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
            repository: context
                .read<EmployeeWorkingLocationTransferRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => EmployeeWorkingLocationTransferDetailsProvider(
            repository: context
                .read<EmployeeWorkingLocationTransferRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => BusinessCompanyProvider(
            repository: context.read<BusinessCompanyRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AttendanceRecordProvider(
            attendanceRecordRepository: context
                .read<AttendanceRecordRepository>(),
            manualAttendanceRepository: context
                .read<ManualAttendanceRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AttendanceSettingsProvider(
            repository: context.read<AttendanceSettingsRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => WorkshiftsProvider(
            repository: context.read<WorkshiftsRepository>(),
          ),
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
          create: (context) => OvertimeTypeProvider(
            repository: context.read<OvertimeRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => OvertimeRecordProvider(
            repository: context.read<OvertimeRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => OvertimeRecordDetailsProvider(
            repository: context.read<OvertimeRepository>(),
          ),
        ),
        ChangeNotifierProvider(create: (context) => HolidayProvider()),
        ChangeNotifierProvider(
          create: (context) => CompanyHolidayProvider(
            repository: context.read<HolidayRepository>(),
          ),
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
          create: (context) => SalaryGradeProvider(
            repository: context.read<SalaryGradeRepository>(),
          ),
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
          create: (context) => BankAdviceProvider(
            repository: context.read<BankAdviceRepository>(),
          ),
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
          create: (context) => TaxSummaryProvider(
            repository: context.read<TaxSummaryRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => TaxBracketProvider(
            repository: context.read<TaxBracketRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => PayPeriodProvider(
            repository: context.read<PayPeriodRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => ManualTaxProvider(
            repository: context.read<ManualTaxRepository>(),
          ),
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
            collectionRepository: context
                .read<MessFoodingCollectionRepository>(),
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
          create: (context) => BonusTypeProvider(
            repository: context.read<BonusTypeRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => BonusTypeDetailsProvider(
            repository: context.read<BonusTypeRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => BonusRecordProvider(
            repository: context.read<BonusRecordRepository>(),
          ),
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
          create: (context) => MyAdvancesProvider(
            repository: context.read<MyAdvanceRepository>(),
          ),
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
          create: (context) => LoanTypeDetailsProvider(
            repository: context.read<LoanTypeRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              MyLoansProvider(repository: context.read<MyLoanRepository>()),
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
            advanceRepository: context
                .read<SalaryAdvanceManagementRepository>(),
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
          create: (context) => LeavePolicyProvider(
            repository: context.read<LeavePolicyRepository>(),
          ),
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
          create: (context) => BudgetManagementProvider(
            repository: context.read<BudgetRepository>(),
          ),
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
          create: (context) => AssetCategoryProvider(
            repository: context.read<AssetCategoryRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AssetCategoryDetailsProvider(
            repository: context.read<AssetCategoryRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AssetSubCategoryProvider(
            repository: context.read<AssetSubCategoryRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AssetSubCategoryDetailsProvider(
            repository: context.read<AssetSubCategoryRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              AssetProvider(repository: context.read<AssetRepository>()),
        ),
        ChangeNotifierProvider(
          create: (context) => AssetDetailsProvider(
            repository: context.read<AssetRepository>(),
            meterReadingRepository: context.read<AssetMeterReadingRepository>(),
            fuelLogRepository: context.read<AssetFuelLogRepository>(),
            workLogRepository: context.read<AssetWorkLogRepository>(),
            maintenancePlanRepository: context
                .read<AssetMaintenancePlanRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AssetMeterReadingProvider(
            repository: context.read<AssetMeterReadingRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AssetFuelLogProvider(
            repository: context.read<AssetFuelLogRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AssetWorkLogProvider(
            repository: context.read<AssetWorkLogRepository>(),
            meterReadingRepository: context.read<AssetMeterReadingRepository>(),
            fuelLogRepository: context.read<AssetFuelLogRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AssetMaintenancePlanProvider(
            repository: context.read<AssetMaintenancePlanRepository>(),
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
          create: (context) => ApprovalCenterProvider(
            repository: context.read<WorkspaceRepository>(),
          ),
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
          create: (context) => NexoraAiProvider(
            repository: context.read<NexoraAiRepository>(),
          ),
        ),
      ],
      child: const MyApp(),
    )),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    return PushSync(
      child: LiveSync(
      child: ToastificationWrapper(
        child: MaterialApp(
          title: 'Nexora',
          debugShowCheckedModeBanner: false,
          navigatorKey: AppRoutes.navigatorKey,
          navigatorObservers: [ClearFocusObserver()],
          themeMode: themeProvider.themeMode,
          theme: AppTheme.lightTheme,
          themeAnimationCurve: Curves.easeInOut,
          themeAnimationDuration: const Duration(milliseconds: 400),
          darkTheme: AppTheme.darkTheme,
          initialRoute: AppRoutes.splash,
          routes: AppRoutes.routes,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            // What a screen with no app bar of its own gets.
            value: AppTheme.statusBarStyle(Theme.of(context).brightness),
            child: _TextScaleOverride(
              child: _KeyboardAvoider(
                // Above the navigator, so an outdated app shows no screen of it.
                child: ForceUpdateGate(child: child!),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Pushes the whole app above the on-screen keyboard, in one place, instead
/// of every screen/modal/drawer/bottom sheet having to add its own
/// `MediaQuery.viewInsets.bottom` padding.
///
/// Sits above the [Navigator] (via [MaterialApp.builder]), so it covers
/// every route, dialog, bottom sheet, and drawer the app pushes — not just
/// the widget that happens to be focused. It consumes `viewInsets.bottom`
/// itself (as padding) and zeroes it out in the [MediaQuery] handed to
/// [child], so nested consumers — a `Scaffold`'s own
/// `resizeToAvoidBottomInset`, or a modal's now-unnecessary manual
/// `viewInsets.bottom` padding — see no keyboard inset left to react to and
/// don't double-compensate.
///
/// Applies [ThemeProvider.textScaler] app-wide, when the user has opted
/// into a custom font scale — otherwise leaves the platform's own text
/// scale setting untouched.
class _TextScaleOverride extends StatelessWidget {
  final Widget? child;

  const _TextScaleOverride({required this.child});

  @override
  Widget build(BuildContext context) {
    final textScaler = context.watch<ThemeProvider>().textScaler;
    if (textScaler == null) return child ?? const SizedBox.shrink();

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: child ?? const SizedBox.shrink(),
    );
  }
}

class _KeyboardAvoider extends StatelessWidget {
  final Widget? child;

  const _KeyboardAvoider({required this.child});

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final viewInsets = mediaQuery.viewInsets;

    return MediaQuery(
      data: mediaQuery.copyWith(
        viewInsets: EdgeInsets.only(
          left: viewInsets.left,
          top: viewInsets.top,
          right: viewInsets.right,
        ),
      ),

      /// Deliberately a plain [Padding], not an animated one — matching
      /// `Scaffold`'s own (non-animated) body resize. Widgets elsewhere that
      /// reposition themselves off a measured global position (e.g. the
      /// searchable dropdowns' overlay panels, which re-measure on
      /// `WidgetsBindingObserver.didChangeMetrics`) read that position the very
      /// next frame after the keyboard inset changes; an `AnimatedPadding` here
      /// would still be mid-animation at that point, so they'd measure a stale,
      /// pre-shift position every time. The keyboard's own native slide
      /// animation already makes the transition feel smooth regardless.
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: child,
      ),
    );
  }
}

class ClearFocusObserver extends NavigatorObserver {
  void _clearFocus() {
    // Safely removes focus from any active TextField globally
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _clearFocus();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _clearFocus();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _clearFocus();
  }
}
