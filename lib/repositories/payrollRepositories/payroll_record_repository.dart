import 'package:dio/dio.dart' show CancelToken;
import '../../models/payroll/payroll_record_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// The Payroll Records page's two lists, paged and searched by the server.
class PayrollRecordRepository {
  final ApiService _apiService;
  final BackendSource backend;

  PayrollRecordRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  Future<Map<String, dynamic>> _page(
    String url,
    String failure, {
    required Map<String, dynamic> query,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      url,
      queryParams: query,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status == null || status < 200 || status >= 300) {
      throw ApiException(
        statusCode: status,
        message: _apiService.extractMessage(decoded) ?? failure,
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  /// `payroll-runs/fetch-all/`: the runs of every company the user may see.
  Future<PayrollRunListResponse> fetchRuns({
    int page = 1,
    int pageSize = 20,
    String search = '',
    CancelToken? cancelToken,
  }) async => PayrollRunListResponse.fromJson(
    await _page(
      ApiEndpoints.payrollRunFetchAll,
      'Failed to load the payroll runs',
      query: {
        'page': page,
        'page_size': pageSize,
        if (search.isNotEmpty) 'search': search,
      },
      cancelToken: cancelToken,
    ),
    pageSize,
  );

  /// `payroll-records/fetch-all/`: it answers in full unless asked for a page.
  Future<PayrollRecordPage> fetchRecords(
    int runId, {
    int page = 1,
    int pageSize = 20,
    String search = '',
    CancelToken? cancelToken,
  }) async => PayrollRecordPage.fromJson(
    await _page(
      ApiEndpoints.payrollRecordsFetchAll,
      'Failed to load the payroll records',
      query: {
        'payroll_run_id': runId,
        'page': page,
        'page_size': pageSize,
        if (search.isNotEmpty) 'search': search,
      },
      cancelToken: cancelToken,
    ),
    pageSize,
  );
}
