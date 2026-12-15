import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/payroll/pay_period_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The HTTP client of the Pay Period feature (`pay-periods/`, service_payroll).
/// One method per endpoint; no UI state.
class PayPeriodRepository {
  final ApiService _apiService;
  final BackendSource backend;

  PayPeriodRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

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

  Map<String, dynamic> _bodyOf(
    int? statusCode,
    dynamic data,
    String fallbackMessage,
  ) {
    final decoded = _apiService.safeDecode(data);
    if (!_isSuccess(statusCode)) {
      throw _failure(statusCode, decoded, fallbackMessage);
    }
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  /// `GET pay-periods/utils/?static=true` — the companies the user may use and
  /// the status choices.
  Future<PayPeriodUtils> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.payPeriodUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );
    return PayPeriodUtils.fromJson(
      _bodyOf(
        response.statusCode,
        response.data,
        'Failed to fetch pay period filters',
      ),
    );
  }

  /// `GET pay-periods/fetch/`. `company_id` is mandatory server-side; `search`
  /// matches the period name. Newest first.
  Future<PayPeriodListResponse> fetchPayPeriods({
    required int companyId,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.payPeriodFetch,
      queryParams: {
        'company_id': companyId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (search != null && search.isNotEmpty) 'search': search,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    return PayPeriodListResponse.fromJson(
      _bodyOf(
        response.statusCode,
        response.data,
        'Failed to fetch pay periods',
      ),
    );
  }

  /// `GET pay-periods/{pk}/fetch-pay-period/`.
  Future<PayPeriodDetail> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.payPeriodDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return PayPeriodDetail.fromJson(
      _bodyOf(
        response.statusCode,
        response.data,
        'Failed to fetch the pay period',
      ),
    );
  }

  /// `GET pay-periods/{pk}/dashboard/` — the whole details page in one call.
  Future<PayPeriodDashboard> fetchDashboard(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.payPeriodDashboard(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return PayPeriodDashboard.fromJson(
      _bodyOf(
        response.statusCode,
        response.data,
        'Failed to load the pay period dashboard',
      ),
    );
  }

  /// `POST pay-periods/create/`.
  Future<PayPeriodDetail> createPayPeriod(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.payPeriodCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return PayPeriodDetail.fromJson(
      _bodyOf(
        response.statusCode,
        response.data,
        'Failed to create the pay period',
      ),
    );
  }

  /// `PUT pay-periods/{pk}/update/`. Not partial: the whole record goes,
  /// `company` included.
  Future<PayPeriodDetail> updatePayPeriod(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.put(
      ApiEndpoints.payPeriodUpdate(pk.toString()),
      data,
      requiresAuth: true,
      backend: backend,
    );
    return PayPeriodDetail.fromJson(
      _bodyOf(
        response.statusCode,
        response.data,
        'Failed to update the pay period',
      ),
    );
  }

  /// `DELETE pay-periods/{pk}/delete/` — answers 200 `{success: …}`; a period
  /// that is processing, closed or finalized is refused with a 400.
  Future<void> deletePayPeriod(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.payPeriodDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete the pay period',
      );
    }
  }

  /// `POST pay-periods/generate-periods/` — `{company_id, start_date,
  /// periods_count}`. The server needs the company's payroll settings (the
  /// frequency decides the period length) and skips any period that would
  /// overlap an existing one.
  Future<PayPeriodGenerateResult> generatePeriods(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.payPeriodGenerate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return PayPeriodGenerateResult.fromJson(
      _bodyOf(
        response.statusCode,
        response.data,
        'Failed to generate pay periods',
      ),
    );
  }

  /// `PATCH pay-periods/bulk-status-update/` — `{period_ids, status}`. One
  /// transaction: a period the server refuses fails the whole call.
  Future<PayPeriodBulkStatusResult> bulkStatusUpdate({
    required List<int> periodIds,
    required String status,
  }) async {
    final response = await _apiService.patch(
      ApiEndpoints.payPeriodBulkStatusUpdate,
      data: {'period_ids': periodIds, 'status': status},
      requiresAuth: true,
      backend: backend,
    );
    return PayPeriodBulkStatusResult.fromJson(
      _bodyOf(
        response.statusCode,
        response.data,
        'Failed to update the pay periods',
      ),
    );
  }

  Future<AuditHistoryByIdResponse<PayPeriodHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.payPeriodHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch the pay period history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid pay period history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: PayPeriodHistoryByIdData.fromJson,
    );
  }
}
