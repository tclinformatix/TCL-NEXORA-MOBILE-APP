import 'package:dio/dio.dart';

import '../../models/audit_history_models.dart';
import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../models/payroll/payroll_run_records_models.dart';
import '../../models/payroll/payroll_run_simulation_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import 'tax_summary_repository.dart' show TaxExportFormat;

/// The run's own reports, as the export sheet lists them.
enum PayrollRunExportType {
  payroll('Payroll Report', 'Export payroll records with salary details'),
  disbursement(
    'Disbursement Report',
    'Comprehensive report with employee breakdown and summary totals',
  ),
  locations(
    'Location-wise Reports',
    'Location-wise payroll summary for the company',
  ),
  tax(
    'Tax Reports by Location',
    'Tax deduction reports grouped by location and payroll run',
  ),
  compare(
    'Compare Payroll Runs',
    'Compare this payroll run with other payroll runs',
  );

  final String label;
  final String description;

  const PayrollRunExportType(this.label, this.description);

  /// Whether the report can be narrowed to some of the run's locations.
  bool get takesLocations =>
      this == payroll || this == locations || this == tax;
}

/// The HTTP client of the Payroll Run feature (`payroll-runs/`, plus the
/// run-scoped reads under `payroll-calculation-skips/`, `payroll-sync-issues/`
/// and `emergency-advance-payouts/`). One method per endpoint; no UI state.
class PayrollRunRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  PayrollRunRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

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

  Future<Map<String, dynamic>> _getMap(
    String url,
    String failure, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    final decoded = await _get(
      url,
      failure,
      query: query,
      cancelToken: cancelToken,
    );
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> _post(
    String url,
    String failure, {
    Map<String, dynamic>? body,
  }) async {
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

  /// `utils/?static=true`: the companies and the status choices.
  Future<PayrollRunUtils> fetchUtils() async {
    return PayrollRunUtils.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunUtils,
        'Failed to load the payroll run filters',
        query: {'static': true},
      ),
    );
  }

  /// The company's locations, pay periods and / or runs, in one request when
  /// several are asked for. [pageParams] is a previous page's
  /// `nextPageQueryParams`.
  Future<PayrollRunScopedUtils> fetchScopedUtils({
    required int companyId,
    bool location = false,
    bool payPeriod = false,
    bool payrollRun = false,
    String? locationSearch,
    String? payPeriodSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    return PayrollRunScopedUtils.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunUtils,
        'Failed to load the filter options',
        query: {
          'company_id': companyId,
          if (location) 'location': true,
          if (payPeriod) 'pay_period': true,
          if (payrollRun) 'payroll_run': true,
          if (locationSearch != null && locationSearch.isNotEmpty)
            'location_search': locationSearch,
          if (payPeriodSearch != null && payPeriodSearch.isNotEmpty)
            'pay_period_search': payPeriodSearch,
          ...?pageParams,
        },
      ),
    );
  }

  // ── The list ──────────────────────────────────────────────────────────────

  Map<String, dynamic> _listFilters({
    required int companyId,
    int? locationId,
    int? payPeriodId,
    String? status,
    String? startDate,
    String? endDate,
    String? search,
  }) => _query({
    'company_id': companyId,
    'location_id': locationId,
    'pay_period_id': payPeriodId,
    'status': status,
    'start_date': startDate,
    'end_date': endDate,
    'search': search,
  });

  /// `fetch/`: `company_id` is mandatory; the date range filters on the pay
  /// period's own dates; `search` is a fuzzy match on the run. Newest first.
  Future<PayrollRunListResponse> fetchRuns({
    required int companyId,
    int? locationId,
    int? payPeriodId,
    String? status,
    String? startDate,
    String? endDate,
    String? search,
    int page = 1,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return PayrollRunListResponse.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunFetch,
        'Failed to load the payroll runs',
        query: {
          ..._listFilters(
            companyId: companyId,
            locationId: locationId,
            payPeriodId: payPeriodId,
            status: status,
            startDate: startDate,
            endDate: endDate,
            search: search,
          ),
          'page': page,
          'page_size': pageSize,
        },
        cancelToken: cancelToken,
      ),
      pageSize,
    );
  }

  /// `status-summary/`: every status under the other filters (the status
  /// filter itself is ignored server-side), for the pipeline strip.
  Future<PayrollRunStatusSummary> fetchStatusSummary({
    required int companyId,
    int? locationId,
    int? payPeriodId,
    String? startDate,
    String? endDate,
    String? search,
  }) async {
    return PayrollRunStatusSummary.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunStatusSummary,
        'Failed to load the pipeline totals',
        query: _listFilters(
          companyId: companyId,
          locationId: locationId,
          payPeriodId: payPeriodId,
          startDate: startDate,
          endDate: endDate,
          search: search,
        ),
      ),
    );
  }

  // ── One run ───────────────────────────────────────────────────────────────

  Future<PayrollRunDetail> fetchDetails(int pk) async {
    return PayrollRunDetail.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunDetails('$pk'),
        'Failed to load the payroll run',
      ),
    );
  }

  /// `POST create/` — `{company, location[], pay_period, run_name, notes,
  /// employees[]}`. Answers the new run's id.
  Future<int?> createRun(Map<String, dynamic> data) async {
    final json = await _post(
      ApiEndpoints.payrollRunCreate,
      'Failed to create the payroll run',
      body: data,
    );
    final id = json['id'];
    return id is int ? id : int.tryParse(id?.toString() ?? '');
  }

  /// `PATCH {pk}/update/`. Refused once the run is past Calculated.
  Future<void> updateRun(int pk, Map<String, dynamic> data) async {
    final response = await _apiService.patch(
      ApiEndpoints.payrollRunUpdate('$pk'),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to update the payroll run',
      );
    }
  }

  /// `DELETE {pk}/delete/` — 204. Only a draft may go.
  Future<void> deleteRun(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.payrollRunDelete('$pk'),
      requiresAuth: true,
      backend: backend,
    );
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete the payroll run',
      );
    }
  }

  Future<AuditHistoryByIdResponse<PayrollRunHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final decoded = await _get(
      ApiEndpoints.payrollRunHistoryById('$pk'),
      'Failed to fetch the payroll run history',
    );
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(message: 'Invalid payroll run history response');
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: PayrollRunHistoryByIdData.fromJson,
    );
  }

  // ── Create: who the run would cover ───────────────────────────────────────

  /// `verify/`: everyone eligible at [locationIds] for the pay period — the
  /// run's whole default list, never narrowed by a search.
  Future<List<PayrollRunCandidate>> verify({
    required int companyId,
    required int payPeriodId,
    required List<int> locationIds,
  }) async {
    final json = await _getMap(
      ApiEndpoints.payrollRunVerify,
      'Failed to verify the employees',
      query: {
        'company_id': companyId,
        'pay_period_id': payPeriodId,
        // Comma-separated: the server splits it, whatever the list encoding.
        'location_ids': locationIds.join(','),
      },
    );
    final raw = json['included_employees'];
    return [
      if (raw is List)
        for (final entry in raw)
          if (entry is Map)
            PayrollRunCandidate.fromJson(entry.cast<String, dynamic>()),
    ];
  }

  /// `verify/excluded/`: everyone at the locations the run leaves out, each
  /// with the rule that applies to them. Paginated and server-searched.
  Future<PayrollRunExcludedPage> fetchExcluded({
    required int companyId,
    required int payPeriodId,
    required List<int> locationIds,
    int page = 1,
    String? search,
  }) async {
    return PayrollRunExcludedPage.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunVerifyExcluded,
        'Failed to load the excluded employees',
        query: _query({
          'company_id': companyId,
          'pay_period_id': payPeriodId,
          'location_ids': locationIds.join(','),
          'page': page,
          'page_size': 10,
          'employee_search': search,
        }),
      ),
    );
  }

  // ── Calculate / finalize ──────────────────────────────────────────────────

  /// `{pk}/recovery-preview/` (needs `create`).
  Future<PayrollRecoveryPreview> fetchRecoveryPreview(int pk) async {
    return PayrollRecoveryPreview.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunRecoveryPreview('$pk'),
        'Failed to build the recovery preview',
      ),
    );
  }

  /// `payroll-employees/?payroll_run_id=` — the run's roster. Gated on
  /// `mark-as-pay` server-side, so a caller without it gets a 403.
  Future<List<PayrollRunRosterEmployee>> fetchRosterEmployees(int pk) async {
    final decoded = await _get(
      ApiEndpoints.payrollRunEmployees,
      'Failed to load the employees of this payroll run',
      query: {'payroll_run_id': pk},
    );
    return PayrollRunRosterEmployee.listOf(decoded);
  }

  /// `POST {pk}/calculate/` (needs `calculate`). Deletes and rebuilds every
  /// record of the run.
  Future<PayrollRunCalculationResult> calculate(
    int pk,
    Map<String, dynamic> data,
  ) async {
    return PayrollRunCalculationResult.fromJson(
      await _post(
        ApiEndpoints.payrollRunCalculate('$pk'),
        'Failed to calculate the payroll',
        body: data,
      ),
    );
  }

  /// `POST {pk}/finalize/` (needs `finalize`). Refused while an employee of
  /// the run cannot be charged to a cost centre.
  Future<void> finalize(int pk) async {
    await _post(
      ApiEndpoints.payrollRunFinalize('$pk'),
      'Failed to finalize the payroll run',
    );
  }

  // ── Accounting ────────────────────────────────────────────────────────────

  Future<PayrollRunVouchers> fetchVouchers(int pk) async {
    return PayrollRunVouchers.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunErpVouchers('$pk'),
        'Failed to load the ledger vouchers',
      ),
    );
  }

  /// `POST {pk}/retry-vouchers/` (needs `finalize`). Safe to press twice: only
  /// a failed voucher is re-posted.
  Future<PayrollRetryVouchersResult> retryVouchers(int pk) async {
    return PayrollRetryVouchersResult.fromJson(
      await _post(
        ApiEndpoints.payrollRunRetryVouchers('$pk'),
        'Could not retry the voucher posting',
      ),
    );
  }

  Future<PayrollRunCoverage> fetchCoverage(int pk) async {
    return PayrollRunCoverage.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunCostCenterCoverage('$pk'),
        'Failed to check the cost centres',
      ),
    );
  }

  /// The company's active payroll groups with their members, for the records
  /// sheet's group filter (`payroll-groups/options/`, which the run permission
  /// may read). A screen filter only: nothing the server computes or exports
  /// depends on it.
  Future<List<PayrollGroupOption>> fetchPayrollGroups(int companyId) async {
    final decoded = await _get(
      ApiEndpoints.payrollGroupOptions,
      'Failed to load the payroll groups',
      query: {'company_id': companyId},
    );
    if (decoded is! List) return const [];
    return [
      for (final entry in decoded)
        if (entry is Map<String, dynamic>) PayrollGroupOption.fromJson(entry),
    ];
  }

  Future<PayrollErpReadiness> fetchErpReadiness(int companyId) async {
    return PayrollErpReadiness.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunErpAccountingStatus,
        'Failed to check the accounting setup',
        query: {'company_id': companyId},
      ),
    );
  }

  /// The salary advice letters raised against the run.
  Future<List<PayrollBankAdvice>> fetchAdvices(int pk) async {
    final decoded = await _get(
      ApiEndpoints.bankAdviceList,
      'Failed to load the bank advices',
      query: {'payroll_run_id': pk},
    );
    final raw = decoded is Map<String, dynamic> ? decoded['results'] : decoded;
    return [
      if (raw is List)
        for (final entry in raw)
          if (entry is Map)
            PayrollBankAdvice.fromJson(entry.cast<String, dynamic>()),
    ];
  }

  // ── Warnings ──────────────────────────────────────────────────────────────

  Future<PayrollCalculationSkips> fetchSkips(int runId) async {
    return PayrollCalculationSkips.fromJson(
      await _getMap(
        ApiEndpoints.payrollCalculationSkipsForRun,
        'Failed to load the skipped employees',
        query: {'payroll_run_id': runId},
      ),
    );
  }

  /// [mode] is `snooze` (24 hours) or `dismiss` (until the next calculation).
  Future<void> dismissSkip(int skipId, String mode) async {
    await _post(
      ApiEndpoints.payrollCalculationSkipDismiss('$skipId'),
      'Could not dismiss',
      body: {'mode': mode},
    );
  }

  Future<PayrollSyncIssues> fetchSyncIssues(int runId) async {
    return PayrollSyncIssues.fromJson(
      await _getMap(
        ApiEndpoints.payrollSyncIssuesForRun,
        'Failed to load the changed payroll inputs',
        query: {'payroll_run_id': runId},
      ),
    );
  }

  /// [mode] is `snooze` (24 hours) or `dismiss` (until it changes again).
  Future<void> dismissSyncIssue(int issueId, String mode) async {
    await _post(
      ApiEndpoints.payrollSyncIssueDismiss('$issueId'),
      'Could not dismiss',
      body: {'mode': mode},
    );
  }

  /// Recalculates these records from their current inputs, discarding manual
  /// edits made on them in this run.
  Future<void> recalculateRecords(List<int> recordIds) async {
    await _post(
      ApiEndpoints.payrollRecordsRecalculate,
      'Recalculation failed',
      body: {'payroll_record_ids': recordIds},
    );
  }

  Future<PayrollEmergencyRecords> fetchEmergencyRecords(int runId) async {
    return PayrollEmergencyRecords.fromJson(
      await _getMap(
        ApiEndpoints.emergencyAdvancePayoutForRun,
        'Failed to load the emergency requests',
        query: {'payroll_run_id': runId},
      ),
    );
  }

  // ── The run's records ─────────────────────────────────────────────────────

  /// The run export's Summary of Salary page, over the saved records.
  Future<PayrollRunSummary> fetchRunSummary(int runId) async {
    return PayrollRunSummary.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunSummary('$runId'),
        'Failed to load the payroll summary',
      ),
    );
  }

  /// Every record of the run, unpaged: the sheet edits the whole run.
  Future<List<PayrollSheetRecord>> fetchSheetRecords(int runId) async {
    final decoded = await _get(
      ApiEndpoints.payrollRecordsFetchAll,
      'Failed to load the payroll records',
      query: {'payroll_run_id': runId, 'payroll_run': runId},
    );
    final list = decoded is List ? decoded : const [];
    return [
      for (final item in list)
        if (item is Map<String, dynamic>) PayrollSheetRecord(item),
    ];
  }

  /// Saves whole rows (see [PayrollSheetRecord.savePayload]); the answer is
  /// every row as the server recalculated it.
  Future<List<PayrollSheetRecord>> updateSheetRecords(
    List<Map<String, dynamic>> rows,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.payrollRecordsUpdate,
      data: {'payroll_records': rows},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      // A refused row says why in `failed_updates`, not in `error`.
      var message = _apiService.extractMessage(decoded);
      if (decoded is Map && decoded['failed_updates'] is List) {
        final first = (decoded['failed_updates'] as List)
            .whereType<Map>()
            .map((f) => f['error']?.toString() ?? '')
            .firstWhere((e) => e.isNotEmpty, orElse: () => '');
        if (first.isNotEmpty) message = first;
      }
      throw ApiException(
        statusCode: response.statusCode,
        message: message ?? 'Failed to save the change',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
    return [
      if (decoded is List)
        for (final item in decoded)
          if (item is Map<String, dynamic>) PayrollSheetRecord(item),
    ];
  }

  Future<void> deleteRecord(int recordId) async {
    final response = await _apiService.delete(
      ApiEndpoints.payrollRecordDelete('$recordId'),
      requiresAuth: true,
      backend: backend,
    );
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete the payroll record',
      );
    }
  }

  /// Who could still join the (already calculated) run.
  Future<List<PayrollAddableEmployee>> fetchAddableEmployees(
    int runId, {
    int? locationId,
    String? search,
  }) async {
    final decoded = await _get(
      ApiEndpoints.payrollRunAddableEmployees('$runId'),
      'Failed to load the eligible employees',
      query: _query({'location_ids': locationId, 'search': search}),
    );
    return [
      if (decoded is List)
        for (final item in decoded)
          if (item is Map<String, dynamic>)
            PayrollAddableEmployee.fromJson(item),
    ];
  }

  /// Adds these employees and calculates only them; everyone else's record,
  /// manual edits included, is left as it is.
  Future<PayrollAddEmployeesResult> addEmployees(
    int runId,
    List<String> employeeIds,
  ) async {
    return PayrollAddEmployeesResult.fromJson(
      await _post(
        ApiEndpoints.payrollRunAddEmployees('$runId'),
        'Failed to add the employees',
        body: {'employee_ids': employeeIds, 'location_ids': const <int>[]},
      ),
    );
  }

  // ── Simulations ───────────────────────────────────────────────────────────

  /// Runs the real calculation and rolls it back: nothing is created.
  Future<PayrollSimulationResult> simulate(Map<String, dynamic> data) async {
    return PayrollSimulationResult.fromJson(
      await _post(
        ApiEndpoints.payrollRunSimulate,
        'Simulation failed',
        body: data,
      ),
    );
  }

  /// Saves a copy under a name. The server re-runs the calculation, so the
  /// answer carries the saved (current) figures and `totals_changed`.
  Future<PayrollSimulationResult> saveSimulation(
    Map<String, dynamic> data,
  ) async {
    return PayrollSimulationResult.fromJson(
      await _post(
        ApiEndpoints.payrollRunSimulations,
        'Failed to save the simulation',
        body: data,
      ),
    );
  }

  Future<PayrollSimulationPage> fetchSimulations({
    required int companyId,
    int? payPeriodId,
    String? search,
    int page = 1,
    int pageSize = 10,
  }) async {
    return PayrollSimulationPage.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunSimulations,
        'Failed to load the saved simulations',
        query: _query({
          'company_id': companyId,
          'pay_period_id': payPeriodId,
          'search': search,
          'page': page,
          'page_size': pageSize,
        }),
      ),
    );
  }

  Future<PayrollSimulationResult> fetchSimulation(int id) async {
    return PayrollSimulationResult.fromJson(
      await _getMap(
        ApiEndpoints.payrollRunSimulation('$id'),
        'Failed to load the simulation',
      ),
    );
  }

  Future<void> deleteSimulation(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.payrollRunSimulation('$id'),
      requiresAuth: true,
      backend: backend,
    );
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete the simulation',
      );
    }
  }

  // ── Exports ───────────────────────────────────────────────────────────────

  String _exportUrl(String endpoint, Map<String, dynamic> params) {
    final query = <String, String>{
      for (final entry in params.entries)
        if (entry.value != null && entry.value.toString().isNotEmpty)
          entry.key: entry.value.toString(),
    };
    return _apiService.absoluteUrl(
      backend: backend,
      endpoint: Uri(path: endpoint, queryParameters: query).toString(),
    );
  }

  /// The pay period summary across the company's runs
  /// (`export-pay-period-summary/`). Note the params are `company` and
  /// `pay_period`, not the `_id` spellings the list uses.
  String buildPayPeriodSummaryUrl({
    required int companyId,
    required int payPeriodId,
    required bool systemGenerated,
    required TaxExportFormat format,
  }) {
    return _exportUrl(ApiEndpoints.payrollRunExportPayPeriodSummary, {
      'company': companyId,
      'pay_period': payPeriodId,
      'system_generated': systemGenerated,
      'type': format.param,
      'export_format': format.param,
    });
  }

  /// One of the run's reports. [locationIds] narrows the three that take
  /// locations; [employeeIds] *or* [excludeEmployeeIds] (whichever is shorter)
  /// narrows the payroll report; [compareRunIds] is the comparison's other
  /// side; [singleTable] puts every employee of the payroll report in one table
  /// (`group_by=none`) instead of one per location.
  String buildRunExportUrl({
    required PayrollRunExportType type,
    required TaxExportFormat format,
    required int companyId,
    required int runId,
    required bool systemGenerated,
    List<int> locationIds = const [],
    List<String> employeeIds = const [],
    List<String> excludeEmployeeIds = const [],
    bool includeZeroTax = false,
    List<int> compareRunIds = const [],
    bool singleTable = false,
  }) {
    if (type == PayrollRunExportType.compare) {
      return _exportUrl(ApiEndpoints.payrollRunExportCompare, {
        'base_payroll_run': runId,
        'comparison_runs': compareRunIds.join(','),
        'export_format': format.param,
        'system_generated': systemGenerated,
      });
    }

    final endpoint = switch (type) {
      PayrollRunExportType.payroll => ApiEndpoints.payrollRunExportPayroll,
      PayrollRunExportType.disbursement =>
        ApiEndpoints.payrollRunExportMainReport,
      PayrollRunExportType.locations =>
        ApiEndpoints.payrollRunExportLocationReports,
      _ => ApiEndpoints.payrollRunExportTaxReport,
    };
    return _exportUrl(endpoint, {
      'company': companyId,
      'payroll_run': runId,
      'system_generated': systemGenerated,
      if (type.takesLocations && locationIds.isNotEmpty)
        'locations': locationIds.join(','),
      if (type == PayrollRunExportType.payroll && employeeIds.isNotEmpty)
        'employee_ids': employeeIds.join(','),
      if (type == PayrollRunExportType.payroll && excludeEmployeeIds.isNotEmpty)
        'exclude_employee_ids': excludeEmployeeIds.join(','),
      // One table for everyone instead of one per location; the server's
      // default is per location, so only this choice is sent.
      if (type == PayrollRunExportType.payroll && singleTable)
        'group_by': 'none',
      if (type == PayrollRunExportType.tax) ...{
        'include_zero_tax': includeZeroTax,
        'export_format': format.param,
      } else
        'type': format.param,
    });
  }

  /// Saves [url] to Downloads as `[name]_<timestamp>.<ext>`.
  Future<DownloadResult> download({
    required String url,
    required String name,
    required TaxExportFormat format,
  }) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    try {
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: '${name}_$stamp.${format.extension}',
        mimeType: format.mimeType,
      );
    } on DioException catch (error) {
      final decoded = _apiService.safeDecode(error.response?.data);
      throw ApiException(
        statusCode: error.response?.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to download the report',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}
