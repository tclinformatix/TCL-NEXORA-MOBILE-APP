import 'package:nexora/utils/api_endpoints.dart';

import '../../models/audit_history_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';
import 'boq_management_and_items_repository.dart';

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

// ─── Projects models ───────────────────────────────────────────────────────

class ProjectUtilsProjectType {
  final String id;
  final String typeName;
  final String companyName;
  final String companyReferenceId;
  final int projectCount;

  ProjectUtilsProjectType({
    required this.id,
    required this.typeName,
    required this.companyName,
    required this.companyReferenceId,
    required this.projectCount,
  });

  factory ProjectUtilsProjectType.fromJson(Map<String, dynamic> json) {
    return ProjectUtilsProjectType(
      id: json['id'] ?? '',
      typeName: json['type_name'] ?? '',
      companyName: json['company_name'] ?? '',
      companyReferenceId: (json['company_reference_id'] ?? '').toString(),
      projectCount: json['project_count'] ?? 0,
    );
  }
}

class ProjectUtilsLocation {
  final String id;
  final String referenceId;
  final String locationName;

  ProjectUtilsLocation({
    required this.id,
    required this.referenceId,
    required this.locationName,
  });

  factory ProjectUtilsLocation.fromJson(Map<String, dynamic> json) {
    return ProjectUtilsLocation(
      id: json['id'] ?? '',
      referenceId: (json['reference_id'] ?? '').toString(),
      locationName: json['location_name'] ?? '',
    );
  }
}

class ProjectUtilsEmployee {
  final String employeeId;
  final String employeeFullName;
  final String? companyName;
  final String? departmentName;
  final String? designationTitle;

  ProjectUtilsEmployee({
    required this.employeeId,
    required this.employeeFullName,
    this.companyName,
    this.departmentName,
    this.designationTitle,
  });

  factory ProjectUtilsEmployee.fromJson(Map<String, dynamic> json) {
    return ProjectUtilsEmployee(
      employeeId: json['employee_id'] ?? '',
      employeeFullName: json['employee_full_name'] ?? '',
      companyName: json['company_name']?.toString(),
      departmentName: json['employee_department_name']?.toString(),
      designationTitle: json['employee_designation_title']?.toString(),
    );
  }
}

class ProjectsUtilsModel {
  final List<ProjectTypeCompanyModel> companies;
  final List<ProjectUtilsProjectType> projectTypes;
  final List<ProjectUtilsLocation> locations;
  final List<ProjectUtilsEmployee> employees;

  ProjectsUtilsModel({
    required this.companies,
    required this.projectTypes,
    required this.locations,
    required this.employees,
  });

