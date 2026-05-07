class BoqHeaderListItem {
  final int id;
  final String code;
  final String title;
  final int version;
  final String status;
  final String statusDisplay;
  final String projectName;
  final String projectCode;
  final String projectWorkName;
  final String projectWorkId;
  final String createdAt;
  final String updatedAt;

  BoqHeaderListItem({
    required this.id,
    required this.code,
    required this.title,
    required this.version,
    required this.status,
    required this.statusDisplay,
    required this.projectName,
    required this.projectCode,
    required this.projectWorkName,
    required this.projectWorkId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BoqHeaderListItem.fromJson(Map<String, dynamic> json) => BoqHeaderListItem(
    id: json['id'] ?? 0,
    code: json['code'] ?? '',
    title: json['title'] ?? '',
    version: json['version'] ?? 1,
    status: json['status'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    projectName: json['project_name'] ?? '',
    projectCode: json['project_code'] ?? '',
    projectWorkName: json['project_work_name'] ?? '',
    projectWorkId: json['project_work_id'] ?? '',
    createdAt: json['created_at'] ?? '',
    updatedAt: json['updated_at'] ?? '',
  );
}

class FetchBoqHeadersResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<BoqHeaderListItem> results;

  FetchBoqHeadersResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory FetchBoqHeadersResponse.fromJson(Map<String, dynamic> json) => FetchBoqHeadersResponse(
    count: json['count'] ?? 0,
    totalPages: json['total_pages'] ?? 0,
    currentPage: json['current_page'] ?? 0,
    next: json['next'],
    previous: json['previous'],
    results: (json['results'] as List? ?? [])
        .map((e) => BoqHeaderListItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}

class BoqHeaderDetailProject {
  final String projectCode;
  final String projectName;
  final String? shortName;
  final String? projectValue;
  final String projectType;

  BoqHeaderDetailProject({
    required this.projectCode,
    required this.projectName,
    this.shortName,
    this.projectValue,
    required this.projectType,
  });

  factory BoqHeaderDetailProject.fromJson(Map<String, dynamic> json) => BoqHeaderDetailProject(
    projectCode: json['project_code'] ?? '',
    projectName: json['project_name'] ?? '',
    shortName: json['short_name']?.toString(),
    projectValue: json['project_value']?.toString(),
    projectType: json['project_type'] ?? '',
  );
}

class BoqHeaderDetailProjectWork {
  final String projectWorkId;
  final String projectWorkName;
  final String projectWorkStatus;
  final String statusDisplay;
  final String? expectedDeliveryDate;

  BoqHeaderDetailProjectWork({
    required this.projectWorkId,
    required this.projectWorkName,
    required this.projectWorkStatus,
    required this.statusDisplay,
    this.expectedDeliveryDate,
  });

  factory BoqHeaderDetailProjectWork.fromJson(Map<String, dynamic> json) => BoqHeaderDetailProjectWork(
    projectWorkId: json['project_work_id'] ?? '',
    projectWorkName: json['project_work_name'] ?? '',
    projectWorkStatus: json['project_work_status'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    expectedDeliveryDate: json['expected_delivery_date']?.toString(),
  );
}

class BoqHeaderDetail {
  final int id;
  final String code;
  final String title;
  final int version;
  final String status;
  final String statusDisplay;
  final BoqHeaderDetailProject? project;
  final BoqHeaderDetailProjectWork? projectWork;
  final String createdAt;
  final String updatedAt;

  BoqHeaderDetail({
    required this.id,
    required this.code,
    required this.title,
    required this.version,
    required this.status,
    required this.statusDisplay,
    this.project,
    this.projectWork,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BoqHeaderDetail.fromJson(Map<String, dynamic> json) => BoqHeaderDetail(
    id: json['id'] ?? 0,
    code: json['code'] ?? '',
    title: json['title'] ?? '',
    version: json['version'] ?? 1,
    status: json['status'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    project: json['project'] != null
        ? BoqHeaderDetailProject.fromJson(json['project'] as Map<String, dynamic>)
        : null,
    projectWork: json['project_work'] != null
        ? BoqHeaderDetailProjectWork.fromJson(json['project_work'] as Map<String, dynamic>)
        : null,
    createdAt: json['created_at'] ?? '',
    updatedAt: json['updated_at'] ?? '',
  );
}

class BoqHeaderHistoryByIdData {
  final String code;
  final String boqHeaderStatus;
  final String projectName;
  final String projectCode;
  final String projectWorkName;
  final String title;
  final int version;

  BoqHeaderHistoryByIdData({
    required this.code,
    required this.boqHeaderStatus,
    required this.projectName,
    required this.projectCode,
    required this.projectWorkName,
    required this.title,
    required this.version,
  });

  factory BoqHeaderHistoryByIdData.fromJson(Map<String, dynamic> json) => BoqHeaderHistoryByIdData(
    code: json['code'] ?? '',
    boqHeaderStatus: json['boq_header_status'] ?? '',
    projectName: json['project_name'] ?? '',
    projectCode: json['project_code'] ?? '',
    projectWorkName: json['project_work_name'] ?? '',
    title: json['title'] ?? '',
    version: json['version'] ?? 1,
  );
}