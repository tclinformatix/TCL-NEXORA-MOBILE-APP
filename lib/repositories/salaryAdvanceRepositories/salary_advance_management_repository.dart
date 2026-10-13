import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/audit_history_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class SalaryAdvanceManagementRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  SalaryAdvanceManagementRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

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
  }) async {
    final params = <String, dynamic>{
      if (static_) 'static': true,
      if (companyId != null) 'company_id': companyId,
      if (employee) 'employee': true,
      if (employeeSearch != null && employeeSearch.isNotEmpty)
        'employee_search': employeeSearch,
      if (payPeriod) 'pay_period': true,
      if (payPeriodSearch != null && payPeriodSearch.isNotEmpty)
        'pay_period_search': payPeriodSearch,
      if (payPeriod && employeeId != null && employeeId.isNotEmpty)
        'employee_id': employeeId,
      ...?employeePageParams,
      ...?payPeriodPageParams,
    };

    final response = await _apiService.get(
      ApiEndpoints.salaryAdvanceManagementUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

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
            _apiService.extractMessage(decoded) ??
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
  }) async {
    final params = <String, dynamic>{
      if (companyId != null) 'company_id': companyId,
      if (employeeId != null && employeeId.isNotEmpty)
        'employee_id': employeeId,
      if (status != null && status.isNotEmpty) 'status': status,
      if (payPeriodId != null) 'pay_period_id': payPeriodId,
      if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
      if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.salaryAdvanceManagementFetch,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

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
            _apiService.extractMessage(decoded) ??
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
    final response = await _apiService.post(
      ApiEndpoints.salaryAdvanceManagementCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDetailModel.fromJson(
      _decodeOrThrow(response, 'Failed to create salary advance'),
    );
  }

  /// Success is HTTP 204 with an empty body (so there is no message to read);
  /// a refusal is `{"error": "..."}`, read by `ApiService.extractMessage`.
  Future<String?> deleteSalaryAdvance(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.salaryAdvanceManagementDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return _apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to delete salary advance',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryAdvanceManagementHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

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
            _apiService.extractMessage(decoded) ??
            'Failed to fetch salary advance history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── Bulk Disburse ─────────────────────────────────────────────────────────

  Future<List<SalaryAdvanceErpBankAccountModel>> fetchErpBankAccounts({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryAdvanceManagementErpBankAccounts,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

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
            _apiService.extractMessage(decoded) ??
            'Failed to fetch ERP bank accounts',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<List<SalaryAdvanceErpCashAccountModel>> fetchErpCashAccounts({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryAdvanceManagementErpCashAccounts,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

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
            _apiService.extractMessage(decoded) ??
            'Failed to fetch ERP cash accounts',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<List<SalaryAdvanceErpChequeBookModel>> fetchErpChequeBooks({
    required int companyId,
    String? bankAccountId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryAdvanceManagementErpChequeBooks,
      queryParams: {
        'company_id': companyId,
        if (bankAccountId != null && bankAccountId.isNotEmpty)
          'bank_account_id': bankAccountId,
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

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
            _apiService.extractMessage(decoded) ??
            'Failed to fetch ERP cheque books',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<SalaryAdvanceDisburseBatchResult> disburseBatch(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.salaryAdvanceManagementDisburseBatch,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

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
            _apiService.extractMessage(decoded) ??
            'Failed to disburse selected salary advances',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── Advance Overview ─────────────────────────────────────────────────────

  Future<SalaryAdvanceOverviewResponse> fetchOverview({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.salaryAdvanceManagementOverview,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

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
            _apiService.extractMessage(decoded) ??
            'Failed to fetch advance overview',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── Importable Emergency Records (create modal) ──────────────────────────

  /// One page of the company's `NOT_MIGRATED` emergency advance records.
  /// [pageParams] is the previous page's `nextPageQueryParams`, merged in
  /// verbatim (it already carries `company_id`, `page`, `page_size`, …).
  Future<UtilsPaginatedList<SalaryAdvanceEmergencyRecordModel>>
  fetchImportableEmergencyRecords({
    required int companyId,
    String? employeeId,
    String? search,
    int pageSize = 50,
    Map<String, dynamic>? pageParams,
  }) async {
    final json = await _getJson(
      ApiEndpoints.salaryAdvanceManagementImportableEmergencyRecords,
      queryParams: {
        'company_id': companyId,
        'page_size': pageSize,
        if (employeeId != null && employeeId.isNotEmpty)
          'employee_id': employeeId,
        if (search != null && search.isNotEmpty) 'search': search,
        ...?pageParams,
      },
      failureMessage: 'Failed to fetch emergency advance records',
    );
    return UtilsPaginatedList.fromJson(
      json,
      SalaryAdvanceEmergencyRecordModel.fromJson,
    );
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
    final json = await _getJson(
      ApiEndpoints.salaryAdvanceManagementCompanyStatistics,
      queryParams: {
        'company_id': companyId,
        if (payPeriodId != null) 'pay_period_id': payPeriodId,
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
      await _getJson(
        ApiEndpoints.salaryAdvanceManagementDetails(id.toString()),
        failureMessage: 'Failed to fetch salary advance details',
      ),
    );
  }

  Future<SalaryAdvanceEmployeeStatistics> fetchEmployeeStatistics(
    int advanceId,
  ) async {
    return SalaryAdvanceEmployeeStatistics.fromJson(
      await _getJson(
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
      await _getJson(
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
    final response = await _apiService.put(
      ApiEndpoints.salaryAdvanceManagementUpdate(id.toString()),
      data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDetailModel.fromJson(
      _decodeOrThrow(response, 'Failed to update salary advance'),
    );
  }

  Future<SalaryAdvanceDetailModel> submitSalaryAdvance(int id) async {
    final response = await _apiService.post(
      ApiEndpoints.salaryAdvanceManagementSubmit(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDetailModel.fromJson(
      _decodeOrThrow(response, 'Failed to submit salary advance'),
    );
  }

  /// Blocking: if ERP refuses, nothing is written and the advance stays
  /// APPROVED — the thrown message is ERP's own and is worth showing in full.
  Future<SalaryAdvanceDisburseResult> disburseSalaryAdvance(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.salaryAdvanceManagementDisburse(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAdvanceDisburseResult.fromJson(
      _decodeOrThrow(response, 'Failed to disburse the salary advance'),
    );
  }

  /// [disbursementId] is the AdvanceDisbursement id, not the advance's.
  Future<SalaryAdvanceVoidResult> voidDisbursement(
    int disbursementId, {
    String reason = '',
    bool voidSiblings = false,
  }) async {
    final response = await _apiService.post(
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
      _decodeOrThrow(response, 'Failed to void the disbursement'),
    );
  }

  /// Never throws: the download still works without the picker, which is all a
  /// failed call here costs.
  Future<SalaryAdvanceApplicationTemplates?> fetchApplicationTemplates(
    int id,
  ) async {
    try {
      return SalaryAdvanceApplicationTemplates.fromJson(
        await _getJson(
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
    return _download(
      endpoint: templateId == null
          ? endpoint
          : '$endpoint?template_id=$templateId',
      fileName: 'salary_advance_application_$id',
      failureMessage: 'Failed to download the salary advance application',
    );
  }

  Future<DownloadResult> downloadStatementPdf(int id) {
    return _download(
      endpoint: ApiEndpoints.salaryAdvanceManagementStatementPdf(id.toString()),
      fileName: 'salary_advance_statement_$id',
      failureMessage: 'Failed to download the advance statement',
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  Future<DownloadResult> _download({
    required String endpoint,
    required String fileName,
    required String failureMessage,
  }) async {
    final url = _apiService.absoluteUrl(backend: backend, endpoint: endpoint);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    try {
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: '${fileName}_$timestamp.pdf',
        mimeType: MimeType.pdf,
      );
    } on DioException catch (error) {
      final decoded = _apiService.safeDecode(error.response?.data);
      throw ApiException(
        statusCode: error.response?.statusCode,
        message: _apiService.extractMessage(decoded) ?? failureMessage,
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<Map<String, dynamic>> _getJson(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String failureMessage,
  }) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
    );
    return _decodeOrThrow(response, failureMessage);
  }

  /// The decoded body of a 2xx [response] (an empty map for no body); throws
  /// [ApiException] carrying the backend's message otherwise.
  Map<String, dynamic> _decodeOrThrow(
    Response<dynamic> response,
    String failureMessage,
  ) {
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      return decoded is Map<String, dynamic> ? decoded : const {};
    }
    throw ApiException(
      statusCode: status,
      message: _apiService.extractMessage(decoded) ?? failureMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
