import 'package:dio/dio.dart' show CancelToken;
import 'dart:convert';

import '../../models/audit_history_models.dart';
import '../../models/payroll/payroll_disbursement_models.dart'
    show PayrollChequeLeaf;
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../providers/salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../../utils/pagination_utils.dart';
import 'salary_advance_repository_base.dart';

class SalaryAdvanceManagementRepository extends SalaryAdvanceRepositoryBase
    implements ErpDisbursementLookups {
  SalaryAdvanceManagementRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// Fetches `GET /salary-advances/utils/`. Each optional flag/param only
  /// contributes the corresponding data to the response.
  ///
  /// [employeePageParams]/[payPeriodPageParams], when provided (typically
  /// `UtilsPaginatedList.nextPageQueryParams` from a previous page), are
  /// merged in verbatim to request the next page of a paginated sub-list
  /// without hardcoding its page-param name.
  ///
  /// [employeeId] only matters together with [payPeriod]: the pay periods are
  /// then judged against that employee's own payroll, and each carries
  /// `approved_payroll_run_id`.
  ///
  /// Only the periods an advance can still be recovered from are listed, which
  /// is what the forms want. A list filter asks for [allPayPeriods].
  Future<SalaryAdvanceUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? employeePageParams,
    bool payPeriod = false,
    String? payPeriodSearch,
    String? employeeId,
    Map<String, dynamic>? payPeriodPageParams,
    bool allPayPeriods = false,
  }) async {
    final params = <String, dynamic>{
      if (static_) 'static': true,
      'company_id': ?companyId,
      if (employee) 'employee': true,
      if (employeeSearch != null && employeeSearch.isNotEmpty)
        'employee_search': employeeSearch,
      if (payPeriod) 'pay_period': true,
      if (payPeriod && allPayPeriods) 'all_pay_periods': true,
      if (payPeriodSearch != null && payPeriodSearch.isNotEmpty)
        'pay_period_search': payPeriodSearch,
      if (payPeriod && employeeId != null && employeeId.isNotEmpty)
        'employee_id': employeeId,
      ...?employeePageParams,
      ...?payPeriodPageParams,
    };

    final response = await apiService.get(
      ApiEndpoints.salaryAdvanceManagementUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return SalaryAdvanceUtilsResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to fetch salary advance utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<SalaryAdvanceListResponseModel> fetchSalaryAdvances({
    int? companyId,
    String? employeeId,
    String? status,
    int? payPeriodId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': ?companyId,
      if (employeeId != null && employeeId.isNotEmpty)
        'employee_id': employeeId,
      if (status != null && status.isNotEmpty) 'status': status,
      'pay_period_id': ?payPeriodId,
      if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
      if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
      if (search != null && search.isNotEmpty) 'search': search,
      'page': ?page,
      'page_size': pageSize,
    };

    final response = await apiService.get(
      ApiEndpoints.salaryAdvanceManagementFetch,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return SalaryAdvanceListResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to fetch salary advances',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  /// Returns the created advance (same shape as the details response), so the
  /// caller can open it.
  Future<SalaryAdvanceDetailModel> createSalaryAdvance(
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.post(
      ApiEndpoints.salaryAdvanceManagementCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to create salary advance'),
    );
  }

  /// Success is HTTP 204 with an empty body (so there is no message to read);
  /// a refusal is `{"error": "..."}`, read by `ApiService.extractMessage`.
  Future<String?> deleteSalaryAdvance(int pk) async {
    final response = await apiService.delete(
      ApiEndpoints.salaryAdvanceManagementDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to delete salary advance',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await apiService.get(
      ApiEndpoints.salaryAdvanceManagementHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid salary advance history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: SalaryAdvanceHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to fetch salary advance history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── Bulk Disburse ─────────────────────────────────────────────────────────

  @override
  Future<List<SalaryAdvanceErpBankAccountModel>> fetchErpBankAccounts({
    required int companyId,
  }) async {
    final response = await apiService.get(
      ApiEndpoints.salaryAdvanceManagementErpBankAccounts,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      final raw = decoded is Map<String, dynamic>
          ? decoded['bank_accounts'] as List<dynamic>?
          : null;
      return (raw ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceErpBankAccountModel.fromJson)
          .toList(growable: false);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to fetch ERP bank accounts',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  @override
  Future<List<SalaryAdvanceErpCashAccountModel>> fetchErpCashAccounts({
    required int companyId,
  }) async {
    final response = await apiService.get(
      ApiEndpoints.salaryAdvanceManagementErpCashAccounts,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      final raw = decoded is Map<String, dynamic>
          ? decoded['cash_accounts'] as List<dynamic>?
          : null;
      return (raw ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceErpCashAccountModel.fromJson)
          .toList(growable: false);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to fetch ERP cash accounts',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  @override
  Future<List<PayrollChequeLeaf>> fetchErpChequeLeaves({
    required int companyId,
    required String chequeBookId,
  }) async {
    final json = await getJson(
      ApiEndpoints.salaryAdvanceManagementErpChequeLeaves,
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

  @override
  Future<List<SalaryAdvanceErpChequeBookModel>> fetchErpChequeBooks({
    required int companyId,
    String? bankAccountId,
  }) async {
    final response = await apiService.get(
      ApiEndpoints.salaryAdvanceManagementErpChequeBooks,
      queryParams: {
        'company_id': companyId,
        if (bankAccountId != null && bankAccountId.isNotEmpty)
          'bank_account_id': bankAccountId,
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      final raw = decoded is Map<String, dynamic>
          ? decoded['cheque_books'] as List<dynamic>?
          : null;
      return (raw ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceErpChequeBookModel.fromJson)
          .toList(growable: false);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to fetch ERP cheque books',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<SalaryAdvanceDisburseBatchResult> disburseBatch(
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.post(
      ApiEndpoints.salaryAdvanceManagementDisburseBatch,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return SalaryAdvanceDisburseBatchResult.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to disburse selected salary advances',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── Advance Overview ─────────────────────────────────────────────────────

  Future<SalaryAdvanceOverviewResponse> fetchOverview({
    required int companyId,
  }) async {
    final response = await apiService.get(
      ApiEndpoints.salaryAdvanceManagementOverview,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return SalaryAdvanceOverviewResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to fetch advance overview',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── Advance headroom (create / edit form) ────────────────────────────────

  /// How much [employeeId] may advance against [payPeriodId]
  /// (`GET advance-headroom/`): the basic-salary and projected-net-pay caps, the
  /// loans the period recovers, and why nothing can be advanced when that is so.
  ///
  /// [excludeAdvanceId] is the draft being edited, so it doesn't count against
  /// itself. [loanAdjustments] (`[{loan, amount}]`, `0` = skip) prices the salary
  /// with HR's skipped or reduced loan installments; null means "as saved on the
  /// excluded advance", an empty list means none. [outstandingSkips]
  /// (`[{run, key, source}]`) leaves those carried-forward deductions out of the
  /// limit, with the same null / empty meaning.
  Future<EmergencyAdvanceHeadroomEvaluation> fetchAdvanceHeadroom({
    required String employeeId,
    required int payPeriodId,
    int? excludeAdvanceId,
    List<Map<String, dynamic>>? loanAdjustments,
    List<Map<String, dynamic>>? outstandingSkips,
  }) async {
    final json = await getJson(
      ApiEndpoints.salaryAdvanceManagementAdvanceHeadroom,
      queryParams: {
        'employee': employeeId,
        'recovery_start_period': payPeriodId,
        'exclude_advance': ?excludeAdvanceId,
        if (loanAdjustments != null)
          'loan_adjustments': jsonEncode(loanAdjustments),
        if (outstandingSkips != null)
          'outstanding_skips': jsonEncode(outstandingSkips),
      },
      failureMessage: 'Could not work out the advance limit',
    );
    final evaluation = EmergencyAdvanceHeadroomEvaluation.tryParse(json);
    if (evaluation == null) {
      throw ApiException(message: 'Could not work out the advance limit');
    }
    return evaluation;
  }

  // ── Pay Period Detail (company-statistics) ───────────────────────────────

  /// `pay_period` is `null` when [payPeriodId] wasn't sent. The backend
  /// overrides [startDate]/[endDate] with the period's own dates when it was.
  Future<SalaryAdvancePayPeriodStatistics?> fetchPayPeriodStatistics({
    required int companyId,
    int? payPeriodId,
    String? startDate,
    String? endDate,
  }) async {
    final json = await getJson(
      ApiEndpoints.salaryAdvanceManagementCompanyStatistics,
      queryParams: {
        'company_id': companyId,
        'pay_period_id': ?payPeriodId,
        if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
        if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
      },
      failureMessage: 'Failed to fetch pay period details',
    );
    return SalaryAdvancePayPeriodStatistics.tryParse(json['pay_period']);
  }

  // ── Details screen ───────────────────────────────────────────────────────

  Future<SalaryAdvanceDetailModel> fetchDetails(int id) async {
    return SalaryAdvanceDetailModel.fromJson(
      await getJson(
        ApiEndpoints.salaryAdvanceManagementDetails(id.toString()),
        failureMessage: 'Failed to fetch salary advance details',
      ),
    );
  }

  Future<SalaryAdvanceEmployeeStatistics> fetchEmployeeStatistics(
    int advanceId,
  ) async {
    return SalaryAdvanceEmployeeStatistics.fromJson(
      await getJson(
        ApiEndpoints.salaryAdvanceManagementEmployeeStatistics,
        queryParams: {'advance_id': advanceId},
        failureMessage: 'Failed to fetch the recovery schedule',
      ),
    );
  }

  Future<SalaryAdvanceDisbursementsModel> fetchDisbursements(
    int advanceId,
  ) async {
    return SalaryAdvanceDisbursementsModel.fromJson(
      await getJson(
        ApiEndpoints.salaryAdvanceManagementDisbursements(advanceId.toString()),
        failureMessage: "Failed to fetch this advance's disbursements",
      ),
    );
  }

  /// `PUT` (a partial update, DRAFT advances only).
  Future<SalaryAdvanceDetailModel> updateSalaryAdvance(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.put(
      ApiEndpoints.salaryAdvanceManagementUpdate(id.toString()),
      data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to update salary advance'),
    );
  }

  Future<SalaryAdvanceDetailModel> submitSalaryAdvance(int id) async {
    final response = await apiService.post(
      ApiEndpoints.salaryAdvanceManagementSubmit(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to submit salary advance'),
    );
  }

  /// Blocking: if ERP refuses, nothing is written and the advance stays
  /// APPROVED — the thrown message is ERP's own and is worth showing in full.
  Future<SalaryAdvanceDisburseResult> disburseSalaryAdvance(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.post(
      ApiEndpoints.salaryAdvanceManagementDisburse(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDisburseResult.fromJson(
      decodeOrThrow(response, 'Failed to disburse the salary advance'),
    );
  }

  /// Pays what is left of the advance as part of its period's approved salary,
  /// through payroll's own mark-as-paid. [payment] is the pay window's
  /// `{payment_date, disbursement}`; without it the company's disbursement
  /// settings choose the method and accounts and it is dated today. Nothing is
  /// paid when this throws.
  Future<SalaryAdvanceConvertResult> convertToSalaryPayment(
    int id, {
    Map<String, dynamic>? payment,
  }) async {
    final response = await apiService.post(
      ApiEndpoints.salaryAdvanceManagementConvertToSalaryPayment(id.toString()),
      data: payment ?? const <String, dynamic>{},
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceConvertResult.fromJson(
      decodeOrThrow(response, 'The conversion did not go through'),
    );
  }

  /// [disbursementId] is the AdvanceDisbursement id, not the advance's.
  Future<SalaryAdvanceVoidResult> voidDisbursement(
    int disbursementId, {
    String reason = '',
    bool voidSiblings = false,
  }) async {
    final response = await apiService.post(
      ApiEndpoints.salaryAdvanceManagementVoidDisbursement(
        disbursementId.toString(),
      ),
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

  /// Never throws: the download still works without the picker, which is all a
  /// failed call here costs.
  Future<SalaryAdvanceApplicationTemplates?> fetchApplicationTemplates(
    int id,
  ) async {
    try {
      return SalaryAdvanceApplicationTemplates.fromJson(
        await getJson(
          ApiEndpoints.salaryAdvanceManagementApplicationTemplates(
            id.toString(),
          ),
          failureMessage: 'Failed to fetch application templates',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<DownloadResult> downloadApplicationPdf(int id, {int? templateId}) {
    final endpoint = ApiEndpoints.salaryAdvanceManagementApplicationPdf(
      id.toString(),
    );
    return download(
      endpoint: templateId == null
          ? endpoint
          : '$endpoint?template_id=$templateId',
      fileName: 'salary_advance_application_$id',
      failureMessage: 'Failed to download the salary advance application',
    );
  }

  Future<DownloadResult> downloadStatementPdf(int id) {
    return download(
      endpoint: ApiEndpoints.salaryAdvanceManagementStatementPdf(id.toString()),
      fileName: 'salary_advance_statement_$id',
      failureMessage: 'Failed to download the advance statement',
    );
  }
}
