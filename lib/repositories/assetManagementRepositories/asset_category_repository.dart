import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../models/assetManagement/asset_category_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';

class AssetUtilsCompanyModel {
  final String id;
  final String referenceId;
  final String companyName;

  AssetUtilsCompanyModel({required this.id, required this.referenceId, required this.companyName});

  factory AssetUtilsCompanyModel.fromJson(Map<String, dynamic> json) => AssetUtilsCompanyModel(
    id: json['id'] ?? '',
    referenceId: (json['reference_id'] ?? '').toString(),
    companyName: json['company_name'] ?? '',
  );
}

class AssetCategoryRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AssetCategoryRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<AssetCategoryListFetchResponse> fetchAssetCategoryList({required String companyUuid, String? search, int? page}) async {
    final params = <String, dynamic>{
      'company_id': companyUuid,
    };

    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.assetCategoryFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetCategoryListFetchResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: decoded['detail'],
        details: decoded,
      );
    }
  }

  Future<AssetCategoryDetail> createAssetCategory(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.assetCategoryCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetCategoryDetail.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: decoded['detail'],
        details: decoded,
      );
    }
  }

  Future<AssetCategoryDetail> updateAssetCategory(String pk, Map<String, dynamic> data) async {
    final response = await _apiService.put(
      ApiEndpoints.assetCategoryUpdate(pk),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetCategoryDetail.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: decoded['detail'],
        details: decoded,
      );
    }
  }

  Future<String> deleteAssetCategory(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.assetCategoryDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    
    final decoded = _apiService.safeDecode(response.data);
    
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Asset Category deleted successfully';
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: decoded['detail'],
        details: decoded,
      );
    }
  }

  Future<AssetCategoryUtilsResponse> fetchAssetCategoryUtils(String? companyUuid) async {
    final params = <String, dynamic>{};

    if (companyUuid != null) params['company_id'] = companyUuid;

    final response = await _apiService.get(
      ApiEndpoints.assetCategoryUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetCategoryUtilsResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: decoded['detail'],
        details: decoded,
      );
    }
  }

  Future<AuditHistoryByIdResponse<AssetCategoryHistoryByIdData>> fetchAssetCategoryHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetCategoryHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: AssetCategoryHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: decoded['detail'],
        details: decoded,
      );
    }
  }

  Future<AuditHistoryResponse> fetchAssetCategoryHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.assetCategoryHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: decoded['detail'],
        details: decoded,
      );
    }
  }
}