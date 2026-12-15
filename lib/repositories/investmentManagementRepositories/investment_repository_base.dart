import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show protected;

import '../../models/investmentManagement/investment_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import '../leaveManagementRepositories/leave_multipart_request.dart'
    show toMultipartFile;

/// The endpoint set of one investment API family. My Investment Requests
/// (`employee-investment-requests/`) and Employee Investment Management
/// (`employee-investment-management/`) expose the same operations under
/// different base URLs, so one repository base serves both.
class InvestmentEndpoints {
  final String utils;
  final String fetch;
  final String create;
  final String Function(String pk) detail;
  final String Function(String pk) update;
  final String Function(String pk) cancel;
  final String Function(String pk) submit;

  const InvestmentEndpoints({
    required this.utils,
    required this.fetch,
    required this.create,
    required this.detail,
    required this.update,
    required this.cancel,
    required this.submit,
  });

  static const self = InvestmentEndpoints(
    utils: ApiEndpoints.myInvestmentUtils,
    fetch: ApiEndpoints.myInvestmentFetch,
    create: ApiEndpoints.myInvestmentCreate,
    detail: ApiEndpoints.myInvestmentDetail,
    update: ApiEndpoints.myInvestmentUpdate,
    cancel: ApiEndpoints.myInvestmentCancel,
    submit: ApiEndpoints.myInvestmentSubmit,
  );

  static const management = InvestmentEndpoints(
    utils: ApiEndpoints.employeeInvestmentUtils,
    fetch: ApiEndpoints.employeeInvestmentFetch,
    create: ApiEndpoints.employeeInvestmentCreate,
    detail: ApiEndpoints.employeeInvestmentDetail,
    update: ApiEndpoints.employeeInvestmentUpdate,
    cancel: ApiEndpoints.employeeInvestmentCancel,
    submit: ApiEndpoints.employeeInvestmentSubmit,
  );
}

/// The operations the two investment repositories share: the static utils
/// lookup, the list, loading a declaration, and create / update (multipart, since
/// a declaration can carry a document) / cancel / submit. A subclass only picks
/// its [InvestmentEndpoints] and adds what is specific to it.
abstract class InvestmentRepositoryBase {
  @protected
  final ApiService apiService;
  @protected
  final InvestmentEndpoints endpoints;
  final BackendSource backend;

  InvestmentRepositoryBase({
    required this.apiService,
    required this.endpoints,
    required this.backend,
  });

  /// `utils/?static=true` — the companies, investment types and statuses.
  Future<InvestmentUtilsResponse> fetchStaticUtils() async {
    return InvestmentUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch investment filters',
      ),
    );
  }

  /// [companyId] and [employeeId] only mean something to the HR list; the
  /// self-service list is always the signed-in employee's own.
  Future<InvestmentListResponse> fetchInvestments({
    int? companyId,
    String? employeeId,
    String? investmentType,
    String? fiscalYear,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return InvestmentListResponse.fromJson(
      await getJson(
        endpoints.fetch,
        queryParams: {
          if (companyId != null) 'company_id': companyId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (investmentType != null && investmentType.isNotEmpty)
            'investment_type': investmentType,
          if (fiscalYear != null && fiscalYear.isNotEmpty)
            'fiscal_year': fiscalYear,
          if (status != null && status.isNotEmpty) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch investment declarations',
        cancelToken: cancelToken,
      ),
    );
  }

  Future<InvestmentDetailModel> fetchDetail(int id) async {
    return InvestmentDetailModel.fromJson(
      await getJson(
        endpoints.detail(id.toString()),
        failureMessage: 'Failed to fetch investment declaration details',
      ),
    );
  }

  /// Creates a Draft declaration. [InvestmentFormData.employeeId] is sent only
  /// when set — the self-service payload has no `employee`.
  Future<InvestmentDetailModel> createInvestment(
    InvestmentFormData data,
  ) async {
    final response = await sendMultipart(
      endpoint: endpoints.create,
      method: 'POST',
      data: data,
      isUpdate: false,
    );
    return InvestmentDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to create investment declaration'),
    );
  }

  Future<InvestmentDetailModel> updateInvestment(
    int id,
    InvestmentFormData data,
  ) async {
    final response = await sendMultipart(
      endpoint: endpoints.update(id.toString()),
      method: 'PATCH',
      data: data,
      isUpdate: true,
    );
    return InvestmentDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to update investment declaration'),
    );
  }

  /// `PATCH {id}/cancel/` — no body.
  Future<InvestmentDetailModel> cancelInvestment(int id) async {
    final response = await apiService.patch(
      endpoints.cancel(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return InvestmentDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to cancel investment declaration'),
    );
  }

  /// `POST {id}/submit/` — no body.
  Future<InvestmentDetailModel> submitInvestment(int id) async {
    final response = await apiService.post(
      endpoints.submit(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return InvestmentDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to submit investment declaration'),
    );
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

  /// Sends [data] as `multipart/form-data`: every scalar as a text field and the
  /// optional document as the `investment_document` file part. Built with
  /// `FormData()` by hand because `ApiService` has no multipart helper (the leave
  /// module does the same).
  @protected
  Future<Response<dynamic>> sendMultipart({
    required String endpoint,
    required String method,
    required InvestmentFormData data,
    required bool isUpdate,
  }) async {
    final formData = FormData();
    formData.fields.addAll(
      data
          .toFields(isUpdate: isUpdate)
          .entries
          .map((entry) => MapEntry(entry.key, entry.value)),
    );
    final document = data.document;
    if (document != null) {
      formData.files.add(
        MapEntry('investment_document', await toMultipartFile(document)),
      );
    }

    final options = Options(
      contentType: 'multipart/form-data',
      extra: {'requiresAuth': true, 'backend': backend},
    );
    final url = apiService.absoluteUrl(backend: backend, endpoint: endpoint);
    return method == 'PATCH'
        ? apiService.dio.patch<dynamic>(url, data: formData, options: options)
        : apiService.dio.post<dynamic>(url, data: formData, options: options);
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
