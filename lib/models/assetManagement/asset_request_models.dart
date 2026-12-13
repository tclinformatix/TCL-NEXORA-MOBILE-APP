import '../signatory_details_model.dart';

// A request for an asset: the list row and the record in full.

String _text(dynamic value) => value?.toString() ?? '';

String? _optional(dynamic value) {
  final text = value?.toString() ?? '';
  return text.isEmpty ? null : text;
}

int? _int(dynamic value) => int.tryParse(_text(value));

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

/// A record's `signatory_details`: the signatories of each approval layer.
Map<int, List<SignatoryDetailModel>> assetSignatories(dynamic value) {
  final signatories = <int, List<SignatoryDetailModel>>{};
  for (final entry in _map(value).entries) {
    final layer = int.tryParse(entry.key);
    final entries = entry.value;
    if (layer == null || entries is! List) continue;
    signatories[layer] = entries
        .whereType<Map>()
        .map((e) => SignatoryDetailModel.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }
  return signatories;
}

/// The choices the requester's form offers when the server sends none.
const assetRequestTypeNames = {'PERSONAL': 'Personal', 'PROJECT': 'Project'};
const assetDurationTypeNames = {
  'PERMANENT': 'Permanent',
  'TEMPORARY': 'Temporary',
};

/// One row of a request list. Its status and type come as display names.
class AssetRequestRow {
  final String id;
  final String requestType;
  final String requesterName;
  final String requesterId;
  final String? project;
  final String categoryName;
  final String subCategoryName;
  final int quantity;
  final String? requiredDate;
  final String status;
  final String assignmentStatus;
  final String? description;
  final String? createdAt;

  const AssetRequestRow({
    required this.id,
    this.requestType = '',
    this.requesterName = '',
    this.requesterId = '',
    this.project,
    this.categoryName = '',
    this.subCategoryName = '',
    this.quantity = 1,
    this.requiredDate,
    this.status = '',
    this.assignmentStatus = '',
    this.description,
    this.createdAt,
  });

  /// The status as its key, such as `APPROVED`.
  String get statusKey => status.toUpperCase();

  factory AssetRequestRow.fromJson(Map<String, dynamic> json) {
    final requester = _map(json['requester']);
    return AssetRequestRow(
      id: _text(json['id']),
      requestType: _text(json['request_type']),
      requesterName: _text(requester['employee_name']),
      requesterId: _text(requester['employee_id']),
      project: _optional(json['project']),
      categoryName: _text(_map(json['category'])['category_name']),
      subCategoryName: _text(json['sub_category']),
      quantity: _int(json['quantity']) ?? 1,
      requiredDate: _optional(json['required_date']),
      status: _text(json['status']),
      assignmentStatus: _text(json['asset_assignment_status']),
      description: _optional(json['description']),
      createdAt: _optional(json['created_at']),
    );
  }
}

/// The asset given for a request, once there is one.
class AssetRequestAssignment {
  /// "Pending", "Waiting for Stock", "Assigned" or "Removed".
  final String status;
  final String? assignmentId;
  final String? assetId;
  final String? assetName;
  final String? assetCategory;
  final String? assetSubCategory;

  const AssetRequestAssignment({
    this.status = 'Pending',
    this.assignmentId,
    this.assetId,
    this.assetName,
    this.assetCategory,
    this.assetSubCategory,
  });

  bool get isWaiting => status.toLowerCase() == 'waiting for stock';
  bool get isAssigned => status.toLowerCase() == 'assigned';

  factory AssetRequestAssignment.fromJson(Map<String, dynamic> json) =>
      AssetRequestAssignment(
        status: _optional(json['status']) ?? 'Pending',
        assignmentId: _optional(json['assignment_id']),
        assetId: _optional(json['asset_id']),
        assetName: _optional(json['asset_name']),
        assetCategory: _optional(json['asset_category']),
        assetSubCategory: _optional(json['asset_sub_category']),
      );
}

/// A request in full.
class AssetRequestRecord {
  final String id;
  final String companyId;
  final String companyName;
  final String requestType;
  final String requestTypeLabel;
  final String requesterName;
  final String requesterId;
  final String? projectId;
  final String? projectName;
  final String categoryId;
  final String categoryName;
  final String subCategoryId;
  final String subCategoryName;
  final int quantity;
  final String description;
  final String justification;
  final String? requiredDate;
  final String durationType;
  final String durationTypeLabel;
  final int? durationMonths;
  final String status;
  final String statusLabel;
  final String? createdAt;
  final AssetRequestAssignment assignment;
  final Map<int, List<SignatoryDetailModel>> signatories;
  final SignatoryHistory? signatoryHistory;

  /// What the server says the requester may still do.
  final bool canEdit;
  final bool canSubmit;
  final bool canResubmit;

  /// Said on the all-requests page only.
  final bool canRemoveAssignment;

  const AssetRequestRecord({
    required this.id,
    required this.companyId,
    this.companyName = '',
    this.requestType = '',
    this.requestTypeLabel = '',
    this.requesterName = '',
    this.requesterId = '',
    this.projectId,
    this.projectName,
    this.categoryId = '',
    this.categoryName = '',
    this.subCategoryId = '',
    this.subCategoryName = '',
    this.quantity = 1,
    this.description = '',
    this.justification = '',
    this.requiredDate,
    this.durationType = 'PERMANENT',
    this.durationTypeLabel = '',
    this.durationMonths,
    this.status = '',
    this.statusLabel = '',
    this.createdAt,
    this.assignment = const AssetRequestAssignment(),
    this.signatories = const {},
    this.signatoryHistory,
    this.canEdit = false,
    this.canSubmit = false,
    this.canResubmit = false,
    this.canRemoveAssignment = false,
  });

  bool get isDraft => status == 'DRAFT';
  bool get isApproved => status == 'APPROVED';
  bool get isForProject => requestType == 'PROJECT';
  bool get isTemporary => durationType == 'TEMPORARY';

  factory AssetRequestRecord.fromJson(Map<String, dynamic> json) {
    final requester = _map(json['requester']);
    final project = _map(json['project']);
    final subCategory = _map(json['sub_category']);
    final category = _map(subCategory['category']);
    final company = _map(json['company_information']);

    return AssetRequestRecord(
      id: _text(json['id']),
      companyId: _text(company['company_pk']),
      companyName: _text(company['company_name']),
      requestType: _text(json['request_type']),
      requestTypeLabel: _text(json['request_type_display']),
      requesterName: _text(requester['employee_name']),
      requesterId: _text(requester['employee_id']),
      projectId: _optional(project['id']),
      projectName: _optional(project['project_name']),
      categoryId: _text(category['id']),
      categoryName: _text(category['name']),
      subCategoryId: _text(subCategory['id']),
      subCategoryName: _text(subCategory['name']),
      quantity: _int(json['quantity']) ?? 1,
      description: _text(json['description']),
      justification: _text(json['justification']),
      requiredDate: _optional(json['required_date']),
      durationType: _optional(json['duration_type']) ?? 'PERMANENT',
      durationTypeLabel: _text(json['duration_type_display']),
      durationMonths: _int(json['duration_months']),
      status: _text(json['status']),
      statusLabel: _text(json['status_display']),
      createdAt: _optional(json['created_at']),
      assignment: AssetRequestAssignment.fromJson(
        _map(json['asset_assignment']),
      ),
      signatories: assetSignatories(json['signatory_details']),
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      canEdit: json['can_edit'] == true,
      canSubmit: json['can_submit'] == true,
      canResubmit: json['can_resubmit'] == true,
      canRemoveAssignment: json['can_remove_assignment'] == true,
    );
  }
}
