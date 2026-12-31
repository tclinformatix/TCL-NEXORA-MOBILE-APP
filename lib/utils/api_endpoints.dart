/// The API endpoints class.
///
/// It contains the all the API endpoints needed for the app.
class ApiEndpoints {
  // Auth endpoints
  static const String authBaseUrl = '/auth';

  static const String login = '$authBaseUrl/login/';
  static const String signup = '$authBaseUrl/signup/';
  static const String verifyEmail = '$authBaseUrl/verify-email/';
  static const String resendVerification = '$authBaseUrl/resend-verification/';
  static const String tokenRefresh = '$authBaseUrl/token/refresh/';

  /// A one-minute, single-use ticket to open the HRM WebSocket with.
  static const String websocketTicket = '$authBaseUrl/ws-ticket/';

  static const String passwordResetRequest =
      '$authBaseUrl/password-reset/request/';
  static const String passwordResetConfirm =
      '$authBaseUrl/password-reset/confirm/';
  static const String changePassword = '$authBaseUrl/change-password/';

  // Common app properties
  static const String commonProperties =
      '/system_manager/common-properties/common-properties/';
  static const String myProfile =
      '/system_manager/common-properties/my-profile/';
  static const String myProfilePicture =
      '/system_manager/common-properties/my-profile/picture/';

  static const String logout = '$authBaseUrl/logout/';

  static const String getUserDetails = '$authBaseUrl/get-user-details/';
  static const String updateProfile = '$authBaseUrl/update-profile/';

  static const String validateToken =
      '$authBaseUrl/service/service-validate-token/';

  // The signed-in user's notifications (the web's bell and /notifications).
  static const String notificationBaseUrl =
      '/service_notification/notification';
  static const String userNotifications =
      '$notificationBaseUrl/fetch-user-notifications/';
  static const String userUnreadNotifications =
      '$notificationBaseUrl/fetch-user-unread-notifications/';
  static const String markNotificationsRead =
      '$notificationBaseUrl/mark-as-read/';

  // Permission endpoints
  static const String permissionBaseUrl = '/service_permission';

  static const String permissionCheckBaseUrl =
      '$permissionBaseUrl/permission-check';

  static const String fetchAllFeaturePermissions =
      '$permissionCheckBaseUrl/feature-permissions/';
  static const String checkSpecificPermission =
      '$permissionCheckBaseUrl/check-permission/';
  static const String checkBulkPermissions =
      '$permissionCheckBaseUrl/bulk-check/';

  // Role management (`role-management` for the record, `role-permissions` for
  // what a role grants, its data scope and bulk access).
  static const String roleBaseUrl = '$permissionBaseUrl/role';
  static const String roleFetch = '$roleBaseUrl/fetch-all/';
  static const String roleCreate = '$roleBaseUrl/create/';
  static String roleUpdate(int pk) => '$roleBaseUrl/$pk/update/';
  static String roleDelete(int pk) => '$roleBaseUrl/$pk/delete/';
  static String roleDeleteImpact(int pk) => '$roleBaseUrl/$pk/delete-impact/';
  static String roleHistoryById(int pk) => '$roleBaseUrl/$pk/get-history/';
  static const String roleModelHistory = '$roleBaseUrl/get-model-history/';

  static const String permissionMatrix =
      '$permissionBaseUrl/permission/matrix/';
  static const String rolePermissionSetMatrix =
      '$permissionBaseUrl/role-permission/set-matrix/';
  static const String rolePermissionGrantAll =
      '$permissionBaseUrl/role-permission/grant-all/';
  static const String rolePermissionRevokeAll =
      '$permissionBaseUrl/role-permission/revoke-all/';
  static const String permissionBulkOperationFetch =
      '$permissionBaseUrl/bulk-operation/fetch-all/';
  static String permissionBulkOperationUndo(int pk) =>
      '$permissionBaseUrl/bulk-operation/$pk/undo/';
  static const String permissionAccessLog =
      '$permissionCheckBaseUrl/access-log/';

  static const String permissionDirectory =
      '$permissionBaseUrl/permission/directory/';
  static const String permissionScopeOptions =
      '$permissionBaseUrl/permission/scope-options/';
  static const String userRoleBulkAssign =
      '$permissionBaseUrl/user-role/bulk-assign/';
  static String roleScopeByRole(int roleId) =>
      '$permissionBaseUrl/role-extended-permission/by-role/$roleId/';
  static const String roleScopeAssign =
      '$permissionBaseUrl/role-extended-permission/assign/';
  static const String roleScopeRemove =
      '$permissionBaseUrl/role-extended-permission/remove/';

  // Employee permissions (`employee-permissions`). A user is addressed by
  // username, which the directory gives as the row's id.
  static String permissionDirectoryEntry(String userId) =>
      '$permissionDirectory${Uri.encodeComponent(userId)}/';
  static String permissionEffective(String userId) =>
      '$permissionCheckBaseUrl/effective/${Uri.encodeComponent(userId)}/';
  static const String userPermissionBaseUrl =
      '$permissionBaseUrl/user-permission';
  static const String userPermissionSetMatrix =
      '$userPermissionBaseUrl/set-matrix/';
  static const String userPermissionGrantAll =
      '$userPermissionBaseUrl/grant-all/';
  static const String userPermissionRevokeAll =
      '$userPermissionBaseUrl/revoke-all/';
  static String userPermissionHistory(String userId) =>
      '$userPermissionBaseUrl/${Uri.encodeComponent(userId)}/get-history/';
  static const String userPermissionModelHistory =
      '$userPermissionBaseUrl/get-model-history/';

  // Default permissions (`default-permissions`). The server pins every call to
  // the default employee role.
  static const String defaultPermissionBaseUrl =
      '$permissionBaseUrl/default-permission';
  static const String defaultPermissionSummary =
      '$defaultPermissionBaseUrl/summary/';
  static const String defaultPermissionMatrix =
      '$defaultPermissionBaseUrl/matrix/';
  static const String defaultPermissionSetMatrix =
      '$defaultPermissionBaseUrl/set-matrix/';
  static const String defaultPermissionApply =
      '$defaultPermissionBaseUrl/apply/';
  static const String defaultPermissionOperations =
      '$defaultPermissionBaseUrl/operations/';
  static String defaultPermissionUndo(int pk) =>
      '$defaultPermissionBaseUrl/$pk/undo/';
  static String userScopeByUser(String userId) =>
      '$permissionBaseUrl/user-extended-permission/by-user/'
      '${Uri.encodeComponent(userId)}/';
  static const String userScopeAssign =
      '$permissionBaseUrl/user-extended-permission/assign/';
  static const String userScopeRemove =
      '$permissionBaseUrl/user-extended-permission/remove/';

  // Dashboard endpoints

  // Employee Workspace (HRM). Everything under `me/` is about the signed-in
  // employee; none of it takes an employee id.
  static const String workspaceBaseUrl = '/dashboard/me';
  static const String workspaceSummary = '$workspaceBaseUrl/summary/';
  static const String workspaceCalendar = '$workspaceBaseUrl/calendar/';
  static const String workspaceRequests = '$workspaceBaseUrl/requests/';
  static const String workspaceAttendance = '$workspaceBaseUrl/attendance/';
  static const String workspaceLeave = '$workspaceBaseUrl/leave/';
  static const String workspacePayForecast = '$workspaceBaseUrl/pay-forecast/';
  static const String workspacePayslips = '$workspaceBaseUrl/payslips/';
  static const String workspaceOrgGraph = '$workspaceBaseUrl/org-graph/';
  static const String workspacePayslipDownload =
      '/service_payroll/payroll-runs/export-my-payroll-doc/';
  static const String workspaceAttendanceReportDownload =
      '/employee/employees/download-attendance-report/';

  // Approval Center: the same two paths on each service (the queue is read from
  // the `queue_url` a summary group carries).
  static const String approvalSummaryHrm = '/dashboard/approvals/summary/';
  static const String approvalSummaryErp = '/analytics/approvals/summary/';

  // Approval Reports
  static const String dashboardApprovalReportsBaseUrl = '/dashboard/reports';
  static const String dashboardApprovalReportsCatalogue =
      '$dashboardApprovalReportsBaseUrl/catalogue/list/';
  static const String dashboardApprovalReportsUtils =
      '$dashboardApprovalReportsBaseUrl/catalogue/utils/';
  static String dashboardApprovalReportPreview(String slug) =>
      '$dashboardApprovalReportsBaseUrl/$slug/preview/';
  static String dashboardApprovalReportPdf(String slug) =>
      '$dashboardApprovalReportsBaseUrl/$slug/pdf/';
  static String dashboardApprovalReportExcel(String slug) =>
      '$dashboardApprovalReportsBaseUrl/$slug/excel/';

  // Employee endpoints
  static const String employeeBaseUrl = '/employee';

  // ── Employee List & Add Employee (HRM backend, `employee/` app) ────────────
  // One router, `employee`, mounted at `/api/employee/employee/…`. The list,
  // delete, history, export and bulk upload are guarded by the `employee`
  // permission feature; the lookups an add-employee form needs are small
  // `utils/` routes of the same router (one per section of an employee).
  static const String employeesBaseUrl = '$employeeBaseUrl/employee';

  static const String employeesUtils =
      '$employeesBaseUrl/employee-basic-utils/';
  static const String employeesFetch = '$employeesBaseUrl/fetch-employees/';
  static String employeeDetail(String pk) => '$employeesBaseUrl/$pk/detail/';
  static String employeeDelete(String pk) => '$employeesBaseUrl/$pk/delete/';
  static String employeeHistoryById(String pk) =>
      '$employeesBaseUrl/$pk/history/';
  static const String employeeModelHistory = '$employeesBaseUrl/model-history/';
  static const String employeeExportReport = '$employeesBaseUrl/export-report/';

  static String employeeUpdate(String pk) => '$employeesBaseUrl/$pk/update/';
  static String employeeStatusChangeHistory(String pk) =>
      '$employeesBaseUrl/$pk/status-change-history/';
  static const String employeeExportPayroll =
      '$employeesBaseUrl/export-payroll-doc/';

  // The record behind each section of an employee (`personal-information`,
  // `bank-information`…): `{slug}/{employee id}/detail|update|delete|history/`,
  // `{slug}/create/` and `{slug}/model-history/`. Emergency contacts and the
  // work schedule are keyed by their own id after the first read.
  static String employeeSectionDetail(String slug, String id) =>
      '$employeesBaseUrl/$slug/$id/detail/';
  static String employeeSectionUpdate(String slug, String id) =>
      '$employeesBaseUrl/$slug/$id/update/';
  static String employeeSectionDelete(String slug, String id) =>
      '$employeesBaseUrl/$slug/$id/delete/';
  static String employeeSectionCreate(String slug) =>
      '$employeesBaseUrl/$slug/create/';
  static String employeeEmergencyContactList(String employeeId) =>
      '$employeesBaseUrl/emergency-contact-information/$employeeId/list/';

  static const String employeeAutoGenerateId =
      '$employeesBaseUrl/auto-generate-id/';
  static const String employeeCreate = '$employeesBaseUrl/create-employee/';
  static const String employeeEmergencyContactCreate =
      '$employeesBaseUrl/emergency-contact-information/create/';

  static const String employeePersonalUtils =
      '$employeesBaseUrl/personal-information/utils/';
  static const String employeeEducationalUtils =
      '$employeesBaseUrl/educational-information/utils/';
  static const String employeeNationalityUtils =
      '$employeesBaseUrl/nationality-information/utils/';
  static const String employeeBankUtils =
      '$employeesBaseUrl/bank-information/utils/';
  static const String employeeEmergencyContactUtils =
      '$employeesBaseUrl/emergency-contact-information/utils/';
  static const String employeeSalaryStructureUtils =
      '$employeesBaseUrl/salary-structure/utils/';

  // Bulk upload — the job-based framework (`bulk_operations`): upload returns a
  // job, which is polled, reviewed, then committed. Excel only for employees.
  static const String employeeBulkBaseUrl = '$employeesBaseUrl/bulk';
  static const String employeeBulkOptions = '$employeeBulkBaseUrl/options/';
  static const String employeeBulkTemplate =
      '$employeeBulkBaseUrl/template/excel/';
  static const String employeeBulkUpload = '$employeeBulkBaseUrl/upload/excel/';
  static const String employeeBulkHistory = '$employeeBulkBaseUrl/history/';
  static String employeeBulkStatus(String jobId) =>
      '$employeeBulkBaseUrl/$jobId/status/';
  static String employeeBulkRows(String jobId) =>
      '$employeeBulkBaseUrl/$jobId/rows/';
  static String employeeBulkCommit(String jobId) =>
      '$employeeBulkBaseUrl/$jobId/commit/';
  static String employeeBulkCancel(String jobId) =>
      '$employeeBulkBaseUrl/$jobId/cancel/';
  static String employeeBulkErrorReport(String jobId) =>
      '$employeeBulkBaseUrl/$jobId/error-report/';

  // Employee Reports
  static const String employeeReportsBaseUrl = '$employeeBaseUrl/reports';
  static const String employeeReportsCatalogue =
      '$employeeReportsBaseUrl/catalogue/list/';
  static const String employeeReportsUtils =
      '$employeeReportsBaseUrl/catalogue/utils/';
  static String employeeReportPreview(String slug) =>
      '$employeeReportsBaseUrl/$slug/preview/';
  static String employeeReportPdf(String slug) =>
      '$employeeReportsBaseUrl/$slug/pdf/';
  static String employeeReportExcel(String slug) =>
      '$employeeReportsBaseUrl/$slug/excel/';

  // Business & Company endpoints
  static const String businessCompanyBaseUrl = '/business_company';

  static const String fetchAllCompanies =
      '$businessCompanyBaseUrl/company/fetch-all/';
  static const String fetchAllLocations =
      '$businessCompanyBaseUrl/company-location/fetch-all/';
  static const String fetchAllDepartments =
      '$businessCompanyBaseUrl/company-department/fetch-all/';
  static const String fetchAllDesignations =
      '$businessCompanyBaseUrl/company-designation/fetch-all/';

  // Industry (`industry`, business_company). The doc's two history entries are
  // swapped: `{pk}/history/` is one record's trail, `model-history/` the model's.
  static const String industryBaseUrl = '$businessCompanyBaseUrl/industry';
  static const String industryUtils = '$industryBaseUrl/utils/';
  static const String industryFetch = '$industryBaseUrl/fetch-all/';
  static const String industryCreate = '$industryBaseUrl/create/';
  static String industryUpdate(String pk) => '$industryBaseUrl/$pk/update/';
  static String industryDelete(String pk) => '$industryBaseUrl/$pk/delete/';
  static const String industryModelHistory = '$industryBaseUrl/model-history/';
  static String industryHistoryById(String pk) =>
      '$industryBaseUrl/$pk/history/';

  // Company Group (`company-group`, business_company). No utils endpoint: the
  // country / city pickers are offline (`lib/utils/geo_data.dart`).
  static const String companyGroupBaseUrl =
      '$businessCompanyBaseUrl/company-group';
  static const String companyGroupFetch = '$companyGroupBaseUrl/fetch-all/';
  static const String companyGroupCreate = '$companyGroupBaseUrl/create/';
  static String companyGroupDetails(String pk) =>
      '$companyGroupBaseUrl/$pk/detail/';
  static String companyGroupUpdate(String pk) =>
      '$companyGroupBaseUrl/$pk/update/';
  static String companyGroupDelete(String pk) =>
      '$companyGroupBaseUrl/$pk/delete/';
  static const String companyGroupModelHistory =
      '$companyGroupBaseUrl/model-history/';
  static String companyGroupHistoryById(String pk) =>
      '$companyGroupBaseUrl/$pk/history/';

  // Company (`company`, business_company). The viewset has no delete route
  // (it is commented out server-side), so none is declared here.
  static const String companyBaseUrl = '$businessCompanyBaseUrl/company';
  static const String companyUtils = '$companyBaseUrl/utils/';
  static const String companyFetch = '$companyBaseUrl/fetch-all/';
  static const String companyCreate = '$companyBaseUrl/create/';
  static String companyDetails(String pk) => '$companyBaseUrl/$pk/details/';
  static String companyUpdate(String pk) => '$companyBaseUrl/$pk/update/';
  static const String companyModelHistory = '$companyBaseUrl/model-history/';
  static String companyHistoryById(String pk) => '$companyBaseUrl/$pk/history/';

  // Company Location (`company-location`, business_company). `fetch-all/`
  // needs a `company_id`; `{pk}/history/` is one record's trail and
  // `model-history/` the whole model's.
  static const String companyLocationBaseUrl =
      '$businessCompanyBaseUrl/company-location';
  static const String companyLocationUtils = '$companyLocationBaseUrl/utils/';
  static const String companyLocationFetch =
      '$companyLocationBaseUrl/fetch-all/';
  static const String companyLocationCreate = '$companyLocationBaseUrl/create/';
  static String companyLocationDetails(String pk) =>
      '$companyLocationBaseUrl/$pk/details/';
  static String companyLocationUpdate(String pk) =>
      '$companyLocationBaseUrl/$pk/update/';
  static String companyLocationDelete(String pk) =>
      '$companyLocationBaseUrl/$pk/delete/';
  static const String companyLocationModelHistory =
      '$companyLocationBaseUrl/model-history/';
  static String companyLocationHistoryById(String pk) =>
      '$companyLocationBaseUrl/$pk/history/';

  // Employee ID Settings (`employee-id-settings`, business_company). The router
  // registers the viewset under `company-employee-id-settings` (and a
  // `company-employeeID-settings` alias). `fetch-all/` needs a `company_id` and
  // there is one record per company. `utils/` carries the choices (`static`)
  // and the company's `location` / `department` pickers; the tool routes
  // (`preview/`, `generate-employee-id/`, `analyze-*`, `validate-settings/`,
  // `sync-with-existing-data/`) are POST except `analyze-existing-ids/`.
  static const String employeeIdSettingsBaseUrl =
      '$businessCompanyBaseUrl/company-employee-id-settings';
  static const String employeeIdSettingsUtils =
      '$employeeIdSettingsBaseUrl/utils/';
  static const String employeeIdSettingsFetch =
      '$employeeIdSettingsBaseUrl/fetch-all/';
  static const String employeeIdSettingsCreate =
      '$employeeIdSettingsBaseUrl/create/';
  static String employeeIdSettingsDetails(String pk) =>
      '$employeeIdSettingsBaseUrl/$pk/details/';
  static String employeeIdSettingsUpdate(String pk) =>
      '$employeeIdSettingsBaseUrl/$pk/update/';
  static String employeeIdSettingsDelete(String pk) =>
      '$employeeIdSettingsBaseUrl/$pk/delete/';
  static const String employeeIdSettingsPreview =
      '$employeeIdSettingsBaseUrl/preview/';
  static const String employeeIdSettingsGenerate =
      '$employeeIdSettingsBaseUrl/generate-employee-id/';
  static String employeeIdSettingsAnalyze(String pk) =>
      '$employeeIdSettingsBaseUrl/$pk/analyze-existing-ids/';
  static const String employeeIdSettingsAnalyzeSpecific =
      '$employeeIdSettingsBaseUrl/analyze-specific-combination/';
  static String employeeIdSettingsValidate(String pk) =>
      '$employeeIdSettingsBaseUrl/$pk/validate-settings/';
  static String employeeIdSettingsSync(String pk) =>
      '$employeeIdSettingsBaseUrl/$pk/sync-with-existing-data/';
  static const String employeeIdSettingsModelHistory =
      '$employeeIdSettingsBaseUrl/model-history/';

  // Company Relationship (`company-relationship`, business_company). `fetch-all/`
  // takes an optional `company_id` that matches a relationship on *either*
  // side; `hierarchy/{company_id}/` is the parent / subsidiary / sister tree of
  // one company. (The web also names `by-company/`, `subsidiaries/`, `sisters/`
  // and `partners/` routes the viewset does not have.)
  static const String companyRelationshipBaseUrl =
      '$businessCompanyBaseUrl/company-relationship';
  static const String companyRelationshipUtils =
      '$companyRelationshipBaseUrl/utils/';
  static const String companyRelationshipFetch =
      '$companyRelationshipBaseUrl/fetch-all/';
  static const String companyRelationshipCreate =
      '$companyRelationshipBaseUrl/create/';
  static String companyRelationshipDetails(String pk) =>
      '$companyRelationshipBaseUrl/$pk/details/';
  static String companyRelationshipUpdate(String pk) =>
      '$companyRelationshipBaseUrl/$pk/update/';
  static String companyRelationshipDelete(String pk) =>
      '$companyRelationshipBaseUrl/$pk/delete/';
  static String companyRelationshipHierarchy(String companyId) =>
      '$companyRelationshipBaseUrl/hierarchy/$companyId/';
  static const String companyRelationshipModelHistory =
      '$companyRelationshipBaseUrl/model-history/';
  static String companyRelationshipHistoryById(String pk) =>
      '$companyRelationshipBaseUrl/$pk/history/';
  static String employeeIdSettingsHistoryById(String pk) =>
      '$employeeIdSettingsBaseUrl/$pk/history/';

  // Company Department Type (`company-department-type`, business_company).
  // `fetch-all/` needs a `company_id`; `{pk}/history/` is one record's trail
  // and `model-history/` the whole model's.
  static const String companyDepartmentTypeBaseUrl =
      '$businessCompanyBaseUrl/company-department-type';
  static const String companyDepartmentTypeUtils =
      '$companyDepartmentTypeBaseUrl/utils/';
  static const String companyDepartmentTypeFetch =
      '$companyDepartmentTypeBaseUrl/fetch-all/';
  static const String companyDepartmentTypeCreate =
      '$companyDepartmentTypeBaseUrl/create/';
  static String companyDepartmentTypeUpdate(String pk) =>
      '$companyDepartmentTypeBaseUrl/$pk/update/';
  static String companyDepartmentTypeDelete(String pk) =>
      '$companyDepartmentTypeBaseUrl/$pk/delete/';
  static const String companyDepartmentTypeModelHistory =
      '$companyDepartmentTypeBaseUrl/model-history/';
  static String companyDepartmentTypeHistoryById(String pk) =>
      '$companyDepartmentTypeBaseUrl/$pk/history/';

  // Company Department (`company-department`, business_company). The bulk
  // upload framework's routes (`options/`, `template/…`, `upload/…`,
  // `history/`, `{job}/status/` …) hang straight off the base URL — not under a
  // `bulk/` segment as the employee features' do. `history/` there is the
  // upload history; `{pk}/history/` is one department's audit trail.
  static const String companyDepartmentBaseUrl =
      '$businessCompanyBaseUrl/company-department';
  static const String companyDepartmentUtils =
      '$companyDepartmentBaseUrl/utils/';
  static const String companyDepartmentFetch =
      '$companyDepartmentBaseUrl/fetch-all/';
  static const String companyDepartmentCreate =
      '$companyDepartmentBaseUrl/create/';
  static const String companyDepartmentBulkCreate =
      '$companyDepartmentBaseUrl/bulk-create/';
  static const String companyDepartmentBulkAssign =
      '$companyDepartmentBaseUrl/bulk-assign/';
  static const String companyDepartmentRemoveEmployees =
      '$companyDepartmentBaseUrl/remove-employees/';
  static String companyDepartmentDetails(String pk) =>
      '$companyDepartmentBaseUrl/$pk/details/';
  static String companyDepartmentUpdate(String pk) =>
      '$companyDepartmentBaseUrl/$pk/update/';
  static String companyDepartmentDelete(String pk) =>
      '$companyDepartmentBaseUrl/$pk/delete/';
  static const String companyDepartmentModelHistory =
      '$companyDepartmentBaseUrl/model-history/';
  static String companyDepartmentHistoryById(String pk) =>
      '$companyDepartmentBaseUrl/$pk/history/';

