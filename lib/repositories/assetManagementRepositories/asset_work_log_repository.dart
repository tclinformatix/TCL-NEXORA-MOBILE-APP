import 'package:nexora/models/assetManagement/asset_work_log_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

class AssetWorkLogRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AssetWorkLogRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<AssetWorkLogUtils> fetchUtils({String? companyId, int? assetId}) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;
    if (assetId != null) params['asset_id'] = assetId;

    final response = await _apiService.get(
      ApiEndpoints.assetWorkLogUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetWorkLogUtils.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetWorkLogListResponse> fetchList({
    String? companyId,
    int? assetId,
    String? projectId,
    String? operatorId,
    String? dateFrom,
    String? dateTo,
    String? search,
    int? page,
  }) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;
    if (assetId != null) params['asset_id'] = assetId;
    if (projectId != null) params['project_id'] = projectId;
    if (operatorId != null) params['operator_id'] = operatorId;
    if (dateFrom != null) params['date_from'] = dateFrom;
    if (dateTo != null) params['date_to'] = dateTo;
    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.assetWorkLogFetch,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetWorkLogListResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetWorkLogDetail> fetchById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetWorkLogFetchById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetWorkLogDetail.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetWorkLogDetail> create(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.assetWorkLogCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetWorkLogDetail.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetWorkLogDetail> update(String pk, Map<String, dynamic> data) async {
    final response = await _apiService.patch(
      ApiEndpoints.assetWorkLogUpdate(pk),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetWorkLogDetail.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<String> delete(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.assetWorkLogDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Deleted successfully';
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AuditHistoryByIdResponse<AssetWorkLogHistoryData>> fetchHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetWorkLogHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: AssetWorkLogHistoryData.fromJson,
      );
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AuditHistoryResponse> fetchModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.assetWorkLogModelHistory,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }
}
