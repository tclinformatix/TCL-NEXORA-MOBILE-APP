import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';
import 'asset_category_repository.dart';

class AssetSubCategoryRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AssetSubCategoryRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<AssetSubCategoryListFetchResponse> fetchAssetSubCategoryList({
    required String companyUuid,
    String? categoryId,
    String? search,
    int? page,
  }) async {
    final params = <String, dynamic>{'company_id': companyUuid};
    if (categoryId != null) params['category_id'] = categoryId;
    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.assetSubCategoryFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetSubCategoryListFetchResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetSubCategoryDetailModel> fetchAssetSubCategoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetSubCategoryFetchById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetSubCategoryDetailModel.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetSubCategoryDetailModel> createAssetSubCategory(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.assetSubCategoryCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetSubCategoryDetailModel.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetSubCategoryDetailModel> updateAssetSubCategory(String pk, Map<String, dynamic> data) async {
    final response = await _apiService.put(
      ApiEndpoints.assetSubCategoryUpdate(pk),
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetSubCategoryDetailModel.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<String> deleteAssetSubCategory(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.assetSubCategoryDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Asset Sub-Category deleted successfully';
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetSubCategoryFieldRequirement> setAssetSubCategoryFieldRequirement(String pk, Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.setAssetSubCategoryFieldRequirement(pk),
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetSubCategoryFieldRequirement.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetSubCategoryFieldRequirement> updateAssetSubCategoryFieldRequirement(String subCategoryPk, String fieldPk, Map<String, dynamic> data) async {
    final response = await _apiService.patch(
      ApiEndpoints.updateAssetSubCategoryFieldRequirement(subCategoryPk, fieldPk),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetSubCategoryFieldRequirement.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<String> deleteAssetFieldRequirement(String subcategoryPk, String fieldPk) async {
    final response = await _apiService.delete(
      ApiEndpoints.deleteAssetSubCategoryFieldRequirement(subcategoryPk, fieldPk),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Asset Sub Category field requirement deleted successfully';
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<AssetSubcategoryUtilsResponse> fetchAssetSubCategoryUtils(String? companyUuid) async {
    final params = <String, dynamic>{};
    if (companyUuid != null) params['company_id'] = companyUuid;
    final response = await _apiService.get(
      ApiEndpoints.assetSubCategoryUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetSubcategoryUtilsResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AuditHistoryByIdResponse<AssetSubCategoryHistoryByIdData>> fetchAssetSubCategoryHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetSubCategoryHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: AssetSubCategoryHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AuditHistoryResponse> fetchAssetSubCategoryHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.assetSubCategoryHistory,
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

  Future<AuditHistoryByIdResponse<AssetCategoryFieldRequirementHistoryData>> fetchAssetSubCategoryFieldRequirementHistoryById(String fieldPk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetSubCategoryFieldRequirementHistory(fieldPk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: AssetCategoryFieldRequirementHistoryData.fromJson,
      );
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetListFetchResponse> fetchAssetsBySubCategory({
    required String companyUuid,
    required String subCategoryId,
    String? search,
    int? page,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyUuid,
    };
    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.assetSubCategoryAssetFetch(subCategoryId),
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
}
