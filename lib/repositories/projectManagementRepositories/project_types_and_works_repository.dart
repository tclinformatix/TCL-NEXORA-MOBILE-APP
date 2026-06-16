import 'package:nexora/utils/api_endpoints.dart';

import '../../models/audit_history_models.dart';
import '../../models/projectManagement/boq/boq_management_and_items_models.dart';
import '../../models/projectManagement/project/project_models.dart';
import '../../models/projectManagement/project/project_types_models.dart';
import '../../models/projectManagement/project/project_works_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';


class ProjectTypesAndWorksRepository {
  final ApiService _apiService;
  final BackendSource backend;

  ProjectTypesAndWorksRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<ProjectTypeUtilsModel> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.projectTypesUtils,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectTypeUtilsModel.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch utils',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<FetchProjectTypesResponse> fetchProjectTypes({required String companyId, String? search, int? page}) async {
    final response = await _apiService.get(
      ApiEndpoints.projectTypesFetch,
      queryParams: {
        'company_id': companyId,
        if (search != null && search.isNotEmpty) 'search': search,
        'page': page ?? 1
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FetchProjectTypesResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch project types',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ProjectTypeDetail> fetchProjectTypeById({required String projectTypeId}) async {
    final response = await _apiService.get(
      ApiEndpoints.projectTypesFetchById(projectTypeId),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectTypeDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch project type',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ProjectTypeDetail> createProjectType({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.projectTypesCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectTypeDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to create project type',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ProjectTypeDetail> updateProjectType({
    required String projectTypeId,
    required Map<String, dynamic> data,
  }) async {
    final response = await _apiService.put(
      ApiEndpoints.projectTypesUpdate(projectTypeId),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectTypeDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to update project type',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> deleteProjectType({required String projectTypeId}) async {
    final response = await _apiService.delete(
      ApiEndpoints.projectTypesDelete(projectTypeId),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return decoded['message']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to delete project type',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryResponse> fetchProjectTypeModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.projectTypesHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch model history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryByIdResponse<ProjectTypeHistoryByIdData>> fetchProjectTypeHistoryById({
    required String projectTypeId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.projectTypesHistoryById(projectTypeId),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: (json) => ProjectTypeHistoryByIdData.fromJson(json),
      );
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  // ─── Projects ─────────────────────────────────────────────────────────────

  Future<ProjectsUtilsModel> fetchProjectsUtils({String? companyId, String? locationId}) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;
    if (locationId != null) params['location_id'] = locationId;

    final response = await _apiService.get(
      ApiEndpoints.projectsUtils,
      queryParams: params.isEmpty ? null : params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectsUtilsModel.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch utils',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<FetchProjectsResponse> fetchProjects({
    required String companyId,
    String? projectTypeId,
    String? locationId,
    String? managerId,
    String? search,
    int? page,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      'page': page ?? 1,
    };
    if (projectTypeId != null) params['project_type'] = projectTypeId;
    if (locationId != null) params['location'] = locationId;
    if (managerId != null) params['manager'] = managerId;
    if (search != null && search.isNotEmpty) params['search'] = search;

    final response = await _apiService.get(
      ApiEndpoints.projectsFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FetchProjectsResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch projects',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ProjectDetail> fetchProjectById({required String projectCode}) async {
    final response = await _apiService.get(
      ApiEndpoints.projectsFetchById(projectCode),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch project',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ProjectDetail> createProject({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.projectsCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to create project',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ProjectDetail> updateProject({
    required String projectCode,
    required Map<String, dynamic> data,
  }) async {
    final response = await _apiService.put(
      ApiEndpoints.projectsUpdate(projectCode),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to update project',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> deleteProject({required String projectCode}) async {
    final response = await _apiService.delete(
      ApiEndpoints.projectsDelete(projectCode),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return decoded['message']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to delete project',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryResponse> fetchProjectModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.projectsModelHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch model history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryByIdResponse<ProjectHistoryByIdData>> fetchProjectHistoryById({
    required String projectCode,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.projectsHistoryById(projectCode),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: (json) => ProjectHistoryByIdData.fromJson(json),
      );
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch project history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  // ─── Project Works ─────────────────────────────────────────────────────────

  Future<FetchProjectWorksResponse> fetchProjectWorks({
    required String companyId,
    required String projectCode,
    String? status,
    String? search,
    int? page,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      'project': projectCode,
      'page': page ?? 1,
    };
    if (status != null && status.isNotEmpty) params['status'] = status;
    if (search != null && search.isNotEmpty) params['search'] = search;

    final response = await _apiService.get(
      ApiEndpoints.projectWorksFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FetchProjectWorksResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch project works',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ProjectWorkDetail> fetchProjectWorkById({required String projectWorkId}) async {
    final response = await _apiService.get(
      ApiEndpoints.projectWorksFetchById(projectWorkId),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectWorkDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch project work',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ProjectWorkDetail> createProjectWork({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.projectWorksCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectWorkDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to create project work',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<ProjectWorkDetail> updateProjectWork({
    required String projectWorkId,
    required Map<String, dynamic> data,
  }) async {
    final response = await _apiService.put(
      ApiEndpoints.projectWorksUpdate(projectWorkId),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return ProjectWorkDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to update project work',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> deleteProjectWork({required String projectWorkId}) async {
    final response = await _apiService.delete(
      ApiEndpoints.projectWorksDelete(projectWorkId),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return decoded['message']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to delete project work',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryResponse> fetchProjectWorksModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.projectWorksModelHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch model history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryByIdResponse<ProjectWorkHistoryByIdData>> fetchProjectWorkHistoryById({
    required String projectWorkId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.projectWorksHistoryById(projectWorkId),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: (json) => ProjectWorkHistoryByIdData.fromJson(json),
      );
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch project work history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BoqHeaderDetail> createBoqHeader({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.boqHeaderCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BoqHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to create BOQ header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> previewBoqHeaderCode({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.boqHeaderPreviewCode,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return decoded['boq_header_code_preview']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to preview BOQ code',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

}
