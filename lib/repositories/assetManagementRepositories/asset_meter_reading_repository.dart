import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

class AssetMeterReadingRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AssetMeterReadingRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<AssetMeterReadingUtils> fetchUtils({String? companyId}) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;

    final response = await _apiService.get(
      ApiEndpoints.assetMeterReadingUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMeterReadingUtils.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetMeterReadingListResponse> fetchList({
    String? companyId,
    int? assetId,
    String? meterType,
    String? dateFrom,
    String? dateTo,
    String? search,
    int? page,
  }) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;
    if (assetId != null) params['asset_id'] = assetId;
    if (meterType != null) params['meter_type'] = meterType;
    if (dateFrom != null) params['date_from'] = dateFrom;
    if (dateTo != null) params['date_to'] = dateTo;
    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.assetMeterReadingFetch,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMeterReadingListResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetMeterReadingDetail> fetchById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetMeterReadingFetchById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMeterReadingDetail.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetMeterReadingDetail> create(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.assetMeterReadingCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMeterReadingDetail.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AssetMeterReadingDetail> update(String pk, Map<String, dynamic> data) async {
    final response = await _apiService.patch(
      ApiEndpoints.assetMeterReadingUpdate(pk),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AssetMeterReadingDetail.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<String> delete(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.assetMeterReadingDelete(pk),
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

  Future<AuditHistoryByIdResponse<AssetMeterReadingHistoryData>> fetchHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.assetMeterReadingHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: AssetMeterReadingHistoryData.fromJson,
      );
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AuditHistoryResponse> fetchModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.assetMeterReadingModelHistory,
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
