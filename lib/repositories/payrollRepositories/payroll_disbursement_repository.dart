import 'package:dio/dio.dart' show CancelToken;
import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_disbursement_settings_models.dart';
import '../../models/payroll/payroll_run_models.dart'
    show PayrollEmergencyRecords;
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../providers/salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// Payroll Disbursement: the queue, one run's records / payments / holds, and
/// the writes that pay or hold a salary (`payroll/disbursement/`).
///
/// Also the ERP lookups the pay form's account pickers read, which are the
/// payroll run's own proxies (gated on `mark-as-pay`, the same permission that
/// lets a person pay at all).
class PayrollDisbursementRepository implements ErpDisbursementLookups {
  final ApiService _apiService;
  final BackendSource backend;

  PayrollDisbursementRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  bool _isOk(int? status) => status != null && status >= 200 && status < 300;

  ApiException _failure(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<dynamic> _get(
    String url,
    String failure, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      url,
      queryParams: query == null || query.isEmpty ? null : query,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      throw _failure(response.statusCode, decoded, failure);
    }
    return decoded;
  }

  Future<Map<String, dynamic>> _post(
    String url,
    Map<String, dynamic> body,
    String failure,
  ) async {
    final response = await _apiService.post(
      url,
      data: body,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      throw _failure(response.statusCode, decoded, failure);
    }
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  /// Query values the server should only see when they mean something.
  Map<String, dynamic> _query(Map<String, dynamic> params) => {
    for (final e in params.entries)
      if (e.value != null && e.value.toString().isNotEmpty) e.key: e.value,
  };

  // ── Filters ───────────────────────────────────────────────────────────────

  Future<PayrollDisbursementStaticUtils> fetchStaticUtils() async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementUtils,
      'Failed to load the companies',
      query: {'static': true},
    );
    return PayrollDisbursementStaticUtils.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// The company's locations and / or pay periods, in one request when both
  /// are asked for. [pageParams] is a previous page's `nextPageQueryParams`.
  Future<PayrollDisbursementScopedUtils> fetchScopedUtils({
    required int companyId,
    bool location = false,
    bool payPeriod = false,
    String? locationSearch,
    String? payPeriodSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementUtils,
      'Failed to load the filter options',
      query: {
        'company_id': companyId,
        if (location) 'location': true,
        if (payPeriod) 'pay_period': true,
        if (locationSearch != null && locationSearch.isNotEmpty)
          'location_search': locationSearch,
        if (payPeriodSearch != null && payPeriodSearch.isNotEmpty)
          'pay_period_search': payPeriodSearch,
        ...?pageParams,
      },
    );
    return PayrollDisbursementScopedUtils.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  // ── The queue ─────────────────────────────────────────────────────────────

  Future<PayrollRunListPage> fetchRuns({
    required int companyId,
    int? locationId,
    int? payPeriodId,
    String? search,
    int page = 1,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementRuns,
      'Failed to load the payroll runs',
      query: _query({
        'company_id': companyId,
        'location_id': locationId,
        'pay_period_id': payPeriodId,
        'search': search,
        'page': page,
        'page_size': pageSize,
      }),
      cancelToken: cancelToken,
    );
    return PayrollRunListPage.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
      pageSize,
    );
  }