  // Company Designation (`company-designation`, business_company). Like the
  // departments, its bulk upload routes hang straight off the base URL, and
  // `history/` there is the upload history while `{pk}/history/` is one
  // designation's audit trail. (`fetchAllDesignations` above is the same
  // `fetch-all/` route, used by the pickers elsewhere.) Employees leave a
  // designation one at a time: there is no bulk removal route.
  static const String companyDesignationBaseUrl =
      '$businessCompanyBaseUrl/company-designation';
  static const String companyDesignationUtils =
      '$companyDesignationBaseUrl/utils/';
  static const String companyDesignationFetch =
      '$companyDesignationBaseUrl/fetch-all/';
  static const String companyDesignationCreate =
      '$companyDesignationBaseUrl/create/';
  static const String companyDesignationBulkCreate =
      '$companyDesignationBaseUrl/bulk-create/';
  static const String companyDesignationBulkAssign =
      '$companyDesignationBaseUrl/bulk-assign/';
  static const String companyDesignationRemoveEmployee =
      '$companyDesignationBaseUrl/remove-employee-designation/';
  static String companyDesignationDetails(String pk) =>
      '$companyDesignationBaseUrl/$pk/details/';
  static String companyDesignationUpdate(String pk) =>
      '$companyDesignationBaseUrl/$pk/update/';
  static String companyDesignationDelete(String pk) =>
      '$companyDesignationBaseUrl/$pk/delete/';
  static const String companyDesignationModelHistory =
      '$companyDesignationBaseUrl/model-history/';
  static String companyDesignationHistoryById(String pk) =>
      '$companyDesignationBaseUrl/$pk/history/';

  // Attendance endpoints
  static const String attendanceBaseUrl = '/service_attendance';

  static const String attendanceSettingsBaseUrl =
      '$attendanceBaseUrl/attendance-settings';
  static const String attendanceSettingsUtils =
      '$attendanceSettingsBaseUrl/utils/';
  static const String attendanceSettingsFetch =
      '$attendanceSettingsBaseUrl/get-attendance-settings/';
  static const String attendanceSettingsCreate =
      '$attendanceSettingsBaseUrl/create/';
  static String attendanceSettingsUpdate(String pk) =>
      '$attendanceSettingsBaseUrl/$pk/update/';
  static String attendanceSettingsDelete(String pk) =>
      '$attendanceSettingsBaseUrl/$pk/delete/';
  static const String attendanceSettingsModelHistory =
      '$attendanceSettingsBaseUrl/model-history/';
  static String attendanceSettingsHistoryById(String pk) =>
      '$attendanceSettingsBaseUrl/$pk/history/';

  // Per-location punch window overrides (same `attendance-settings` permission).
  static const String attendanceLocationSettingsBaseUrl =
      '$attendanceBaseUrl/attendance-location-settings';
  static const String attendanceLocationSettingsList =
      '$attendanceLocationSettingsBaseUrl/list/';
  static const String attendanceLocationSettingsCreate =
      '$attendanceLocationSettingsBaseUrl/create/';
  static String attendanceLocationSettingsUpdate(String pk) =>
      '$attendanceLocationSettingsBaseUrl/$pk/update/';
  static String attendanceLocationSettingsDelete(String pk) =>
      '$attendanceLocationSettingsBaseUrl/$pk/delete/';

  static const String attendanceWorkshiftsBaseUrl =
      '$attendanceBaseUrl/workshifts';
  static const String attendanceWorkshiftsUtils =
      '$attendanceWorkshiftsBaseUrl/utils/';
  static const String attendanceWorkshiftsFetch =
      '$attendanceWorkshiftsBaseUrl/fetch-all/';

  /// Every work shift of the user's companies, unpaginated. The only shift
  /// list an Add Employee user may read (it is guarded by `workshifts`,
  /// `employee-list` *or* `add-employee`); the backend marks it "remove later".
  static const String attendanceWorkshiftsForAssignment =
      '$attendanceWorkshiftsBaseUrl/get-workshifts/';
  static String attendanceWorkshiftsDetails(String pk) =>
      '$attendanceWorkshiftsBaseUrl/$pk/details/';
  static String attendanceWorkshiftsEmployees(String pk) =>
      '$attendanceWorkshiftsBaseUrl/$pk/fetch-workshift-employees/';
  static const String attendanceWorkshiftsCreate =
      '$attendanceWorkshiftsBaseUrl/create/';
  static String attendanceWorkshiftsUpdate(String pk) =>
      '$attendanceWorkshiftsBaseUrl/$pk/update/';
  static String attendanceWorkshiftsDelete(String pk) =>
      '$attendanceWorkshiftsBaseUrl/$pk/delete/';
  static const String attendanceWorkshiftsModelHistory =
      '$attendanceWorkshiftsBaseUrl/model-history/';
  static String attendanceWorkshiftsHistoryById(String pk) =>
      '$attendanceWorkshiftsBaseUrl/$pk/history/';

  static const String attendanceRecordsBaseUrl =
      '$attendanceBaseUrl/attendance-records';
  static const String attendanceRecordsUtils =
      '$attendanceRecordsBaseUrl/utils/';
  static const String attendanceRecordsFetch =
      '$attendanceRecordsBaseUrl/list-attendance-records/';
  static const String attendanceRecordsAnalytics =
      '$attendanceRecordsBaseUrl/analytics/';
  static const String attendanceRecordsLock =
      '$attendanceRecordsBaseUrl/lock-attendance/';
  static const String attendanceRecordsUnlock =
      '$attendanceRecordsBaseUrl/unlock-attendance/';
  static const String attendanceRecordsSyncBiotime =
      '$attendanceRecordsBaseUrl/sync-biotime/';
  static const String attendanceRecordsModelHistory =
      '$attendanceRecordsBaseUrl/model-history/';
  static String attendanceRecordsHistoryById(String pk) =>
      '$attendanceRecordsBaseUrl/$pk/history/';
  static String attendanceRecordsDetail(String pk) =>
      '$attendanceRecordsBaseUrl/$pk/detail/';
  static const String attendanceRecordsIngestHealth =
      '$attendanceRecordsBaseUrl/ingest-health/';

  static const String attendanceEmployeeDailyReport =
      '$attendanceRecordsBaseUrl/employee-daily-report/';
  static const String attendanceEmployeeWeeklyReport =
      '$attendanceRecordsBaseUrl/employee-weekly-report/';
  static const String attendanceEmployeeMonthlyReport =
      '$attendanceRecordsBaseUrl/employee-monthly-report/';

  static const String attendanceEmployeeDailyPdf =
      '$attendanceRecordsBaseUrl/employee-daily-pdf/';
  static const String attendanceEmployeeDailyExcel =
      '$attendanceRecordsBaseUrl/employee-daily-excel/';
  static const String attendanceEmployeeWeeklyPdf =
      '$attendanceRecordsBaseUrl/employee-weekly-pdf/';
  static const String attendanceEmployeeWeeklyExcel =
      '$attendanceRecordsBaseUrl/employee-weekly-excel/';
  static const String attendanceEmployeeMonthlyPdf =
      '$attendanceRecordsBaseUrl/employee-monthly-pdf/';
  static const String attendanceEmployeeMonthlyExcel =
      '$attendanceRecordsBaseUrl/employee-monthly-excel/';
  static const String attendanceEmployeeCustomRangePdf =
      '$attendanceRecordsBaseUrl/employee-custom-range-pdf/';
  static const String attendanceEmployeeCustomRangeExcel =
      '$attendanceRecordsBaseUrl/employee-custom-range-excel/';

  static const String attendanceCompanyDailyPdf =
      '$attendanceRecordsBaseUrl/company-daily-pdf/';
  static const String attendanceCompanyDailyExcel =
      '$attendanceRecordsBaseUrl/company-daily-excel/';
  static const String attendanceCompanyMonthlySummaryPdf =
      '$attendanceRecordsBaseUrl/company-monthly-summary-pdf/';
  static const String attendanceCompanyMonthlySummaryExcel =
      '$attendanceRecordsBaseUrl/company-monthly-summary-excel/';
  static const String attendanceCompanyMonthlyCalendarPdf =
      '$attendanceRecordsBaseUrl/company-monthly-calendar-pdf/';
  static const String attendanceCompanyMonthlyCalendarExcel =
      '$attendanceRecordsBaseUrl/company-monthly-calendar-excel/';
  static const String attendanceCompanyCustomRangePdf =
      '$attendanceRecordsBaseUrl/company-custom-range-pdf/';
  static const String attendanceCompanyCustomRangeExcel =
      '$attendanceRecordsBaseUrl/company-custom-range-excel/';

  static const String manualAttendanceBaseUrl =
      '$attendanceBaseUrl/manual-attendance';
  static const String manualAttendanceUtils = '$manualAttendanceBaseUrl/utils/';
  static const String manualAttendanceList =
      '$manualAttendanceBaseUrl/list-employees/';
  static const String manualAttendanceCreate =
      '$manualAttendanceBaseUrl/create/';
  static const String manualAttendanceUpdate =
      '$manualAttendanceBaseUrl/update/';
  static const String manualAttendanceBulkUpdate =
      '$manualAttendanceBaseUrl/bulk-update/';
  static const String manualAttendanceEmployeeBulkSave =
      '$manualAttendanceBaseUrl/employee-bulk-save/';
  static const String manualAttendanceModelHistory =
      '$manualAttendanceBaseUrl/model-history/';
  static const String manualAttendanceDownloadTemplate =
      '$manualAttendanceBaseUrl/download-template/';
  static const String manualAttendanceBulkUpload =
      '$manualAttendanceBaseUrl/bulk-upload/';

  static const String attendanceRegularizationRequestsBaseUrl =
      '$attendanceBaseUrl/attendance-regularization-requests';

  static const String attendanceEmployeeRegularizationBaseUrl =
      '$attendanceBaseUrl/employee-regularization';
  static const String attendanceEmployeeRegularizationUtils =
      '$attendanceEmployeeRegularizationBaseUrl/utils/';
  static const String attendanceEmployeeRegularizationFetch =
      '$attendanceEmployeeRegularizationBaseUrl/fetch-all/';
  static String attendanceEmployeeRegularizationDetails(String pk) =>
      '$attendanceEmployeeRegularizationBaseUrl/$pk/details/';
  static String attendanceEmployeeRegularizationUpdate(String pk) =>
      '$attendanceEmployeeRegularizationBaseUrl/$pk/update/';
  static const String attendanceEmployeeRegularizationModelHistory =
      '$attendanceEmployeeRegularizationBaseUrl/model-history/';
  static String attendanceEmployeeRegularizationHistoryById(String pk) =>
      '$attendanceEmployeeRegularizationBaseUrl/$pk/history/';

  static const String myRegularizationRequestBaseUrl =
      '$attendanceBaseUrl/my-regularization-request';
  static const String myRegularizationRequestUtils =
      '$myRegularizationRequestBaseUrl/utils/';
  static const String myRegularizationRequestFetch =
      '$myRegularizationRequestBaseUrl/fetch-all/';
  static String myRegularizationRequestDetails(String pk) =>
      '$myRegularizationRequestBaseUrl/$pk/details/';
  static const String myRegularizationRequestFetchAttendance =
      '$myRegularizationRequestBaseUrl/fetch-attendance/';
  static const String myRegularizationRequestCreate =
      '$myRegularizationRequestBaseUrl/create/';
  static String myRegularizationRequestUpdate(String pk) =>
      '$myRegularizationRequestBaseUrl/$pk/update/';
  static String myRegularizationRequestDelete(String pk) =>
      '$myRegularizationRequestBaseUrl/$pk/delete/';
  static String myRegularizationRequestSubmit(String pk) =>
      '$myRegularizationRequestBaseUrl/$pk/submit/';

  static const String myRegularizationRequestModelHistory =
      '$myRegularizationRequestBaseUrl/model-history/';
  static String myRegularizationRequestHistoryById(String pk) =>
      '$myRegularizationRequestBaseUrl/$pk/history/';

  static const String overtimeTypeBaseUrl = '$attendanceBaseUrl/overtime-type';
  static const String overtimeTypeUtils = '$overtimeTypeBaseUrl/utils/';
  static const String overtimeTypeFetch = '$overtimeTypeBaseUrl/fetch-all/';
  static const String overtimeTypeCreate = '$overtimeTypeBaseUrl/create/';
  static String overtimeTypeUpdate(String pk) =>
      '$overtimeTypeBaseUrl/$pk/update/';
  static String overtimeTypeDelete(String pk) =>
      '$overtimeTypeBaseUrl/$pk/delete/';
  static const String overtimeTypeModelHistory =
      '$overtimeTypeBaseUrl/model-history/';
  static String overtimeTypeHistoryById(String pk) =>
      '$overtimeTypeBaseUrl/$pk/history/';

  static const String overtimeRecordBaseUrl =
      '$attendanceBaseUrl/overtime-record';
  static const String overtimeRecordUtils = '$overtimeRecordBaseUrl/utils/';
  static const String overtimeRecordFetch = '$overtimeRecordBaseUrl/fetch-all/';
  static String overtimeRecordDetail(String pk) =>
      '$overtimeRecordBaseUrl/$pk/detail/';
  static const String overtimeRecordCreate = '$overtimeRecordBaseUrl/create/';
  static String overtimeRecordUpdate(String pk) =>
      '$overtimeRecordBaseUrl/$pk/update/';
  static String overtimeRecordDelete(String pk) =>
      '$overtimeRecordBaseUrl/$pk/delete/';
  static String overtimeRecordApprove(String pk) =>
      '$overtimeRecordBaseUrl/$pk/approve/';
  static const String overtimeRecordModelHistory =
      '$overtimeRecordBaseUrl/model-history/';
  static String overtimeRecordHistoryById(String pk) =>
      '$overtimeRecordBaseUrl/$pk/history/';

  static const String companyHolidayBaseUrl =
      '$attendanceBaseUrl/company-holiday';
  static const String companyHolidayUtils = '$companyHolidayBaseUrl/utils/';
  static const String companyHolidayFetch = '$companyHolidayBaseUrl/fetch-all/';
  static const String companyHolidayCreate = '$companyHolidayBaseUrl/create/';
  static String companyHolidayDetails(String pk) =>
      '$companyHolidayBaseUrl/$pk/details/';
  static String companyHolidayUpdate(String pk) =>
      '$companyHolidayBaseUrl/$pk/update/';
  static String companyHolidayDelete(String pk) =>
      '$companyHolidayBaseUrl/$pk/delete/';
  static const String companyHolidayModelHistory =
      '$companyHolidayBaseUrl/model-history/';
  static String companyHolidayHistoryById(String pk) =>
      '$companyHolidayBaseUrl/$pk/history/';

  static const String employeeSpecificHolidayBaseUrl =
      '$attendanceBaseUrl/employee-specific-holiday';
  static const String employeeSpecificHolidayUtils =
      '$employeeSpecificHolidayBaseUrl/utils/';
  static const String employeeSpecificHolidayFetch =
      '$employeeSpecificHolidayBaseUrl/fetch-employee-specific-holidays/';
  static const String employeeSpecificHolidayCreate =
      '$employeeSpecificHolidayBaseUrl/create-employee-specific-holidays/';
  static String employeeSpecificHolidayUpdate(String pk) =>
      '$employeeSpecificHolidayBaseUrl/$pk/update-employee-specific-holidays/';
  static String employeeSpecificHolidayDelete(String pk) =>
      '$employeeSpecificHolidayBaseUrl/$pk/delete-employee-specific-holidays/';
  static const String employeeSpecificHolidayBulkUpdate =
      '$employeeSpecificHolidayBaseUrl/bulk-update/';
  static const String employeeSpecificHolidayModelHistory =
      '$employeeSpecificHolidayBaseUrl/model-history/';
  static String employeeSpecificHolidayHistoryById(String pk) =>
      '$employeeSpecificHolidayBaseUrl/$pk/history/';

  // Attendance Reports
  static const String attendanceReportsBaseUrl = '/service_attendance/reports';
  static const String attendanceReportsCatalogue =
      '$attendanceReportsBaseUrl/catalogue/list/';
  static const String attendanceReportsUtils =
      '$attendanceReportsBaseUrl/catalogue/utils/';
  static String attendanceReportPreview(String slug) =>
      '$attendanceReportsBaseUrl/$slug/preview/';
  static String attendanceReportPdf(String slug) =>
      '$attendanceReportsBaseUrl/$slug/pdf/';
  static String attendanceReportExcel(String slug) =>
      '$attendanceReportsBaseUrl/$slug/excel/';

  // Employee Leave Management
  static const String employeeLeaveManagementBaseUrl =
      '/service_leave_management/leave-management';
  static const String employeeLeaveManagementUtils =
      '$employeeLeaveManagementBaseUrl/utils/';
  static const String employeeLeaveManagementFetch =
      '$employeeLeaveManagementBaseUrl/fetch/';
  static const String employeeLeaveManagementDownloadSummary =
      '$employeeLeaveManagementBaseUrl/download_leave_request_summary/';
  static const String employeeLeaveManagementBulkAction =
      '$employeeLeaveManagementBaseUrl/bulk-action/';
  static const String employeeLeaveManagementModelHistory =
      '$employeeLeaveManagementBaseUrl/model-history/';
  static String employeeLeaveManagementHistoryById(String pk) =>
      '$employeeLeaveManagementBaseUrl/$pk/history/';
  static String employeeLeaveManagementDetail(String pk) =>
      '$employeeLeaveManagementBaseUrl/$pk/detail/';
  static const String employeeLeaveManagementCreate =
      '$employeeLeaveManagementBaseUrl/create/';
  // The API doc gives this endpoint with no `{pk}` segment, unlike every
  // other per-record endpoint in this feature (`{pk}/detail/`, `{pk}/cancel/`,
  // `{pk}/history/`, `{pk}/download_leave_request_pdf/`) — treated as a
  // documentation omission and given the `{pk}/update/` shape to match.
  static String employeeLeaveManagementUpdate(String pk) =>
      '$employeeLeaveManagementBaseUrl/$pk/update/';
  static const String employeeLeaveManagementEligiblePolicies =
      '$employeeLeaveManagementBaseUrl/eligible-leave-policies/';
  static const String employeeLeaveManagementPolicyBreakdown =
      '$employeeLeaveManagementBaseUrl/leave-policy-breakdown/';
  static const String employeeLeaveManagementPreview =
      '$employeeLeaveManagementBaseUrl/leave-request-preview/';
  static String employeeLeaveManagementCancel(String pk) =>
      '$employeeLeaveManagementBaseUrl/$pk/cancel/';
  static String employeeLeaveManagementDownloadPdf(String pk) =>
      '$employeeLeaveManagementBaseUrl/$pk/download_leave_request_pdf/';
  // Leave approves through its own chain, not ERP's engine. Unlike the routes
  // above, the `{pk}` here is a signatory's `approval_id` (from the request's
  // `approvals[].all_signatories[]`), not the leave request's id.
  static String employeeLeaveManagementApprove(String approvalId) =>
      '$employeeLeaveManagementBaseUrl/$approvalId/approve/';
  static String employeeLeaveManagementReject(String approvalId) =>
      '$employeeLeaveManagementBaseUrl/$approvalId/reject/';
  static String employeeLeaveManagementOverrideApprove(String approvalId) =>
      '$employeeLeaveManagementBaseUrl/$approvalId/override-approve/';
  static String employeeLeaveManagementOverrideReject(String approvalId) =>
      '$employeeLeaveManagementBaseUrl/$approvalId/override-reject/';

  // My Leave Requests (self-service counterpart of Employee Leave Management)
  static const String myLeaveRequestBaseUrl =
      '/service_leave_management/employee-leave-request';
  static const String myLeaveRequestUtils = '$myLeaveRequestBaseUrl/utils/';
  static const String myLeaveRequestFetch = '$myLeaveRequestBaseUrl/fetch/';
  static String myLeaveRequestDetail(String pk) =>
      '$myLeaveRequestBaseUrl/$pk/detail/';
  static const String myLeaveRequestCreate = '$myLeaveRequestBaseUrl/create/';
  static String myLeaveRequestUpdate(String pk) =>
      '$myLeaveRequestBaseUrl/$pk/update/';
  static const String myLeaveRequestPolicyBreakdown =
      '$myLeaveRequestBaseUrl/leave-policy-breakdown/';
  // The API doc writes this as `$baseUrlapi/...` (missing slash) — treated as a
  // typo for the same base URL every other endpoint uses.
  static const String myLeaveRequestPreview =
      '$myLeaveRequestBaseUrl/leave-request-preview/';
  static String myLeaveRequestCancel(String pk) =>
      '$myLeaveRequestBaseUrl/$pk/cancel/';
  static String myLeaveRequestExport(String pk) =>
      '$myLeaveRequestBaseUrl/$pk/export/';
  static const String myLeaveRequestLeaveBalance =
      '$myLeaveRequestBaseUrl/leave-balance/';

  // My Encashment Requests (self-service leave encashment)
  static const String myEncashmentBaseUrl =
      '/service_leave_management/leave-encashment-requests';
  static const String myEncashmentUtils = '$myEncashmentBaseUrl/utils/';
  static const String myEncashmentFetch = '$myEncashmentBaseUrl/fetch/';
  static String myEncashmentDetail(String pk) =>
      '$myEncashmentBaseUrl/$pk/details/';
  static const String myEncashmentCreate = '$myEncashmentBaseUrl/create/';
  static String myEncashmentUpdate(String pk) =>
      '$myEncashmentBaseUrl/$pk/update/';
  static String myEncashmentCancel(String pk) =>
      '$myEncashmentBaseUrl/$pk/cancel/';
  static String myEncashmentSubmit(String pk) =>
      '$myEncashmentBaseUrl/$pk/submit/';

  // Employee Encashment Management (HR counterpart of My Encashment Requests)
  static const String employeeEncashmentBaseUrl =
      '/service_leave_management/leave-encashment-management';
  static const String employeeEncashmentUtils =
      '$employeeEncashmentBaseUrl/utils/';
  static const String employeeEncashmentFetch =
      '$employeeEncashmentBaseUrl/fetch/';
  static String employeeEncashmentDetail(String pk) =>
      '$employeeEncashmentBaseUrl/$pk/details/';
  static const String employeeEncashmentCreate =
      '$employeeEncashmentBaseUrl/create/';
  static String employeeEncashmentUpdate(String pk) =>
      '$employeeEncashmentBaseUrl/$pk/update/';
  static String employeeEncashmentCancel(String pk) =>
      '$employeeEncashmentBaseUrl/$pk/cancel/';
  static String employeeEncashmentSubmit(String pk) =>
      '$employeeEncashmentBaseUrl/$pk/submit/';
  static const String employeeEncashmentModelHistory =
      '$employeeEncashmentBaseUrl/model-history/';
  static String employeeEncashmentHistoryById(String pk) =>
      '$employeeEncashmentBaseUrl/$pk/history/';

  // Leave Policy
  static const String leavePolicyBaseUrl =
      '/service_leave_management/leave-policies';
  static const String leavePolicyUtils = '$leavePolicyBaseUrl/utils/';
  static const String leavePolicyFetch = '$leavePolicyBaseUrl/fetch/';
  static String leavePolicyDetail(String pk) =>
      '$leavePolicyBaseUrl/$pk/detail/';
  static const String leavePolicyCreate = '$leavePolicyBaseUrl/create/';
  static String leavePolicyUpdate(String pk) =>
      '$leavePolicyBaseUrl/$pk/update/';
  static String leavePolicyDelete(String pk) =>
      '$leavePolicyBaseUrl/$pk/delete/';
  static String leavePolicyHistoryById(String pk) =>
      '$leavePolicyBaseUrl/$pk/history/';
  static const String leavePolicyModelHistory =
      '$leavePolicyBaseUrl/model-history/';

  // Leave Balance
  static const String leaveBalanceBaseUrl =
      '/service_leave_management/employee-leave-balances';
  static const String leaveBalanceUtils = '$leaveBalanceBaseUrl/utils/';
  static const String leaveBalanceFetch = '$leaveBalanceBaseUrl/fetch/';
  static String leaveBalanceDetail(String pk) =>
      '$leaveBalanceBaseUrl/$pk/detail/';
  static const String leaveBalanceCreate = '$leaveBalanceBaseUrl/create/';
  static String leaveBalanceUpdate(String pk) =>
      '$leaveBalanceBaseUrl/$pk/update/';
  static String leaveBalanceCarryForward(String pk) =>
      '$leaveBalanceBaseUrl/$pk/carry-forward/';
  static const String leaveBalanceBulkCarryForward =
      '$leaveBalanceBaseUrl/bulk-carry-forward/';
  static String leaveBalanceHistoryById(String pk) =>
      '$leaveBalanceBaseUrl/$pk/history/';
  static const String leaveBalanceModelHistory =
      '$leaveBalanceBaseUrl/model-history/';