  factory ProjectsUtilsModel.fromJson(Map<String, dynamic> json) {
    return ProjectsUtilsModel(
      companies: (json['companies'] as List? ?? [])
          .map((e) => ProjectTypeCompanyModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      projectTypes: (json['project_types'] as List? ?? [])
          .map((e) => ProjectUtilsProjectType.fromJson(e as Map<String, dynamic>))
          .toList(),
      locations: (json['location'] as List? ?? [])
          .map((e) => ProjectUtilsLocation.fromJson(e as Map<String, dynamic>))
          .toList(),
      employees: (json['employees'] as List? ?? [])
          .map((e) => ProjectUtilsEmployee.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ProjectListItem {
  final String projectCode;
  final String projectName;
  final String? shortName;
  final String projectTypeName;
  final String companyName;
  final String? locationName;
  final String? managerName;
  final String? projectValue;
  final int worksCount;
  final String createdAt;

  ProjectListItem({
    required this.projectCode,
    required this.projectName,
    this.shortName,
    required this.projectTypeName,
    required this.companyName,
    this.locationName,
    this.managerName,
    this.projectValue,
    required this.worksCount,
    required this.createdAt,
  });

  factory ProjectListItem.fromJson(Map<String, dynamic> json) {
    return ProjectListItem(
      projectCode: json['project_code'] ?? '',
      projectName: json['project_name'] ?? '',
      shortName: json['short_name']?.toString(),
      projectTypeName: json['project_type_name'] ?? '',
      companyName: json['company_name'] ?? '',
      locationName: json['location_name']?.toString(),
      managerName: json['manager_name']?.toString(),
      projectValue: json['project_value']?.toString(),
      worksCount: json['works_count'] ?? 0,
      createdAt: json['created_at'] ?? '',
    );
  }
}

class FetchProjectsResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<ProjectListItem> results;

  FetchProjectsResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory FetchProjectsResponse.fromJson(Map<String, dynamic> json) {
    return FetchProjectsResponse(
      count: json['count'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
      currentPage: json['current_page'] ?? 0,
      next: json['next'],
      previous: json['previous'],
      results: (json['results'] as List? ?? [])
          .map((e) => ProjectListItem.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}

class ProjectDetailWork {
  final String projectWorkId;
  final String projectWorkName;
  final String projectWorkStatus;
  final String? expectedDeliveryDate;
  final String createdAt;

  ProjectDetailWork({
    required this.projectWorkId,
    required this.projectWorkName,
    required this.projectWorkStatus,
    this.expectedDeliveryDate,
    required this.createdAt,
  });

  factory ProjectDetailWork.fromJson(Map<String, dynamic> json) {
    return ProjectDetailWork(
      projectWorkId: json['project_work_id'] ?? '',
      projectWorkName: json['project_work_name'] ?? '',
      projectWorkStatus: json['project_work_status'] ?? '',
      expectedDeliveryDate: json['expected_delivery_date']?.toString(),
      createdAt: json['created_at'] ?? '',
    );
  }
}

class ProjectStatistics {
  final int totalWorks;
  final Map<String, int> statusBreakdown;

  ProjectStatistics({required this.totalWorks, required this.statusBreakdown});

  factory ProjectStatistics.fromJson(Map<String, dynamic> json) {
    final breakdown = <String, int>{};
    final raw = json['status_breakdown'] as Map<String, dynamic>? ?? {};
    for (final entry in raw.entries) {
      breakdown[entry.key] = entry.value is int ? entry.value as int : int.tryParse(entry.value.toString()) ?? 0;
    }
    return ProjectStatistics(
      totalWorks: json['total_works'] ?? 0,
      statusBreakdown: breakdown,
    );
  }
}

class ProjectDetail {
  final String projectCode;
  final String projectName;
  final String? shortName;
  final String? projectTypeId;
  final String? projectTypeName;
  final String? projectTypeCompanyName;
  final String? projectLocationName;
  final String? managerEmployeeId;
  final String? managerName;
  final String? projectValue;
  final List<ProjectDetailWork> works;
  final ProjectStatistics? statistics;
  final String? createdAt;
  final String? updatedAt;

  ProjectDetail({
    required this.projectCode,
    required this.projectName,
    this.shortName,
    this.projectTypeId,
    this.projectTypeName,
    this.projectTypeCompanyName,
    this.projectLocationName,
    this.managerEmployeeId,
    this.managerName,
    this.projectValue,
    required this.works,
    this.statistics,
    this.createdAt,
    this.updatedAt,
  });

  factory ProjectDetail.fromJson(Map<String, dynamic> json) {
    final projectType = json['project_type'] as Map<String, dynamic>?;
    final company = projectType?['company'] as Map<String, dynamic>?;
    final location = json['project_location'] as Map<String, dynamic>?;
    final manager = json['manager'] as Map<String, dynamic>?;
    return ProjectDetail(
      projectCode: json['project_code'] ?? '',
      projectName: json['project_name'] ?? '',
      shortName: json['short_name']?.toString(),
      projectTypeId: projectType?['id']?.toString(),
      projectTypeName: projectType?['type_name']?.toString(),
      projectTypeCompanyName: company?['company_name']?.toString(),
      projectLocationName: location?['location_name']?.toString(),
      managerEmployeeId: manager?['employee_id']?.toString(),
      managerName: manager?['employee_full_name']?.toString(),
      projectValue: json['project_value']?.toString(),
      works: (json['works'] as List? ?? [])
          .map((e) => ProjectDetailWork.fromJson(e as Map<String, dynamic>))
          .toList(),
      statistics: json['statistics'] != null
          ? ProjectStatistics.fromJson(json['statistics'] as Map<String, dynamic>)
          : null,
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }
}

class ProjectHistoryByIdData {
  final String projectCode;
  final String projectName;
  final String companyName;

  ProjectHistoryByIdData({
    required this.projectCode,
    required this.projectName,
    required this.companyName,
  });

  factory ProjectHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return ProjectHistoryByIdData(
      projectCode: json['project_code'] ?? '',
      projectName: json['project_name'] ?? '',
      companyName: json['company_name'] ?? '',
    );
  }
}

// ─── Project Works models ──────────────────────────────────────────────────

class ProjectWorkListItem {
  final String projectWorkId;
  final String projectWorkName;
  final String projectName;
  final String projectCode;
  final String? parentWorkName;
  final String projectWorkStatus;
  final String statusDisplay;
  final String createdAt;
  final String? expectedDeliveryDate;
  final bool isOverdue;
  final int? boqHeaderPk;

  ProjectWorkListItem({
    required this.projectWorkId,
    required this.projectWorkName,
    required this.projectName,
    required this.projectCode,
    this.parentWorkName,
    required this.projectWorkStatus,
    required this.statusDisplay,
    required this.createdAt,
    this.expectedDeliveryDate,
    required this.isOverdue,
    this.boqHeaderPk,
  });

  factory ProjectWorkListItem.fromJson(Map<String, dynamic> json) {
    return ProjectWorkListItem(
      projectWorkId: json['project_work_id'] ?? '',
      projectWorkName: json['project_work_name'] ?? '',
      projectName: json['project_name'] ?? '',
      projectCode: json['project_code'] ?? '',
      parentWorkName: json['parent_work_name']?.toString(),
      projectWorkStatus: json['project_work_status'] ?? '',
      statusDisplay: json['status_display'] ?? '',
      createdAt: json['created_at'] ?? '',
      expectedDeliveryDate: json['expected_delivery_date']?.toString(),
      isOverdue: json['is_overdue'] == true,
      boqHeaderPk: json['boq_header_pk'] is int? ? json['boq_header_pk'] as int? : null,
    );
  }
}

class FetchProjectWorksResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<ProjectWorkListItem> results;

  FetchProjectWorksResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory FetchProjectWorksResponse.fromJson(Map<String, dynamic> json) {
    return FetchProjectWorksResponse(
      count: json['count'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
      currentPage: json['current_page'] ?? 0,
      next: json['next'],
      previous: json['previous'],
      results: (json['results'] as List? ?? [])
          .map((e) => ProjectWorkListItem.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}

class ProjectWorkDetailProject {
  final String projectCode;
  final String projectName;
  final String projectType;
  final String company;

  ProjectWorkDetailProject({
    required this.projectCode,
    required this.projectName,
    required this.projectType,
    required this.company,
  });

  factory ProjectWorkDetailProject.fromJson(Map<String, dynamic> json) {
    return ProjectWorkDetailProject(
      projectCode: json['project_code'] ?? '',
      projectName: json['project_name'] ?? '',
      projectType: json['project_type'] ?? '',
      company: json['company'] ?? '',
    );
  }
}

class ProjectWorkDetail {
  final String projectWorkId;
  final String projectWorkName;
  final ProjectWorkDetailProject? project;
  final String? parentWork;
  final String projectWorkStatus;
  final String statusDisplay;
  final List<dynamic> subWorks;
  final String createdAt;
  final String? expectedDeliveryDate;

  ProjectWorkDetail({
    required this.projectWorkId,
    required this.projectWorkName,
    this.project,
    this.parentWork,
    required this.projectWorkStatus,
    required this.statusDisplay,
    required this.subWorks,
    required this.createdAt,
    this.expectedDeliveryDate,
  });

  factory ProjectWorkDetail.fromJson(Map<String, dynamic> json) {
    return ProjectWorkDetail(
      projectWorkId: json['project_work_id'] ?? '',
      projectWorkName: json['project_work_name'] ?? '',
      project: json['project'] != null
          ? ProjectWorkDetailProject.fromJson(json['project'] as Map<String, dynamic>)
          : null,
      parentWork: json['parent_work']?.toString(),
      projectWorkStatus: json['project_work_status'] ?? '',
      statusDisplay: json['status_display'] ?? '',
      subWorks: json['sub_works'] as List? ?? const [],
      createdAt: json['created_at'] ?? '',
      expectedDeliveryDate: json['expected_delivery_date']?.toString(),
    );
  }
}

class ProjectWorkHistoryByIdData {
  final String projectWorkId;
  final String projectName;
  final String projectCode;
  final String projectWorkName;
  final String projectWorkStatus;

  ProjectWorkHistoryByIdData({
    required this.projectWorkId,
    required this.projectName,
    required this.projectCode,
    required this.projectWorkName,
    required this.projectWorkStatus,
  });

  factory ProjectWorkHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return ProjectWorkHistoryByIdData(
      projectWorkId: json['project_work_id'] ?? '',
      projectName: json['project_name'] ?? '',
      projectCode: json['project_code'] ?? '',
      projectWorkName: json['project_work_name'] ?? '',
      projectWorkStatus: json['project_work_status'] ?? '',
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────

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
