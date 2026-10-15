import '../../signatory_details_model.dart';

class BudgetHeaderHistoryByIdData {
  final String uuid;
  final String boqHeaderCode;
  final String title;
  final String status;

  BudgetHeaderHistoryByIdData({required this.uuid, required this.boqHeaderCode, required this.title, required this.status});

  factory BudgetHeaderHistoryByIdData.fromJson(Map<String, dynamic> json) => BudgetHeaderHistoryByIdData(
    uuid: json['id'] ?? '',
    boqHeaderCode: json['boq_code'] ?? '',
    title: json['title'] ?? '',
    status: json['status'] ?? '',
  );
}

class BudgetHeaderDetail {
  final String uuid;
  final String title;
  final String boqHeaderPk;
  final String boqHeaderCode;
  final String boqHeaderProjectCode;
  final String boqHeaderProjectName;
  final String statusDisplay;
  final bool canSubmit;
  final bool canResubmit;
  final int latestVersionPk;
  final List<BudgetVersionDetail> boqBudgetVersions;
  final Map<int, List<SignatoryDetailModel>> signatoryDetails;
  final SignatoryHistory? signatoryHistory;
  final DateTime createdAt;
  final CreatedByDetail? createdBy;
  final double estimatedCost;

  BudgetHeaderDetail({required this.uuid, required this.title, required this.boqHeaderPk, required this.boqHeaderCode, required this.boqHeaderProjectCode, required this.boqHeaderProjectName, required this.statusDisplay, required this.canSubmit, required this.canResubmit, required this.latestVersionPk, required this.boqBudgetVersions, required this.signatoryDetails, this.signatoryHistory, required this.createdAt, required this.createdBy, required this.estimatedCost});

  factory BudgetHeaderDetail.fromJson(Map<String, dynamic> json) => BudgetHeaderDetail(
    uuid: json['id'] ?? '',
    title: json['title'] ?? '',
    boqHeaderPk: json['boq_header_pk'] ?? '',
    boqHeaderCode: json['boq_header_code'] ?? '',
    boqHeaderProjectCode: json['boq_header_project_code'] ?? '',
    boqHeaderProjectName: json['boq_header_project_name'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    canSubmit: json['can_submit'] ?? false,
    canResubmit: json['can_resubmit'] ?? false,
    latestVersionPk: json['boq_budget_latest_version_pk'] ?? 1,
    boqBudgetVersions: (json['boq_budget_versions'] as List? ?? [])
        .map((e) => BudgetVersionDetail.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    signatoryDetails: (json['signatory_details'] as Map).map((key, value) {
      return MapEntry(
          int.parse(key),
          (value as List).map((x) {
            return SignatoryDetailModel.fromJson(x);
          }).toList()
      );
    }),
    signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
    createdAt: DateTime.parse(json['created_at']).toLocal(),
    createdBy: json['created_by'] != null ? CreatedByDetail.fromJson(json['created_by'] as Map<String, dynamic>) : null,
    estimatedCost: json['boq_header_line_estimated_cost']?.toDouble() ?? 0.0,
  );
}

class BudgetHeaderListItem {
  final String uuid;
  final String title;
  final String boqHeaderPk;
  final String boqHeaderCode;
  final String boqHeaderProjectCode;
  final String statusDisplay;
  final DateTime createdAt;
  final List<BudgetVersion> boqBudgetVersions;

  BudgetHeaderListItem({
    required this.uuid,
    required this.title,
    required this.boqHeaderPk,
    required this.boqHeaderCode,
    required this.boqHeaderProjectCode,
    required this.statusDisplay,
    required this.createdAt,
    required this.boqBudgetVersions
  });

  factory BudgetHeaderListItem.fromJson(Map<String, dynamic> json) => BudgetHeaderListItem(
    uuid: json['id'] ?? '',
    title: json['title'] ?? '',
    boqHeaderPk: json['boq_header_pk'] ?? '',
    boqHeaderCode: json['boq_header_code'] ?? '',
    boqHeaderProjectCode: json['boq_header_project_code'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    createdAt: DateTime.parse(json['created_at']).toLocal(),
    boqBudgetVersions: (json['boq_budget_versions'] as List? ?? [])
        .map((e) => BudgetVersion.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}

class BudgetVersion {
  final int id;
  final String budgetHeaderTitle;
  final int versionNumber;
  final DateTime createdAt;

  BudgetVersion({required this.id, required this.budgetHeaderTitle, required this.versionNumber, required this.createdAt});

  factory BudgetVersion.fromJson(Map<String, dynamic> json) => BudgetVersion(
    id: json['id'] ?? 0,
    budgetHeaderTitle: json['budget_header_title'] ?? '',
    versionNumber: json['version_no'] ?? 0,
    createdAt: DateTime.parse(json['created_at']).toLocal(),
  );
}

class CreatedByDetail {
  final String employeeId;
  final String employeeFullName;
  final String companyName;

  CreatedByDetail({required this.employeeId, required this.employeeFullName, required this.companyName});

  factory CreatedByDetail.fromJson(Map<String, dynamic> json) => CreatedByDetail(
    employeeId: json['employee_id'] ?? '',
    employeeFullName: json['employee_full_name'] ?? '',
    companyName: json['company_name'] ?? '',
  );
}

class BudgetVersionDetail {
  final int id;
  final String budgetHeaderTitle;
  final int versionNumber;
  final String? description;
  final CreatedByDetail? createdBy;
  final DateTime createdAt;

  BudgetVersionDetail({required this.id, required this.budgetHeaderTitle, required this.versionNumber, this.description, this.createdBy, required this.createdAt});

  factory BudgetVersionDetail.fromJson(Map<String, dynamic> json) => BudgetVersionDetail(
    id: json['id'] ?? 0,
    budgetHeaderTitle: json['budget_header_title'] ?? '',
    versionNumber: json['version_no'] ?? 0,
    description: json['description']?.toString(),
    createdBy: json['created_by'] != null ? CreatedByDetail.fromJson(json['created_by'] as Map<String, dynamic>) : null,
    createdAt: DateTime.parse(json['created_at']).toLocal(),
  );
}

class FetchBudgetHeadersResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<BudgetHeaderListItem> results;

  FetchBudgetHeadersResponse({required this.count, required this.totalPages, required this.currentPage, required this.next, required this.previous, required this.results});

  factory FetchBudgetHeadersResponse.fromJson(Map<String, dynamic> json) => FetchBudgetHeadersResponse(
    count: json['count'] ?? 0,
    totalPages: json['total_pages'] ?? 0,
    currentPage: json['current_page'] ?? 0,
    next: json['next'],
    previous: json['previous'],
    results: (json['results'] as List? ?? [])
        .map((e) => BudgetHeaderListItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}
