import 'package:dio/dio.dart' show CancelToken;
import '../../models/attendance/overtime_models.dart';
import '../../models/audit_history_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class OvertimeRepository {
  final ApiService _apiService;
  final BackendSource backend;

  OvertimeRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  // ── Overtime Type ─────────────────────────────────────────────────────────

  Future<OvertimeTypeUtilsResponse> fetchOvertimeTypeUtils({
    bool static_ = false,
    int? companyId,
  }) async {
    final params = <String, dynamic>{
      if (static_) 'static': true,
      if (companyId != null) 'company_id': companyId,
    };

    final response = await _apiService.get(
      ApiEndpoints.overtimeTypeUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return OvertimeTypeUtilsResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch overtime type utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<OvertimeTypeListResponseModel> fetchOvertimeTypes({
    required int companyId,
    int? page,
    String? search,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      if (page != null) 'page': page,
      if (search != null && search.isNotEmpty) 'search': search,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.overtimeTypeFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return OvertimeTypeListResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch overtime types',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<OvertimeTypeListItemModel> createOvertimeType(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.overtimeTypeCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return OvertimeTypeListItemModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to create overtime type',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<OvertimeTypeListItemModel> updateOvertimeType(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.overtimeTypeUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return OvertimeTypeListItemModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to update overtime type',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteOvertimeType(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.overtimeTypeDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) {
        final success = decoded['success'];
        if (success is String && success.isNotEmpty) return success;
      }
      return _apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to delete overtime type',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<OvertimeTypeHistoryByIdData>>
  fetchOvertimeTypeHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.overtimeTypeHistoryById(pk.toString()),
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
          message: 'Invalid overtime type history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: OvertimeTypeHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch overtime type history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── Overtime Record ───────────────────────────────────────────────────────

  Future<OvertimeRecordUtilsResponse> fetchOvertimeRecordUtils({
    bool static_ = false,
    int? companyId,
    bool overtimeType = false,
    String? overtimeTypeSearch,
    Map<String, dynamic>? overtimeTypePageParams,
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
      if (overtimeType) 'overtime_type': true,
      if (overtimeTypeSearch != null && overtimeTypeSearch.isNotEmpty)
        'overtime_type_search': overtimeTypeSearch,
      if (employee) 'employee': true,
      if (employeeSearch != null && employeeSearch.isNotEmpty)
        'employee_search': employeeSearch,
      if (payPeriod) 'pay_period': true,
      if (payPeriodSearch != null && payPeriodSearch.isNotEmpty)
        'pay_period_search': payPeriodSearch,
      ...?overtimeTypePageParams,
      ...?employeePageParams,
      ...?payPeriodPageParams,
    };

    final response = await _apiService.get(
      ApiEndpoints.overtimeRecordUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return OvertimeRecordUtilsResponse.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch overtime record utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<OvertimeRecordListResponseModel> fetchOvertimeRecords({
    int? companyId,
    int? overtimeTypeId,
    String? employeeId,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      if (companyId != null) 'company_id': companyId,
      if (overtimeTypeId != null) 'overtime_type_id': overtimeTypeId,
      if (employeeId != null && employeeId.isNotEmpty)
        'employee_id': employeeId,
      if (status != null && status.isNotEmpty) 'status': status,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.overtimeRecordFetch,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return OvertimeRecordListResponseModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch overtime records',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<OvertimeRecordDetailModel> fetchOvertimeRecordDetail(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.overtimeRecordDetail(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return OvertimeRecordDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch overtime record details',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<OvertimeRecordDetailModel> createOvertimeRecord(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.overtimeRecordCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return OvertimeRecordDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to create overtime record',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<OvertimeRecordDetailModel> updateOvertimeRecord(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.overtimeRecordUpdate(pk.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return OvertimeRecordDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to update overtime record',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteOvertimeRecord(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.overtimeRecordDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) {
        final success = decoded['success'];
        if (success is String && success.isNotEmpty) return success;
      }
      return _apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to delete overtime record',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<OvertimeRecordDetailModel> approveOrRejectOvertimeRecord(
    int pk, {
    required String status,
    String? remarks,
  }) async {
    final response = await _apiService.patch(
      ApiEndpoints.overtimeRecordApprove(pk.toString()),
      data: {'status': status, if (remarks != null) 'remarks': remarks},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      // The approve endpoint's own response only echoes back a handful of
      // fields (id/status/approved_by/approved_at/remarks) — the caller
      // re-fetches the full detail afterwards, so this partial parse (most
      // fields defaulting) is only used for its `status`.
      return OvertimeRecordDetailModel.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to update overtime record status',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<OvertimeRecordHistoryByIdData>>
  fetchOvertimeRecordHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.overtimeRecordHistoryById(pk.toString()),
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
          message: 'Invalid overtime record history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: OvertimeRecordHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch overtime record history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}
