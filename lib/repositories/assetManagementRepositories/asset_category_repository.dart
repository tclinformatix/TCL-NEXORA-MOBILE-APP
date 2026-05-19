import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../models/assetManagement/asset_category_models.dart';
import '../../models/assetManagement/asset_models.dart';
import '../../models/assetManagement/asset_subcategory_models.dart';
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
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<AssetCategoryDetail> fetchAssetCategoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetCategoryFetchById(pk),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetCategoryDetail.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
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
        message: _apiService.extractMessage(decoded),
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
        message: _apiService.extractMessage(decoded),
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
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<AssetCategoryFieldRequirement> setAssetFieldRequirement(String categoryPk, Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.setAssetCategoryFieldRequirement(categoryPk),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetCategoryFieldRequirement.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<AssetCategoryFieldRequirement> updateAssetFieldRequirement(String categoryPk, String fieldPk, Map<String, dynamic> data) async {
    final response = await _apiService.patch(
      ApiEndpoints.updateAssetCategoryFieldRequirement(categoryPk, fieldPk),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetCategoryFieldRequirement.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<String> deleteAssetFieldRequirement(String categoryPk, String fieldPk) async {
    final response = await _apiService.delete(
      ApiEndpoints.deleteAssetCategoryFieldRequirement(categoryPk, fieldPk),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Asset Category field requirement deleted successfully';
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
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
        message: _apiService.extractMessage(decoded),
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
        message: _apiService.extractMessage(decoded),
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
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<AuditHistoryByIdResponse<AssetCategoryFieldRequirementHistoryData>> fetchAssetCategoryFieldRequirementHistoryById(String categoryId, String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetCategoryFieldRequirementHistory(categoryId, pk),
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
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<AssetSubCategoryListFetchResponse> fetchAssetSubCategoryList({required String categoryId, required String companyUuid, String? search, int? page}) async {
    final params = <String, dynamic>{
      'company_id': companyUuid,
    };

    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.assetCategorySubCategoryFetch(categoryId),
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetSubCategoryListFetchResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<AssetListFetchResponse> fetchAssetList({
    required String companyUuid,
    required String categoryId,
    String? status,
    String? subCategoryId,
    String? currentLocationId,
    String? projectCode,
    String? custodianEmployeeId,
    String? purchaseStartDate,
    String? purchaseEndDate,
    String? search,
    int? page
  }) async {
    final params = <String, dynamic>{
      'company_id': companyUuid,
    };
    
    if (status != null) params['status'] = status;
    if (subCategoryId != null) params['sub_category_id'] = subCategoryId;
    if (currentLocationId != null) params['current_location_id'] = currentLocationId;
    if (projectCode != null) params['project_code'] = projectCode;
    if (custodianEmployeeId != null) params['custodian_employee_id'] = custodianEmployeeId;
    if (purchaseStartDate != null) params['purchase_start_date'] = purchaseStartDate;
    if (purchaseEndDate != null) params['purchase_end_date'] = purchaseEndDate;
    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;
    
    final response = await _apiService.get(
      ApiEndpoints.assetCategoryAssetFetch(categoryId),
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    
    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetListFetchResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }
}