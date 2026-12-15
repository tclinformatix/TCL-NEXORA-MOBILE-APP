import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/salary/bonus_record_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class BonusRecordRepository {
  final ApiService _apiService;
  final BackendSource backend;

  BonusRecordRepository({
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

  Future<Map<String, dynamic>> _getJson(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String failureMessage,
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
      throw _failure(response.statusCode, decoded, failureMessage);
    }
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  Future<Map<String, dynamic>> _postJson(
    String endpoint, {
    required Map<String, dynamic> data,
    required String failureMessage,
  }) async {
    final response = await _apiService.post(
      endpoint,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, failureMessage);
    }
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  /// `GET /bonus-records/utils/?static=true` — the companies the user may use
  /// and the statuses.
  Future<BonusRecordUtilsResponse> fetchUtils() async {
    return BonusRecordUtilsResponse.fromJson(
      await _getJson(
        ApiEndpoints.bonusRecordUtils,
        queryParams: {'static': true},
        failureMessage: 'Failed to fetch bonus record filters',
      ),
    );
  }

  /// `GET /bonus-records/utils/?company_id=…` with any of the three paged lists
  /// (`employee`, `bonus_type`, `pay_period`) switched on, so a first load can
  /// batch them into one call. [pageParams] is the previous page's
  /// `nextPageQueryParams`, passed through unchanged for "Load More".
  Future<BonusRecordUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool employees = false,
    bool bonusTypes = false,
    bool payPeriods = false,
    String? employeeSearch,
    String? bonusTypeSearch,
    String? payPeriodSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    return BonusRecordUtilsResponse.fromJson(
      await _getJson(
        ApiEndpoints.bonusRecordUtils,
        queryParams: {
          'company_id': companyId,
          if (employees) 'employee': true,
          if (bonusTypes) 'bonus_type': true,
          if (payPeriods) 'pay_period': true,
          if (employeeSearch != null && employeeSearch.isNotEmpty)
            'employee_search': employeeSearch,
          if (bonusTypeSearch != null && bonusTypeSearch.isNotEmpty)
            'bonus_type_search': bonusTypeSearch,
          if (payPeriodSearch != null && payPeriodSearch.isNotEmpty)
            'pay_period_search': payPeriodSearch,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch bonus record options',
      ),
    );
  }

  /// `GET /bonus-records/fetch-all/`. `company_id` is mandatory server-side.
  /// [employeeId] is the employee's code, [dateFrom] / [dateTo] are
  /// `yyyy-MM-dd`.
  Future<BonusRecordsListResponseModel> fetchBonusRecords({
    required int companyId,
    String? status,
    String? employeeId,
    int? bonusTypeId,
    int? payPeriodId,
    String? dateFrom,
    String? dateTo,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return BonusRecordsListResponseModel.fromJson(
      await _getJson(
        ApiEndpoints.bonusRecordFetch,
        queryParams: {
          'company_id': companyId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (bonusTypeId != null) 'bonus_type_id': bonusTypeId,
          if (payPeriodId != null) 'pay_period_id': payPeriodId,
          if (dateFrom != null && dateFrom.isNotEmpty)
            'bonus_date_from': dateFrom,
          if (dateTo != null && dateTo.isNotEmpty) 'bonus_date_to': dateTo,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch bonus records',
        cancelToken: cancelToken,
      ),
    );
  }

  /// `GET /bonus-records/{pk}/details/`.
  Future<BonusRecordDetailModel> fetchDetails(int pk) async {
    return BonusRecordDetailModel.fromJson(
      await _getJson(
        ApiEndpoints.bonusRecordDetails(pk.toString()),
        failureMessage: 'Failed to fetch bonus record details',
      ),
    );
  }

  /// `GET /bonus-records/calculate-amount/` — what [bonusTypeId] works out to
  /// for [employeeId] (the employee's code), with the salary and rule behind it.
  Future<BonusAmountPreview> calculateAmount({
    required String employeeId,
    required int bonusTypeId,
  }) async {
    return BonusAmountPreview.fromJson(
      await _getJson(
        ApiEndpoints.bonusRecordCalculateAmount,
        queryParams: {'employee_id': employeeId, 'bonus_type_id': bonusTypeId},
        failureMessage: 'Failed to calculate the bonus amount',
      ),
    );
  }

  /// `POST /bonus-records/create/` — `employee`, `bonus_type`, `pay_period`,
  /// `bonus_amount`, `bonus_date`, `remarks`. It starts out pending.
  Future<BonusRecordDetailModel> createBonusRecord(
    Map<String, dynamic> data,
  ) async {
    return BonusRecordDetailModel.fromJson(
      await _postJson(
        ApiEndpoints.bonusRecordCreate,
        data: data,
        failureMessage: 'Failed to create bonus record',
      ),
    );
  }

  /// `PATCH /bonus-records/{pk}/update/`. Only a pending record; the employee
  /// cannot change.
  Future<BonusRecordDetailModel> updateBonusRecord(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.bonusRecordUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update bonus record',
      );
    }
    return BonusRecordDetailModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `DELETE /bonus-records/{pk}/delete/`. Only a pending record. Answers
  /// `{"detail": ...}`, which `extractMessage` does not read.
  Future<void> deleteBonusRecord(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.bonusRecordDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete bonus record',
      );
    }
  }

  /// `POST /bonus-records/{pk}/approve/` with optional `remarks`.
  Future<BonusRecordDetailModel> approve(int pk, {String? remarks}) async {
    return BonusRecordDetailModel.fromJson(
      await _postJson(
        ApiEndpoints.bonusRecordApprove(pk.toString()),
        data: {if (remarks != null && remarks.isNotEmpty) 'remarks': remarks},
        failureMessage: 'Failed to approve bonus record',
      ),
    );
  }

  /// `POST /bonus-records/{pk}/reject/` with optional `remarks`.
  Future<BonusRecordDetailModel> reject(int pk, {String? remarks}) async {
    return BonusRecordDetailModel.fromJson(
      await _postJson(
        ApiEndpoints.bonusRecordReject(pk.toString()),
        data: {if (remarks != null && remarks.isNotEmpty) 'remarks': remarks},
        failureMessage: 'Failed to reject bonus record',
      ),
    );
  }

  /// `POST /bonus-records/{pk}/mark-as-paid/`. Only an approved record.
  Future<BonusRecordDetailModel> markAsPaid(int pk) async {
    return BonusRecordDetailModel.fromJson(
      await _postJson(
        ApiEndpoints.bonusRecordMarkAsPaid(pk.toString()),
        data: const {},
        failureMessage: 'Failed to mark bonus record as paid',
      ),
    );
  }

  /// `POST /bonus-records/bulk-action/` — [action] is `approve` or `reject`.
  /// A record that can't be decided is reported in the result, not thrown.
  Future<BonusBulkDecisionResult> bulkDecide({
    required String action,
    required List<int> bonusRecordIds,
    String? remarks,
  }) async {
    return BonusBulkDecisionResult.fromJson(
      await _postJson(
        ApiEndpoints.bonusRecordBulkAction,
        data: {
          'action': action,
          'bonus_record_ids': bonusRecordIds,
          if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
        },
        failureMessage: 'Failed to $action the selected bonus records',
      ),
    );
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.bonusRecordHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch bonus record history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid bonus record history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );
  }
}
