// An asset handed to someone: the list row and the record in full.

String _text(dynamic value) => value?.toString() ?? '';

String? _optional(dynamic value) {
  final text = value?.toString() ?? '';
  return text.isEmpty ? null : text;
}

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

/// One row of the assignment list. Its status comes as a display name.
class AssetAssignmentRow {
  final String id;
  final String assetName;
  final String assetCode;
  final String? assignedFrom;
  final String? assignedTo;
  final String status;
  final String? operatorName;
  final String? operatorId;

  /// Set only when it was assigned for a request.
  final String? requesterName;
  final bool canRemove;

  const AssetAssignmentRow({
    required this.id,
    this.assetName = '',
    this.assetCode = '',
    this.assignedFrom,
    this.assignedTo,
    this.status = '',
    this.operatorName,
    this.operatorId,
    this.requesterName,
    this.canRemove = false,
  });

  factory AssetAssignmentRow.fromJson(Map<String, dynamic> json) {
    final operator = _map(json['operator_information']);
    return AssetAssignmentRow(
      id: _text(json['pk']),
      assetName: _text(json['asset_name']),
      assetCode: _text(json['asset_code']),
      assignedFrom: _optional(json['assigned_from']),
      assignedTo: _optional(json['assigned_to']),
      status: _text(json['asset_assignment_status']),
      operatorName: _optional(operator['employee_full_name']),
      operatorId: _optional(operator['employee_id']),
      requesterName: _optional(
        _map(json['requester_information'])['employee_full_name'],
      ),
      canRemove: json['can_remove_assignment'] == true,
    );
  }
}

class AssetAssignmentRecord {
  final String id;
  final String status;
  final String? assignedFrom;
  final String? assignedTo;
  final String assetId;
  final String assetName;
  final String assetCode;
  final String? operatorName;
  final String? operatorId;
  final String? requesterName;
  final String? requesterId;
  final String? requestType;
  final String? projectCode;
  final String? projectName;

  /// The server names the location but does not give its id.
  final String? locationName;
  final String condition;
  final String notes;
  final bool canEdit;
  final bool canRemove;

  const AssetAssignmentRecord({
    required this.id,
    this.status = '',
    this.assignedFrom,
    this.assignedTo,
    this.assetId = '',
    this.assetName = '',
    this.assetCode = '',
    this.operatorName,
    this.operatorId,
    this.requesterName,
    this.requesterId,
    this.requestType,
    this.projectCode,
    this.projectName,
    this.locationName,
    this.condition = '',
    this.notes = '',
    this.canEdit = false,
    this.canRemove = false,
  });

  factory AssetAssignmentRecord.fromJson(Map<String, dynamic> json) {
    final asset = _map(json['asset_information']);
    final operator = _map(json['operator_information']);
    final requester = _map(json['requester_information']);
    final project = _map(json['project_information']);
    return AssetAssignmentRecord(
      id: _text(json['pk']),
      status: _text(json['asset_assignment_status']),
      assignedFrom: _optional(json['assigned_from']),
      assignedTo: _optional(json['assigned_to']),
      assetId: _text(asset['asset_pk']),
      assetName: _text(asset['asset_name']),
      assetCode: _text(asset['asset_code']),
      operatorName: _optional(operator['employee_full_name']),
      operatorId: _optional(operator['employee_id']),
      requesterName: _optional(requester['employee_full_name']),
      requesterId: _optional(requester['employee_id']),
      requestType: _optional(requester['asset_request_type']),
      projectCode: _optional(project['project_code']),
      projectName: _optional(project['project_name']),
      locationName: _optional(
        _map(json['location_information'])['location_name'],
      ),
      condition: _text(json['condition']),
      notes: _text(json['notes']),
      canEdit: json['can_edit'] == true,
      canRemove: json['can_remove_assignment'] == true,
    );
  }
}