  Future<PayrollDisbursementSummary> fetchSummary({
    required int companyId,
    int? locationId,
    int? payPeriodId,
    String? search,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementSummary,
      'Failed to load the disbursement totals',
      query: _query({
        'company_id': companyId,
        'location_id': locationId,
        'pay_period_id': payPeriodId,
        'search': search,
      }),
    );
    return PayrollDisbursementSummary.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// The company's disbursement defaults, readable by anyone who may pay.
  Future<PayrollDisbursementSettingsModel> fetchSettings({
    required int companyId,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementSettingsRead,
      'Failed to load the disbursement defaults',
      query: {'company_id': companyId},
    );
    return PayrollDisbursementSettingsModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  // ── One run ───────────────────────────────────────────────────────────────

  Future<PayrollDisbursementRun> fetchRun(int runId) async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementRun('$runId'),
      'Failed to load the payroll run',
    );
    return PayrollDisbursementRun.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// The emergency requests open for this run's people and period
  /// (`emergency-advance-payouts/for-run/`). Needs the emergency permission.
  Future<PayrollEmergencyRecords> fetchEmergencyRecords(int runId) async {
    final decoded = await _get(
      ApiEndpoints.emergencyAdvancePayoutForRun,
      'Failed to load the emergency requests',
      query: {'payroll_run_id': runId},
    );
    return PayrollEmergencyRecords.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// The run's records. With [page] the answer is one page; without it, the
  /// whole filtered run (what the pay form needs to build its batch).
  Future<PayrollRecordsPage> fetchRecords(
    int runId, {
    String state = PayrollRecordState.all,
    int? locationId,
    int? payrollGroupId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementRecords('$runId'),
      'Failed to load the records',
      query: _query({
        'state': state,
        'location_id': locationId,
        // Members of the payroll group (a screen filter only).
        'payroll_group_id': payrollGroupId,
        'start_date': startDate,
        'end_date': endDate,
        'search': search,
        'page': page,
        'page_size': page == null ? null : pageSize,
      }),
      cancelToken: cancelToken,
    );
    return PayrollRecordsPage.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
      pageSize,
    );
  }

  Future<PayrollPaymentsPage> fetchPayments(
    int runId, {
    String? search,
    int page = 1,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementPayments('$runId'),
      'Failed to load the payments',
      query: _query({'search': search, 'page': page, 'page_size': pageSize}),
      cancelToken: cancelToken,
    );
    return PayrollPaymentsPage.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
      pageSize,
    );
  }

  /// The salary holds of one run ([runId]) or of a whole company ([companyId]).
  Future<PayrollHoldsPage> fetchHolds({
    int? runId,
    int? companyId,
    String? status,
    String? search,
    int page = 1,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementHolds,
      'Failed to load the salary holds',
      query: _query({
        if (runId != null) 'run_id': runId else 'company_id': companyId,
        'status': status,
        'search': search,
        'page': page,
        'page_size': pageSize,
      }),
      cancelToken: cancelToken,
    );
    return PayrollHoldsPage.fromJson(decoded, pageSize);
  }

  /// The company's active payroll groups, for the records filter.
  Future<List<PayrollGroupOption>> fetchPayrollGroups(int companyId) async {
    final decoded = await _get(
      ApiEndpoints.payrollGroupOptions,
      'Failed to load the payroll groups',
      query: _query({'company_id': companyId}),
    );
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(PayrollGroupOption.fromJson)
        .toList(growable: false);
  }

  Future<List<PayrollHoldCategory>> fetchHoldCategories() async {
    final decoded = await _get(
      ApiEndpoints.payrollDisbursementHoldCategories,
      'Failed to load the hold reasons',
    );
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(PayrollHoldCategory.fromJson)
        .toList(growable: false);
  }

