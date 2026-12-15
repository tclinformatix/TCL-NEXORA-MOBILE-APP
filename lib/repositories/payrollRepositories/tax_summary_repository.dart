import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/payroll/tax_common_models.dart';
import '../../models/payroll/tax_summary_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The two formats the tax exports come in (`export_format=pdf|excel`).
enum TaxExportFormat {
  pdf('pdf', 'pdf'),
  excel('excel', 'xlsx');

  /// What the backend's `export_format` param is called.
  final String param;
  final String extension;

  const TaxExportFormat(this.param, this.extension);

  MimeType get mimeType =>
      this == TaxExportFormat.pdf ? MimeType.pdf : MimeType.microsoftExcel;
}

class TaxSummaryRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  TaxSummaryRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  bool _isSuccess(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;

  ApiException _failure(
    int? statusCode,
    dynamic decoded,
    String fallbackMessage,
  ) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallbackMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<dynamic> _get(
    String endpoint,
    String fallbackMessage, {
    Map<String, dynamic>? queryParams,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, fallbackMessage);
    }
    return decoded;
  }

  /// `GET tax/utils/?static=true` — the companies the user may use.
  Future<TaxCompaniesUtils> fetchUtils() async {
    final decoded = await _get(
      ApiEndpoints.taxSummaryUtils,
      'Failed to fetch tax summary filters',
      queryParams: {'static': true},
    );
    return TaxCompaniesUtils.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET tax/utils/?company_id=…&location=true` — the location filter, 20 a
  /// page and server-searched (`location_search`). [pageParams] is the previous
  /// page's `nextPageQueryParams`; only its cursor is forwarded.
  Future<UtilsPaginatedList<TaxScopeOption>> fetchLocationOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      'location': true,
      if (search != null && search.isNotEmpty) 'location_search': search,
    };
    final page = pageParams?['locations_page'];
    if (page != null) params['locations_page'] = page;

    final decoded = await _get(
      ApiEndpoints.taxSummaryUtils,
      'Failed to fetch locations',
      queryParams: params,
    );
    return UtilsPaginatedList.fromJson(
      decoded is Map<String, dynamic> ? decoded['locations'] : null,
      TaxScopeOption.location,
    );
  }

  /// `GET tax/fetch-all/` — the company's payroll runs. `company_id` is
  /// mandatory server-side. The fiscal dates are `YYYY-MM-DD`: a run is kept
  /// when its fiscal year starts on/after [fiscalStart] and ends on/before
  /// [fiscalEnd].
  Future<TaxSummaryListResponse> fetchPayrollRuns({
    required int companyId,
    int? locationId,
    String? fiscalStart,
    String? fiscalEnd,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final decoded = await _get(
      ApiEndpoints.taxSummaryFetch,
      'Failed to fetch payroll runs',
      queryParams: {
        'company_id': companyId,
        if (locationId != null) 'location_id': locationId,
        if (fiscalStart != null && fiscalStart.isNotEmpty)
          'fiscal_start_year': fiscalStart,
        if (fiscalEnd != null && fiscalEnd.isNotEmpty)
          'fiscal_end_year': fiscalEnd,
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      cancelToken: cancelToken,
    );
    return TaxSummaryListResponse.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET tax/fiscal-year-summary/`. The backend answers an empty body when no
  /// run falls in the range, which reads as an all-zero summary.
  Future<TaxFiscalYearSummary> fetchFiscalYearSummary({
    required int companyId,
    required String fiscalStart,
    required String fiscalEnd,
  }) async {
    final decoded = await _get(
      ApiEndpoints.taxSummaryFiscalYear,
      'Failed to fetch the fiscal year summary',
      queryParams: {
        'company_id': companyId,
        'fiscal_start_year': fiscalStart,
        'fiscal_end_year': fiscalEnd,
      },
    );
    if (decoded is! Map<String, dynamic>) {
      return TaxFiscalYearSummary.empty(
        start: DateTime.tryParse(fiscalStart),
        end: DateTime.tryParse(fiscalEnd),
      );
    }
    return TaxFiscalYearSummary.fromJson(decoded);
  }

  /// `GET tax/{run}/payroll-run-summary/`.
  Future<TaxPayrollRunSummary> fetchPayrollRunSummary(int runId) async {
    final decoded = await _get(
      ApiEndpoints.taxSummaryPayrollRun(runId.toString()),
      'Failed to fetch the payroll run summary',
    );
    return TaxPayrollRunSummary.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET tax/employee-with-tax/?payroll_run_id=`.
  Future<TaxEmployeesWithTax> fetchEmployeesWithTax(int runId) async {
    final decoded = await _get(
      ApiEndpoints.taxSummaryEmployeesWithTax,
      'Failed to fetch the employees with tax',
      queryParams: {'payroll_run_id': runId},
    );
    return TaxEmployeesWithTax.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `GET tax/employee-tax-details/?payroll_run_id=&employee_id=`.
  Future<TaxEmployeeDetails> fetchEmployeeTaxDetails({
    required int runId,
    required String employeeId,
  }) async {
    final decoded = await _get(
      ApiEndpoints.taxSummaryEmployeeDetails,
      'Failed to fetch the employee tax details',
      queryParams: {'payroll_run_id': runId, 'employee_id': employeeId},
    );
    return TaxEmployeeDetails.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  // ── Exports ───────────────────────────────────────────────────────────────
  //
  // All three need `company_id` (the backend refuses without it), which the web
  // client never sends.

  String _exportUrl(String endpoint, Map<String, dynamic> params) {
    final query = <String, String>{
      for (final entry in params.entries)
        if (entry.value != null) entry.key: entry.value.toString(),
    };
    return _apiService.absoluteUrl(
      backend: backend,
      endpoint: Uri(path: endpoint, queryParameters: query).toString(),
    );
  }

  String buildFiscalYearExportUrl({
    required int companyId,
    required String fiscalStart,
    required String fiscalEnd,
    required TaxExportFormat format,
  }) {
    return _exportUrl(ApiEndpoints.taxSummaryExportFiscalYear, {
      'company_id': companyId,
      'fiscal_start_year': fiscalStart,
      'fiscal_end_year': fiscalEnd,
      'export_format': format.param,
    });
  }

  /// [includeEmployees] adds one row per taxed employee instead of the run's
  /// single total row.
  String buildPayrollRunExportUrl({
    required int companyId,
    required int runId,
    required TaxExportFormat format,
    bool includeEmployees = false,
  }) {
    return _exportUrl(ApiEndpoints.taxSummaryExportPayrollRun('$runId'), {
      'company_id': companyId,
      'export_format': format.param,
      'include_employees': includeEmployees,
    });
  }

  String buildEmployeeExportUrl({
    required int companyId,
    required int runId,
    required String employeeId,
    required TaxExportFormat format,
  }) {
    return _exportUrl(ApiEndpoints.taxSummaryExportEmployeeDetails, {
      'company_id': companyId,
      'payroll_run_id': runId,
      'employee_id': employeeId,
      'export_format': format.param,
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
            'Failed to download the tax report',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}
