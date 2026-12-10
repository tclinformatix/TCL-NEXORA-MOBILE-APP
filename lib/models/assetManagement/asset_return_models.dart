import '../signatory_details_model.dart';
import 'asset_assignment_models.dart';
import 'asset_request_models.dart' show assetSignatories;

// A request to give an assigned asset back: the list row and the record.

String _text(dynamic value) => value?.toString() ?? '';

String? _optional(dynamic value) {
  final text = value?.toString() ?? '';
  return text.isEmpty ? null : text;
}

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

/// One row of a return request list. Its status comes as a display name.
class AssetReturnRow {
  final String id;
  final AssetAssignmentRow assignment;
  final String reason;
  final String condition;
  final String status;

  const AssetReturnRow({
    required this.id,
    required this.assignment,
    this.reason = '',
    this.condition = '',
    this.status = '',
  });

  /// The status as its key, such as `PENDING`.
  String get statusKey => status.toUpperCase();

  factory AssetReturnRow.fromJson(Map<String, dynamic> json) => AssetReturnRow(
    id: _text(json['pk']),
    assignment: AssetAssignmentRow.fromJson(_map(json['assignment'])),
    reason: _text(json['reason']),
    condition: _text(json['condition']),
    status: _text(json['status']),
  );
}

class AssetReturnRecord {
  final String id;
  final AssetAssignmentRecord assignment;
  final String assetName;
  final String assetCode;
  final String reason;
  final String condition;
  final String status;
  final String? createdAt;
  final Map<int, List<SignatoryDetailModel>> signatories;
  final SignatoryHistory? signatoryHistory;

  /// Said on the requester's page only.
  final bool canEdit;

  const AssetReturnRecord({
    required this.id,
    required this.assignment,
    this.assetName = '',
    this.assetCode = '',
    this.reason = '',
    this.condition = '',
    this.status = '',
    this.createdAt,
    this.signatories = const {},
    this.signatoryHistory,
    this.canEdit = false,
  });

  String get statusKey => status.toUpperCase();
  bool get isPending => statusKey == 'PENDING';

  factory AssetReturnRecord.fromJson(Map<String, dynamic> json) {
    final assignment = AssetAssignmentRecord.fromJson(_map(json['assignment']));
    final asset = _map(json['asset_information']);
    return AssetReturnRecord(
      id: _text(json['pk']),
      assignment: assignment,
      assetName: _optional(asset['asset_name']) ?? assignment.assetName,
      assetCode: _optional(asset['asset_code']) ?? assignment.assetCode,
      reason: _text(json['reason']),
      condition: _text(json['condition']),
      status: _text(json['status']),
      createdAt: _optional(json['created_at']),
      signatories: assetSignatories(json['signatory_details']),
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      canEdit: json['can_edit'] == true,
    );
  }
}
