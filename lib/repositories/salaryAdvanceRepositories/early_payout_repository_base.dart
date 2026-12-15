import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show protected;

import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The endpoint set of one early-payout API family. My Early Payouts
/// (`my-payroll-payment-collection/`) and Employee Early Payouts
/// (`payroll-payment-collection/`) expose the same operations under different
/// base URLs, so one repository base serves both.
class EarlyPayoutEndpoints {
  final String utils;
  final String fetch;
  final String create;
  final String Function(String pk) detail;
  final String Function(String pk) update;
  final String Function(String pk) submit;
  final String Function(String pk) delete;
  final String Function(String pk) applicationPdf;

  const EarlyPayoutEndpoints({
    required this.utils,
    required this.fetch,
    required this.create,
    required this.detail,
    required this.update,
    required this.submit,
    required this.delete,
    required this.applicationPdf,
  });

  static const self = EarlyPayoutEndpoints(
    utils: ApiEndpoints.myEarlyPayoutUtils,
    fetch: ApiEndpoints.myEarlyPayoutFetch,
    create: ApiEndpoints.myEarlyPayoutCreate,
    detail: ApiEndpoints.myEarlyPayoutDetail,
    update: ApiEndpoints.myEarlyPayoutUpdate,
    submit: ApiEndpoints.myEarlyPayoutSubmit,
    delete: ApiEndpoints.myEarlyPayoutDelete,
    applicationPdf: ApiEndpoints.myEarlyPayoutApplicationPdf,
  );

  static const management = EarlyPayoutEndpoints(
    utils: ApiEndpoints.employeeEarlyPayoutUtils,
    fetch: ApiEndpoints.employeeEarlyPayoutFetch,
    create: ApiEndpoints.employeeEarlyPayoutCreate,
    detail: ApiEndpoints.employeeEarlyPayoutDetail,
    update: ApiEndpoints.employeeEarlyPayoutUpdate,
    submit: ApiEndpoints.employeeEarlyPayoutSubmit,
    delete: ApiEndpoints.employeeEarlyPayoutDelete,
    applicationPdf: ApiEndpoints.employeeEarlyPayoutApplicationPdf,
  );
}

/// The operations the two early-payout repositories share: the utils lookups
/// (companies / statuses, a company's payroll runs), the list, loading a
/// request, and its update / submit / delete / application-PDF actions. Creating
/// a request differs per feature and lives in the subclasses.
abstract class EarlyPayoutRepositoryBase {
  @protected
  final ApiService apiService;
  @protected
  final EarlyPayoutEndpoints endpoints;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  EarlyPayoutRepositoryBase({
    required this.apiService,
    required DownloadManager downloadManager,
    required this.endpoints,
    required this.backend,
  }) : _downloadManager = downloadManager;

  /// `utils/?static=true` — the companies and the status choices.
  Future<MyEarlyPayoutUtilsResponse> fetchStaticUtils() async {
    return MyEarlyPayoutUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch early payout filters',
      ),
    );
  }

  /// `utils/?company_id=…&payroll_run=true` — one page of the company's payroll
  /// runs. [pageParams] is the previous page's
  /// `UtilsPaginatedList.nextPageQueryParams`, merged in verbatim so the page
  /// param's name isn't hardcoded.
  Future<UtilsPaginatedList<MyEarlyPayoutRunOptionModel>> fetchPayrollRuns({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final result = MyEarlyPayoutUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: {
          'company_id': companyId,
          'payroll_run': true,
          if (search != null && search.isNotEmpty) 'payroll_run_search': search,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch payroll runs',
      ),
    );
    return result.payrollRuns ?? UtilsPaginatedList.initial();
  }

  /// [employeeId] is only meaningful for the employee-facing list; the
  /// self-service list is always the signed-in employee's.
  Future<MyEarlyPayoutListResponse> fetchRequests({
    int? companyId,
    int? payrollRunId,
    String? employeeId,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return MyEarlyPayoutListResponse.fromJson(
      await getJson(
        endpoints.fetch,
        queryParams: {
          if (companyId != null) 'company_id': companyId,
          if (payrollRunId != null) 'payroll_run_id': payrollRunId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch early payouts',
        cancelToken: cancelToken,
      ),
    );
  }

  Future<MyEarlyPayoutDetailModel> fetchDetail(int id) async {
    return MyEarlyPayoutDetailModel.fromJson(
      await getJson(
        endpoints.detail(id.toString()),
        failureMessage: 'Failed to fetch early payout details',
      ),
    );
  }

  Future<MyEarlyPayoutDetailModel> updateRequest(
    int id, {
    required String reason,
    String remarks = '',
  }) async {
    final response = await apiService.patch(
      endpoints.update(id.toString()),
      data: {'reason': reason, 'remarks': remarks},
      requiresAuth: true,
      backend: backend,
    );
    return MyEarlyPayoutDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to update early payout request'),
    );
  }

  Future<MyEarlyPayoutDetailModel> submitRequest(int id) => postForDetail(
    endpoints.submit(id.toString()),
    'Failed to submit early payout request',
  );

  /// The endpoint answers with an empty body on success.
  Future<void> deleteRequest(int id) async {
    final response = await apiService.delete(
      endpoints.delete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    decodeOrThrow(response, 'Failed to delete early payout request');
  }

  Future<DownloadResult> downloadApplicationPdf(int id) async {
    final url = apiService.absoluteUrl(
      backend: backend,
      endpoint: endpoints.applicationPdf(id.toString()),
    );
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    try {
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: 'early_payout_${id}_$timestamp.pdf',
        mimeType: MimeType.pdf,
      );
    } on DioException catch (error) {
      final decoded = apiService.safeDecode(error.response?.data);
      throw ApiException(
        statusCode: error.response?.statusCode,
        message:
            apiService.extractMessage(decoded) ??
            'Failed to download early payout application',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── Helpers for the subclasses ────────────────────────────────────────────

  @protected
  Future<Map<String, dynamic>> getJson(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String failureMessage,
    CancelToken? cancelToken,
  }) async {
    final response = await apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    return decodeOrThrow(response, failureMessage);
  }

  /// POSTs an empty body to [endpoint] and parses the detail it answers with
  /// (submit and mark-as-paid).
  @protected
  Future<MyEarlyPayoutDetailModel> postForDetail(
    String endpoint,
    String failureMessage,
  ) async {
    final response = await apiService.post(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );
    return MyEarlyPayoutDetailModel.fromJson(
      decodeOrThrow(response, failureMessage),
    );
  }

  /// The decoded body of a 2xx [response] (an empty map for no body); throws
  /// [ApiException] carrying the backend's message otherwise.
  @protected
  Map<String, dynamic> decodeOrThrow(
    Response<dynamic> response,
    String failureMessage,
  ) {
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      return decoded is Map<String, dynamic> ? decoded : const {};
    }
    throw ApiException(
      statusCode: status,
      message: apiService.extractMessage(decoded) ?? failureMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
