import 'package:nexora/models/assetManagement/asset_maintenance_plan_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

class AssetMaintenancePlanRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AssetMaintenancePlanRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<AssetMaintenancePlanUtils> fetchUtils({String? companyId}) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;

    final response = await _apiService.get(
      ApiEndpoints.assetMaintenancePlanUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMaintenancePlanUtils.fromJson(decoded);
    } else {
      throw ApiException(
          statusCode: response.statusCode,
          message: _apiService.extractMessage(decoded),
          details: decoded);
    }
  }

  Future<AssetMaintenancePlanListResponse> fetchList({
    String? companyId,
    int? assetId,
    String? status,
    bool? active,
    String? search,
    int? page,
  }) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;
    if (assetId != null) params['asset_id'] = assetId;
    if (status != null) params['status'] = status;
    if (active != null) params['active'] = active;
    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.assetMaintenancePlanFetch,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMaintenancePlanListResponse.fromJson(decoded);
    } else {
      throw ApiException(
          statusCode: response.statusCode,
          message: _apiService.extractMessage(decoded),
          details: decoded);
    }
  }

  Future<AssetMaintenancePlanDetail> fetchById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetMaintenancePlanFetchById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMaintenancePlanDetail.fromJson(decoded);
    } else {
      throw ApiException(
          statusCode: response.statusCode,
          message: _apiService.extractMessage(decoded),
          details: decoded);
    }
  }

  Future<AssetMaintenancePlanDetail> create(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.assetMaintenancePlanCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMaintenancePlanDetail.fromJson(decoded);
    } else {
      throw ApiException(
          statusCode: response.statusCode,
          message: _apiService.extractMessage(decoded),
          details: decoded);
    }
  }

  Future<AssetMaintenancePlanDetail> update(String pk, Map<String, dynamic> data) async {
    final response = await _apiService.patch(
      ApiEndpoints.assetMaintenancePlanUpdate(pk),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMaintenancePlanDetail.fromJson(decoded);
    } else {
      throw ApiException(
          statusCode: response.statusCode,
          message: _apiService.extractMessage(decoded),
          details: decoded);
    }
  }

  Future<String> delete(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.assetMaintenancePlanDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Deleted successfully';
    } else {
      throw ApiException(
          statusCode: response.statusCode,
          message: _apiService.extractMessage(decoded),
          details: decoded);
    }
  }

  Future<AuditHistoryByIdResponse<AssetMaintenancePlanHistoryData>> fetchHistoryById(
      String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetMaintenancePlanHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: AssetMaintenancePlanHistoryData.fromJson,
      );
    } else {
      throw ApiException(
          statusCode: response.statusCode,
          message: _apiService.extractMessage(decoded),
          details: decoded);
    }
  }

  Future<AuditHistoryResponse> fetchModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.assetMaintenancePlanModelHistory,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
          statusCode: response.statusCode,
          message: _apiService.extractMessage(decoded),
          details: decoded);
    }
  }
}
