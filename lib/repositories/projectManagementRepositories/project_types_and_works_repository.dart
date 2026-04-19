import 'package:nexora/utils/api_endpoints.dart';

import '../../models/audit_history_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';

enum ProjectTypesStatus { initial, loading, loaded, empty, error }

class ProjectTypeCompanyModel {
  final String id;
  final String referenceId;
  final String name;

  ProjectTypeCompanyModel({
    required this.id,
    required this.referenceId,
    required this.name,
  });

  factory ProjectTypeCompanyModel.fromJson(Map<String, dynamic> json) {
    return ProjectTypeCompanyModel(
      id: json['id'] ?? '',
      referenceId: (json['reference_id'] ?? '').toString(),
      name: json['company_name'] ?? '',
    );
  }
}

class ProjectTypeUtilsModel {
  final List<ProjectTypeCompanyModel> companies;

  ProjectTypeUtilsModel({required this.companies});

  factory ProjectTypeUtilsModel.fromJson(Map<String, dynamic> json) {
    final companiesList = json['companies'] as List<dynamic>? ?? [];
    return ProjectTypeUtilsModel(
      companies: companiesList
          .map((e) => ProjectTypeCompanyModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class FetchProjectTypesResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<ProjectTypeListItem> results;

  FetchProjectTypesResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.results
  });

  factory FetchProjectTypesResponse.fromJson(Map<String, dynamic> json) {
    return FetchProjectTypesResponse(
      count: json['count'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
      currentPage: json['current_page'] ?? 0,
      next: json['next'],
      previous: json['previous'],
      results: (json['results'] as List? ?? []).map((e) => ProjectTypeListItem.fromJson(e as Map<String, dynamic>)).toList(growable: false),
    );
  }
}

class ProjectTypeListItem {
  final String id;
  final String typeName;
  final String companyName;
  final String companyReferenceId;
  final int projectCount;

  ProjectTypeListItem({
    required this.id,
    required this.typeName,
    required this.companyName,
    required this.companyReferenceId,
    required this.projectCount,
  });

  factory ProjectTypeListItem.fromJson(Map<String, dynamic> json) {
    return ProjectTypeListItem(
      id: json['id'] ?? '',
      typeName: json['type_name'] ?? '',
      companyName: json['company_name'] ?? '',
      companyReferenceId: (json['company_reference_id'] ?? '').toString(),
      projectCount: json['project_count'] ?? 0,
    );
  }
}

class ProjectTypeDetailCompany {
  final String id;
  final String referenceId;
  final String companyName;
  final String companyShortName;
  final String health;

  ProjectTypeDetailCompany({
    required this.id,
    required this.referenceId,
    required this.companyName,
    required this.companyShortName,
    required this.health,
  });

  factory ProjectTypeDetailCompany.fromJson(Map<String, dynamic> json) {
    return ProjectTypeDetailCompany(
      id: json['id'] ?? '',
      referenceId: (json['reference_id'] ?? '').toString(),
      companyName: json['company_name'] ?? '',
      companyShortName: json['company_short_name'] ?? '',
      health: json['health'] ?? '',
    );
  }
}

class ProjectTypeProject {
  final String projectCode;
  final String projectName;
  final String? projectValue;

  ProjectTypeProject({
    required this.projectCode,
    required this.projectName,
    this.projectValue,
  });

  factory ProjectTypeProject.fromJson(Map<String, dynamic> json) {
    return ProjectTypeProject(
      projectCode: json['project_code'] ?? '',
      projectName: json['project_name'] ?? '',
      projectValue: json['project_value']?.toString(),
    );
  }
}

class ProjectTypeDetail {
  final String id;
  final String typeName;
  final ProjectTypeDetailCompany? company;
  final List<ProjectTypeProject> projects;

  ProjectTypeDetail({
    required this.id,
    required this.typeName,
    this.company,
    required this.projects,
  });

  factory ProjectTypeDetail.fromJson(Map<String, dynamic> json) {
    final projectsList = json['projects'] as List<dynamic>? ?? [];
    return ProjectTypeDetail(
      id: json['id'] ?? '',
      typeName: json['type_name'] ?? '',
      company: json['company'] != null
          ? ProjectTypeDetailCompany.fromJson(json['company'] as Map<String, dynamic>)
          : null,
      projects: projectsList
          .map((e) => ProjectTypeProject.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ProjectTypeHistoryByIdData {
  final String projectTypeId;
  final String typeName;
  final String companyName;

  ProjectTypeHistoryByIdData({
    required this.projectTypeId,
    required this.typeName,
    required this.companyName,
  });

  factory ProjectTypeHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return ProjectTypeHistoryByIdData(
      projectTypeId: json['project_type_id'] ?? '',
      typeName: json['type_name'] ?? '',
      companyName: json['company_name'] ?? '',
    );
  }
}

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

  Future<FetchProjectTypesResponse> fetchProjectTypes({required String companyId, int? page}) async {
    final response = await _apiService.get(
      ApiEndpoints.projectTypesFetch,
      queryParams: {'company_id': companyId, 'page': page ?? 1},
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
}