  // Leave Reports
  static const String leaveReportsBaseUrl = '/service_leave_management/reports';
  static const String leaveReportsCatalogue =
      '$leaveReportsBaseUrl/catalogue/list/';
  static const String leaveReportsUtils =
      '$leaveReportsBaseUrl/catalogue/utils/';
  static String leaveReportPreview(String slug) =>
      '$leaveReportsBaseUrl/$slug/preview/';
  static String leaveReportPdf(String slug) =>
      '$leaveReportsBaseUrl/$slug/pdf/';
  static String leaveReportExcel(String slug) =>
      '$leaveReportsBaseUrl/$slug/excel/';

  // Leave Signatory Layers
  static const String leaveSignatoryLayerBaseUrl =
      '/service_leave_management/leave-signatory-layers';
  static const String leaveSignatoryLayerUtils =
      '$leaveSignatoryLayerBaseUrl/utils/';
  static const String leaveSignatoryLayerFetchCompanies =
      '$leaveSignatoryLayerBaseUrl/fetch-companies/';
  static const String leaveSignatoryLayerFetchLocations =
      '$leaveSignatoryLayerBaseUrl/fetch-locations/';
  static const String leaveSignatoryLayerFetchLeaveTypes =
      '$leaveSignatoryLayerBaseUrl/fetch-leave-types/';
  static const String leaveSignatoryLayerFetch =
      '$leaveSignatoryLayerBaseUrl/fetch/';
  static String leaveSignatoryLayerDetail(String pk) =>
      '$leaveSignatoryLayerBaseUrl/$pk/detail/';
  static const String leaveSignatoryLayerCreate =
      '$leaveSignatoryLayerBaseUrl/create/';
  static const String leaveSignatoryLayerBulkCreate =
      '$leaveSignatoryLayerBaseUrl/bulk-create/';
  static String leaveSignatoryLayerUpdate(String pk) =>
      '$leaveSignatoryLayerBaseUrl/$pk/update/';
  static String leaveSignatoryLayerDelete(String pk) =>
      '$leaveSignatoryLayerBaseUrl/$pk/delete/';
  static String leaveSignatoryLayerHistoryById(String pk) =>
      '$leaveSignatoryLayerBaseUrl/$pk/history/';
  static const String leaveSignatoryLayerModelHistory =
      '$leaveSignatoryLayerBaseUrl/model-history/';

  // Payroll

  // Payroll Reports
  static const String payrollReportsBaseUrl =
      '/service_payroll/payroll/reports';
  static const String payrollReportsCatalogue =
      '$payrollReportsBaseUrl/catalogue/list/';
  static const String payrollReportsUtils =
      '$payrollReportsBaseUrl/catalogue/utils/';
  static String payrollReportPreview(String slug) =>
      '$payrollReportsBaseUrl/$slug/preview/';
  static String payrollReportPdf(String slug) =>
      '$payrollReportsBaseUrl/$slug/pdf/';
  static String payrollReportExcel(String slug) =>
      '$payrollReportsBaseUrl/$slug/excel/';

  // Salary Advance Endpoints
  static const String salaryAdvanceBaseUrl = '/salary_advances';
  static const String salaryAdvanceEmployeeBaseUrl =
      '$salaryAdvanceBaseUrl/employee';
  static const String salaryAdvanceSettingsBaseUrl =
      '$salaryAdvanceBaseUrl/settings';
  static const String salaryAdvanceSignatoryBaseUrl =
      '$salaryAdvanceBaseUrl/signatory';

  static const String salaryAdvanceFetchAll =
      '$salaryAdvanceBaseUrl/fetch-all/';
  static const String salaryAdvanceCreate = '$salaryAdvanceBaseUrl/create/';
  static const String salaryAdvanceSalaryTable =
      '$salaryAdvanceBaseUrl/salary-table/';

  static const String salaryAdvanceExportPdf =
      '$salaryAdvanceBaseUrl/export-pdf/';
  static const String salaryAdvanceExportExcel =
      '$salaryAdvanceBaseUrl/export-excel/';

  static const String salaryAdvanceEmployeeFetchAll =
      '$salaryAdvanceEmployeeBaseUrl/fetch-all/';
  static const String salaryAdvanceEmployeeFetchUtils =
      '$salaryAdvanceEmployeeBaseUrl/fetch-employee-utils/';
  static const String salaryAdvanceEmployeeFetchSalaryAdvance =
      '$salaryAdvanceEmployeeBaseUrl/fetch-employee-salary-advance/';
  static const String salaryAdvanceEmployeeCreate =
      '$salaryAdvanceEmployeeBaseUrl/create/';

  static const String salaryAdvanceSettingsCreate =
      '$salaryAdvanceSettingsBaseUrl/create/';

  static const String salaryAdvanceSignatoryFetchAll =
      '$salaryAdvanceSignatoryBaseUrl/fetch-all/';
  static const String salaryAdvanceSignatoryFetchUtils =
      '$salaryAdvanceSignatoryBaseUrl/fetch-utils/';
  static const String salaryAdvanceSignatoryCreate =
      '$salaryAdvanceSignatoryBaseUrl/create/';

  // Salary Grades (`salary-grade`, service_payroll). There is no details
  // endpoint: `fetch-all/` carries everything a grade has. Clone is a POST whose
  // body may override fields; the app sends none.
  static const String salaryGradeBaseUrl = '/service_payroll/salary-grades';
  static const String salaryGradeUtils = '$salaryGradeBaseUrl/utils/';
  static const String salaryGradeFetch = '$salaryGradeBaseUrl/fetch-all/';
  static const String salaryGradeCreate = '$salaryGradeBaseUrl/create/';
  static String salaryGradeUpdate(String pk) =>
      '$salaryGradeBaseUrl/$pk/update/';
  static String salaryGradeClone(String pk) => '$salaryGradeBaseUrl/$pk/clone/';
  static String salaryGradeDelete(String pk) =>
      '$salaryGradeBaseUrl/$pk/delete/';
  static const String salaryGradeModelHistory =
      '$salaryGradeBaseUrl/model-history/';
  static String salaryGradeHistoryById(String pk) =>
      '$salaryGradeBaseUrl/$pk/history/';

  // Mess Fooding (`mess_fooding` app on the HRM backend, mounted at
  // `/api/mess-fooding/`). Four viewsets share one `…/util/` router:
  //   mess-fooding            → Config      (`mess-fooding-config`)
  //   mess-fooding-header     → Management  (`mess-fooding-management`)
  //   mess-fooding-credited   → Disbursements (`mess-fooding-disbursement`)
  //   mess-fooding-debited    → Collections (`mess-fooding-collection`)
  static const String messFoodingBaseUrl = '/mess-fooding';

  static const String messFoodingConfigUtils =
      '$messFoodingBaseUrl/mess-fooding-util/util/';
  static const String messFoodingConfigBaseUrl =
      '$messFoodingBaseUrl/mess-fooding';
  static const String messFoodingConfigFetch =
      '$messFoodingConfigBaseUrl/list/';
  static const String messFoodingConfigCreate =
      '$messFoodingConfigBaseUrl/create/';
  static String messFoodingConfigDelete(String pk) =>
      '$messFoodingConfigBaseUrl/$pk/delete/';
  static const String messFoodingConfigModelHistory =
      '$messFoodingConfigBaseUrl/model-history/';
  static String messFoodingConfigHistoryById(String pk) =>
      '$messFoodingConfigBaseUrl/$pk/history/';

  static const String messFoodingHeaderUtils =
      '$messFoodingBaseUrl/mess-fooding-util/mess-fooding-header-util/';
  static const String messFoodingHeaderBaseUrl =
      '$messFoodingBaseUrl/mess-fooding-header';
  static const String messFoodingHeaderFetch =
      '$messFoodingHeaderBaseUrl/list/';
  static String messFoodingHeaderDetails(String pk) =>
      '$messFoodingHeaderBaseUrl/$pk/details/';
  static const String messFoodingHeaderCreate =
      '$messFoodingHeaderBaseUrl/create/';
  static String messFoodingHeaderUpdate(String pk) =>
      '$messFoodingHeaderBaseUrl/$pk/update/';
  static String messFoodingHeaderDelete(String pk) =>
      '$messFoodingHeaderBaseUrl/$pk/delete/';
  static String messFoodingHeaderSubmit(String pk) =>
      '$messFoodingHeaderBaseUrl/$pk/submit/';
  static String messFoodingHeaderFinalize(String pk) =>
      '$messFoodingHeaderBaseUrl/$pk/finalize/';
  // `{company_id, ids}`; each header is moved on its own and reported.
  static const String messFoodingHeaderBulkSubmit =
      '$messFoodingHeaderBaseUrl/bulk-submit/';
  static const String messFoodingHeaderBulkFinalize =
      '$messFoodingHeaderBaseUrl/bulk-finalize/';
  static const String messFoodingHeaderExportPdf =
      '$messFoodingHeaderBaseUrl/export-pdf/';
  static const String messFoodingHeaderExportSummaryPdf =
      '$messFoodingHeaderBaseUrl/export-summary-pdf/';
  static const String messFoodingHeaderModelHistory =
      '$messFoodingHeaderBaseUrl/model-history/';
  static String messFoodingHeaderHistoryById(String pk) =>
      '$messFoodingHeaderBaseUrl/$pk/history/';

  static const String messFoodingDisbursementUtils =
      '$messFoodingBaseUrl/mess-fooding-util/mess-fooding-credited-util/';
  static const String messFoodingDisbursementBaseUrl =
      '$messFoodingBaseUrl/mess-fooding-credited';
  static const String messFoodingDisbursementFetch =
      '$messFoodingDisbursementBaseUrl/list/';
  static const String messFoodingDisbursementCreate =
      '$messFoodingDisbursementBaseUrl/create/';
  static String messFoodingDisbursementUpdate(String pk) =>
      '$messFoodingDisbursementBaseUrl/$pk/update/';
  static String messFoodingDisbursementDelete(String pk) =>
      '$messFoodingDisbursementBaseUrl/$pk/delete/';
  static const String messFoodingDisbursementModelHistory =
      '$messFoodingDisbursementBaseUrl/model-history/';
  static String messFoodingDisbursementHistoryById(String pk) =>
      '$messFoodingDisbursementBaseUrl/$pk/history/';

  static const String messFoodingCollectionUtils =
      '$messFoodingBaseUrl/mess-fooding-util/mess-fooding-debited-util/';
  static const String messFoodingCollectionBaseUrl =
      '$messFoodingBaseUrl/mess-fooding-debited';
  static const String messFoodingCollectionFetch =
      '$messFoodingCollectionBaseUrl/list/';
  static const String messFoodingCollectionCreate =
      '$messFoodingCollectionBaseUrl/create/';
  static String messFoodingCollectionUpdate(String pk) =>
      '$messFoodingCollectionBaseUrl/$pk/update/';
  static String messFoodingCollectionDelete(String pk) =>
      '$messFoodingCollectionBaseUrl/$pk/delete/';
  // The job-based bulk upload (`bulk/options|template|upload|history|{job}/…`),
  // which replaced `bulk-upload/` and `bulk-download-template/`. Excel, CSV and
  // JSON, each under its own action; the header comes in as
  // `mess_fooding_header_id` (template query / upload `params`).
  static const String messFoodingCollectionBulkBaseUrl =
      '$messFoodingCollectionBaseUrl/bulk';
  static const String messFoodingCollectionModelHistory =
      '$messFoodingCollectionBaseUrl/model-history/';
  static String messFoodingCollectionHistoryById(String pk) =>
      '$messFoodingCollectionBaseUrl/$pk/history/';

  // Salary Allowance Types (`salary-allowance-type`, service_payroll). The
  // backend calls them `allowance-types`; the code is generated server-side.
  static const String salaryAllowanceTypeBaseUrl =
      '/service_payroll/allowance-types';
  static const String salaryAllowanceTypeUtils =
      '$salaryAllowanceTypeBaseUrl/utils/';
  static const String salaryAllowanceTypeFetch =
      '$salaryAllowanceTypeBaseUrl/fetch-all/';
  static String salaryAllowanceTypeDetails(String pk) =>
      '$salaryAllowanceTypeBaseUrl/$pk/details/';
  static const String salaryAllowanceTypeCreate =
      '$salaryAllowanceTypeBaseUrl/create/';
  static String salaryAllowanceTypeUpdate(String pk) =>
      '$salaryAllowanceTypeBaseUrl/$pk/update/';
  static String salaryAllowanceTypeDelete(String pk) =>
      '$salaryAllowanceTypeBaseUrl/$pk/delete/';
  static const String salaryAllowanceTypeModelHistory =
      '$salaryAllowanceTypeBaseUrl/model-history/';
  static String salaryAllowanceTypeHistoryById(String pk) =>
      '$salaryAllowanceTypeBaseUrl/$pk/history/';

  // Salary Deduction Types (`salary-deduction-type`, service_payroll): the same
  // shape as the allowance types above, under `deduction-types`.
  static const String salaryDeductionTypeBaseUrl =
      '/service_payroll/deduction-types';
  static const String salaryDeductionTypeUtils =
      '$salaryDeductionTypeBaseUrl/utils/';
  static const String salaryDeductionTypeFetch =
      '$salaryDeductionTypeBaseUrl/fetch-all/';
  static String salaryDeductionTypeDetails(String pk) =>
      '$salaryDeductionTypeBaseUrl/$pk/details/';
  static const String salaryDeductionTypeCreate =
      '$salaryDeductionTypeBaseUrl/create/';
  static String salaryDeductionTypeUpdate(String pk) =>
      '$salaryDeductionTypeBaseUrl/$pk/update/';
  static String salaryDeductionTypeDelete(String pk) =>
      '$salaryDeductionTypeBaseUrl/$pk/delete/';
  static const String salaryDeductionTypeModelHistory =
      '$salaryDeductionTypeBaseUrl/model-history/';
  static String salaryDeductionTypeHistoryById(String pk) =>
      '$salaryDeductionTypeBaseUrl/$pk/history/';

  // Bonus Types (`bonus-types`, service_payroll): the same shape as the
  // allowance / deduction types above.
  static const String bonusTypeBaseUrl = '/service_payroll/bonus-types';
  static const String bonusTypeUtils = '$bonusTypeBaseUrl/utils/';
  static const String bonusTypeFetch = '$bonusTypeBaseUrl/fetch-all/';
  static String bonusTypeDetails(String pk) => '$bonusTypeBaseUrl/$pk/details/';
  static const String bonusTypeCreate = '$bonusTypeBaseUrl/create/';
  static String bonusTypeUpdate(String pk) => '$bonusTypeBaseUrl/$pk/update/';
  static String bonusTypeDelete(String pk) => '$bonusTypeBaseUrl/$pk/delete/';
  static const String bonusTypeModelHistory =
      '$bonusTypeBaseUrl/model-history/';
  static String bonusTypeHistoryById(String pk) =>
      '$bonusTypeBaseUrl/$pk/history/';

  // Bonus Records (`bonus-records`, service_payroll). Approve / reject / mark
  // as paid are POSTs; `bulk-action/` decides many pending records at once.
  // (The backend also has `bulk/…` upload routes; the app does not use them.)
  static const String bonusRecordBaseUrl = '/service_payroll/bonus-records';
  static const String bonusRecordUtils = '$bonusRecordBaseUrl/utils/';
  static const String bonusRecordFetch = '$bonusRecordBaseUrl/fetch-all/';
  static String bonusRecordDetails(String pk) =>
      '$bonusRecordBaseUrl/$pk/details/';
  static const String bonusRecordCalculateAmount =
      '$bonusRecordBaseUrl/calculate-amount/';
  static const String bonusRecordCreate = '$bonusRecordBaseUrl/create/';
  static String bonusRecordUpdate(String pk) =>
      '$bonusRecordBaseUrl/$pk/update/';
  static String bonusRecordDelete(String pk) =>
      '$bonusRecordBaseUrl/$pk/delete/';
  static String bonusRecordApprove(String pk) =>
      '$bonusRecordBaseUrl/$pk/approve/';
  static String bonusRecordReject(String pk) =>
      '$bonusRecordBaseUrl/$pk/reject/';
  static String bonusRecordMarkAsPaid(String pk) =>
      '$bonusRecordBaseUrl/$pk/mark-as-paid/';
  static const String bonusRecordBulkAction =
      '$bonusRecordBaseUrl/bulk-action/';
  static const String bonusRecordModelHistory =
      '$bonusRecordBaseUrl/model-history/';
  static String bonusRecordHistoryById(String pk) =>
      '$bonusRecordBaseUrl/$pk/history/';

  // Salary Structures (`salary-structures`, service_payroll). Besides the usual
  // CRUD + audit routes: clone, a breakdown / validate per structure, a compare
  // and a company summary (all `analysis`), and the employees assigned to one.
  static const String salaryStructureBaseUrl =
      '/service_payroll/salary-structures';
  static const String salaryStructureUtils = '$salaryStructureBaseUrl/utils/';
  static const String salaryStructureFetch =
      '$salaryStructureBaseUrl/fetch-all/';
  static String salaryStructureDetails(String pk) =>
      '$salaryStructureBaseUrl/$pk/details/';
  static const String salaryStructureCreate = '$salaryStructureBaseUrl/create/';
  static String salaryStructureUpdate(String pk) =>
      '$salaryStructureBaseUrl/$pk/update/';
  static String salaryStructureDelete(String pk) =>
      '$salaryStructureBaseUrl/$pk/delete/';
  static String salaryStructureClone(String pk) =>
      '$salaryStructureBaseUrl/$pk/clone/';
  static String salaryStructureBreakdown(String pk) =>
      '$salaryStructureBaseUrl/$pk/breakdown/';
  static String salaryStructureValidate(String pk) =>
      '$salaryStructureBaseUrl/$pk/validate/';
  static const String salaryStructureCompare =
      '$salaryStructureBaseUrl/compare/';
  static const String salaryStructureSummary =
      '$salaryStructureBaseUrl/summary/';
  static String salaryStructureEmployees(String pk) =>
      '$salaryStructureBaseUrl/$pk/employees/';
  static String salaryStructureAssignEmployees(String pk) =>
      '$salaryStructureBaseUrl/$pk/assign-employees/';
  static String salaryStructureRemoveEmployees(String pk) =>
      '$salaryStructureBaseUrl/$pk/remove-employees/';
  static const String salaryStructureModelHistory =
      '$salaryStructureBaseUrl/model-history/';
  static String salaryStructureHistoryById(String pk) =>
      '$salaryStructureBaseUrl/$pk/history/';

  // Employee Salary Structures (`employee-salary-structures`, service_payroll):
  // which structure each employee is paid on. This is not the `employee/
  // salary-structure/` profile block above (keyed by employee, no list, no
  // delete) — the list / details / delete routes live here.
  static const String employeeSalaryStructureAssignmentBaseUrl =
      '/service_payroll/employee-salary-structures';
  static const String employeeSalaryStructureAssignmentUtils =
      '$employeeSalaryStructureAssignmentBaseUrl/utils/';
  static const String employeeSalaryStructureAssignmentFetch =
      '$employeeSalaryStructureAssignmentBaseUrl/fetch-all/';
  static String employeeSalaryStructureAssignmentDetails(String pk) =>
      '$employeeSalaryStructureAssignmentBaseUrl/$pk/details/';
  static const String employeeSalaryStructureAssignmentCreate =
      '$employeeSalaryStructureAssignmentBaseUrl/create/';
  static String employeeSalaryStructureAssignmentUpdate(String pk) =>
      '$employeeSalaryStructureAssignmentBaseUrl/$pk/update/';
  static String employeeSalaryStructureAssignmentDelete(String pk) =>
      '$employeeSalaryStructureAssignmentBaseUrl/$pk/delete/';
  static const String employeeSalaryStructureAssignmentModelHistory =
      '$employeeSalaryStructureAssignmentBaseUrl/model-history/';
  static String employeeSalaryStructureAssignmentHistoryById(String pk) =>
      '$employeeSalaryStructureAssignmentBaseUrl/$pk/history/';

  // Employee Benefits (`employee-allowances`) and Employee Deductions
  // (`employee-deductions`, service_payroll): the allowances and deductions each
  // employee carries. Both have the same routes (`utils/`, `fetch-all/`,
  // `{pk}/details|update|delete|history/`, `create/`, `bulk-create/`,
  // `model-history/` and the job-based `bulk/…`), so `EmployeePayItemEndpoints`
  // builds them from these bases.
  static const String employeeBenefitBaseUrl =
      '/service_payroll/employee-allowances';
  static const String employeeBenefitModelHistory =
      '$employeeBenefitBaseUrl/model-history/';
  static const String employeeBenefitBulkBaseUrl =
      '$employeeBenefitBaseUrl/bulk';
  static const String employeeDeductionBaseUrl =
      '/service_payroll/employee-deductions';
  static const String employeeDeductionModelHistory =
      '$employeeDeductionBaseUrl/model-history/';
  static const String employeeDeductionBulkBaseUrl =
      '$employeeDeductionBaseUrl/bulk';

  // Employee Hierarchy (`employee-hierarchy`, employee app): who reports to
  // whom. `utils/` always answers the company's locations, departments,
  // designations and employees together (it takes no per-list flag).
  static const String employeeHierarchyBaseUrl =
      '$employeeBaseUrl/employee-hierarchy';
  static const String employeeHierarchyUtils =
      '$employeeHierarchyBaseUrl/utils/';
  static const String employeeHierarchyFetch =
      '$employeeHierarchyBaseUrl/fetch-all/';
  static const String employeeHierarchyCreate =
      '$employeeHierarchyBaseUrl/create/';
  static String employeeHierarchyUpdate(String pk) =>
      '$employeeHierarchyBaseUrl/$pk/update/';
  static String employeeHierarchyDelete(String pk) =>
      '$employeeHierarchyBaseUrl/$pk/delete/';
  static String employeeHierarchyDeactivate(String pk) =>
      '$employeeHierarchyBaseUrl/$pk/deactivate/';
  static const String employeeHierarchyBulkAssign =
      '$employeeHierarchyBaseUrl/bulk-assign/';
  static const String employeeHierarchyReassignManager =
      '$employeeHierarchyBaseUrl/reassign-manager/';
  static const String employeeHierarchyGraph =
      '$employeeHierarchyBaseUrl/graph/';
  static const String employeeHierarchyAnalytics =
      '$employeeHierarchyBaseUrl/analytics/';
  static const String employeeHierarchyIntegrity =
      '$employeeHierarchyBaseUrl/integrity/';
  static const String employeeHierarchyModelHistory =
      '$employeeHierarchyBaseUrl/model-history/';
  static String employeeHierarchyHistoryById(String pk) =>
      '$employeeHierarchyBaseUrl/$pk/history/';

  // Company Salary Appraisal Settings (`company-salary-appraisal-settings`,
  // salary_appraisal). One row per company: the yearly policy %, the day and
  // month it runs, and the employees exempted from it.
  static const String salaryAppraisalSettingBaseUrl =
      '/salary_appraisal/company-salary-appraisal-settings';
  static const String salaryAppraisalSettingUtils =
      '$salaryAppraisalSettingBaseUrl/utils/';
  static const String salaryAppraisalSettingFetch =
      '$salaryAppraisalSettingBaseUrl/fetch/';
  static String salaryAppraisalSettingDetails(String pk) =>
      '$salaryAppraisalSettingBaseUrl/$pk/details/';
  static const String salaryAppraisalSettingCreate =
      '$salaryAppraisalSettingBaseUrl/create/';
  static String salaryAppraisalSettingUpdate(String pk) =>
      '$salaryAppraisalSettingBaseUrl/$pk/update/';
  static String salaryAppraisalSettingDelete(String pk) =>
      '$salaryAppraisalSettingBaseUrl/$pk/delete/';
  static const String salaryAppraisalSettingModelHistory =
      '$salaryAppraisalSettingBaseUrl/model-history/';
  static String salaryAppraisalSettingHistoryById(String pk) =>
      '$salaryAppraisalSettingBaseUrl/$pk/history/';