  /// Whether ERP can take a posting for the company. Never throws a refusal at
  /// the page: an unreadable answer is "unknown".
  Future<PayrollErpReadiness> fetchErpReadiness(int companyId) async {
    final decoded = await _get(
      ApiEndpoints.payrollRunErpAccountingStatus,
      'Failed to check the accounting setup',
      query: {'company_id': companyId},
    );
    return PayrollErpReadiness.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  // ── Bank advices ──────────────────────────────────────────────────────────

  Future<List<PayrollBankAdvice>> fetchBankAdvices(int runId) async {
    final decoded = await _get(
      ApiEndpoints.bankAdviceList,
      'Failed to load the bank advices',
      query: {'payroll_run_id': runId},
    );
    final raw = decoded is Map<String, dynamic> ? decoded['results'] : decoded;
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(PayrollBankAdvice.fromJson)
        .toList(growable: false);
  }

  /// Who one letter tells the bank to pay (the list leaves its lines out).
  Future<List<PayrollBankAdviceLine>> fetchBankAdviceLines(int adviceId) async {
    final decoded = await _get(
      ApiEndpoints.bankAdviceDetail('$adviceId'),
      'Failed to load the bank advice',
    );
    final lines = decoded is Map<String, dynamic> ? decoded['lines'] : null;
    if (lines is! List) return const [];
    return lines
        .whereType<Map<String, dynamic>>()
        .map(PayrollBankAdviceLine.fromJson)
        .toList(growable: false);
  }

  // ── Writes ────────────────────────────────────────────────────────────────

  /// `{employee_ids, payment_date, amounts?, disbursement}` — see the pay form.
  Future<PayrollDisburseResult> disburse(
    int runId,
    Map<String, dynamic> body,
  ) async {
    final decoded = await _post(
      ApiEndpoints.payrollDisbursementDisburse('$runId'),
      body,
      'Disbursement failed',
    );
    return PayrollDisburseResult.fromJson(decoded);
  }

  /// `{employee_ids, category, reason}`; answers the message to toast.
  Future<String> holdSalaries(int runId, Map<String, dynamic> body) async {
    final decoded = await _post(
      ApiEndpoints.payrollDisbursementHold('$runId'),
      body,
      'Could not hold the salary',
    );
    return decoded['message']?.toString() ?? 'Salary put on hold.';
  }

  /// `{hold_ids, note}`; answers the message to toast.
  Future<String> releaseHolds(Map<String, dynamic> body) async {
    final decoded = await _post(
      ApiEndpoints.payrollDisbursementReleaseHolds,
      body,
      'Could not release the hold',
    );
    return decoded['message']?.toString() ?? 'Hold released.';
  }

  // ── ERP pickers ───────────────────────────────────────────────────────────

  @override
  Future<List<SalaryAdvanceErpBankAccountModel>> fetchErpBankAccounts({
    required int companyId,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollRunErpBankAccounts,
      'Failed to load the bank accounts',
      query: {'company_id': companyId},
    );
    final raw = decoded is Map<String, dynamic>
        ? decoded['bank_accounts']
        : null;
    return _list(raw, SalaryAdvanceErpBankAccountModel.fromJson);
  }

  @override
  Future<List<SalaryAdvanceErpCashAccountModel>> fetchErpCashAccounts({
    required int companyId,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollRunErpCashAccounts,
      'Failed to load the cash accounts',
      query: {'company_id': companyId},
    );
    final raw = decoded is Map<String, dynamic>
        ? decoded['cash_accounts']
        : null;
    return _list(raw, SalaryAdvanceErpCashAccountModel.fromJson);
  }

  @override
  Future<List<SalaryAdvanceErpChequeBookModel>> fetchErpChequeBooks({
    required int companyId,
    String? bankAccountId,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollRunErpChequeBooks,
      'Failed to load the cheque books',
      query: _query({
        'company_id': companyId,
        'bank_account_id': bankAccountId,
      }),
    );
    final raw = decoded is Map<String, dynamic>
        ? decoded['cheque_books']
        : null;
    return _list(raw, SalaryAdvanceErpChequeBookModel.fromJson);
  }

  /// The free pages of one cheque book, in page order — so the disburser can
  /// choose the page a cheque is written on instead of always the next one.
  @override
  Future<List<PayrollChequeLeaf>> fetchErpChequeLeaves({
    required int companyId,
    required String chequeBookId,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollRunErpChequeLeaves,
      'Failed to load the cheque pages',
      query: {'company_id': companyId, 'cheque_book_id': chequeBookId},
    );
    final raw = decoded is Map<String, dynamic> ? decoded['leaves'] : null;
    return _list(raw, PayrollChequeLeaf.fromJson);
  }

  List<T> _list<T>(dynamic raw, T Function(Map<String, dynamic>) parse) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(parse)
        .toList(growable: false);
  }
}
