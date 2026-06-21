import 'package:nexora/models/projectManagement/project/project_types_models.dart';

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
  final List<ProjectTypeUtilsCompanyModel> companies;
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
          .map((e) => ProjectTypeUtilsCompanyModel.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      projectTypes: (json['project_types'] as List? ?? [])
          .map((e) => ProjectUtilsProjectType.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      locations: (json['location'] as List? ?? [])
          .map((e) => ProjectUtilsLocation.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      employees: (json['employees'] as List? ?? [])
          .map((e) => ProjectUtilsEmployee.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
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
  final ProjectDetailProjectTypeModel projectType;
  final ProjectDetailsLocationModel? projectLocation;
  final ProjectDetailManagerModel? manager;
  final String? projectValue;
  final List<ProjectDetailWork> works;
  final ProjectStatistics? statistics;
  final String? createdAt;
  final String? updatedAt;

  ProjectDetail({
    required this.projectCode,
    required this.projectName,
    this.shortName,
    required this.projectType,
    this.projectLocation,
    this.manager,
    this.projectValue,
    required this.works,
    this.statistics,
    this.createdAt,
    this.updatedAt,
  });

  factory ProjectDetail.fromJson(Map<String, dynamic> json) {
    return ProjectDetail(
      projectCode: json['project_code'] ?? '',
      projectName: json['project_name'] ?? '',
      shortName: json['short_name']?.toString(),
      projectType: ProjectDetailProjectTypeModel.fromJson(json['project_type'] as Map<String, dynamic>),
      projectLocation: json['project_location'] == null ? null : ProjectDetailsLocationModel.fromJson(json['project_location'] as Map<String, dynamic>),
      manager: json['manager'] == null ? null : ProjectDetailManagerModel.fromJson(json['manager'] as Map<String, dynamic>),
      projectValue: json['project_value']?.toString(),
      works: (json['works'] as List? ?? [])
          .map((e) => ProjectDetailWork.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      statistics: json['statistics'] != null
          ? ProjectStatistics.fromJson(json['statistics'] as Map<String, dynamic>)
          : null,
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }
}

class ProjectDetailProjectTypeModel {
  final String id;
  final String typeName;
  final ProjectTypeUtilsCompanyModel company;

  ProjectDetailProjectTypeModel({
    required this.id,
    required this.typeName,
    required this.company,
  });

  factory ProjectDetailProjectTypeModel.fromJson(Map<String, dynamic> json) {
    return ProjectDetailProjectTypeModel(
      id: json['id'] ?? '',
      typeName: json['type_name'] ?? '',
      company: ProjectTypeUtilsCompanyModel.fromJson(json['company'] as Map<String, dynamic>),
    );
  }
}

class ProjectDetailManagerModel {
  final String employeeId;
  final String employeeFullName;
  final String employeeStatus;
  final String health;

  ProjectDetailManagerModel({
    required this.employeeId,
    required this.employeeFullName,
    required this.employeeStatus,
    required this.health,
  });

  factory ProjectDetailManagerModel.fromJson(Map<String, dynamic> json) {
    return ProjectDetailManagerModel(
      employeeId: json['employee_id'] ?? '',
      employeeFullName: json['employee_full_name'] ?? '',
      employeeStatus: json['employee_status'] ?? '',
      health: json['health'] ?? '',
    );
  }
}

class ProjectDetailsLocationModel {
  final String id;
  final String referenceId;
  final String locationName;
  final String locationCode;
  final String city;
  final String country;

  ProjectDetailsLocationModel({
    required this.id,
    required this.referenceId,
    required this.locationName,
    required this.locationCode,
    required this.city,
    required this.country,
  });

  factory ProjectDetailsLocationModel.fromJson(Map<String, dynamic> json) {
    return ProjectDetailsLocationModel(
      id: json['id'] ?? '',
      referenceId: (json['reference_id'] ?? '').toString(),
      locationName: json['location_name'] ?? '',
      locationCode: json['location_code'] ?? '',
      city: json['city'] ?? '',
      country: json['country'] ?? '',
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
