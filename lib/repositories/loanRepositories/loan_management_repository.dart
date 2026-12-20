import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/loan/loan_details_models.dart';
import '../../models/loan/loan_management_models.dart';
import '../../models/payroll/payroll_disbursement_models.dart'
    show PayrollChequeLeaf;
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../providers/salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import '../salaryAdvanceRepositories/salary_advance_repository_base.dart';

/// Loan Management (`loan/…`, guarded by `loan-management`).
///
/// It runs on the salary advance repositories' plumbing
/// ([SalaryAdvanceRepositoryBase]) and returns the salary advance models for
/// everything the two modules share — the option lists, the ERP account
/// pickers and the disbursement contract — and loan models for the rest.
class LoanManagementRepository extends SalaryAdvanceRepositoryBase
    implements ErpDisbursementLookups {
  LoanManagementRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// `GET loan/utils/`. Each optional flag only contributes its own list.
  ///
  /// [employeePageParams] / [payPeriodPageParams] / [loanTypePageParams] are a
  /// previous page's `nextPageQueryParams`, merged in verbatim to ask for the
  /// next page without hardcoding the page-param names.
  Future<LoanUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? employeePageParams,
    bool payPeriod = false,
    String? payPeriodSearch,
    Map<String, dynamic>? payPeriodPageParams,
    bool loanType = false,
    String? loanTypeSearch,
  }) async {
    final json = await getJson(
      ApiEndpoints.loanManagementUtils,
      queryParams: {
        if (static_) 'static': true,
        'company_id': ?companyId,
        if (employee) 'employee': true,
        if (employeeSearch != null && employeeSearch.isNotEmpty)
          'employee_search': employeeSearch,
        if (payPeriod) 'pay_period': true,
        if (payPeriodSearch != null && payPeriodSearch.isNotEmpty)
          'pay_period_search': payPeriodSearch,
        if (loanType) 'loan_type': true,
        if (loanTypeSearch != null && loanTypeSearch.isNotEmpty)
          'loan_type_search': loanTypeSearch,
        ...?employeePageParams,
        ...?payPeriodPageParams,
      },
      failureMessage: 'Failed to fetch loan utils',
    );
    return LoanUtilsResponse.fromJson(json);
  }

  Future<LoanListResponseModel> fetchLoans({
    int? companyId,
    String? employeeId,
    String? status,
    int? loanTypeId,
    int? payPeriodId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final json = await getJson(
      ApiEndpoints.loanManagementFetch,
      queryParams: {
        'company_id': ?companyId,
        if (employeeId != null && employeeId.isNotEmpty)
          'employee_id': employeeId,
        if (status != null && status.isNotEmpty) 'status': status,
        'loan_type_id': ?loanTypeId,
        'pay_period_id': ?payPeriodId,
        if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
        if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
        if (search != null && search.isNotEmpty) 'search': search,
        'page': ?page,
        'page_size': pageSize,
      },
      failureMessage: 'Failed to fetch loans',
      cancelToken: cancelToken,
    );
    return LoanListResponseModel.fromJson(json);
  }

  /// When the repayment of a new loan of [loanTypeId] for [employeeId] could
  /// start. Never throws: it only pre-fills a date the user can still change,
  /// so a failed call costs nothing but the suggestion.
  Future<LoanSuggestedStart?> fetchSuggestedStart({
    required int loanTypeId,
    required String employeeId,
  }) async {
    try {
      return LoanSuggestedStart.fromJson(
        await getJson(
          ApiEndpoints.loanManagementSuggestiveRecovery,
          queryParams: {'loan_type': loanTypeId, 'employee_id': employeeId},
          failureMessage: 'Could not suggest a repayment start date',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Returns the created loan (same shape as the details response).
  Future<LoanDetailModel> createLoan(Map<String, dynamic> data) async {
    final response = await apiService.post(
      ApiEndpoints.loanManagementCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return LoanDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to create the loan request'),
    );
  }

  /// `PATCH` (a partial update, DRAFT loans only).
  Future<LoanDetailModel> updateLoan(int id, Map<String, dynamic> data) async {
    final response = await apiService.patch(
      ApiEndpoints.loanManagementUpdate(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return LoanDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to update the loan request'),
    );
  }

  Future<LoanDetailModel> submitLoan(int id) async {
    final response = await apiService.post(
      ApiEndpoints.loanManagementSubmit(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return LoanDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to submit the loan request'),
    );
  }

  /// Success is HTTP 204 with an empty body; a refusal is `{"error": "..."}`.
  Future<void> deleteLoan(int id) async {
    final response = await apiService.delete(
      ApiEndpoints.loanManagementDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    decodeOrThrow(response, 'Failed to delete the loan request');
  }

  Future<AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>>
  fetchHistoryById(int id) async {
    final json = await getJson(
      ApiEndpoints.loanManagementHistoryById(id.toString()),
      failureMessage: 'Failed to fetch loan history',
    );
    return AuditHistoryByIdResponse.fromJson(
      json: json,
      moduleDataParser: SalaryAdvanceHistoryByIdData.fromJson,
    );
  }

  // ── Details screen ───────────────────────────────────────────────────────

  Future<LoanDetailModel> fetchDetails(int id) async {
    return LoanDetailModel.fromJson(
      await getJson(
        ApiEndpoints.loanManagementDetails(id.toString()),
        failureMessage: 'Failed to fetch loan details',
      ),
    );
  }

  /// The repayment schedule of [loanId] and the borrower's other loans. The
  /// endpoint derives the employee from the loan.
  Future<LoanEmployeeStatistics> fetchEmployeeStatistics(int loanId) async {
    return LoanEmployeeStatistics.fromJson(
      await getJson(
        ApiEndpoints.loanManagementEmployeeStatistics,
        queryParams: {'loan_id': loanId},
        failureMessage: 'Failed to fetch the repayment schedule',
      ),
    );
  }

  /// The amortization table. Empty (and so no tab) for any loan disbursed with
  /// interest off.
  Future<LoanAmortization> fetchInstallmentSchedule(int loanId) async {
    return LoanAmortization.fromJson(
      await getJson(
        ApiEndpoints.loanManagementInstallmentSchedule(loanId.toString()),
        failureMessage: 'Failed to fetch the amortization schedule',
      ),
    );
  }

  Future<SalaryAdvanceDisbursementsModel> fetchDisbursements(int loanId) async {
    return SalaryAdvanceDisbursementsModel.fromJson(
      await getJson(
        ApiEndpoints.loanManagementDisbursements(loanId.toString()),
        failureMessage: "Failed to fetch this loan's disbursements",
      ),
    );
  }

  /// Blocking: if ERP refuses, nothing is written and the loan stays APPROVED —
  /// the thrown message is ERP's own and is worth showing in full.
  Future<SalaryAdvanceDisburseResult> disburseLoan(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.post(
      ApiEndpoints.loanManagementDisburse(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDisburseResult.fromJson(
      decodeOrThrow(response, 'Failed to disburse the loan'),
    );
  }

  Future<SalaryAdvanceDisburseBatchResult> disburseBatch(
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.post(
      ApiEndpoints.loanManagementDisburseBatch,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDisburseBatchResult.fromJson(
      decodeOrThrow(response, 'Failed to disburse the selected loans'),
    );
  }

  /// [disbursementId] is the LoanDisbursement id, not the loan's.
  Future<SalaryAdvanceVoidResult> voidDisbursement(
    int disbursementId, {
    String reason = '',
    bool voidSiblings = false,
  }) async {
    final response = await apiService.post(
      ApiEndpoints.loanManagementVoidDisbursement(disbursementId.toString()),
      data: {
        if (reason.isNotEmpty) 'reason': reason,
        if (voidSiblings) 'void_siblings': true,
      },
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceVoidResult.fromJson(
      decodeOrThrow(response, 'Failed to void the disbursement'),
    );
  }

  // ── ERP account pickers (disburse) ───────────────────────────────────────

  @override
  Future<List<SalaryAdvanceErpBankAccountModel>> fetchErpBankAccounts({
    required int companyId,
  }) async {
    final json = await getJson(
      ApiEndpoints.loanManagementErpBankAccounts,
      queryParams: {'company_id': companyId},
      failureMessage: 'Failed to fetch ERP bank accounts',
    );
    return _list(
      json['bank_accounts'],
      SalaryAdvanceErpBankAccountModel.fromJson,
    );
  }

  @override
  Future<List<SalaryAdvanceErpCashAccountModel>> fetchErpCashAccounts({
    required int companyId,
  }) async {
    final json = await getJson(
      ApiEndpoints.loanManagementErpCashAccounts,
      queryParams: {'company_id': companyId},
      failureMessage: 'Failed to fetch ERP cash accounts',
    );
    return _list(
      json['cash_accounts'],
      SalaryAdvanceErpCashAccountModel.fromJson,
    );
  }

  @override
  Future<List<SalaryAdvanceErpChequeBookModel>> fetchErpChequeBooks({
    required int companyId,
    String? bankAccountId,
  }) async {
    final json = await getJson(
      ApiEndpoints.loanManagementErpChequeBooks,
      queryParams: {
        'company_id': companyId,
        if (bankAccountId != null && bankAccountId.isNotEmpty)
          'bank_account_id': bankAccountId,
      },
      failureMessage: 'Failed to fetch ERP cheque books',
    );
    return _list(
      json['cheque_books'],
      SalaryAdvanceErpChequeBookModel.fromJson,
    );
  }

  @override
  Future<List<PayrollChequeLeaf>> fetchErpChequeLeaves({
    required int companyId,
    required String chequeBookId,
  }) async {
    final json = await getJson(
      ApiEndpoints.loanManagementErpChequeLeaves,
      queryParams: {'company_id': companyId, 'cheque_book_id': chequeBookId},
      failureMessage: 'Failed to load the cheque pages',
    );
    final leaves = json['leaves'];
    if (leaves is! List) return const [];
    return leaves
        .whereType<Map<String, dynamic>>()
        .map(PayrollChequeLeaf.fromJson)
        .toList(growable: false);
  }

  static List<T> _list<T>(dynamic raw, T Function(Map<String, dynamic>) parse) {
    if (raw is! List) return const [];
    return raw.whereType<Map<String, dynamic>>().map(parse).toList();
  }

  // ── Overview / Pay Period Detail ─────────────────────────────────────────

  /// `GET loan/dashboard/company-summary/` — the same payload as the advance
  /// dashboard, plus `by_type`.
  Future<SalaryAdvanceOverviewResponse> fetchOverview({
    required int companyId,
  }) async {
    return SalaryAdvanceOverviewResponse.fromJson(
      await getJson(
        ApiEndpoints.loanManagementOverview,
        queryParams: {'company_id': companyId},
        failureMessage: 'Failed to fetch the loan overview',
      ),
    );
  }

  /// `pay_period` is `null` when [payPeriodId] wasn't sent.
  Future<LoanPayPeriodStatistics?> fetchPayPeriodStatistics({
    required int companyId,
    int? payPeriodId,
    String? startDate,
    String? endDate,
  }) async {
    final json = await getJson(
      ApiEndpoints.loanManagementCompanyStatistics,
      queryParams: {
        'company_id': companyId,
        'pay_period_id': ?payPeriodId,
        if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
        if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
      },
      failureMessage: 'Failed to fetch pay period details',
    );
    return LoanPayPeriodStatistics.tryParse(json['pay_period']);
  }

  // ── Documents ────────────────────────────────────────────────────────────

  /// Never throws: the download still works without the picker, which is all a
  /// failed call here costs.
  Future<SalaryAdvanceApplicationTemplates?> fetchApplicationTemplates(
    int id,
  ) async {
    try {
      return SalaryAdvanceApplicationTemplates.fromJson(
        await getJson(
          ApiEndpoints.loanManagementApplicationTemplates(id.toString()),
          failureMessage: 'Failed to fetch application templates',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<DownloadResult> downloadApplicationPdf(int id, {int? templateId}) {
    final endpoint = ApiEndpoints.loanManagementApplicationPdf(id.toString());
    return download(
      endpoint: templateId == null
          ? endpoint
          : '$endpoint?template_id=$templateId',
      fileName: 'loan_application_$id',
      failureMessage: 'Failed to download the loan application',
    );
  }

  Future<DownloadResult> downloadStatementPdf(int id) {
    return download(
      endpoint: ApiEndpoints.loanManagementStatementPdf(id.toString()),
      fileName: 'loan_statement_$id',
      failureMessage: 'Failed to download the loan statement',
    );
  }
}
