import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_location_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The `company-location` feature's own client. (`BusinessCompanyRepository` is
/// a different, read-only "every location" client for other screens' pickers.)
class CompanyLocationRepository {
  final ApiService _apiService;
  final BackendSource backend;

  CompanyLocationRepository({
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

  Map<String, dynamic> _map(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : {};

  /// `GET /company-location/utils/?static=true` → the companies the user can
  /// see and the location types.
  Future<CompanyLocationUtilsResponse> fetchUtils({
    bool staticData = true,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.companyLocationUtils,
      queryParams: {if (staticData) 'static': true},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch filters');
    }
    return CompanyLocationUtilsResponse.fromJson(_map(decoded));
  }

  /// `GET /company-location/fetch-all/`. [companyId] is required by the API.
  /// [search] matches the name, location code, short name, city and — as the
  /// stored codes — the location type and country.
  Future<CompanyLocationListResponseModel> fetchLocations({
    required int companyId,
    String? locationType,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      if (locationType != null && locationType.isNotEmpty)
        'location_type': locationType,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.companyLocationFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company locations',
      );
    }
    return CompanyLocationListResponseModel.fromJson(_map(decoded));
  }

  /// `GET /company-location/{pk}/details/`.
  Future<CompanyLocationDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyLocationDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company location',
      );
    }
    return CompanyLocationDetailModel.fromJson(_map(decoded));
  }

  /// `POST /company-location/create/` (JSON).
  Future<CompanyLocationDetailModel> createLocation(
    CompanyLocationFormData data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.companyLocationCreate,
      data: data.toJson(),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create company location',
      );
    }
    return CompanyLocationDetailModel.fromJson(_map(decoded));
  }

  /// `PATCH /company-location/{pk}/update/` (JSON). Every field is sent, so an
  /// emptied optional one is cleared.
  Future<CompanyLocationDetailModel> updateLocation(
    int pk,
    CompanyLocationFormData data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.companyLocationUpdate(pk.toString()),
      data: data.toJson(),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update company location',
      );
    }
    return CompanyLocationDetailModel.fromJson(_map(decoded));
  }

  /// `DELETE /company-location/{pk}/delete/`. A success answers an empty body.
  Future<void> deleteLocation(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.companyLocationDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete company location',
      );
    }
  }

  /// `GET /company-location/{pk}/history/` — one record's audit trail.
  Future<AuditHistoryByIdResponse<CompanyLocationHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyLocationHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company location history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid company location history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: CompanyLocationHistoryByIdData.fromJson,
    );
  }
}
