import '../../models/audit_history_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class SalaryAdvanceManagementRepository {
  final ApiService _apiService;
  final BackendSource backend;

  SalaryAdvanceManagementRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  /// Fetches `GET /salary-advances/utils/`. Each optional flag/param only
  /// contributes the corresponding data to the response.
  ///
  /// [employeePageParams]/[payPeriodPageParams], when provided (typically
  /// `UtilsPaginatedList.nextPageQueryParams` from a previous page), are
  /// merged in verbatim to request the next page of a paginated sub-list
  /// without hardcoding its page-param name.
  Future<SalaryAdvanceUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? employeePageParams,
    bool payPeriod = false,
    String? payPeriodSearch,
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

  Future<void> createSalaryAdvance(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.salaryAdvanceManagementCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode == null ||
        response.statusCode! < 200 ||
        response.statusCode! >= 300) {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to create salary advance',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  /// Response is `{"message": "..."}` on success or `{"error": "..."}` on
  /// failure — both read by `ApiService.extractMessage`.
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
}
