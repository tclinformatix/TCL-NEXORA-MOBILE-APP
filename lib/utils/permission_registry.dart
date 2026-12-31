class PermissionFeature {
  /// Nexora AI, declared by the AI service itself; `view` lets a person use it.
  static const nexoraAi = "nexora-ai";

  static const dashboards = "dashboards";
  static const dashboardApprovalReports = "approval-reports";

  static const analytics = "analytics";
  static const businessCompany = "business-company";
  static const industry = "industry";
  static const companyGroup = "company-group";
  static const company = "company";
  static const companyLocation = "company-location";
  static const companyDepartmentType = "company-department-type";
  static const companyDepartment = "company-department";
  static const designation = "designation";
  static const employeeIdSettings = "employee-id-settings";
  static const companyRelationship = "company-relationship";
  static const employees = "employees";

  /// The sidebar entry of Employee List. The list's own endpoints (list,
  /// delete, history, export, bulk upload) are guarded by [employee] instead;
  /// this key still guards its analytics and attendance reports.
  static const employeeList = "employee-list";

  /// The permission feature behind the employee viewset — what Employee List
  /// and (for its create) Add Employee actually call.
  static const employee = "employee";
  static const addEmployee = "add-employee";
  static const employeeResignation = "employee-resignation";
  static const terminationApproval = "termination-approval";
  static const terminationSignatory = "termination-signatory";
  static const employeeAllowances = "employee-allowances";
  static const employeeDeductions = "employee-deductions";
  static const employeeLoans = "employee-loans";
  static const employeeSalaryManagement = "employee-salary-management";
  static const employeeSalaryStructures = "employee-salary-structures";
  static const employeeReports = "employee-reports";
  static const attendance = "attendance";
  static const attendanceSettings = "attendance-settings";
  static const workshifts = "workshifts";
  static const attendanceRecords = "record-attendance";
  static const manualAttendance = "manual-attendance";
  static const attendanceRegularization = "attendance-regularization";
  static const attendanceRegularizationRequest =
      "attendance-regularization-request";
  static const overtime = "overtime";
  static const overtimeType = "overtime-type";
  static const overtimeRecord = "overtime-record";
  static const holiday = "holiday";
  static const companyHoliday = "company-holiday";
  static const employeeSpecificHoliday = "employee-specific-holiday";
  static const attendanceReports = "attendance-reports";
  static const leaveManagement = "leave-management";
  static const employeeLeaveManagement = "employee-leave-management";
  static const myLeaveRequests = "my-leave-requests";
  static const leavePolicy = "leave-policy";
  static const leaveApproval = "leave-approval";
  static const leaveBalance = "leave-balance";
  static const leaveReports = "leave-reports";
  static const signatoryLayers = "signatory-layers";
  static const employeeLeave = "employee-leave";
  static const payroll = "payroll";
  static const payrollSettings = "payroll-settings";
  static const payPeriod = "pay-period";
  static const payrollRunManagement = "payroll-run-management";
  static const payrollDisbursement = "payroll-disbursement";
  static const payrollGroup = "payroll-group";
  static const payrollRecordManagement = "payroll-record-management";
  static const bankAdvice = "bank-advice";
  static const payrollReports = "payroll-reports";
  static const paymentMethodManagement = "payment-method-management";
  static const taxBrackets = "tax-brackets";
  static const taxSummary = "tax-summary";
  static const manualTax = "manual-tax";
  static const salary = "salary";
  static const salaryGrades = "salary-grade";
  static const messFooding = "mess-fooding";
  static const messFoodingConfig = "mess-fooding-config";
  static const messFoodingManagement = "mess-fooding-management";
  static const messFoodingDisbursement = "mess-fooding-disbursement";
  static const messFoodingCollection = "mess-fooding-collection";
  static const salaryStructures = "salary-structures";
  static const salaryAllowanceDeduction = "salary-allowance-deduction";
  static const salaryAllowanceType = "salary-allowance-type";
  static const salaryDeductionType = "salary-deduction-type";
  static const salaryAdvanceManagement = "salary-advance-management";
  static const myEarlyPayouts = "my-payroll-payment-collection";
  static const myAdvances = "my-advances";
  static const employeeEarlyPayouts =
      "employee-payroll-payment-collection-request";
  static const emergencyAdvancePayout = "emergency-advance-payout";
  static const earlyPayoutSettings = "payroll-payment-collection-settings";
  static const bonusTypes = "bonus-types";
  static const bonusRecords = "bonus-records";
  static const loan = "loan";
  static const loanAnalytics = "loan-analytics";
  static const loanCalculator = "loan-calculator";
  static const loanRepayments = "loan-repayments";
  static const loanReports = "loan-reports";
  static const loanTypes = "loan-types";
  static const permissions = "permissions";
  static const roleManagement = "role-management";
  static const employeeRoleAssign = "employee-role-assign";
  static const rolePermissions = "role-permissions";
  static const employeePermissions = "employee-permissions";
  static const defaultPermissions = "default-permissions";
  static const hrDashboard = "hr-dashboard";
  static const myLoanRequests = "my-loan-requests";
  static const employeeHierarchy = "employee-hierarchy";
  static const myAttendanceReport = "my-attendance-report";
  static const payrollSignatory = "payroll-signatory";
  static const payrollApproval = "payroll-approval";
  static const companyTermination = "company-termination";
  static const taxManagement = "tax-management";
  static const employeeInvestment = "employee-investment";
  static const investment = "investment";
  static const myInvestmentRequests = "employee-investment-request";
  static const employeeInvestmentManagement = "employee-investment-management";
  static const investmentSignatory = "investment-signatory";
  static const investmentApproval = "investment-approval";
  static const offboarding = "offboarding";
  static const myResignationRequests = "employee-resignation-request";
  static const employeeResignationManagement =
      "employee-resignation-management";
  static const resignationPolicy = "company-resignation-policy-settings";
  static const terminationPolicy = "company-termination-policy-settings";
  static const employeeTerminationManagement =
      "employee-termination-management";
  static const salaryAppraisal = "salary-appraisal";
  static const employeeSalaryIncrementRequest =
      "employee-salary-increment-request";
  static const employeeSalaryIncrementManagement =
      "employee-salary-increment-management";
  static const salaryIncrementSignatoryLayer =
      "salary-increment-signatory-layer";
  static const salaryIncrementApproval = "salary-increment-approval";
  static const hrSalaryAppraisal = "hr-salary-appraisal";
  static const coreHr = "core-hr";
  static const generateDocuments = "generate-documents";
  static const companySalaryAppraisalSettings =
      "company-salary-appraisal-settings";
  static const automatedSalaryAppraisals = "auto-created-appraisals";
  static const encashmentSignatoryLayers = "encashment-signatory-layers";
  static const myEncashmentRequests = "employee-encashment";
  static const encashmentApproval = "encashment-approval";
  static const employeeSpecificHolidays = "employee-specific-holidays";
  static const hrEncashment = "hr-encashment";
  static const employeeWorkingLocationTransfer =
      "employee-working-location-transfer";
  static const employeeWorkingLocationTransferApproval =
      "employee-working-location-transfer-approval";
  static const employeeWorkingLocationTransferSignatory =
      "employee-working-location-transfer-signatory";
  static const employeeWorkingLocationTransferManagement =
      "employee-working-location-transfer-management";
  static const myWorkingLocationTransferRequests =
      "employee-working-location-transfer-request";
  static const accounting = "accounting";
  static const accountingConfiguration = "accounting-configuration";
  static const chartOfAccounts = "chart-of-accounts";
  static const voucherTypeManagement = "voucher-type-management";
  static const voucherManagement = "voucher-management";
  static const projectManagement = "project-management";
  static const projectTypes = "project-types";
  static const project = "project";
  static const projectWorks = "project-works";
  static const boqManagement = "boq-management";
  static const boqItems = "boq-items";
  static const budgetManagement = "budget-management";
  static const budgetItems = "budget-items";
  static const assetCategory = "asset-category";
  static const assetSubCategory = "asset-sub-category";
  static const assetFieldRequirement = "asset-field-requirement";
  static const assetSubCategorySignatory = "asset-subcategory-signatory";
  static const asset = "asset";
  static const myAssetRequests = "my-asset-requests";
  static const allAssetRequests = "all-asset-requests";
  static const assetAssignment = "asset-assignment";
  static const myAssetReturnRequests = "my-asset-return-requests";
  static const allAssetReturnRequests = "asset-return-request";
  static const assetMeterReading = "asset-meter-reading";
  static const assetFuelLog = "asset-fuel-log";
  static const assetWorkLog = "asset-work-log";
  static const assetMaintenancePlan = "asset-maintenance-plan";
  static const employeeLoanRequest = "employee-loan-request";
  static const employeeSalaryAdvanceRequest = "employee-salary-advance-request";
  static const salaryAdvance = "salary-advance";
  static const salaryAdvanceSettings = "salary-advance-settings";
  static const salaryAdvanceSignatory = "salary-advance-signatory";
  static const salaryAdvanceApproval = "salary-advance-approval";
  static const salaryAdvanceReports = "salary-advance-reports";
  static const loanSettings = "loan-settings";
  static const loanSignatory = "loan-signatory";
  static const loanApproval = "loan-approval";
  static const loanManagement = "loan-management";
  static const myLoans = "my-loans";
  static const erpSignatory = "erp-signatory";
  static const erpSignatoryEngine = "erp-signatory-engine";
  static const erpSignatoryLayers = "erp-signatory-layers";
  static const requisitionList = "requisition-list";
  static const approvedRequisitions = "approved-requisitions";
  static const dailySiteRequisitions = "daily-site-requisitions";

  /// Opens the summarizer page; what can be done there is under [topSheet].
  static const requisitionSummarizer = "requisition-summarizer";
  static const requisitionReports = "requisition-reports";
  static const topSheet = "top-sheet";
  static const raisedRequisitionsForPurchase =
      "raised-requisitions-for-purchase";
  static const requestForQuotation = "request-for-quotation";
  static const supplierQuotation = "supplier-quotation";
  static const comparativeStatement = "comparative-statement";
  static const purchaseOrder = "purchase-order";
  static const termsAndConditions = "terms-and-conditions";
  static const procurementAccountingConfig = "procurement-accounting-config";
  static const vendorBill = "vendor-bill";
  static const vendorAdjustment = "vendor-adjustment";
  static const procurementReports = "procurement-reports";

  // Inventory Management
  static const unitOfMeasurement = "unit-of-measurement";
  static const uomConversion = "uom-conversion";
  static const itemCategory = "item-category";
  static const itemSubCategory = "item-sub-category";
  static const item = "item";
  static const serial = "serial";
  static const batch = "batch";

  /// Its `export` action guards every inventory report and list export.
  static const inventoryReports = "inventory-reports";
}