  // Employee Salary Increment Management (`employee-salary-increment-
  // management`, HR) and My Salary Increment Requests (`employee-salary-
  // increment-request`, self service). The same operations under two base URLs;
  // only HR's has the audit routes.
  static const String salaryIncrementManagementBaseUrl =
      '/salary_appraisal/salary-increment-management';
  static const String salaryIncrementManagementUtils =
      '$salaryIncrementManagementBaseUrl/utils/';
  static const String salaryIncrementManagementCurrentSalary =
      '$salaryIncrementManagementBaseUrl/current-salary/';
  static const String salaryIncrementManagementFetch =
      '$salaryIncrementManagementBaseUrl/fetch/';
  static String salaryIncrementManagementDetails(String pk) =>
      '$salaryIncrementManagementBaseUrl/$pk/details/';
  static const String salaryIncrementManagementCreate =
      '$salaryIncrementManagementBaseUrl/create/';
  static String salaryIncrementManagementUpdate(String pk) =>
      '$salaryIncrementManagementBaseUrl/$pk/update/';
  static String salaryIncrementManagementCancel(String pk) =>
      '$salaryIncrementManagementBaseUrl/$pk/cancel/';
  static String salaryIncrementManagementSubmit(String pk) =>
      '$salaryIncrementManagementBaseUrl/$pk/submit/';
  static const String salaryIncrementManagementModelHistory =
      '$salaryIncrementManagementBaseUrl/model-history/';
  static String salaryIncrementManagementHistoryById(String pk) =>
      '$salaryIncrementManagementBaseUrl/$pk/history/';

  static const String mySalaryIncrementBaseUrl =
      '/salary_appraisal/salary-appraisal';
  static const String mySalaryIncrementUtils =
      '$mySalaryIncrementBaseUrl/utils/';
  static const String mySalaryIncrementCurrentSalary =
      '$mySalaryIncrementBaseUrl/current-salary/';
  static const String mySalaryIncrementFetch =
      '$mySalaryIncrementBaseUrl/fetch/';
  static String mySalaryIncrementDetails(String pk) =>
      '$mySalaryIncrementBaseUrl/$pk/details/';
  static const String mySalaryIncrementCreate =
      '$mySalaryIncrementBaseUrl/create/';
  static String mySalaryIncrementUpdate(String pk) =>
      '$mySalaryIncrementBaseUrl/$pk/update/';
  static String mySalaryIncrementCancel(String pk) =>
      '$mySalaryIncrementBaseUrl/$pk/cancel/';
  static String mySalaryIncrementSubmit(String pk) =>
      '$mySalaryIncrementBaseUrl/$pk/submit/';

  // Employee Promotion and Appraisals (`hr-salary-appraisal`): the
  // appraisals HR raises directly. Its PDF / Excel report belongs to the same
  // permission feature and lists the salary change history.
  static const String hrSalaryAppraisalBaseUrl =
      '/salary_appraisal/hr-salary-appraisal';
  static const String hrSalaryAppraisalUtils =
      '$hrSalaryAppraisalBaseUrl/utils/';
  static const String hrSalaryAppraisalCurrentSalary =
      '$hrSalaryAppraisalBaseUrl/current-salary/';
  static const String hrSalaryAppraisalFetch =
      '$hrSalaryAppraisalBaseUrl/fetch/';
  static String hrSalaryAppraisalDetails(String pk) =>
      '$hrSalaryAppraisalBaseUrl/$pk/details/';
  static const String hrSalaryAppraisalCreate =
      '$hrSalaryAppraisalBaseUrl/create/';
  static String hrSalaryAppraisalUpdate(String pk) =>
      '$hrSalaryAppraisalBaseUrl/$pk/update/';
  static String hrSalaryAppraisalDelete(String pk) =>
      '$hrSalaryAppraisalBaseUrl/$pk/delete/';
  static String hrSalaryAppraisalSubmit(String pk) =>
      '$hrSalaryAppraisalBaseUrl/$pk/submit/';
  static const String hrSalaryAppraisalModelHistory =
      '$hrSalaryAppraisalBaseUrl/model-history/';
  static String hrSalaryAppraisalHistoryById(String pk) =>
      '$hrSalaryAppraisalBaseUrl/$pk/history/';
  static const String salaryAppraisalReportPdf =
      '/salary_appraisal/generate-report/export-pdf/';
  static const String salaryAppraisalReportExcel =
      '/salary_appraisal/generate-report/export-excel/';

  // Automated Salary Appraisals (`auto-created-appraisals`): the appraisals
  // the yearly policy creates, which HR approves or rejects.
  static const String autoSalaryAppraisalBaseUrl =
      '/salary_appraisal/company-salary-appraisal';
  static const String autoSalaryAppraisalUtils =
      '$autoSalaryAppraisalBaseUrl/utils/';
  static const String autoSalaryAppraisalFetch =
      '$autoSalaryAppraisalBaseUrl/fetch/';
  static String autoSalaryAppraisalDetails(String pk) =>
      '$autoSalaryAppraisalBaseUrl/$pk/details/';
  static String autoSalaryAppraisalApprove(String pk) =>
      '$autoSalaryAppraisalBaseUrl/$pk/approve/';
  static String autoSalaryAppraisalReject(String pk) =>
      '$autoSalaryAppraisalBaseUrl/$pk/reject/';
  static String autoSalaryAppraisalDelete(String pk) =>
      '$autoSalaryAppraisalBaseUrl/$pk/delete/';
  static const String autoSalaryAppraisalModelHistory =
      '$autoSalaryAppraisalBaseUrl/model-history/';
  static String autoSalaryAppraisalHistoryById(String pk) =>
      '$autoSalaryAppraisalBaseUrl/$pk/history/';

