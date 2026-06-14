class ProjectTypeUtilsCompanyModel {
  final String id;
  final String referenceId;
  final String name;

  ProjectTypeUtilsCompanyModel({
    required this.id,
    required this.referenceId,
    required this.name,
  });

  factory ProjectTypeUtilsCompanyModel.fromJson(Map<String, dynamic> json) {
    return ProjectTypeUtilsCompanyModel(
      id: json['id'] ?? '',
      referenceId: (json['reference_id'] ?? '').toString(),
      name: json['company_name'] ?? '',
    );
  }
}

class ProjectTypeUtilsModel {
  final List<ProjectTypeUtilsCompanyModel> companies;

  ProjectTypeUtilsModel({required this.companies});

  factory ProjectTypeUtilsModel.fromJson(Map<String, dynamic> json) {
    final companiesList = json['companies'] as List<dynamic>? ?? [];
    return ProjectTypeUtilsModel(
      companies: companiesList
          .map((e) => ProjectTypeUtilsCompanyModel.fromJson(e as Map<String, dynamic>))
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
      projectValue: json['project_value']?.toString() ?? 'N/A',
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