class PermissionAction {
  static const assign = "assign";
  static const view = "view";
  static const pendingRequest = "pending_request";
  static const create = "create";
  static const calculate = "calculate";

  /// Payroll Run only: previewing a run without creating one.
  static const simulate = "simulate";
  static const update = "update";
  static const delete = "delete";
  static const export = "export";

  /// Chart of Accounts only: the raw-data JSON file, on top of `export`.
  static const exportJson = "export-json";
  static const import = "import";
  static const approve = "approve";
  static const finalize = "finalize";
  static const markAsPay = "mark-as-pay";

  /// Payroll Disbursement only: stopping a salary, and (separately, so that
  /// whoever stops one need not be who restarts it) releasing the stop.
  static const hold = "hold";
  static const releaseHold = "release-hold";
  static const reject = "reject";
  static const analysis = "analysis";
  static const generate = "generate";
  static const preview = "preview";
  static const reverse = "reverse";
  static const returnItem = "return-item";
  static const excelExport = "excel_export";
  static const bulkUpload = "bulk-upload";

  /// Payroll Run's record sheet: changing an employee's Monthly Salary on it
  /// needs this on top of `update` (the server refuses the save otherwise).
  static const editMonthlySalary = "edit-monthly-salary";

  /// The job-based bulk upload framework gates every route with one action
  /// per format; employees only have the Excel one.
  static const bulkUploadExcel = "bulk-upload-excel";
  static const bulkUploadCsv = "bulk-upload-csv";
  static const bulkUploadJson = "bulk-upload-json";

  /// Mess fooding's bulk upload is guarded by `bulk_upload` (underscore), a
  /// different action from `bulk-upload` as far as the backend is concerned.
  static const bulkUploadSnakeCase = "bulk_upload";
  static const override = "override";
  static const exportSystemGenerated = "export-system-generated";
  static const viewSalaryAppraisals = "view_salary_appraisals";
  static const viewSalaryRequests = "view_salary_requests";
  static const lockUnlockAttendance = "lock_unlock_attendance";
  static const createHRMUser = "create_hrm_user";
  static const locationPermission = "location-permission";

  /// Handing out, or stripping, the whole catalogue at once (roles and users).
  static const grantAll = "grant-all";
  static const revokeAll = "revoke-all";
  static const auditView = "audit-view";
  static const auditViewModel = "audit-view-model";
  static const disburse = "disburse";
  static const resolve = "resolve";
  static const bulk = "bulk";
  static const accountCodeEdit = "account_code_edit";
  static const submit = "submit";
  static const resubmit = "resubmit";
  static const cancel = "cancel";

  /// Vendor Adjustment only: booking an approved adjustment to the ledger.
  static const post = "post";
  static const publish = "publish";
}
