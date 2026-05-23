import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

class AssetRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AssetRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<AssetListFetchResponse> fetchAssetList({
    required String companyId,
    String? categoryId,
    String? subCategoryId,
    String? status,
    String? locationId,
    String? projectCode,
    String? custodianId,
    String? search,
    int? page,
  }) async {
    final params = <String, dynamic>{};
    if (categoryId != null) params['category_id'] = categoryId;
    if (subCategoryId != null) params['sub_category_id'] = subCategoryId;
    if (status != null) params['status'] = status;
    if (locationId != null) params['current_location_id'] = locationId;
    if (projectCode != null) params['project_code'] = projectCode;
    if (custodianId != null) params['custodian_employee_id'] = custodianId;
    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.assetFetch(companyId),
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetListFetchResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetDetailModel> createAsset(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.assetCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetDetailModel.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<String> deleteAsset(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.assetDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Asset deleted successfully';
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetUtilsResponse> fetchAssetUtils({String? companyId, String? categoryId}) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;
    if (categoryId != null) params['category_id'] = categoryId;

    final response = await _apiService.get(
      ApiEndpoints.assetUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetUtilsResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AuditHistoryResponse> fetchAssetModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.assetHistory,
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

  Future<AssetDetailModel> fetchAssetById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetFetchById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetDetailModel.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetDetailModel> updateAsset(String pk, Map<String, dynamic> data) async {
    final response = await _apiService.put(
      ApiEndpoints.assetUpdate(pk),
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetDetailModel.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<void> changeAssetStatus(String pk, Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.assetChangeStatus(pk),
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return;
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AuditHistoryByIdResponse<AssetHistoryByIdData>> fetchAssetHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: AssetHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }
}
