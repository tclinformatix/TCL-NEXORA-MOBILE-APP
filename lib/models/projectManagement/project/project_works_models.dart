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