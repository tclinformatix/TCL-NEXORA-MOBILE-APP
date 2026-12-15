import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/businessCompany/company_relationship_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The `company-relationship` feature's client: relationships between two
/// companies (subsidiary, sister concern, partner, …) and each company's
/// hierarchy.
class CompanyRelationshipRepository {
  final ApiService _apiService;
  final BackendSource backend;

  CompanyRelationshipRepository({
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

  /// `GET /company-relationship/utils/?static=true` → every company and the
  /// relationship types.
  Future<CompanyRelationshipUtilsResponse> fetchUtils({
    bool staticData = true,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.companyRelationshipUtils,
      queryParams: {if (staticData) 'static': true},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch filters');
    }
    return CompanyRelationshipUtilsResponse.fromJson(_map(decoded));
  }

  /// `GET /company-relationship/fetch-all/`. [companyId] keeps the relationships
  /// the company is either end of. [isActive] `true` keeps those with no end
  /// date or one that has not passed, `false` those that have ended. [search]
  /// matches either company's name or short name, the relationship type code and
  /// the notes.
  Future<CompanyRelationshipListResponseModel> fetchRelationships({
    int? companyId,
    String? relationshipType,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      if (companyId != null) 'company_id': companyId,
      if (relationshipType != null && relationshipType.isNotEmpty)
        'relationship_type': relationshipType,
      if (isActive != null) 'is_active': isActive,
      if (search != null && search.isNotEmpty) 'search': search,
      if (page != null) 'page': page,
      'page_size': pageSize,
    };

    final response = await _apiService.get(
      ApiEndpoints.companyRelationshipFetch,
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
        'Failed to fetch company relationships',
      );
    }
    return CompanyRelationshipListResponseModel.fromJson(_map(decoded));
  }

  /// `GET /company-relationship/{pk}/details/`.
  Future<CompanyRelationshipDetailModel> fetchDetails(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyRelationshipDetails(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company relationship',
      );
    }
    return CompanyRelationshipDetailModel.fromJson(_map(decoded));
  }

  /// `GET /company-relationship/hierarchy/{company_id}/`.
  Future<CompanyHierarchy> fetchHierarchy(int companyId) async {
    final response = await _apiService.get(
      ApiEndpoints.companyRelationshipHierarchy(companyId.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch the corporate hierarchy',
      );
    }
    return CompanyHierarchy.fromJson(_map(decoded));
  }

  /// `POST /company-relationship/create/` (JSON). A second relationship of the
  /// same type between the same two companies, a company related to itself and
  /// an end date before the start are refused with a 400 whose message is the
  /// reason.
  Future<CompanyRelationshipDetailModel> createRelationship(
    CompanyRelationshipFormData data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.companyRelationshipCreate,
      data: data.toJson(),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create company relationship',
      );
    }
    return CompanyRelationshipDetailModel.fromJson(_map(decoded));
  }

  /// `PATCH /company-relationship/{pk}/update/` (JSON). Everything but the two
  /// companies is sent, so an emptied optional field is cleared.
  Future<CompanyRelationshipDetailModel> updateRelationship(
    int pk,
    CompanyRelationshipFormData data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.companyRelationshipUpdate(pk.toString()),
      data: data.toJson(includeCompanies: false),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update company relationship',
      );
    }
    return CompanyRelationshipDetailModel.fromJson(_map(decoded));
  }

  /// `DELETE /company-relationship/{pk}/delete/`.
  Future<void> deleteRelationship(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.companyRelationshipDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete company relationship',
      );
    }
  }

  /// `GET /company-relationship/{pk}/history/` — one record's audit trail.
  Future<AuditHistoryByIdResponse<CompanyRelationshipHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.companyRelationshipHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch company relationship history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid company relationship history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: CompanyRelationshipHistoryByIdData.fromJson,
    );
  }
}