  // Salary Advance Management Endpoints (service_payroll backend — distinct
  // from the salary_advances/* block above, which belongs to the older
  // settings/signatory/approval placeholders).
  static const String salaryAdvanceManagementBaseUrl =
      '/service_payroll/salary-advances';
  static const String salaryAdvanceManagementUtils =
      '$salaryAdvanceManagementBaseUrl/utils/';
  static const String salaryAdvanceManagementFetch =
      '$salaryAdvanceManagementBaseUrl/fetch-all/';
  static const String salaryAdvanceManagementCreate =
      '$salaryAdvanceManagementBaseUrl/create/';
  static String salaryAdvanceManagementDelete(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/delete/';
  static const String salaryAdvanceManagementModelHistory =
      '$salaryAdvanceManagementBaseUrl/history/';
  static String salaryAdvanceManagementHistoryById(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/history/';
  static const String salaryAdvanceManagementOverview =
      '$salaryAdvanceManagementBaseUrl/dashboard/company-summary/';
  static const String salaryAdvanceManagementErpBankAccounts =
      '$salaryAdvanceManagementBaseUrl/erp-bank-accounts/';
  static const String salaryAdvanceManagementErpCashAccounts =
      '$salaryAdvanceManagementBaseUrl/erp-cash-accounts/';
  static const String salaryAdvanceManagementErpChequeBooks =
      '$salaryAdvanceManagementBaseUrl/erp-cheque-books/';
  static const String salaryAdvanceManagementErpChequeLeaves =
      '$salaryAdvanceManagementBaseUrl/erp-cheque-leaves/';
  static const String salaryAdvanceManagementDisburseBatch =
      '$salaryAdvanceManagementBaseUrl/disburse-batch/';
  // The basic-salary / projected-net-pay caps for an employee against a pay
  // period (`?employee=&recovery_start_period=`, plus `exclude_advance` when
  // editing and `loan_adjustments` as JSON). Replaced the removed
  // `importable-emergency-records/`.
  static const String salaryAdvanceManagementAdvanceHeadroom =
      '$salaryAdvanceManagementBaseUrl/advance-headroom/';
  static const String salaryAdvanceManagementCompanyStatistics =
      '$salaryAdvanceManagementBaseUrl/company-statistics/';
  static const String salaryAdvanceManagementEmployeeStatistics =
      '$salaryAdvanceManagementBaseUrl/employee-statistics/';
  static String salaryAdvanceManagementDetails(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/fetch-advance/';
  // `update` is PUT-only on the backend (a partial update; PATCH is a 405).
  static String salaryAdvanceManagementUpdate(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/update/';
  static String salaryAdvanceManagementSubmit(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/submit/';
  static String salaryAdvanceManagementDisbursements(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/disbursements/';
  static String salaryAdvanceManagementDisburse(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/disburse/';
  // Pays what is left of an advance as part of its period's approved salary.
  static String salaryAdvanceManagementConvertToSalaryPayment(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/convert-to-salary-payment/';
  // `pk` is the AdvanceDisbursement id, not the salary advance's.
  static String salaryAdvanceManagementVoidDisbursement(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/void-disbursement/';
  // The management route; `.../employee/$pk/application/pdf/` is the employee
  // self-service one and needs a different permission.
  static String salaryAdvanceManagementApplicationPdf(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/application/pdf/';
  static String salaryAdvanceManagementApplicationTemplates(String pk) =>
      '$salaryAdvanceManagementBaseUrl/$pk/application/templates/';
  static String salaryAdvanceManagementStatementPdf(String pk) =>
      '$salaryAdvanceManagementBaseUrl/reports/$pk/advance-detail/';

  // My Advances (the signed-in employee's own advances). The `employee/` routes
  // answer to the `my-advances` permission; the management routes above do not.
  static const String myAdvanceBaseUrl =
      '$salaryAdvanceManagementBaseUrl/employee';
  static const String myAdvanceUtils =
      '$myAdvanceBaseUrl/fetch-employee-utils/';
  static const String myAdvancePortfolio = '$myAdvanceBaseUrl/my-portfolio/';
  // How much the caller may advance against a pay period (`?recovery_start_period=`,
  // plus `exclude_advance` when editing). The management twin also takes the
  // employee and HR's loan installment choices; this one takes neither.
  static const String myAdvanceHeadroom = '$myAdvanceBaseUrl/advance-headroom/';
  static const String myAdvanceCreate = '$myAdvanceBaseUrl/create/';
  static String myAdvanceDetails(String pk) =>
      '$myAdvanceBaseUrl/$pk/fetch_advance/';
  // PUT-only, like the management update.
  static String myAdvanceUpdate(String pk) => '$myAdvanceBaseUrl/$pk/update/';
  static String myAdvanceDelete(String pk) => '$myAdvanceBaseUrl/$pk/delete/';
  static String myAdvanceSubmit(String pk) => '$myAdvanceBaseUrl/$pk/submit/';
  static String myAdvanceApplicationPdf(String pk) =>
      '$myAdvanceBaseUrl/$pk/application/pdf/';
  static String myAdvanceApplicationTemplates(String pk) =>
      '$myAdvanceBaseUrl/$pk/application/templates/';

  // Salary Advance Reports
  static const String salaryAdvanceReportsBaseUrl =
      '$salaryAdvanceManagementBaseUrl/reports';
  static const String salaryAdvanceReportsCatalogue =
      '$salaryAdvanceReportsBaseUrl/catalogue/list/';
  static const String salaryAdvanceReportsUtils =
      '$salaryAdvanceReportsBaseUrl/catalogue/utils/';
  static String salaryAdvanceReportPreview(String slug) =>
      '$salaryAdvanceReportsBaseUrl/$slug/preview/';
  static String salaryAdvanceReportPdf(String slug) =>
      '$salaryAdvanceReportsBaseUrl/$slug/pdf/';
  static String salaryAdvanceReportExcel(String slug) =>
      '$salaryAdvanceReportsBaseUrl/$slug/excel/';

  // My Early Payouts (self-service payroll payment collection)
  static const String myEarlyPayoutBaseUrl =
      '/service_payroll/my-payroll-payment-collection';
  static const String myEarlyPayoutUtils = '$myEarlyPayoutBaseUrl/utils/';
  static const String myEarlyPayoutFetch = '$myEarlyPayoutBaseUrl/fetch-all/';
  static String myEarlyPayoutDetail(String pk) =>
      '$myEarlyPayoutBaseUrl/$pk/fetch/';
  static const String myEarlyPayoutCreate = '$myEarlyPayoutBaseUrl/create/';
  static String myEarlyPayoutUpdate(String pk) =>
      '$myEarlyPayoutBaseUrl/$pk/update/';
  static String myEarlyPayoutSubmit(String pk) =>
      '$myEarlyPayoutBaseUrl/$pk/submit/';
  static String myEarlyPayoutDelete(String pk) =>
      '$myEarlyPayoutBaseUrl/$pk/delete/';
  static String myEarlyPayoutApplicationPdf(String pk) =>
      '$myEarlyPayoutBaseUrl/$pk/application/pdf/';

  // Employee Early Payouts (HR counterpart of My Early Payouts)
  static const String employeeEarlyPayoutBaseUrl =
      '/service_payroll/payroll-payment-collection';
  static const String employeeEarlyPayoutUtils =
      '$employeeEarlyPayoutBaseUrl/utils/';
  static const String employeeEarlyPayoutFetch =
      '$employeeEarlyPayoutBaseUrl/fetch-all/';
  static String employeeEarlyPayoutDetail(String pk) =>
      '$employeeEarlyPayoutBaseUrl/$pk/fetch/';
  static const String employeeEarlyPayoutCreate =
      '$employeeEarlyPayoutBaseUrl/create/';
  static String employeeEarlyPayoutUpdate(String pk) =>
      '$employeeEarlyPayoutBaseUrl/$pk/update/';
  static String employeeEarlyPayoutSubmit(String pk) =>
      '$employeeEarlyPayoutBaseUrl/$pk/submit/';
  static String employeeEarlyPayoutDelete(String pk) =>
      '$employeeEarlyPayoutBaseUrl/$pk/delete/';
  static String employeeEarlyPayoutApplicationPdf(String pk) =>
      '$employeeEarlyPayoutBaseUrl/$pk/application/pdf/';
  static String employeeEarlyPayoutMarkAsPaid(String pk) =>
      '$employeeEarlyPayoutBaseUrl/$pk/mark-as-paid/';
  static const String employeeEarlyPayoutModelHistory =
      '$employeeEarlyPayoutBaseUrl/model-history/';
  static String employeeEarlyPayoutHistoryById(String pk) =>
      '$employeeEarlyPayoutBaseUrl/$pk/history/';

  // Emergency Advance & Early Payouts (a request is recorded first, then
  // resolved through payroll disbursement or a salary advance)
  static const String emergencyAdvancePayoutBaseUrl =
      '/service_payroll/emergency-advance-payouts';
  static const String emergencyAdvancePayoutUtils =
      '$emergencyAdvancePayoutBaseUrl/utils/';
  static const String emergencyAdvancePayoutEmployeeContext =
      '$emergencyAdvancePayoutBaseUrl/employee-context/';
  static const String emergencyAdvancePayoutCreationState =
      '$emergencyAdvancePayoutBaseUrl/creation-state/';
  static const String emergencyAdvancePayoutFetch =
      '$emergencyAdvancePayoutBaseUrl/fetch-all/';
  static const String emergencyAdvancePayoutSummary =
      '$emergencyAdvancePayoutBaseUrl/summary/';
  static String emergencyAdvancePayoutDetail(String pk) =>
      '$emergencyAdvancePayoutBaseUrl/$pk/fetch/';
  static const String emergencyAdvancePayoutCreate =
      '$emergencyAdvancePayoutBaseUrl/create/';
  // Several employees and pay periods at once; `?preview=true` checks without saving.
  static const String emergencyAdvancePayoutBulkCreate =
      '$emergencyAdvancePayoutBaseUrl/bulk-create/';
  static String emergencyAdvancePayoutResolvePayroll(String pk) =>
      '$emergencyAdvancePayoutBaseUrl/$pk/resolve/payroll/';
  static String emergencyAdvancePayoutResolveAdvance(String pk) =>
      '$emergencyAdvancePayoutBaseUrl/$pk/resolve/advance/';
  // Resolving several records from the list: their live state, then one of the
  // two bulk steps (disbursing goes through the advances' own batch route).
  static const String emergencyAdvancePayoutBulkResolution =
      '$emergencyAdvancePayoutBaseUrl/bulk-resolution/';
  static const String emergencyAdvancePayoutBulkResolvePayroll =
      '$emergencyAdvancePayoutBaseUrl/bulk-resolve/payroll/';
  static const String emergencyAdvancePayoutBulkResolveAdvance =
      '$emergencyAdvancePayoutBaseUrl/bulk-resolve/advance/';
  // PATCH and PUT are routed to the same partial update.
  static String emergencyAdvancePayoutUpdate(String pk) =>
      '$emergencyAdvancePayoutBaseUrl/$pk/update/';
  static String emergencyAdvancePayoutDelete(String pk) =>
      '$emergencyAdvancePayoutBaseUrl/$pk/delete/';
  static const String emergencyAdvancePayoutModelHistory =
      '$emergencyAdvancePayoutBaseUrl/model-history/';
  static String emergencyAdvancePayoutHistoryById(String pk) =>
      '$emergencyAdvancePayoutBaseUrl/$pk/history/';

  // My Investment Requests (self-service investment declarations)
  static const String myInvestmentBaseUrl =
      '$employeeBaseUrl/employee/employee-investment-requests';
  static const String myInvestmentUtils = '$myInvestmentBaseUrl/utils/';
  static const String myInvestmentFetch = '$myInvestmentBaseUrl/fetch/';
  static String myInvestmentDetail(String pk) =>
      '$myInvestmentBaseUrl/$pk/details/';
  static const String myInvestmentCreate = '$myInvestmentBaseUrl/create/';
  static String myInvestmentUpdate(String pk) =>
      '$myInvestmentBaseUrl/$pk/update/';
  static String myInvestmentCancel(String pk) =>
      '$myInvestmentBaseUrl/$pk/cancel/';
  static String myInvestmentSubmit(String pk) =>
      '$myInvestmentBaseUrl/$pk/submit/';

  // Employee Investment Management (HR counterpart of My Investment Requests)
  static const String employeeInvestmentBaseUrl =
      '$employeeBaseUrl/employee/employee-investment-management';
  static const String employeeInvestmentUtils =
      '$employeeInvestmentBaseUrl/utils/';
  static const String employeeInvestmentFetch =
      '$employeeInvestmentBaseUrl/fetch/';
  static String employeeInvestmentDetail(String pk) =>
      '$employeeInvestmentBaseUrl/$pk/details/';
  static const String employeeInvestmentCreate =
      '$employeeInvestmentBaseUrl/create/';
  static String employeeInvestmentUpdate(String pk) =>
      '$employeeInvestmentBaseUrl/$pk/update/';
  static String employeeInvestmentCancel(String pk) =>
      '$employeeInvestmentBaseUrl/$pk/cancel/';
  static String employeeInvestmentSubmit(String pk) =>
      '$employeeInvestmentBaseUrl/$pk/submit/';
  static const String employeeInvestmentModelHistory =
      '$employeeInvestmentBaseUrl/model-history/';
  static String employeeInvestmentHistoryById(String pk) =>
      '$employeeInvestmentBaseUrl/$pk/history/';

  // Loan Management
  static const String loanBaseUrl = '/service_payroll/loan';
  static const String loanManagementUtils = '$loanBaseUrl/utils/';
  static const String loanManagementFetch = '$loanBaseUrl/fetch/';
  static const String loanManagementCreate = '$loanBaseUrl/create/';
  static const String loanManagementModelHistory =
      '$loanBaseUrl/model-history/';
  static const String loanManagementOverview =
      '$loanBaseUrl/dashboard/company-summary/';
  static const String loanManagementCompanyStatistics =
      '$loanBaseUrl/company-statistics/';
  static const String loanManagementEmployeeStatistics =
      '$loanBaseUrl/employee-statistics/';
  // Suggested first repayment date for an employee and loan type
  // (`?employee_id=&loan_type=`); the self-service twin takes no employee.
  static const String loanManagementSuggestiveRecovery =
      '$loanBaseUrl/suggestive-recovery/';
  static const String loanManagementDisburseBatch =
      '$loanBaseUrl/disburse-batch/';
  static const String loanManagementErpBankAccounts =
      '$loanBaseUrl/erp-bank-accounts/';
  static const String loanManagementErpCashAccounts =
      '$loanBaseUrl/erp-cash-accounts/';
  static const String loanManagementErpChequeBooks =
      '$loanBaseUrl/erp-cheque-books/';
  static const String loanManagementErpChequeLeaves =
      '$loanBaseUrl/erp-cheque-leaves/';
  static String loanManagementDetails(String pk) => '$loanBaseUrl/$pk/detail/';
  static String loanManagementInstallmentSchedule(String pk) =>
      '$loanBaseUrl/$pk/installment-schedule/';
  // `update` is PATCH here, unlike salary advances (PUT).
  static String loanManagementUpdate(String pk) => '$loanBaseUrl/$pk/update/';
  static String loanManagementDelete(String pk) => '$loanBaseUrl/$pk/delete/';
  static String loanManagementSubmit(String pk) => '$loanBaseUrl/$pk/submit/';
  static String loanManagementHistoryById(String pk) =>
      '$loanBaseUrl/$pk/history/';
  static String loanManagementDisbursements(String pk) =>
      '$loanBaseUrl/$pk/disbursements/';
  static String loanManagementDisburse(String pk) =>
      '$loanBaseUrl/$pk/disburse/';
  // `pk` is the LoanDisbursement id, not the loan's.
  static String loanManagementVoidDisbursement(String pk) =>
      '$loanBaseUrl/$pk/void-disbursement/';
  static String loanManagementApplicationPdf(String pk) =>
      '$loanBaseUrl/$pk/application/pdf/';
  static String loanManagementApplicationTemplates(String pk) =>
      '$loanBaseUrl/$pk/application/templates/';
  // The Loan Statement, under `loan-management → export`.
  static String loanManagementStatementPdf(String pk) =>
      '$loanBaseUrl/reports/$pk/loan-detail/';

  // Loan Calculator (`loan-calculator → calculate`). Four POSTs; nothing is
  // saved. It sits beside `loan/`, not under it. Its lookups (companies,
  // employees, loan types, settleable loans) are its own flag-based `utils/`
  // (`loan-calculator → view`), no longer Loan Management's.
  static const String loanCalculatorBaseUrl = '/service_payroll/calculator';
  static const String loanCalculatorUtils = '$loanCalculatorBaseUrl/utils/';
  static const String loanCalculatorInstallment =
      '$loanCalculatorBaseUrl/calculate-installment/';
  static const String loanCalculatorSchedule =
      '$loanCalculatorBaseUrl/generate-schedule/';
  static const String loanCalculatorEligibility =
      '$loanCalculatorBaseUrl/check-eligibility/';
  static String loanCalculatorEarlySettlement(String loanId) =>
      '$loanCalculatorBaseUrl/$loanId/early-settlement/';

  // Loan Types (`loan-types`, a sibling of `loan/`). The old `fetch-loan-type/`
  // and `fetch-by-company/` routes are gone; `fetch-all/` is also readable with
  // `loan-calculator` or `loan-reports → view`.
  static const String loanTypeBaseUrl = '/service_payroll/loan-types';
  static const String loanTypeUtils = '$loanTypeBaseUrl/utils/';
  static const String loanTypeFetch = '$loanTypeBaseUrl/fetch-all/';
  static String loanTypeDetails(String pk) => '$loanTypeBaseUrl/$pk/details/';
  static const String loanTypeCreate = '$loanTypeBaseUrl/create/';
  static String loanTypeUpdate(String pk) => '$loanTypeBaseUrl/$pk/update/';
  static String loanTypeDelete(String pk) => '$loanTypeBaseUrl/$pk/delete/';
  static const String loanTypeModelHistory = '$loanTypeBaseUrl/model-history/';
  static String loanTypeHistoryById(String pk) =>
      '$loanTypeBaseUrl/$pk/history/';

  // My Loans (the signed-in employee's own loans). The `employee/` routes
  // answer to `my-loans` (or `employee-loan-request`); the management routes
  // above do not.
  static const String myLoanBaseUrl = '$loanBaseUrl/employee';
  static const String myLoanUtils = '$myLoanBaseUrl/utils/';
  static const String myLoanPortfolio = '$myLoanBaseUrl/my-portfolio/';
  static const String myLoanSuggestiveRecovery =
      '$myLoanBaseUrl/suggestive-recovery/';
  static const String myLoanCreate = '$myLoanBaseUrl/create/';
  static String myLoanDetails(String pk) => '$myLoanBaseUrl/$pk/details/';
  static String myLoanInstallmentSchedule(String pk) =>
      '$myLoanBaseUrl/$pk/installment-schedule/';
  static String myLoanUpdate(String pk) => '$myLoanBaseUrl/$pk/update/';
  static String myLoanDelete(String pk) => '$myLoanBaseUrl/$pk/delete/';
  static String myLoanSubmit(String pk) => '$myLoanBaseUrl/$pk/submit/';
  static String myLoanApplicationPdf(String pk) =>
      '$myLoanBaseUrl/$pk/application/pdf/';
  static String myLoanApplicationTemplates(String pk) =>
      '$myLoanBaseUrl/$pk/application/templates/';

  // Loan settlements: a loan paid back outside payroll. The employee's own
  // answer to `my-loans`; the management routes to `loan-repayments`.
  static const String myLoanSettlementsBaseUrl = '$myLoanBaseUrl/settlements';
  static const String myLoanSettlementsFetchAll =
      '$myLoanSettlementsBaseUrl/fetch-all/';
  static const String myLoanSettlementQuote =
      '$myLoanSettlementsBaseUrl/quote/';
  static const String myLoanSettlementCreate =
      '$myLoanSettlementsBaseUrl/create/';
  static String myLoanSettlementDetails(String pk) =>
      '$myLoanSettlementsBaseUrl/$pk/details/';
  static String myLoanSettlementUpdate(String pk) =>
      '$myLoanSettlementsBaseUrl/$pk/update/';
  static String myLoanSettlementDelete(String pk) =>
      '$myLoanSettlementsBaseUrl/$pk/delete/';
  static String myLoanSettlementSubmit(String pk) =>
      '$myLoanSettlementsBaseUrl/$pk/submit/';
  static String myLoanSettlementCancel(String pk) =>
      '$myLoanSettlementsBaseUrl/$pk/cancel/';
  static String myLoanSettlementAttachments(String pk) =>
      '$myLoanSettlementsBaseUrl/$pk/attachments/';
  static String myLoanSettlementAttachment(String pk, String attachmentId) =>
      '$myLoanSettlementsBaseUrl/$pk/attachments/$attachmentId/';

  static const String loanSettlementsBaseUrl =
      '/service_payroll/loan-settlements';
  static String loanSettlementDetails(String pk) =>
      '$loanSettlementsBaseUrl/$pk/details/';
  static String loanSettlementAttachment(String pk, String attachmentId) =>
      '$loanSettlementsBaseUrl/$pk/attachments/$attachmentId/';

  // Loan Reports
  static const String loanReportsBaseUrl = '$loanBaseUrl/reports';
  static const String loanReportsCatalogue =
      '$loanReportsBaseUrl/catalogue/list/';
  static const String loanReportsUtils = '$loanReportsBaseUrl/catalogue/utils/';
  static String loanReportPreview(String slug) =>
      '$loanReportsBaseUrl/$slug/preview/';
  static String loanReportPdf(String slug) => '$loanReportsBaseUrl/$slug/pdf/';
  static String loanReportExcel(String slug) =>
      '$loanReportsBaseUrl/$slug/excel/';

  // Application templates and the per-company settings that sit beside them
  // (Loan, Salary Advance and Early Payout settings — one backend each, one
  // shape). The `salaryAdvanceSettings*` constants further up belong to the
  // older placeholder block and are not these.
  static const String applicationTemplatesBaseUrl =
      '/service_payroll/application-templates';
  static const String applicationTemplates = '$applicationTemplatesBaseUrl/';
  static const String applicationTemplatePlaceholders =
      '$applicationTemplatesBaseUrl/placeholders/';
  static const String applicationTemplatePreviewDraft =
      '$applicationTemplatesBaseUrl/preview/';
  static String applicationTemplateDetail(int id) =>
      '$applicationTemplatesBaseUrl/$id/';
  static String applicationTemplateSetDefault(int id) =>
      '$applicationTemplatesBaseUrl/$id/set-default/';
  static String applicationTemplateDuplicate(int id) =>
      '$applicationTemplatesBaseUrl/$id/duplicate/';
  static String applicationTemplatePreviewPdf(int id) =>
      '$applicationTemplatesBaseUrl/$id/preview/pdf/';

  static const String loanSettingsBaseUrl = '/service_payroll/loan/settings';
  static const String advanceSettingsBaseUrl =
      '/service_payroll/salary-advances/settings';
  static const String earlyPayoutSettingsBaseUrl =
      '/service_payroll/payroll-payment-collection/settings';

  // The six routes every module's settings share, off its own base URL.
  static String moduleSettingsUtils(String base) => '$base/utils/';
  static String moduleSettingsFetch(String base) => '$base/';
  static String moduleSettingsCreate(String base) => '$base/create/';
  static String moduleSettingsUpdate(String base, int id) =>
      '$base/$id/update/';
  static String moduleSettingsDelete(String base, int id) =>
      '$base/$id/delete/';
  static String moduleSettingsModelHistory(String base) =>
      '$base/model-history/';

  // Accounting Endpoints
  static const String accountingBaseUrl = '/accounting';
  static const String accountingUtilsBaseUrl =
      '$accountingBaseUrl/accounting-utils';
  // Chart of Accounts (lazy tree: one level per call)
  static const String accountingAccountBaseUrl = '$accountingBaseUrl/account';
  static const String accountingAccountGetAccounts =
      '$accountingAccountBaseUrl/get-accounts/';
  static const String accountingAccountSearchAccounts =
      '$accountingAccountBaseUrl/search-accounts/';

  /// [format] is `pdf`, `excel` or `json`.
  static String accountingAccountExport(String format) =>
      '$accountingAccountBaseUrl/export/$format/';
  static const String accountingAccountUtils =
      '$accountingUtilsBaseUrl/account/utils/';
  // Accounting Configuration
  static const String accountingConfigurationBaseUrl =
      '$accountingBaseUrl/configuration';
  static const String accountingConfigurationUtils =
      '$accountingUtilsBaseUrl/accounting-configuration/utils/';
  static const String accountingConfigurationGetConfigs =
      '$accountingConfigurationBaseUrl/get-configs/';
  static String accountingConfigurationGetConfig(String pk) =>
      '$accountingConfigurationBaseUrl/$pk/get-config/';
  static const String accountingConfigurationCreateConfig =
      '$accountingConfigurationBaseUrl/create-config/';
  static String accountingConfigurationUpdateConfig(String pk) =>
      '$accountingConfigurationBaseUrl/update-config/$pk/';
  static String accountingConfigurationDeleteConfig(String pk) =>
      '$accountingConfigurationBaseUrl/$pk/delete-config/';
  static const String accountingConfigurationHistory =
      '$accountingConfigurationBaseUrl/get-company-accounting-configuration-model-history/';

  // Accounting Currencies
  static const String accountingCurrenciesBaseUrl =
      '$accountingBaseUrl/currencies';
  static const String accountingCurrenciesCreate =
      '$accountingCurrenciesBaseUrl/create-currency/';
  static String accountingCurrenciesUpdate(String pk) =>
      '$accountingCurrenciesBaseUrl/update-currency/$pk/';
  static String accountingCurrenciesDelete(String pk) =>
      '$accountingCurrenciesBaseUrl/delete-currency/$pk/';
  static const String accountingCurrenciesHistory =
      '$accountingCurrenciesBaseUrl/get-currency-model-history/';
  static String accountingCurrenciesHistoryById(String pk) =>
      '$accountingCurrenciesBaseUrl/get-currency-history/$pk/';

  // Accounting FxRates
  static const String accountingFxRatesBaseUrl = '$accountingBaseUrl/fx-rate';
  static const String accountingFxRatesFetchAll =
      '$accountingFxRatesBaseUrl/get-fxrates/';
  static String accountingFxRatesFetch(String pk) =>
      '$accountingFxRatesBaseUrl/$pk/get-fxrate/';
  static const String accountingFxRatesCreate =
      '$accountingFxRatesBaseUrl/create-fxrate/';
  static String accountingFxRatesUpdate(String pk) =>
      '$accountingFxRatesBaseUrl/update-fxrate/$pk/';
  static String accountingFxRatesDelete(String pk) =>
      '$accountingFxRatesBaseUrl/$pk/delete-fxrate/';
  static const String accountingFxRatesHistory =
      '$accountingFxRatesBaseUrl/get-fxrate-model-history/';
  static String accountingFxRatesHistoryById(String pk) =>
      '$accountingFxRatesBaseUrl/$pk/get-fxrate-history/';

  // Accounting Fiscal Year
  static const String accountingFiscalYearBaseUrl =
      '$accountingBaseUrl/fiscal-year';
  static const String accountingFiscalYearFetchAll =
      accountingFiscalYearBaseUrl;
  static const String accountingFiscalYearCreate =
      '$accountingFiscalYearBaseUrl/create-fiscal-year/';
  static String accountingFiscalYearUpdate(String pk) =>
      '$accountingFiscalYearBaseUrl/update-fiscal-year/$pk/';
  static String accountingFiscalYearDelete(String pk) =>
      '$accountingFiscalYearBaseUrl/delete-fiscal-year/$pk/';
  static const String accountingFiscalYearHistory =
      '$accountingFiscalYearBaseUrl/get-fiscal-year-model-history/';
  static String accountingFiscalYearHistoryById(String pk) =>
      '$accountingFiscalYearBaseUrl/get-fiscal-year-history/$pk/';

  // Accounting Fiscal Period
  static const String accountingFiscalPeriodBaseUrl =
      '$accountingBaseUrl/fiscal-period';
  static const String accountingFiscalPeriodFetchAll =
      accountingFiscalPeriodBaseUrl;
  static const String accountingFiscalPeriodCreate =
      '$accountingFiscalPeriodBaseUrl/create-fiscal-period/';
  static String accountingFiscalPeriodUpdate(String pk) =>
      '$accountingFiscalPeriodBaseUrl/update-fiscal-period/$pk/';
  static String accountingFiscalPeriodDelete(String pk) =>
      '$accountingFiscalPeriodBaseUrl/delete-fiscal-period/$pk/';
  static const String accountingFiscalPeriodHistory =
      '$accountingFiscalPeriodBaseUrl/get-fiscal-period-model-history/';
  static String accountingFiscalPeriodHistoryById(String pk) =>
      '$accountingFiscalPeriodBaseUrl/get-fiscal-period-history/$pk/';

  // Accounting Journal
  static const String accountingJournalTypeBaseUrl =
      '$accountingBaseUrl/journal';
  static const String accountingJournalEntriesBaseUrl =
      '$accountingBaseUrl/journal-entry';
  static const String accountingJournalEntriesUtils =
      '$accountingUtilsBaseUrl/journal-entries/utils/';
  static const String accountingJournalEntriesVoucherLinesUtils =
      '$accountingUtilsBaseUrl/journal-lines/utils/';
  // Accounting Journal Type
  static const String accountingJournalTypeFetch =
      '$accountingJournalTypeBaseUrl/fetch-journals/';
  static const String accountingJournalTypeCreate =
      '$accountingJournalTypeBaseUrl/create-journal/';
  static String accountingJournalTypeUpdate(String pk) =>
      '$accountingJournalTypeBaseUrl/$pk/update-journal/';
  static String accountingJournalTypeDelete(String pk) =>
      '$accountingJournalTypeBaseUrl/$pk/delete-journal/';
  static const String accountingJournalTypeHistory =
      '$accountingJournalTypeBaseUrl/get-journal-model-history/';
  static String accountingJournalTypeHistoryById(String pk) =>
      '$accountingJournalTypeBaseUrl/$pk/get-journal-history/';
  // Accounting Journal Entries
  static const String accountingJournalEntriesFetch =
      '$accountingJournalEntriesBaseUrl/fetch-journal-entries/';
  static String accountingJournalEntriesFetchById(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/fetch-journal-entry/';
  static const String accountingJournalEntriesCreate =
      '$accountingJournalEntriesBaseUrl/create-journal-entry/';
  static String accountingJournalEntriesUpdate(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/update-journal-entry/';
  static String accountingJournalEntriesArchive(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/archive-journal-entry/';
  static String accountingJournalEntriesReverse(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/reverse-journal-entry/';
  static String accountingJournalEntriesSubmit(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/submit-journal-entry/';
  static String accountingJournalEntriesResubmit(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/resubmit-journal-entry/';
  static String accountingJournalEntriesCanResubmit(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/can-resubmit-journal-entry/';

  static const String accountingJournalEntryLinesCreate =
      '$accountingJournalEntriesBaseUrl/add-journal-line/';
  static String accountingJournalEntryLinesUpdate(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/update-journal-line/';
  static String accountingJournalEntryLinesDelete(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/delete-journal-line/';
  static const String accountingJournalEntriesHistory =
      '$accountingJournalEntriesBaseUrl/fetch-journal-entry-model-history/';
  static String accountingJournalEntriesHistoryById(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/fetch-journal-entry-history/';
  static String accountingJournalEntriesExport(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/export-journal-entry/';
  // The voucher as an Excel workbook (voucher-management `excel_export`).
  static String accountingJournalEntriesExcelExport(String pk) =>
      '$accountingJournalEntriesBaseUrl/$pk/excel-export-journal-entry/';

  // Project Management Endpoints
  static const String projectManagementBaseUrl = '/project-management';
  static const String projectManagementUtilsBaseUrl =
      '$projectManagementBaseUrl/project-management-utils';

  // Project Types
  static const String projectTypesBaseUrl =
      '$projectManagementBaseUrl/project-types';
  static const String projectTypesFetch =
      '$projectTypesBaseUrl/fetch-project-types/';
  static String projectTypesFetchById(String pk) =>
      '$projectTypesBaseUrl/$pk/get-project-type/';
  static const String projectTypesCreate =
      '$projectTypesBaseUrl/create-project-type/';
  static String projectTypesUpdate(String pk) =>
      '$projectTypesBaseUrl/$pk/update-project-type/';
  static String projectTypesDelete(String pk) =>
      '$projectTypesBaseUrl/$pk/delete-project-type/';
  static const String projectTypesHistory =
      '$projectTypesBaseUrl/get-project-type-model-history/';
  static String projectTypesHistoryById(String pk) =>
      '$projectTypesBaseUrl/$pk/get-project-type-history/';
  static const String projectTypesUtils =
      '$projectManagementUtilsBaseUrl/project-type/utils/';

  // Projects
  static const String projectsBaseUrl = '$projectManagementBaseUrl/projects';
  static const String projectsFetch = '$projectsBaseUrl/fetch-projects/';
  static String projectsFetchById(String pk) =>
      '$projectsBaseUrl/$pk/get-project/';
  static const String projectsCreate = '$projectsBaseUrl/create-project/';
  static String projectsUpdate(String pk) =>
      '$projectsBaseUrl/$pk/update-project/';
  static String projectsDelete(String pk) =>
      '$projectsBaseUrl/$pk/delete-project/';
  static const String projectsModelHistory =
      '$projectsBaseUrl/get-project-model-history/';
  static String projectsHistoryById(String pk) =>
      '$projectsBaseUrl/$pk/get-project-history/';
  static const String projectsUtils =
      '$projectManagementUtilsBaseUrl/project/utils/';

  // Project Works
  static const String projectWorksBaseUrl =
      '$projectManagementBaseUrl/project-works';
  static const String projectWorksFetch =
      '$projectWorksBaseUrl/fetch-project-works/';
  static String projectWorksFetchById(String pk) =>
      '$projectWorksBaseUrl/$pk/get-project-work/';
  static const String projectWorksCreate =
      '$projectWorksBaseUrl/create-project-work/';
  static String projectWorksUpdate(String pk) =>
      '$projectWorksBaseUrl/$pk/update-project-work/';
  static String projectWorksDelete(String pk) =>
      '$projectWorksBaseUrl/$pk/delete-project-work/';
  static const String projectWorksModelHistory =
      '$projectWorksBaseUrl/get-project-works-model-history/';
  static String projectWorksHistoryById(String pk) =>
      '$projectWorksBaseUrl/$pk/get-project-works-history/';

  // BOQ Management
  static const String boqHeaderBaseUrl =
      '$projectManagementBaseUrl/boq-management/boq-header';
  static const String boqHeaderFetch = '$boqHeaderBaseUrl/fetch-boq-header/';
  static String boqHeaderFetchById(String pk) =>
      '$boqHeaderBaseUrl/$pk/get-boq-header/';
  static const String boqHeaderPreviewCode =
      '$boqHeaderBaseUrl/preview-boq-header-code/';
  static const String boqHeaderCreate = '$boqHeaderBaseUrl/create-boq-header/';
  static String boqHeaderUpdate(String pk) =>
      '$boqHeaderBaseUrl/$pk/update-boq-header/';
  static String boqHeaderDelete(String pk) =>
      '$boqHeaderBaseUrl/$pk/delete-boq-header/';
  static const String boqHeaderModelHistory =
      '$boqHeaderBaseUrl/get-boq-header-model-history/';
  static String boqHeaderHistoryById(String pk) =>
      '$boqHeaderBaseUrl/$pk/get-boq-header-history/';

  static const String boqLineBaseUrl =
      '$projectManagementBaseUrl/boq-management/boq-header-line-items';
  static const String boqLineFetch =
      '$boqLineBaseUrl/fetch-boq-header-line-items/';
  static const String boqCompanyLineFetch =
      '$boqLineBaseUrl/fetch-company-boq-header-line-items/';
  static String boqLineFetchById(String pk) =>
      '$boqLineBaseUrl/$pk/get-boq-header-line-item/';
  static const String boqLineCreate =
      '$boqLineBaseUrl/create-boq-header-line-item/';
  static String boqLineUpdate(String pk) =>
      '$boqLineBaseUrl/$pk/update-boq-header-line-item/';
  static String boqLineDelete(String pk) =>
      '$boqLineBaseUrl/$pk/delete-boq-header-line-item/';
  static const String boqLineModelHistory =
      '$boqLineBaseUrl/get-boq-header-line-item-model-history/';
  static String boqLineHistoryById(String pk) =>
      '$boqLineBaseUrl/$pk/get-boq-header-line-item-history/';

  static const String boqHeaderUtils =
      '$projectManagementUtilsBaseUrl/boq-header/utils/';
  static const String boqLineUtils =
      '$projectManagementUtilsBaseUrl/boq-header-line-items/utils/';

  // Budget Management
  static const String budgetEstimationBaseUrl =
      '$projectManagementBaseUrl/budgeting-and-estimation';
  static const String budgetHeaderBaseUrl =
      '$budgetEstimationBaseUrl/boq-budgeting-header';

  static const String budgetHeaderFetch =
      '$budgetHeaderBaseUrl/fetch-boq-budgeting-header/';
  static String budgetHeaderFetchById(String pk) =>
      '$budgetHeaderBaseUrl/$pk/get-boq-budgeting-header/';
  static const String budgetHeaderCreate =
      '$budgetHeaderBaseUrl/create-boq-budgeting-header/';
  static String budgetHeaderUpdate(String pk) =>
      '$budgetHeaderBaseUrl/$pk/update-boq-budgeting-header/';
  static String budgetHeaderDelete(String pk) =>
      '$budgetHeaderBaseUrl/$pk/delete-boq-budgeting-header/';
  static const String budgetHeaderModelHistory =
      '$budgetHeaderBaseUrl/get-boq-budgeting-header-model-history/';
  static String budgetHeaderHistoryById(String pk) =>
      '$budgetHeaderBaseUrl/$pk/get-boq-budgeting-header-history/';

  static String budgetHeaderSubmit(String pk) =>
      '$budgetHeaderBaseUrl/$pk/submit-for-approval/';
  static String budgetHeaderCanResubmit(String pk) =>
      '$budgetHeaderBaseUrl/$pk/can-resubmit-for-approval/';
  static String budgetHeaderResubmit(String pk) =>
      '$budgetHeaderBaseUrl/$pk/resubmit-approval/';

  static const String budgetHeaderUtils =
      '$projectManagementUtilsBaseUrl/boq-budgeting-header/utils/';

  //Budget Items
  static const String budgetItemBaseUrl =
      '$budgetEstimationBaseUrl/boq-budgeting-line';
  static const String budgetItemFetch =
      '$budgetItemBaseUrl/fetch-boq-budgeting-line/';
  static const String budgetItemCompanyFetch =
      '$budgetItemBaseUrl/fetch-company-boq-budgeting-line/';
  static String budgetItemFetchById(String pk) =>
      '$budgetItemBaseUrl/$pk/get-boq-budgeting-line/';
  static const String budgetItemCreate =
      '$budgetItemBaseUrl/create-boq-budgeting-line/';
  static String budgetItemUpdate(String pk) =>
      '$budgetItemBaseUrl/$pk/update-boq-budgeting-line/';
  static String budgetItemDelete(String pk) =>
      '$budgetItemBaseUrl/$pk/delete-boq-budgeting-line/';
  static const String budgetItemModelHistory =
      '$budgetItemBaseUrl/get-boq-budgeting-line-model-history/';
  static String budgetItemHistoryById(String pk) =>
      '$budgetItemBaseUrl/$pk/get-boq-budgeting-line-history/';

  static const String budgetItemUtils =
      '$projectManagementUtilsBaseUrl/boq-budgeting-line/utils/';

  // Asset Management Endpoints
  static const String assetManagementBaseUrl = '/asset-management';
  static const String assetManagementUtilsBaseUrl =
      '$assetManagementBaseUrl/utils';

  // Asset Category
  static const String assetCategoryBaseUrl = '$assetManagementBaseUrl/category';
  static const String assetCategoryFetch = '$assetCategoryBaseUrl/list/';
  static String assetCategoryFetchById(String pk) =>
      '$assetCategoryBaseUrl/$pk/detail/';
  static const String assetCategoryCreate = '$assetCategoryBaseUrl/create/';
  static String assetCategoryUpdate(String pk) =>
      '$assetCategoryBaseUrl/$pk/update/';
  static String assetCategoryDelete(String pk) =>
      '$assetCategoryBaseUrl/$pk/delete/';
  static String setAssetCategoryFieldRequirement(String pk) =>
      '$assetCategoryBaseUrl/$pk/field-requirement/set/';
  static String updateAssetCategoryFieldRequirement(
    String categoryPk,
    String fieldPk,
  ) => '$assetCategoryBaseUrl/$categoryPk/field-requirement/$fieldPk/update/';
  static String deleteAssetCategoryFieldRequirement(
    String categoryPk,
    String fieldPk,
  ) => '$assetCategoryBaseUrl/$categoryPk/field-requirement/$fieldPk/delete/';
  static const String assetCategoryHistory =
      '$assetCategoryBaseUrl/get-asset-category-model-history/';
  static String assetCategoryHistoryById(String pk) =>
      '$assetCategoryBaseUrl/$pk/get-asset-category-history/';
  static String assetCategoryFieldRequirementHistory(
    String categoryPk,
    String fieldPk,
  ) =>
      '$assetCategoryBaseUrl/$categoryPk/field-requirement/$fieldPk/get-asset-field-requirement-history/';

  static String assetCategorySubCategoryFetch(String pk) =>
      '$assetCategoryBaseUrl/$pk/list-sub-categories/';
  static String assetCategoryAssetFetch(String pk) =>
      '$assetCategoryBaseUrl/$pk/list-asset/';

  static const String assetCategoryUtils =
      '$assetManagementUtilsBaseUrl/category/utils/';

  // Asset Subcategory
  static const String assetSubCategoryBaseUrl =
      '$assetManagementBaseUrl/sub-category';
  static const String assetSubCategoryFetch = '$assetSubCategoryBaseUrl/list/';
  static String assetSubCategoryFetchById(String pk) =>
      '$assetSubCategoryBaseUrl/$pk/detail/';
  static const String assetSubCategoryCreate =
      '$assetSubCategoryBaseUrl/create/';
  static String assetSubCategoryUpdate(String pk) =>
      '$assetSubCategoryBaseUrl/$pk/update/';
  static String assetSubCategoryDelete(String pk) =>
      '$assetSubCategoryBaseUrl/$pk/delete/';
  static String setAssetSubCategoryFieldRequirement(String pk) =>
      '$assetSubCategoryBaseUrl/$pk/field-requirement/set/';
  static String updateAssetSubCategoryFieldRequirement(
    String subcategoryPk,
    String fieldPk,
  ) =>
      '$assetSubCategoryBaseUrl/$subcategoryPk/field-requirement/$fieldPk/update/';
  static String deleteAssetSubCategoryFieldRequirement(
    String subcategoryPk,
    String fieldPk,
  ) =>
      '$assetSubCategoryBaseUrl/$subcategoryPk/field-requirement/$fieldPk/delete/';
  static const String assetSubCategoryHistory =
      '$assetSubCategoryBaseUrl/get-asset-sub-category-model-history/';
  static String assetSubCategoryHistoryById(String pk) =>
      '$assetSubCategoryBaseUrl/$pk/get-asset-sub-category-history/';
  static String assetSubCategoryFieldRequirementHistory(String fieldPk) =>
      '$assetSubCategoryBaseUrl/$fieldPk/get-asset-field-requirement-history/';

  static const String assetSubCategoryUtils =
      '$assetManagementUtilsBaseUrl/sub-category/utils/';
  static String assetSubCategoryAssetFetch(String pk) =>
      '$assetSubCategoryBaseUrl/$pk/list-asset/';
  static String assetSubCategoryRuleHistory(
    String subCategoryPk,
    String fieldPk,
  ) =>
      '$assetSubCategoryBaseUrl/$subCategoryPk/field-requirement/$fieldPk/get-asset-field-requirement-history/';

  // Asset sub category approval levels (the signatory chain)
  static const String assetApprovalLevelBaseUrl =
      '$assetManagementBaseUrl/asset-sub-category-approval-level';
  static const String assetApprovalLevels = '$assetApprovalLevelBaseUrl/list/';
  static const String assetApprovalLevelCreate =
      '$assetApprovalLevelBaseUrl/create/';
  static String assetApprovalLevelUpdate(String pk) =>
      '$assetApprovalLevelBaseUrl/$pk/update/';
  static String assetApprovalLevelDelete(String pk) =>
      '$assetApprovalLevelBaseUrl/$pk/delete/';
  static String assetApprovalLevelHistory(String pk) =>
      '$assetApprovalLevelBaseUrl/$pk/get-approval-level-history/';
  static const String assetApprovalLevelModelHistory =
      '$assetApprovalLevelBaseUrl/get-approval-level-model-history/';
  static const String assetApprovalLevelUtils =
      '$assetManagementUtilsBaseUrl/asset-sub-category-approval-level/utils/';

  // Assets
  static const String assetBaseUrl = '$assetManagementBaseUrl/asset';
  static String assetFetch(String companyId) =>
      '$assetBaseUrl/$companyId/list/';
  static String assetFetchById(String pk) => '$assetBaseUrl/$pk/detail/';
  static const String assetCreate = '$assetBaseUrl/create/';
  static String assetUpdate(String pk) => '$assetBaseUrl/$pk/update/';
  static String assetChangeStatus(String pk) =>
      '$assetBaseUrl/$pk/change-status/';
  static String assetDelete(String pk) => '$assetBaseUrl/$pk/delete/';
  static const String assetHistory = '$assetBaseUrl/get-asset-model-history/';
  static String assetHistoryById(String pk) =>
      '$assetBaseUrl/$pk/get-asset-history/';
  static const String assetUtils = '$assetManagementUtilsBaseUrl/asset/utils/';

  // Asset Requests. The requester's own and everyone's are two routes with the
  // same read paths; [base] is one of these two.
  static const String myAssetRequestBaseUrl =
      '$assetManagementBaseUrl/my-asset-request';
  static const String allAssetRequestBaseUrl =
      '$assetManagementBaseUrl/asset-request';
  static String assetRequestList(String base) => '$base/list/';
  static String assetRequestDetails(String base, String pk) =>
      '$base/$pk/details/';
  static String assetRequestHistoryById(String base, String pk) =>
      '$base/$pk/get-asset-request-history/';
  static String assetRequestHistory(String base) =>
      '$base/get-asset-request-model-history/';
  static const String assetRequestCreate = '$myAssetRequestBaseUrl/create/';
  static String assetRequestUpdate(String pk) =>
      '$myAssetRequestBaseUrl/$pk/update/';
  static String assetRequestDelete(String pk) =>
      '$myAssetRequestBaseUrl/$pk/delete/';
  static String assetRequestSubmit(String pk) =>
      '$myAssetRequestBaseUrl/$pk/submit/';
  static String assetRequestResubmit(String pk) =>
      '$myAssetRequestBaseUrl/$pk/resubmit/';
  static String assetRequestAssign(String pk) =>
      '$allAssetRequestBaseUrl/$pk/assign/';

  /// Takes the assignment's id, not the request's.
  static String assetRequestRemoveAssignment(String assignmentId) =>
      '$allAssetRequestBaseUrl/$assignmentId/remove/';
  static const String myAssetRequestUtils =
      '$assetManagementUtilsBaseUrl/my-asset-request/utils/';
  static const String allAssetRequestUtils =
      '$assetManagementUtilsBaseUrl/asset-request/utils/';

  // Asset Assignments
  static const String assetAssignmentBaseUrl =
      '$assetManagementBaseUrl/asset-assignment';
  static const String assetAssignmentList = '$assetAssignmentBaseUrl/list/';
  static String assetAssignmentDetails(String pk) =>
      '$assetAssignmentBaseUrl/$pk/details/';
  static const String assetAssignmentCreate = '$assetAssignmentBaseUrl/create/';
  static String assetAssignmentUpdate(String pk) =>
      '$assetAssignmentBaseUrl/$pk/update/';
  static String assetAssignmentRemove(String pk) =>
      '$assetAssignmentBaseUrl/$pk/remove/';
  static String assetAssignmentHistoryById(String pk) =>
      '$assetAssignmentBaseUrl/$pk/get-asset-assignment-history/';
  static const String assetAssignmentHistory =
      '$assetAssignmentBaseUrl/get-asset-assignment-model-history/';
  static const String assetAssignmentUtils =
      '$assetManagementUtilsBaseUrl/asset-assignment/utils/';

  // Asset Return Requests. Like the requests, two routes with the same read
  // paths; only the requester's can be written to.
  static const String myAssetReturnBaseUrl =
      '$assetManagementBaseUrl/my-asset-return-request';
  static const String allAssetReturnBaseUrl =
      '$assetManagementBaseUrl/asset-return-request';
  static String assetReturnList(String base) => '$base/list/';
  static String assetReturnDetails(String base, String pk) =>
      '$base/$pk/details/';
  static String assetReturnHistoryById(String base, String pk) =>
      '$base/$pk/get-asset-return-request-history/';
  static String assetReturnHistory(String base) =>
      '$base/get-asset-return-request-model-history/';
  static const String assetReturnCreate = '$myAssetReturnBaseUrl/create/';
  static String assetReturnUpdate(String pk) =>
      '$myAssetReturnBaseUrl/$pk/update/';
  static String assetReturnDelete(String pk) =>
      '$myAssetReturnBaseUrl/$pk/delete/';
  static const String myAssetReturnUtils =
      '$assetManagementUtilsBaseUrl/my-asset-return-request/utils/';
  static const String allAssetReturnUtils =
      '$assetManagementUtilsBaseUrl/asset-return-request/utils/';

  // Asset Fuel Log
  static const String assetFuelLogBaseUrl =
      '$assetManagementBaseUrl/asset-fuel-log';
  static const String assetFuelLogUtils =
      '$assetManagementUtilsBaseUrl/asset-fuel-log/utils/';
  static const String assetFuelLogFetch = '$assetFuelLogBaseUrl/list/';
  static String assetFuelLogFetchById(String pk) =>
      '$assetFuelLogBaseUrl/$pk/details/';
  static const String assetFuelLogCreate = '$assetFuelLogBaseUrl/create/';
  static String assetFuelLogUpdate(String pk) =>
      '$assetFuelLogBaseUrl/$pk/update/';
  static String assetFuelLogDelete(String pk) =>
      '$assetFuelLogBaseUrl/$pk/delete/';
  static String assetFuelLogHistoryById(String pk) =>
      '$assetFuelLogBaseUrl/$pk/get-asset-fuel-history/';
  static const String assetFuelLogModelHistory =
      '$assetFuelLogBaseUrl/get-asset-fuel-model-history/';

  // Asset Meter Reading
  static const String assetMeterReadingBaseUrl =
      '$assetManagementBaseUrl/asset-meter-log';
  static const String assetMeterReadingUtils =
      '$assetManagementUtilsBaseUrl/asset-meter-log/utils/';
  static const String assetMeterReadingFetch =
      '$assetMeterReadingBaseUrl/list/';
  static String assetMeterReadingFetchById(String pk) =>
      '$assetMeterReadingBaseUrl/$pk/details/';
  static const String assetMeterReadingCreate =
      '$assetMeterReadingBaseUrl/create/';
  static String assetMeterReadingUpdate(String pk) =>
      '$assetMeterReadingBaseUrl/$pk/update/';
  static String assetMeterReadingDelete(String pk) =>
      '$assetMeterReadingBaseUrl/$pk/delete/';
  static String assetMeterReadingHistoryById(String pk) =>
      '$assetMeterReadingBaseUrl/$pk/get-asset-meter-history/';
  static const String assetMeterReadingModelHistory =
      '$assetMeterReadingBaseUrl/get-asset-meter-model-history/';

  // Asset Work Log
  static const String assetWorkLogBaseUrl =
      '$assetManagementBaseUrl/asset-work-log';
  static const String assetWorkLogUtils =
      '$assetManagementUtilsBaseUrl/asset-work-log/utils/';
  static const String assetWorkLogFetch = '$assetWorkLogBaseUrl/list/';
  static String assetWorkLogFetchById(String pk) =>
      '$assetWorkLogBaseUrl/$pk/details/';
  static const String assetWorkLogCreate = '$assetWorkLogBaseUrl/create/';
  static String assetWorkLogUpdate(String pk) =>
      '$assetWorkLogBaseUrl/$pk/update/';
  static String assetWorkLogDelete(String pk) =>
      '$assetWorkLogBaseUrl/$pk/delete/';
  static String assetWorkLogHistoryById(String pk) =>
      '$assetWorkLogBaseUrl/$pk/get-asset-work-log-history/';
  static const String assetWorkLogModelHistory =
      '$assetWorkLogBaseUrl/get-asset-work-log-model-history/';

  // Asset Maintenance Plan
  static const String assetMaintenancePlanBaseUrl =
      '$assetManagementBaseUrl/asset-maintainance-plan';
  static const String assetMaintenancePlanUtils =
      '$assetManagementUtilsBaseUrl/asset-maintainance-plan/utils/';
  static const String assetMaintenancePlanFetch =
      '$assetMaintenancePlanBaseUrl/list/';
  static String assetMaintenancePlanFetchById(String pk) =>
      '$assetMaintenancePlanBaseUrl/$pk/details/';
  static const String assetMaintenancePlanCreate =
      '$assetMaintenancePlanBaseUrl/create/';
  static String assetMaintenancePlanUpdate(String pk) =>
      '$assetMaintenancePlanBaseUrl/$pk/update/';
  static String assetMaintenancePlanDelete(String pk) =>
      '$assetMaintenancePlanBaseUrl/$pk/delete/';
  static String assetMaintenancePlanHistoryById(String pk) =>
      '$assetMaintenancePlanBaseUrl/$pk/get-maintenance-plan-history/';
  static const String assetMaintenancePlanModelHistory =
      '$assetMaintenancePlanBaseUrl/get-maintenance-plan-model-history/';

  // Requisition Management Endpoints
  static const String requisitionManagementBaseUrl = '/requisition-management';
  static const String requisitionUtilsBaseUrl =
      '$requisitionManagementBaseUrl/requisition-management-utils';

  static const String requisitionInfoUtils =
      '$requisitionUtilsBaseUrl/informations/utils/';
  static const String requisitionProjectsUtils =
      '$requisitionUtilsBaseUrl/projects/';
  static const String requisitionEmployeesUtils =
      '$requisitionUtilsBaseUrl/employees/';
  static const String requisitionCostCentersUtils =
      '$requisitionUtilsBaseUrl/cost-centers/';

  static const String requisitionBoqHeaders =
      '$requisitionUtilsBaseUrl/boq-headers/';
  static const String requisitionBoqHeaderLineItems =
      '$requisitionUtilsBaseUrl/boq-header-line-items/';
  static const String requisitionItemsByType =
      '$requisitionUtilsBaseUrl/items-by-type/';

  static const String requisitionsListBaseUrl =
      '$requisitionManagementBaseUrl/requisitions';
  static const String requisitionsFetch =
      '$requisitionsListBaseUrl/fetch-requisitions/';
  static const String requisitionsCreate =
      '$requisitionsListBaseUrl/create-requisition/';
  static String requisitionFetchById(String pk) =>
      '$requisitionsListBaseUrl/$pk/get-requisition/';
  static String requisitionUpdate(String pk) =>
      '$requisitionsListBaseUrl/$pk/update-requisition/';
  static String requisitionDelete(String pk) =>
      '$requisitionsListBaseUrl/$pk/delete-requisition/';
  static String requisitionHistoryById(String pk) =>
      '$requisitionsListBaseUrl/$pk/get-history/';
  static const String requisitionModelHistory =
      '$requisitionsListBaseUrl/get-model-history/';

  static String requisitionSubmit(String pk) =>
      '$requisitionsListBaseUrl/$pk/submit-requisition/';
  static String requisitionReopen(String pk) =>
      '$requisitionsListBaseUrl/$pk/reopen-requisition/';
  static String requisitionAdjustQuantities(String pk) =>
      '$requisitionsListBaseUrl/$pk/adjust-line-quantities/';
  static String requisitionQuantityAdjustments(String pk) =>
      '$requisitionsListBaseUrl/$pk/quantity-adjustments/';
  static String requisitionPurchaseOrders(String pk) =>
      '$requisitionsListBaseUrl/$pk/purchase-orders/';
  static String requisitionMaterialIssues(String pk) =>
      '$requisitionsListBaseUrl/$pk/material-issues/';
  static String requisitionStockTransfers(String pk) =>
      '$requisitionsListBaseUrl/$pk/stock-transfers/';
  static String requisitionRefreshBudget(String pk) =>
      '$requisitionsListBaseUrl/$pk/refresh-budget-snapshot/';
  static const String requisitionItemHistory =
      '$requisitionUtilsBaseUrl/fetch-by-params/';
  static const String requisitionItemHistorySummary =
      '$requisitionUtilsBaseUrl/item-history-summary/';
  static const String requisitionItemHistoryExportPdf =
      '$requisitionManagementBaseUrl/item-requisition-history-export/pdf/';
  static const String requisitionItemHistoryExportExcel =
      '$requisitionManagementBaseUrl/item-requisition-history-export/excel/';
  static const String requisitionExportPdf =
      '$requisitionManagementBaseUrl/requisitions-export/pdf/';
  static const String requisitionExportExcel =
      '$requisitionManagementBaseUrl/requisitions-export/excel/';

  // Daily site requisitions: the lines on one day's sheet.
  static const String dailySiteUtils =
      '$requisitionUtilsBaseUrl/summary-lines/informations/utils/';
  static const String dailySiteBaseUrl =
      '$requisitionManagementBaseUrl/daily-requisition-summary-line-item';
  static const String dailySiteLines = '$dailySiteBaseUrl/list/';
  static const String dailySiteLineCreate = '$dailySiteBaseUrl/create/';
  static String dailySiteLineUpdate(String pk) =>
      '$dailySiteBaseUrl/$pk/update/';
  static String dailySiteLineDelete(String pk) =>
      '$dailySiteBaseUrl/$pk/delete/';
  static const String dailySiteBulkDelete = '$dailySiteBaseUrl/bulk-delete/';
  static String dailySiteLineHistory(String pk) =>
      '$dailySiteBaseUrl/$pk/history/';
  static const String dailySiteModelHistory =
      '$dailySiteBaseUrl/model-history/';

  /// [format] is `pdf`, `excel` or `image`.
  static String dailySiteExport(String format) =>
      '$requisitionManagementBaseUrl/daily-site-requisition-export/$format/';

  static const String summarizerUtils =
      '$requisitionUtilsBaseUrl/summary-header/informations/utils/';
  static const String topSheetBaseUrl =
      '$requisitionManagementBaseUrl/daily-requisition-summary-header';
  static const String topSheetList = '$topSheetBaseUrl/list/';
  static String topSheetRowUpdate(String pk) => '$topSheetBaseUrl/$pk/update/';
  static String topSheetRowHistory(String pk) =>
      '$topSheetBaseUrl/$pk/history/';
  static const String topSheetModelHistory = '$topSheetBaseUrl/model-history/';
  static const String topSheetSummarize = '$topSheetBaseUrl/summarize/';
  static const String topSheetSummarizeStatus =
      '$topSheetBaseUrl/summarize-status/';
  static const String summarizerAnalytics = '$topSheetBaseUrl/analytics/';

  /// [format] is `pdf`, `excel` or `image`.
  static String topSheetExport(String format) =>
      '$requisitionManagementBaseUrl/daily-site-requisition-top-sheet-export/$format/';

  static const String requisitionReportsBaseUrl =
      '$requisitionManagementBaseUrl/reports';
  static const String requisitionReportsCatalogue =
      '$requisitionReportsBaseUrl/catalogue/list/';
  static const String requisitionReportsUtils =
      '$requisitionReportsBaseUrl/catalogue/utils/';
  static String requisitionReportPreview(String slug) =>
      '$requisitionReportsBaseUrl/$slug/preview/';
  static String requisitionReportPdf(String slug) =>
      '$requisitionReportsBaseUrl/$slug/pdf/';
  static String requisitionReportExcel(String slug) =>
      '$requisitionReportsBaseUrl/$slug/excel/';
  static String requisitionReportLookup(String path) =>
      '$requisitionReportsBaseUrl/lookups/$path/';

  static const String requisitionLinesUtils =
      '$requisitionUtilsBaseUrl/lines/informations/utils/';

  static const String requisitionLinesBaseUrl =
      '$requisitionManagementBaseUrl/line-items';
  static const String requisitionLinesFetch =
      '$requisitionLinesBaseUrl/fetch-line-items/';
  static const String requisitionLineItemCreate =
      '$requisitionLinesBaseUrl/create-line-item/';
  static String requisitionLinesFetchByRequisition(String pk) =>
      '$requisitionLinesBaseUrl/by-requisition/$pk/';
  static String requisitionLineItemUpdate(String pk) =>
      '$requisitionLinesBaseUrl/$pk/update-line-item/';
  static String requisitionLineItemDelete(String pk) =>
      '$requisitionLinesBaseUrl/$pk/delete-line-item/';
  static String requisitionLineItemHistoryById(String pk) =>
      '$requisitionLinesBaseUrl/$pk/get-line-item-history/';
  static const String requisitionLinesAddToToday =
      '$requisitionLinesBaseUrl/add-multiple-to-today/';

  static const String procurementBaseUrl = '/procurement';

  static const String procurementReportsBaseUrl = '$procurementBaseUrl/reports';
  static const String procurementReportsCatalogue =
      '$procurementReportsBaseUrl/catalogue/list/';
  static const String procurementReportsUtils =
      '$procurementReportsBaseUrl/catalogue/utils/';
  static String procurementReportPreview(String slug) =>
      '$procurementReportsBaseUrl/$slug/preview/';
  static String procurementReportPdf(String slug) =>
      '$procurementReportsBaseUrl/$slug/pdf/';
  static String procurementReportExcel(String slug) =>
      '$procurementReportsBaseUrl/$slug/excel/';
  static String procurementReportLookup(String path) =>
      '$procurementReportsBaseUrl/lookups/$path/';
  static const String requisitionRaiseForPo =
      '$procurementBaseUrl/purchase-order/raised-for-po/raise-for-po/';

  // Procurement Management: Raised Requisitions For Purchase
  static const String raisedForPoBaseUrl =
      '$procurementBaseUrl/purchase-order/raised-for-po';
  static const String raisedForPoList = '$raisedForPoBaseUrl/fetch/';
  static String raisedForPoDetails(String pk) =>
      '$raisedForPoBaseUrl/$pk/detail/';
  static const String raisedForPoRaise = requisitionRaiseForPo;
  static String raisedForPoUpdate(String pk) =>
      '$raisedForPoBaseUrl/$pk/update/';
  static String raisedForPoDelete(String pk) =>
      '$raisedForPoBaseUrl/$pk/delete/';
  static String raisedForPoHistoryById(String pk) =>
      '$raisedForPoBaseUrl/$pk/status-history/';
  static const String raisedForPoHistory =
      '$raisedForPoBaseUrl/get-requisition-raised-for-po-model-history/';
  static const String raisedForPoUtils =
      '$procurementBaseUrl/utils/requisition-raised-for-po/utils/';

  // Procurement Management: Request For Quotation
  static const String rfqBaseUrl = '$procurementBaseUrl/rfq/rfqs';
  static const String rfqList = '$rfqBaseUrl/fetch/';
  static String rfqDetails(String pk) => '$rfqBaseUrl/$pk/detail/';
  static const String rfqRaiseFromRequisition =
      '$rfqBaseUrl/raise-from-requisition/';
  static const String rfqRaiseFromPo = '$rfqBaseUrl/raise-from-po/';
  static String rfqUpdate(String pk) => '$rfqBaseUrl/$pk/update/';
  static String rfqPublish(String pk) => '$rfqBaseUrl/$pk/publish/';
  static String rfqCancel(String pk) => '$rfqBaseUrl/$pk/cancel/';
  static String rfqHistoryById(String pk) => '$rfqBaseUrl/$pk/get-rfq-history/';
  static const String rfqHistory = '$rfqBaseUrl/get-rfq-model-history/';
  static const String rfqLineBaseUrl = '$procurementBaseUrl/rfq/rfq-line-items';
  static String rfqLineUpdate(String pk) => '$rfqLineBaseUrl/$pk/update/';
  static String rfqLineHistoryById(String pk) =>
      '$rfqLineBaseUrl/$pk/get-rfq-line-item-history/';
  static const String rfqLineHistory =
      '$rfqLineBaseUrl/get-rfq-line-item-model-history/';
  static const String rfqUtils = '$procurementBaseUrl/utils/rfq/utils/';
  static const String rfqCapableVendors =
      '$procurementBaseUrl/utils/rfq/capable-vendors/';

  // Procurement Management: Supplier Quotation
  static const String supplierQuotationBaseUrl =
      '$procurementBaseUrl/rfq/supplier-quotations';
  static const String supplierQuotationList =
      '$supplierQuotationBaseUrl/fetch/';
  static String supplierQuotationDetails(String pk) =>
      '$supplierQuotationBaseUrl/$pk/detail/';
  static String supplierQuotationUpdate(String pk) =>
      '$supplierQuotationBaseUrl/$pk/update/';
  static String supplierQuotationSubmit(String pk) =>
      '$supplierQuotationBaseUrl/$pk/submit/';
  static String supplierQuotationCancel(String pk) =>
      '$supplierQuotationBaseUrl/$pk/cancel/';
  static String supplierQuotationHistoryById(String pk) =>
      '$supplierQuotationBaseUrl/$pk/get-supplier-quotation-history/';
  static const String supplierQuotationHistory =
      '$supplierQuotationBaseUrl/get-supplier-quotation-model-history/';
  static const String supplierQuotationLineBaseUrl =
      '$procurementBaseUrl/rfq/supplier-quotation-line-items';
  static const String supplierQuotationLineCreate =
      '$supplierQuotationLineBaseUrl/create/';
  static String supplierQuotationLineUpdate(String pk) =>
      '$supplierQuotationLineBaseUrl/$pk/update/';
  static String supplierQuotationLineDelete(String pk) =>
      '$supplierQuotationLineBaseUrl/$pk/delete/';
  static String supplierQuotationLineHistoryById(String pk) =>
      '$supplierQuotationLineBaseUrl/$pk/get-supplier-quotation-line-item-history/';
  static const String supplierQuotationLineHistory =
      '$supplierQuotationLineBaseUrl/get-supplier-quotation-line-item-model-history/';
  static const String supplierQuotationUtils =
      '$procurementBaseUrl/utils/supplier-quotation/utils/';
  static const String supplierQuotationLineUtils =
      '$procurementBaseUrl/utils/supplier-quotation-line-item/utils/';

  // Procurement: Comparative Statement (the server calls it a "comparison")
  static const String comparisonBaseUrl = '$procurementBaseUrl/rfq/comparisons';
  static const String comparisonList = '$comparisonBaseUrl/fetch/';
  static String comparisonDetails(String pk) =>
      '$comparisonBaseUrl/$pk/detail/';
  static const String comparisonCreate = '$comparisonBaseUrl/create/';
  static String comparisonAwardLine(String pk) =>
      '$comparisonBaseUrl/$pk/award-line/';
  static String comparisonAwardAll(String pk) =>
      '$comparisonBaseUrl/$pk/award-all-to-supplier/';
  static String comparisonSubmit(String pk) => '$comparisonBaseUrl/$pk/submit/';
  static String comparisonRedraft(String pk) =>
      '$comparisonBaseUrl/$pk/re-draft/';
  static String comparisonCancel(String pk) => '$comparisonBaseUrl/$pk/cancel/';
  static String comparisonHistoryById(String pk) =>
      '$comparisonBaseUrl/$pk/get-comparision-history/';
  static const String comparisonHistory =
      '$comparisonBaseUrl/get-comparision-model-history/';
  static const String comparisonUtils =
      '$procurementBaseUrl/utils/comparision-cs/utils/';
  static const String comparisonExportPdf =
      '$procurementBaseUrl/reports/comparative-statement-export/pdf/';

  // Procurement: Purchase Order
  static const String purchaseOrderBaseUrl =
      '$procurementBaseUrl/purchase-order/purchase-orders';
  static const String purchaseOrderList = '$purchaseOrderBaseUrl/fetch/';
  static String purchaseOrderDetails(String pk) =>
      '$purchaseOrderBaseUrl/$pk/detail/';
  static const String purchaseOrderCreate = '$purchaseOrderBaseUrl/create/';
  static String purchaseOrderUpdate(String pk) =>
      '$purchaseOrderBaseUrl/$pk/update/';
  static String purchaseOrderSubmit(String pk) =>
      '$purchaseOrderBaseUrl/$pk/submit/';
  static String purchaseOrderAssignSupplier(String pk) =>
      '$purchaseOrderBaseUrl/$pk/assign-supplier/';
  static String purchaseOrderCancel(String pk) =>
      '$purchaseOrderBaseUrl/$pk/cancel/';
  static String purchaseOrderStatusHistory(String pk) =>
      '$purchaseOrderBaseUrl/$pk/status-history/';
  static String purchaseOrderHistoryById(String pk) =>
      '$purchaseOrderBaseUrl/$pk/get-po-history/';
  static String purchaseOrderBudgetComparison(String pk) =>
      '$purchaseOrderBaseUrl/$pk/budget-comparison/';
  static String purchaseOrderAccountingSummary(String pk) =>
      '$purchaseOrderBaseUrl/$pk/accounting-summary/';
  static String purchaseOrderEmployeeSettlement(String pk) =>
      '$purchaseOrderBaseUrl/$pk/employee-settlement/';
  static String purchaseOrderMaterialIssues(String pk) =>
      '$purchaseOrderBaseUrl/$pk/material-issues/';
  static String purchaseOrderStockTransfers(String pk) =>
      '$purchaseOrderBaseUrl/$pk/stock-transfers/';
  static String purchaseOrderShopBillAdd(String pk) =>
      '$purchaseOrderBaseUrl/$pk/shop-bills/add/';
  static String purchaseOrderShopBillUpdate(String pk, String billId) =>
      '$purchaseOrderBaseUrl/$pk/shop-bills/$billId/update/';
  static String purchaseOrderShopBillDelete(String pk, String billId) =>
      '$purchaseOrderBaseUrl/$pk/shop-bills/$billId/delete/';
  static const String purchaseOrderItemPriceHistory =
      '$procurementBaseUrl/utils/item/price-history/';
  static const String vendorQuickCreateLocalShop =
      '/vendor-management/vendors/quick-create-local-shop/';
  static const String purchaseOrderHistory =
      '$purchaseOrderBaseUrl/get-po-model-history/';
  static const String purchaseOrderLineBaseUrl =
      '$procurementBaseUrl/purchase-order/line-items';
  static const String purchaseOrderLineCreate =
      '$purchaseOrderLineBaseUrl/create/';
  static const String purchaseOrderLineBulkCreate =
      '$purchaseOrderLineBaseUrl/bulk-create/';
  static String purchaseOrderLineUpdate(String pk) =>
      '$purchaseOrderLineBaseUrl/$pk/update/';
  static String purchaseOrderLineDelete(String pk) =>
      '$purchaseOrderLineBaseUrl/$pk/delete/';
  static String purchaseOrderLineHistoryById(String pk) =>
      '$purchaseOrderLineBaseUrl/$pk/get-po-line-item-history/';
  static const String purchaseOrderLineHistory =
      '$purchaseOrderLineBaseUrl/get-po-line-item-model-history/';
  static const String purchaseOrderUtils =
      '$procurementBaseUrl/utils/po/utils/';
  static const String purchaseOrderExportPdf =
      '$procurementBaseUrl/reports/purchase-order-export/pdf/';
  static const String purchaseOrderExportExcel =
      '$procurementBaseUrl/reports/purchase-order-export/excel/';

  // Terms & Conditions
  static const String termsBaseUrl = '$procurementBaseUrl/terms-and-conditions';
  static const String termsUtils = '$termsBaseUrl/utility-informations/';
  static const String termsList = '$termsBaseUrl/list/';
  static String termsDetails(String pk) => '$termsBaseUrl/$pk/details/';
  static const String termsCreate = '$termsBaseUrl/create/';
  static String termsUpdate(String pk) => '$termsBaseUrl/$pk/update/';
  static String termsDelete(String pk) => '$termsBaseUrl/$pk/delete/';
  static String termsHistoryById(String pk) => '$termsBaseUrl/$pk/history/';
  static const String termsHistory = '$termsBaseUrl/model-history/';

  // Procurement Accounting Config: one record per company.
  static const String procurementConfigBaseUrl =
      '$procurementBaseUrl/procurement-accounting-config';
  static const String procurementConfigUtils =
      '$procurementConfigBaseUrl/utils/';
  static const String procurementConfigGet =
      '$procurementConfigBaseUrl/get-config/';
  static const String procurementConfigSet =
      '$procurementConfigBaseUrl/set-config/';
  static String procurementConfigHistoryById(String pk) =>
      '$procurementConfigBaseUrl/$pk/get-procurement-accounting-config-history/';
  static const String procurementConfigHistory =
      '$procurementConfigBaseUrl/get-procurement-accounting-config-model-history/';

  // Vendor Bill: the supplier's invoice matched against the PO and the goods
  // received, then posted to the real Accounts Payable.
  static const String vendorBillBaseUrl = '$procurementBaseUrl/vendor-bill';
  static const String vendorBillLookupCompanies =
      '$vendorBillBaseUrl/lookups/companies/';
  static const String vendorBillLookupSuppliers =
      '$vendorBillBaseUrl/lookups/suppliers/';
  static const String vendorBillList = '$vendorBillBaseUrl/fetch/';
  static const String vendorBillBillableGrns =
      '$vendorBillBaseUrl/billable-grns/';
  static const String vendorBillCreate = '$vendorBillBaseUrl/create/';
  static String vendorBillDetails(String pk) =>
      '$vendorBillBaseUrl/$pk/detail/';
  static String vendorBillUpdate(String pk) => '$vendorBillBaseUrl/$pk/update/';
  static String vendorBillMatch(String pk) => '$vendorBillBaseUrl/$pk/match/';
  static String vendorBillSubmit(String pk) =>
      '$vendorBillBaseUrl/$pk/submit-approval/';
  static String vendorBillReject(String pk) => '$vendorBillBaseUrl/$pk/reject/';
  static String vendorBillReverse(String pk) =>
      '$vendorBillBaseUrl/$pk/reverse/';
  static String vendorBillPaymentHold(String pk) =>
      '$vendorBillBaseUrl/$pk/payment-hold/';
  static String vendorBillHistoryById(String pk) =>
      '$vendorBillBaseUrl/$pk/get-history/';
  static const String vendorBillHistory =
      '$vendorBillBaseUrl/get-model-history/';

  // Vendor Adjustment: a supplier's advances and credits used against their
  // posted bills.
  static const String vendorAdjustmentBaseUrl =
      '$procurementBaseUrl/vendor-adjustment';
  static const String vendorAdjustmentLookupCompanies =
      '$vendorAdjustmentBaseUrl/lookups/companies/';
  static const String vendorAdjustmentLookupSuppliers =
      '$vendorAdjustmentBaseUrl/lookups/suppliers/';
  static const String vendorAdjustmentLookupOpenBills =
      '$vendorAdjustmentBaseUrl/lookups/open-bills/';
  static const String vendorAdjustmentLookupOpenCredits =
      '$vendorAdjustmentBaseUrl/lookups/open-credits/';
  static const String vendorAdjustmentList = '$vendorAdjustmentBaseUrl/fetch/';
  static const String vendorAdjustmentSuggest =
      '$vendorAdjustmentBaseUrl/suggest/';
  static const String vendorAdjustmentCreate =
      '$vendorAdjustmentBaseUrl/create/';
  static String vendorAdjustmentDetails(String pk) =>
      '$vendorAdjustmentBaseUrl/$pk/detail/';
  static String vendorAdjustmentUpdate(String pk) =>
      '$vendorAdjustmentBaseUrl/$pk/update/';
  static String vendorAdjustmentSubmit(String pk) =>
      '$vendorAdjustmentBaseUrl/$pk/submit/';
  static String vendorAdjustmentApprove(String pk) =>
      '$vendorAdjustmentBaseUrl/$pk/approve/';
  static String vendorAdjustmentReject(String pk) =>
      '$vendorAdjustmentBaseUrl/$pk/reject/';
  static String vendorAdjustmentCancel(String pk) =>
      '$vendorAdjustmentBaseUrl/$pk/cancel/';
  static String vendorAdjustmentPost(String pk) =>
      '$vendorAdjustmentBaseUrl/$pk/post/';
  static String vendorAdjustmentReverse(String pk) =>
      '$vendorAdjustmentBaseUrl/$pk/reverse/';
  static String vendorAdjustmentHistoryById(String pk) =>
      '$vendorAdjustmentBaseUrl/$pk/get-history/';

  // Inventory Management
  static const String inventoryManagementBaseUrl = '/inventory-management';
  static const String utilsWarehousesFetch =
      '$inventoryManagementBaseUrl/warehouse/fetch-warehouses/';

  /// The inventory report engine: `{slug}/pdf/` and `{slug}/excel/`.
  static const String inventoryReportsBaseUrl =
      '$inventoryManagementBaseUrl/reports';

  // Unit of Measurement
  static const String uomBaseUrl = '$inventoryManagementBaseUrl/uom';
  static const String uomUtils = '$uomBaseUrl/utils/';
  static const String uomList = '$uomBaseUrl/fetch-uoms/';
  static String uomDetails(String pk) => '$uomBaseUrl/$pk/details/';
  static const String uomCreate = '$uomBaseUrl/create-uom/';
  static String uomUpdate(String pk) => '$uomBaseUrl/$pk/update-uom/';
  static String uomDelete(String pk) => '$uomBaseUrl/$pk/delete-uom/';
  static String uomHistoryById(String pk) => '$uomBaseUrl/$pk/get-uom-history/';
  static const String uomHistory = '$uomBaseUrl/get-uom-model-history/';
  static const String uomBulkBaseUrl = '$uomBaseUrl/bulk';

  static const String uomConversionBaseUrl =
      '$inventoryManagementBaseUrl/uom-conversion';
  static const String uomConversionUtils = '$uomConversionBaseUrl/utils/';
  static const String uomConversionList =
      '$uomConversionBaseUrl/fetch-conversions/';
  static String uomConversionDetails(String pk) =>
      '$uomConversionBaseUrl/$pk/details/';
  static const String uomConversionCreate =
      '$uomConversionBaseUrl/create-conversion/';
  static String uomConversionUpdate(String pk) =>
      '$uomConversionBaseUrl/$pk/update-conversion/';
  static String uomConversionDelete(String pk) =>
      '$uomConversionBaseUrl/$pk/delete-conversion/';
  static String uomConversionHistoryById(String pk) =>
      '$uomConversionBaseUrl/$pk/get-conversion-history/';
  static const String uomConversionHistory =
      '$uomConversionBaseUrl/get-conversion-model-history/';

  // Item Category
  static const String itemCategoryBaseUrl =
      '$inventoryManagementBaseUrl/item-category';
  static const String itemCategoryUtils = '$itemCategoryBaseUrl/utils/';
  static const String itemCategoryList =
      '$itemCategoryBaseUrl/fetch-categories/';
  static String itemCategoryDetails(String pk) =>
      '$itemCategoryBaseUrl/$pk/details/';
  static const String itemCategoryCreate =
      '$itemCategoryBaseUrl/create-category/';
  static String itemCategoryUpdate(String pk) =>
      '$itemCategoryBaseUrl/$pk/update-category/';
  static String itemCategoryDelete(String pk) =>
      '$itemCategoryBaseUrl/$pk/delete-category/';
  static String itemCategoryHistoryById(String pk) =>
      '$itemCategoryBaseUrl/$pk/get-item-category-history/';
  static const String itemCategoryHistory =
      '$itemCategoryBaseUrl/get-item-category-model-history/';
  static const String itemCategorySubCategories =
      '$itemCategoryBaseUrl/fetch-sub-categories/';
  static const String itemCategoryItems = '$itemCategoryBaseUrl/fetch-items/';
  static const String itemCategoryBulkBaseUrl = '$itemCategoryBaseUrl/bulk';

  // Item Sub Category
  static const String itemSubCategoryBaseUrl =
      '$inventoryManagementBaseUrl/item-subcategory';
  static const String itemSubCategoryUtils = '$itemSubCategoryBaseUrl/utils/';
  static const String itemSubCategoryList =
      '$itemSubCategoryBaseUrl/fetch-subcategories/';
  static String itemSubCategoryDetails(String pk) =>
      '$itemSubCategoryBaseUrl/$pk/details/';
  static const String itemSubCategoryCreate =
      '$itemSubCategoryBaseUrl/create-subcategory/';
  static String itemSubCategoryUpdate(String pk) =>
      '$itemSubCategoryBaseUrl/$pk/update-subcategory/';
  static String itemSubCategoryDelete(String pk) =>
      '$itemSubCategoryBaseUrl/$pk/delete-subcategory/';
  static String itemSubCategoryHistoryById(String pk) =>
      '$itemSubCategoryBaseUrl/$pk/get-item-subcategory-history/';
  static const String itemSubCategoryHistory =
      '$itemSubCategoryBaseUrl/get-item-subcategory-model-history/';
  static const String itemSubCategoryItems =
      '$itemSubCategoryBaseUrl/fetch-items/';
  static const String itemSubCategoryBulkBaseUrl =
      '$itemSubCategoryBaseUrl/bulk';

  // Item
  static const String itemBaseUrl = '$inventoryManagementBaseUrl/item';
  static const String itemUtils = '$itemBaseUrl/utils/';
  static const String itemList = '$itemBaseUrl/fetch-items/';
  static String itemDetails(String pk) => '$itemBaseUrl/$pk/fetch-item-detail/';
  static const String itemCreate = '$itemBaseUrl/create-item/';
  static String itemUpdate(String pk) => '$itemBaseUrl/$pk/update-item/';
  static String itemDelete(String pk) => '$itemBaseUrl/$pk/delete-item/';
  static String itemClone(String pk) => '$itemBaseUrl/$pk/clone-item/';
  static const String itemBulkActivate = '$itemBaseUrl/bulk-activate/';
  static const String itemBulkDeactivate = '$itemBaseUrl/bulk-deactivate/';
  static String itemSuppliers(String pk) => '$itemBaseUrl/$pk/suppliers/';
  static String itemAddSupplier(String pk) => '$itemBaseUrl/$pk/add-supplier/';
  static String itemUpdateSupplier(String pk) =>
      '$itemBaseUrl/$pk/update-supplier/';
  static String itemPreferSupplier(String pk) =>
      '$itemBaseUrl/$pk/set-preferred-supplier/';
  static String itemRemoveSupplier(String pk) =>
      '$itemBaseUrl/$pk/remove-supplier/';
  static String itemHistoryById(String pk) =>
      '$itemBaseUrl/$pk/get-item-history/';
  static const String itemHistory = '$itemBaseUrl/get-item-model-history/';
  static const String itemBulkBaseUrl = '$itemBaseUrl/bulk';
  static const String stockBalanceList =
      '$inventoryManagementBaseUrl/stock/balance/fetch/';

  // Item analytics
  static const String itemCategorySummary =
      '$inventoryManagementBaseUrl/item-analytics/analytics/category-summary/';
  static const String itemTypeDistribution =
      '$inventoryManagementBaseUrl/item-analytics/analytics/item-type-distribution/';
  static const String itemLowStock =
      '$inventoryManagementBaseUrl/item-analytics/analytics/low-stock/';
  static const String itemReorderSuggestions =
      '$inventoryManagementBaseUrl/item-analytics/analytics/reorder-suggestions/';

  // System Manager
  static const String systemManagerBaseUrl = '/system-manager';

  static const String signatoryUtilsBaseUrl =
      '$systemManagerBaseUrl/signatory-utils';

  // ERP Signatory Approval
  static const String erpSignatoryApprovalBaseUrl =
      '$systemManagerBaseUrl/signatory-layer-approval';
  static String erpSignatoryApprove(String signatoryLayerId) =>
      '$erpSignatoryApprovalBaseUrl/$signatoryLayerId/approve/';
  static String erpSignatoryReject(String signatoryLayerId) =>
      '$erpSignatoryApprovalBaseUrl/$signatoryLayerId/reject/';
  static const String erpSignatoryTaskContentTypes =
      '$signatoryUtilsBaseUrl/content-list/';
  static const String erpSignatoryOverrideApprove =
      '$erpSignatoryApprovalBaseUrl/override-approve/';
  static const String erpSignatoryOverrideReject =
      '$erpSignatoryApprovalBaseUrl/override-reject/';
  static const String erpSignatoryApprovalHistory =
      '$erpSignatoryApprovalBaseUrl/get-approval-model-history/';

  // HRM signatory bridge (HRM backend). HRM tasks are approved in ERP's engine,
  // so HRM relays each decision there as the signed-in employee; the approval
  // `pk` is still ERP's, taken from the record's `signatory_details`. Do not
  // point these at the ERP routes above - the HRM host does not serve them.
  static const String hrmSignatoryBaseUrl = '/signatory';
  static String hrmSignatoryApprove(String approvalPk) =>
      '$hrmSignatoryBaseUrl/$approvalPk/approve/';
  static String hrmSignatoryReject(String approvalPk) =>
      '$hrmSignatoryBaseUrl/$approvalPk/reject/';
  static const String hrmSignatoryOverrideApprove =
      '$hrmSignatoryBaseUrl/override-approve/';
  static const String hrmSignatoryOverrideReject =
      '$hrmSignatoryBaseUrl/override-reject/';

  // ── Employee Working Location Transfers (HRM backend, `employee/` app) ────
  // Two routers under `/api/employee/employee/…`:
  //   employee-working-location-transfer-requests    → My Working Location
  //                                                    Transfer Requests
  //   employee-working-location-transfer-management  → Employee Working Location
  //                                                    Transfer Management
  // Both have `utils/`, `fetch/`, `{pk}/details/`, `create/`, `{pk}/update/`
  // (PATCH), `{pk}/cancel/` (PATCH) and `{pk}/submit/` (POST). There is no
  // delete. Only the management router has audit history.

  // My Working Location Transfer Requests (self-service)
  static const String myWorkingLocationTransferBaseUrl =
      '$employeeBaseUrl/employee/employee-working-location-transfer-requests';
  static const String myWorkingLocationTransferUtils =
      '$myWorkingLocationTransferBaseUrl/utils/';
  static const String myWorkingLocationTransferFetch =
      '$myWorkingLocationTransferBaseUrl/fetch/';
  static String myWorkingLocationTransferDetail(String pk) =>
      '$myWorkingLocationTransferBaseUrl/$pk/details/';
  static const String myWorkingLocationTransferCreate =
      '$myWorkingLocationTransferBaseUrl/create/';
  static String myWorkingLocationTransferUpdate(String pk) =>
      '$myWorkingLocationTransferBaseUrl/$pk/update/';
  static String myWorkingLocationTransferCancel(String pk) =>
      '$myWorkingLocationTransferBaseUrl/$pk/cancel/';
  static String myWorkingLocationTransferSubmit(String pk) =>
      '$myWorkingLocationTransferBaseUrl/$pk/submit/';

  // Employee Working Location Transfer Management (HR)
  static const String employeeWorkingLocationTransferBaseUrl =
      '$employeeBaseUrl/employee/employee-working-location-transfer-management';
  static const String employeeWorkingLocationTransferUtils =
      '$employeeWorkingLocationTransferBaseUrl/utils/';
  static const String employeeWorkingLocationTransferFetch =
      '$employeeWorkingLocationTransferBaseUrl/fetch/';
  static String employeeWorkingLocationTransferDetail(String pk) =>
      '$employeeWorkingLocationTransferBaseUrl/$pk/details/';
  static const String employeeWorkingLocationTransferCreate =
      '$employeeWorkingLocationTransferBaseUrl/create/';
  static String employeeWorkingLocationTransferUpdate(String pk) =>
      '$employeeWorkingLocationTransferBaseUrl/$pk/update/';
  static String employeeWorkingLocationTransferCancel(String pk) =>
      '$employeeWorkingLocationTransferBaseUrl/$pk/cancel/';
  static String employeeWorkingLocationTransferSubmit(String pk) =>
      '$employeeWorkingLocationTransferBaseUrl/$pk/submit/';
  static const String employeeWorkingLocationTransferModelHistory =
      '$employeeWorkingLocationTransferBaseUrl/model-history/';
  static String employeeWorkingLocationTransferHistoryById(String pk) =>
      '$employeeWorkingLocationTransferBaseUrl/$pk/history/';

  // ── Employee Offboarding (HRM backend, `employee/` app) ────────────────────
  // Five routers under `/api/employee/employee/…`:
  //   employee-resignation-requests          → My Resignation Requests
  //   employee-resignation-management        → Employee Resignation Management
  //   company-resignation-policy-settings    → Resignation Policy
  //   company-termination-policy-settings    → Termination Policy
  //   employee-termination-management        → Employee Termination Management
  // Every one has `utils/`, `fetch/`, `{pk}/details/`, `create/`, `{pk}/update/`;
  // the requests add `cancel/` and `submit/`, the policies `delete/`. Only the
  // four HR-side ones have audit history — the self-service router has none.

  // My Resignation Requests (self-service)
  static const String myResignationBaseUrl =
      '$employeeBaseUrl/employee/employee-resignation-requests';
  static const String myResignationUtils = '$myResignationBaseUrl/utils/';
  static const String myResignationFetch = '$myResignationBaseUrl/fetch/';
  static String myResignationDetail(String pk) =>
      '$myResignationBaseUrl/$pk/details/';
  static const String myResignationCreate = '$myResignationBaseUrl/create/';
  static String myResignationUpdate(String pk) =>
      '$myResignationBaseUrl/$pk/update/';
  static String myResignationCancel(String pk) =>
      '$myResignationBaseUrl/$pk/cancel/';
  static String myResignationSubmit(String pk) =>
      '$myResignationBaseUrl/$pk/submit/';

  // Employee Resignation Management (HR)
  static const String employeeResignationBaseUrl =
      '$employeeBaseUrl/employee/employee-resignation-management';
  static const String employeeResignationUtils =
      '$employeeResignationBaseUrl/utils/';
  static const String employeeResignationFetch =
      '$employeeResignationBaseUrl/fetch/';
  static String employeeResignationDetail(String pk) =>
      '$employeeResignationBaseUrl/$pk/details/';
  static const String employeeResignationCreate =
      '$employeeResignationBaseUrl/create/';
  static String employeeResignationUpdate(String pk) =>
      '$employeeResignationBaseUrl/$pk/update/';
  static String employeeResignationCancel(String pk) =>
      '$employeeResignationBaseUrl/$pk/cancel/';
  static String employeeResignationSubmit(String pk) =>
      '$employeeResignationBaseUrl/$pk/submit/';
  static const String employeeResignationModelHistory =
      '$employeeResignationBaseUrl/model-history/';
  static String employeeResignationHistoryById(String pk) =>
      '$employeeResignationBaseUrl/$pk/history/';

  // Resignation Policy
  static const String resignationPolicyBaseUrl =
      '$employeeBaseUrl/employee/company-resignation-policy-settings';
  static const String resignationPolicyUtils =
      '$resignationPolicyBaseUrl/utils/';
  static const String resignationPolicyFetch =
      '$resignationPolicyBaseUrl/fetch/';
  static String resignationPolicyDetail(String pk) =>
      '$resignationPolicyBaseUrl/$pk/details/';
  static const String resignationPolicyCreate =
      '$resignationPolicyBaseUrl/create/';
  static String resignationPolicyUpdate(String pk) =>
      '$resignationPolicyBaseUrl/$pk/update/';
  static String resignationPolicyDelete(String pk) =>
      '$resignationPolicyBaseUrl/$pk/delete/';
  static const String resignationPolicyModelHistory =
      '$resignationPolicyBaseUrl/model-history/';
  static String resignationPolicyHistoryById(String pk) =>
      '$resignationPolicyBaseUrl/$pk/history/';

  // Termination Policy
  static const String terminationPolicyBaseUrl =
      '$employeeBaseUrl/employee/company-termination-policy-settings';
  static const String terminationPolicyUtils =
      '$terminationPolicyBaseUrl/utils/';
  static const String terminationPolicyFetch =
      '$terminationPolicyBaseUrl/fetch/';
  static String terminationPolicyDetail(String pk) =>
      '$terminationPolicyBaseUrl/$pk/details/';
  static const String terminationPolicyCreate =
      '$terminationPolicyBaseUrl/create/';
  static String terminationPolicyUpdate(String pk) =>
      '$terminationPolicyBaseUrl/$pk/update/';
  static String terminationPolicyDelete(String pk) =>
      '$terminationPolicyBaseUrl/$pk/delete/';
  static const String terminationPolicyModelHistory =
      '$terminationPolicyBaseUrl/model-history/';
  static String terminationPolicyHistoryById(String pk) =>
      '$terminationPolicyBaseUrl/$pk/history/';

  // Employee Termination Management (HR)
  static const String employeeTerminationBaseUrl =
      '$employeeBaseUrl/employee/employee-termination-management';
  static const String employeeTerminationUtils =
      '$employeeTerminationBaseUrl/utils/';
  static const String employeeTerminationFetch =
      '$employeeTerminationBaseUrl/fetch/';
  static String employeeTerminationDetail(String pk) =>
      '$employeeTerminationBaseUrl/$pk/details/';
  static const String employeeTerminationCreate =
      '$employeeTerminationBaseUrl/create/';
  static String employeeTerminationUpdate(String pk) =>
      '$employeeTerminationBaseUrl/$pk/update/';
  static String employeeTerminationCancel(String pk) =>
      '$employeeTerminationBaseUrl/$pk/cancel/';
  static String employeeTerminationSubmit(String pk) =>
      '$employeeTerminationBaseUrl/$pk/submit/';
  static const String employeeTerminationModelHistory =
      '$employeeTerminationBaseUrl/model-history/';
  static String employeeTerminationHistoryById(String pk) =>
      '$employeeTerminationBaseUrl/$pk/history/';

  // Payroll Settings (`payroll-settings`, service_payroll). One row per
  // company; `company-payroll-settings/` is the read (the others of the old
  // read routes are slated for removal on the backend).
  static const String payrollSettingsBaseUrl =
      '/service_payroll/payroll-settings';
  static const String payrollSettingsUtils = '$payrollSettingsBaseUrl/utils/';
  static const String payrollSettingsFetch =
      '$payrollSettingsBaseUrl/company-payroll-settings/';
  static const String payrollSettingsCreate = '$payrollSettingsBaseUrl/create/';
  static String payrollSettingsUpdate(String pk) =>
      '$payrollSettingsBaseUrl/$pk/update/';
  static String payrollSettingsDelete(String pk) =>
      '$payrollSettingsBaseUrl/$pk/delete/';
  static const String payrollSettingsModelHistory =
      '$payrollSettingsBaseUrl/model-history/';
  static String payrollSettingsHistoryById(String pk) =>
      '$payrollSettingsBaseUrl/$pk/history/';

  // Attendance Pay Rules: nested under `payroll-settings/` and gated on the
  // same `payroll-settings` permission feature.
  static const String attendancePayRulesBaseUrl =
      '$payrollSettingsBaseUrl/attendance-rules';
  static const String attendancePayRulesUtils =
      '$attendancePayRulesBaseUrl/utils/';
  static const String attendancePayRulesFetch = '$attendancePayRulesBaseUrl/';
  static const String attendancePayRulesPreview =
      '$attendancePayRulesBaseUrl/preview/';
  static const String attendancePayRulesCreate =
      '$attendancePayRulesBaseUrl/create/';
  static String attendancePayRulesUpdate(String pk) =>
      '$attendancePayRulesBaseUrl/$pk/update/';
  static String attendancePayRulesDelete(String pk) =>
      '$attendancePayRulesBaseUrl/$pk/delete/';
  static const String attendancePayRulesModelHistory =
      '$attendancePayRulesBaseUrl/model-history/';
  static String attendancePayRulesHistoryById(String pk) =>
      '$attendancePayRulesBaseUrl/$pk/history/';

  // Payroll Disbursement Defaults (`payroll/disbursement-settings/`, also
  // gated on `payroll-settings`). The read always answers: an unconfigured
  // company gets the model defaults with `configured: false` and no `id`.
  static const String payrollDisbursementSettingsBaseUrl =
      '/service_payroll/payroll/disbursement-settings';
  static const String payrollDisbursementSettingsFetch =
      '$payrollDisbursementSettingsBaseUrl/';
  static const String payrollDisbursementSettingsCreate =
      '$payrollDisbursementSettingsBaseUrl/create/';
  static String payrollDisbursementSettingsUpdate(String pk) =>
      '$payrollDisbursementSettingsBaseUrl/$pk/update/';
  // The pickers behind the defaults. The bank / cash lists are the payroll
  // run's ERP proxies (gated on `mark-as-pay`, not on `payroll-settings`); the
  // layouts are the company's bank advice templates (`payroll-settings`).
  static const String payrollRunErpBankAccounts =
      '/service_payroll/payroll-runs/erp-bank-accounts/';
  static const String payrollRunErpCashAccounts =
      '/service_payroll/payroll-runs/erp-cash-accounts/';
  static const String bankAdviceTemplates =
      '/service_payroll/payroll/bank-advice-templates/';
  static const String payrollRunErpChequeBooks =
      '/service_payroll/payroll-runs/erp-cheque-books/';
  // The free pages of one cheque book, so a disburser can choose which page a
  // cheque is written on (only the payroll run routes this; `mark-as-pay`).
  static const String payrollRunErpChequeLeaves =
      '/service_payroll/payroll-runs/erp-cheque-leaves/';

  // Payroll Disbursement (`payroll-disbursement` or `payroll-run-management`,
  // service_payroll): the queue of approved runs with somebody left to pay, one
  // run's records / payments / holds, and the writes that pay or hold a salary.
  static const String payrollDisbursementBaseUrl =
      '/service_payroll/payroll/disbursement';
  static const String payrollDisbursementUtils =
      '$payrollDisbursementBaseUrl/utils/';
  static const String payrollDisbursementRuns =
      '$payrollDisbursementBaseUrl/runs/';
  static const String payrollDisbursementSummary =
      '$payrollDisbursementBaseUrl/summary/';
  static const String payrollDisbursementSettingsRead =
      '$payrollDisbursementBaseUrl/settings/';
  static const String payrollDisbursementHoldCategories =
      '$payrollDisbursementBaseUrl/hold-categories/';
  // Active payroll groups of a company with their member pks - what the To Pay
  // and Paid group filter lists (`payroll-groups`, service_payroll).
  static const String payrollGroupBaseUrl = '/service_payroll/payroll-groups';
  static const String payrollGroupOptions = '$payrollGroupBaseUrl/options/';
  static const String payrollGroupUtils = '$payrollGroupBaseUrl/utils/';
  static const String payrollGroupFetch = '$payrollGroupBaseUrl/fetch-all/';
  static const String payrollGroupEmployees = '$payrollGroupBaseUrl/employees/';
  static const String payrollGroupCreate = '$payrollGroupBaseUrl/create/';
  static String payrollGroupDetail(String pk) => '$payrollGroupBaseUrl/$pk/';
  static String payrollGroupUpdate(String pk) =>
      '$payrollGroupBaseUrl/$pk/update/';
  static String payrollGroupDelete(String pk) =>
      '$payrollGroupBaseUrl/$pk/delete/';
  static const String payrollGroupModelHistory =
      '$payrollGroupBaseUrl/model-history/';
  static String payrollGroupHistoryById(String pk) =>
      '$payrollGroupBaseUrl/$pk/history/';
  static const String payrollDisbursementHolds =
      '$payrollDisbursementBaseUrl/holds/';
  static const String payrollDisbursementReleaseHolds =
      '$payrollDisbursementBaseUrl/holds/release/';
  static String payrollDisbursementRun(String pk) =>
      '$payrollDisbursementBaseUrl/$pk/';
  static String payrollDisbursementRecords(String pk) =>
      '$payrollDisbursementBaseUrl/$pk/records/';
  static String payrollDisbursementPayments(String pk) =>
      '$payrollDisbursementBaseUrl/$pk/payments/';
  static String payrollDisbursementDisburse(String pk) =>
      '$payrollDisbursementBaseUrl/$pk/disburse/';
  static String payrollDisbursementHold(String pk) =>
      '$payrollDisbursementBaseUrl/$pk/hold/';
  // Whether ERP can take a posting for the company, and what is missing.
  static const String payrollRunErpAccountingStatus =
      '/service_payroll/payroll-runs/erp-accounting-status/';
  // The salary advice letters raised against a run (`?payroll_run_id=`), and
  // one letter with its lines.
  static const String bankAdviceBaseUrl =
      '/service_payroll/payroll/bank-advice';
  static const String bankAdviceList = '$bankAdviceBaseUrl/';
  static String bankAdviceDetail(String pk) => '$bankAdviceBaseUrl/$pk/';

  // Bank Advice (`bank-advice`, service_payroll): the register of letters, one
  // letter, and the writes that issue or cancel it. Viewing is also open to
  // `payroll-run-management` and `payroll-disbursement`; raising one belongs to
  // the payroll run (not in the app yet).
  static String bankAdviceIssue(int id) => '$bankAdviceBaseUrl/$id/issue/';
  static String bankAdviceCancel(int id) => '$bankAdviceBaseUrl/$id/cancel/';
  static String bankAdvicePdf(int id) => '$bankAdviceBaseUrl/$id/pdf/';
  // The company selector's source. Borrowed from the disbursement defaults
  // (`payroll-settings`), as the web does — there is no endpoint of its own.
  static const String bankAdviceCompanies =
      '$payrollDisbursementSettingsBaseUrl/utils/';

  // Bank advice templates (`payroll-settings`): the layouts a letter is
  // rendered from, configured beside the payroll settings.
  static String bankAdviceTemplateDetail(int id) => '$bankAdviceTemplates$id/';
  static const String bankAdviceTemplatePlaceholders =
      '${bankAdviceTemplates}placeholders/';
  static const String bankAdviceTemplatePreviewDraft =
      '${bankAdviceTemplates}preview/';
  static String bankAdviceTemplatePreviewPdf(int id) =>
      '$bankAdviceTemplates$id/preview/pdf/';
  static String bankAdviceTemplateSetDefault(int id) =>
      '$bankAdviceTemplates$id/set-default/';
  static String bankAdviceTemplateDuplicate(int id) =>
      '$bankAdviceTemplates$id/duplicate/';

  // Raising a letter from a payroll run: who may be advised, the layouts and
  // the bank accounts the letter may be drawn on, and the write itself.
  static const String bankAdviceGenerate = '$bankAdviceBaseUrl/generate/';
  static const String bankAdviceEligibleEmployees =
      '$bankAdviceBaseUrl/eligible-employees/';
  static const String bankAdviceErpBankAccounts =
      '$bankAdviceBaseUrl/erp-bank-accounts/';
  static const String bankAdviceTemplateOptions =
      '$bankAdviceBaseUrl/templates/';

  // Payroll Run (`payroll-run-management`, service_payroll): the run list with
  // its pipeline strip, one run, the create-time employee verification, the
  // calculate / finalize workflow, the ledger vouchers, simulations and the
  // exports. Paying a run lives under `payroll/disbursement/`.
  static const String payrollRunBaseUrl = '/service_payroll/payroll-runs';
  static const String payrollRunUtils = '$payrollRunBaseUrl/utils/';
  static const String payrollRunFetch = '$payrollRunBaseUrl/fetch/';

  // Every run the user may see, whatever the company (Payroll Records page).
  static const String payrollRunFetchAll = '$payrollRunBaseUrl/fetch-all/';

  // The ledger of amounts taken off loans, a page at a time, and its totals
  static const String loanRepaymentsBrowse =
      '/service_payroll/loan-repayments/browse/';
  static const String loanRepaymentsSummary =
      '/service_payroll/loan-repayments/summary/';

  static const String payrollRunStatusSummary =
      '$payrollRunBaseUrl/status-summary/';
  static String payrollRunDetails(String pk) =>
      '$payrollRunBaseUrl/$pk/detail/';
  static const String payrollRunVerify = '$payrollRunBaseUrl/verify/';
  static const String payrollRunVerifyExcluded =
      '$payrollRunBaseUrl/verify/excluded/';
  static const String payrollRunCreate = '$payrollRunBaseUrl/create/';
  static String payrollRunUpdate(String pk) => '$payrollRunBaseUrl/$pk/update/';
  static String payrollRunDelete(String pk) => '$payrollRunBaseUrl/$pk/delete/';
  static String payrollRunHistoryById(String pk) =>
      '$payrollRunBaseUrl/$pk/history/';
  static const String payrollRunModelHistory =
      '$payrollRunBaseUrl/model-history/';
  static String payrollRunRecoveryPreview(String pk) =>
      '$payrollRunBaseUrl/$pk/recovery-preview/';
  static const String payrollRunEmployees =
      '$payrollRunBaseUrl/payroll-employees/';
  static String payrollRunCalculate(String pk) =>
      '$payrollRunBaseUrl/$pk/calculate/';
  static String payrollRunFinalize(String pk) =>
      '$payrollRunBaseUrl/$pk/finalize/';
  static String payrollRunErpVouchers(String pk) =>
      '$payrollRunBaseUrl/$pk/erp-vouchers/';
  static String payrollRunRetryVouchers(String pk) =>
      '$payrollRunBaseUrl/$pk/retry-vouchers/';
  static String payrollRunCostCenterCoverage(String pk) =>
      '$payrollRunBaseUrl/$pk/cost-center-coverage/';
  static const String payrollRunSimulate =
      '$payrollRunBaseUrl/simulations/simulate/';
  static const String payrollRunSimulations = '$payrollRunBaseUrl/simulations/';
  static String payrollRunSimulation(String pk) =>
      '$payrollRunBaseUrl/simulations/$pk/';
  static const String payrollRunExportPayroll =
      '$payrollRunBaseUrl/export-payroll/';
  static const String payrollRunExportMainReport =
      '$payrollRunBaseUrl/export-main-report/';
  static const String payrollRunExportLocationReports =
      '$payrollRunBaseUrl/export-location-reports/';
  static const String payrollRunExportTaxReport =
      '$payrollRunBaseUrl/get-tax-report-by-location/';
  static const String payrollRunExportCompare =
      '$payrollRunBaseUrl/compare-payroll-runs/';
  static const String payrollRunExportPayPeriodSummary =
      '$payrollRunBaseUrl/export-pay-period-summary/';
  // What a run's page warns about: employees the last calculation skipped,
  // payroll inputs changed since it, and emergency requests waiting on it.
  static const String payrollCalculationSkipsForRun =
      '/service_payroll/payroll-calculation-skips/for-run/';
  static String payrollCalculationSkipDismiss(String pk) =>
      '/service_payroll/payroll-calculation-skips/$pk/dismiss/';
  static const String payrollSyncIssuesForRun =
      '/service_payroll/payroll-sync-issues/for-run/';
  static String payrollSyncIssueDismiss(String pk) =>
      '/service_payroll/payroll-sync-issues/$pk/dismiss/';
  static const String payrollRecordsRecalculate =
      '/service_payroll/payroll-records/recalculate/';

  // The run's record sheet (`payroll-records`, service_payroll): the whole run
  // in one read, edits sent back as whole rows, and the job-based bulk update
  // scoped to the run by `payroll_run_id`.
  static const String payrollRecordsBaseUrl =
      '/service_payroll/payroll-records';
  static const String payrollRecordsFetchAll =
      '$payrollRecordsBaseUrl/fetch-all/';
  static const String payrollRecordsUpdate = '$payrollRecordsBaseUrl/update/';
  static String payrollRecordDelete(String pk) =>
      '$payrollRecordsBaseUrl/$pk/delete/';
  static const String payrollRecordsBulkBaseUrl = '$payrollRecordsBaseUrl/bulk';
  // The run export's "Summary of Salary" page as JSON, and the add-employees
  // pair (who could still join an already-calculated run, then adding them).
  static String payrollRunSummary(String pk) =>
      '$payrollRunBaseUrl/$pk/run-summary/';
  static String payrollRunAddableEmployees(String pk) =>
      '$payrollRunBaseUrl/$pk/addable-employees/';
  static String payrollRunAddEmployees(String pk) =>
      '$payrollRunBaseUrl/$pk/add-employees/';
  static const String emergencyAdvancePayoutForRun =
      '$emergencyAdvancePayoutBaseUrl/for-run/';

  // Employee cost centres for payroll (ERP `payroll_accounting`). Reads take
  // the HRM company id as `company_reference_id`; writes the ERP company uuid
  // the read echoes back.
  static const String payrollCostCenterBaseUrl =
      '$accountingBaseUrl/payroll-employee-cost-center';
  static const String payrollCostCenterUnassigned =
      '$payrollCostCenterBaseUrl/unassigned-employees/';
  static const String payrollCostCenterAssignments =
      '$payrollCostCenterBaseUrl/fetch-assignments/';
  static const String payrollCostCenterBulkAssign =
      '$payrollCostCenterBaseUrl/bulk-assign/';
  static String payrollCostCenterUpdateAssignment(String pk) =>
      '$payrollCostCenterBaseUrl/$pk/update-assignment/';
  static String payrollCostCenterDeactivateAssignment(String pk) =>
      '$payrollCostCenterBaseUrl/$pk/deactivate-assignment/';

  // Tax Summary (`tax-summary`, service_payroll): payroll runs with the tax
  // taken from each, the fiscal-year roll-up, the employees a run taxed and one
  // employee's calculation. Exports share the prefix and the `export_format`
  // param (`pdf` | `excel`).
  static const String taxSummaryBaseUrl = '/service_payroll/tax';
  static const String taxSummaryUtils = '$taxSummaryBaseUrl/utils/';
  static const String taxSummaryFetch = '$taxSummaryBaseUrl/fetch-all/';
  static const String taxSummaryFiscalYear =
      '$taxSummaryBaseUrl/fiscal-year-summary/';
  static String taxSummaryPayrollRun(String pk) =>
      '$taxSummaryBaseUrl/$pk/payroll-run-summary/';
  static const String taxSummaryEmployeesWithTax =
      '$taxSummaryBaseUrl/employee-with-tax/';
  static const String taxSummaryEmployeeDetails =
      '$taxSummaryBaseUrl/employee-tax-details/';
  static const String taxSummaryExportFiscalYear =
      '$taxSummaryBaseUrl/export-fiscal-year-summary/';
  static String taxSummaryExportPayrollRun(String pk) =>
      '$taxSummaryBaseUrl/$pk/export-payroll-run-summary/';
  static const String taxSummaryExportEmployeeDetails =
      '$taxSummaryBaseUrl/export-employee-tax-details/';

  // Tax Brackets (`tax-brackets`, service_payroll).
  static const String taxBracketBaseUrl = '/service_payroll/tax-brackets';
  static const String taxBracketUtils = '$taxBracketBaseUrl/utils/';
  static const String taxBracketFetch = '$taxBracketBaseUrl/fetch-all/';
  static const String taxBracketCreate = '$taxBracketBaseUrl/create/';
  static String taxBracketUpdate(String pk) => '$taxBracketBaseUrl/$pk/update/';
  static String taxBracketDelete(String pk) => '$taxBracketBaseUrl/$pk/delete/';
  static const String taxBracketModelHistory =
      '$taxBracketBaseUrl/model-history/';
  static String taxBracketHistoryById(String pk) =>
      '$taxBracketBaseUrl/$pk/history/';

  // Manual Tax (`manual-tax`, service_payroll): a fixed tax amount per employee.
  static const String manualTaxBaseUrl = '/service_payroll/manual-tax';
  static const String manualTaxUtils = '$manualTaxBaseUrl/utils/';
  static const String manualTaxFetch = '$manualTaxBaseUrl/fetch-all/';
  static const String manualTaxCreate = '$manualTaxBaseUrl/create/';
  static String manualTaxUpdate(String pk) => '$manualTaxBaseUrl/$pk/update/';
  static String manualTaxDelete(String pk) => '$manualTaxBaseUrl/$pk/delete/';
  static const String manualTaxModelHistory =
      '$manualTaxBaseUrl/model-history/';
  static String manualTaxHistoryById(String pk) =>
      '$manualTaxBaseUrl/$pk/history/';

  // Pay Period (`pay-period`, service_payroll). `dashboard/` is registered by
  // the reports package (`pay_period_dashboard_routes`), not by the viewset,
  // but answers under the same prefix.
  static const String payPeriodBaseUrl = '/service_payroll/pay-periods';
  static const String payPeriodUtils = '$payPeriodBaseUrl/utils/';
  static const String payPeriodFetch = '$payPeriodBaseUrl/fetch/';
  static const String payPeriodCreate = '$payPeriodBaseUrl/create/';
  static const String payPeriodGenerate = '$payPeriodBaseUrl/generate-periods/';
  static const String payPeriodBulkStatusUpdate =
      '$payPeriodBaseUrl/bulk-status-update/';
  static const String payPeriodModelHistory =
      '$payPeriodBaseUrl/model-history/';
  static String payPeriodDetails(String pk) =>
      '$payPeriodBaseUrl/$pk/fetch-pay-period/';
  static String payPeriodUpdate(String pk) => '$payPeriodBaseUrl/$pk/update/';
  static String payPeriodDelete(String pk) => '$payPeriodBaseUrl/$pk/delete/';
  static String payPeriodDashboard(String pk) =>
      '$payPeriodBaseUrl/$pk/dashboard/';
  static String payPeriodHistoryById(String pk) =>
      '$payPeriodBaseUrl/$pk/history/';

  // ── Nexora AI (BackendSource.ai) ──────────────────────────────────────────
  // The AI service (TCL-AGENTIC-AI `conversations/urls.py`). Replies stream as
  // Server-Sent Events from `stream/` and `respond/`.
  static const String nexoraAiBaseUrl = '/nexora-ai';
  static const String nexoraAiConversations = '$nexoraAiBaseUrl/conversations/';
  static String nexoraAiConversation(String id) =>
      '$nexoraAiBaseUrl/conversations/$id/';
  static String nexoraAiStream(String id) =>
      '$nexoraAiBaseUrl/conversations/$id/stream/';
  static String nexoraAiRespond(String id, String interactionId) =>
      '$nexoraAiBaseUrl/conversations/$id/interactions/$interactionId/respond/';
  static const String nexoraAiAttachments = '$nexoraAiBaseUrl/attachments/';
  static String nexoraAiAttachmentFile(String id) =>
      '$nexoraAiBaseUrl/attachments/$id/file/';
}
