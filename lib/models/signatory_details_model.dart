import 'package:intl/intl.dart';
import 'package:nexora/utils/json_read.dart';

Map<String, dynamic> _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : const {};

int _asInt(dynamic value) =>
    value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

/// ERP models that carry a signatory chain, named as ERP's `content-list`
/// endpoint knows them (`?model_name=`), which is how an override finds the
/// model's content-type id.
///
/// HRM records are not listed: they are mirrored into ERP under a different
/// model, and their `signatory_details` names the task itself
/// ([HrmSignatoryDetails]).
enum SignatoryTaskType {
  journalentry,
  boqbudgetingheader,
  boqbudgetingversion,
  requisition,
  assetrequest,
  assetreturnrequest,
  supplierquotationcomparison,
  purchaseorder,
  vendorbill,
  vendoradjustment,
}

class SignatoryDetailModel {
  final int pk;
  final String layerFinalStatus;
  final int sequenceNo;
  final String status;
  final String role;

  /// What the layer is called when its backend names it (leave does:
  /// "Line Manager Approval", "Signatory Layer 2"); null otherwise.
  final String? layerName;

  /// The server's verdict on what the signed-in employee may do to this entry
  /// right now. Both ERP and HRM compute these per employee, so they - not the
  /// employee's feature permissions - decide which buttons exist.
  final bool canApprove;
  final bool canReject;
  final bool canOverrideApprove;
  final bool canOverrideReject;
  final SequenceApproverInformation sequenceApproverInformation;
  final ActionByInformation actionByInformation;
  final String actionAt;
  final ExtraInformation extraInformation;

  SignatoryDetailModel({
    required this.pk,
    required this.layerFinalStatus,
    required this.sequenceNo,
    required this.status,
    required this.role,
    this.layerName,
    required this.canApprove,
    required this.canReject,
    required this.canOverrideApprove,
    required this.canOverrideReject,
    required this.sequenceApproverInformation,
    required this.actionByInformation,
    required this.actionAt,
    required this.extraInformation,
  });

  /// One entry of ERP's signatory strip, which HRM relays unchanged inside its
  /// `signatory_details.data`.
  factory SignatoryDetailModel.fromJson(Map<String, dynamic> json) {
    return SignatoryDetailModel(
      pk: _asInt(json['pk']),
      layerFinalStatus: json['layer_final_status']?.toString() ?? '',
      sequenceNo: _asInt(json['sequence_no']),
      status: json['status']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      canApprove: json['can_approve'] == true,
      canReject: json['can_reject'] == true,
      canOverrideApprove: json['can_override_approve'] == true,
      canOverrideReject: json['can_override_reject'] == true,
      // `informtion` is ERP's spelling; accept the corrected one too.
      sequenceApproverInformation: SequenceApproverInformation.fromJson(
        _asMap(
          json['sequence_approver_informtion'] ??
              json['sequence_approver_information'],
        ),
      ),
      actionByInformation: ActionByInformation.fromJson(
        _asMap(json['action_by_information']),
      ),
      actionAt: json['action_at']?.toString() ?? 'N/A',
      extraInformation: ExtraInformation.fromJson(
        _asMap(json['extra_informations']),
      ),
    );
  }

  /// One signatory of a leave request's `approvals[].all_signatories[]`.
  ///
  /// Leave runs its own approval chain instead of ERP's, so the entry is shaped
  /// differently: the row to act on is `approval_id` (not a request id), the
  /// layer carries its own name and status, and the `can_*` flags only appear on
  /// the approver's view of the request - the requester's omits them.
  factory SignatoryDetailModel.fromLeaveJson(
    Map<String, dynamic> layer,
    Map<String, dynamic> signatory,
  ) {
    final status = signatory['status']?.toString() ?? '';
    final actionDate = DateTime.tryParse(
      signatory['action_date']?.toString() ?? '',
    )?.toLocal();
    return SignatoryDetailModel(
      pk: _asInt(signatory['approval_id']),
      layerFinalStatus: layer['layer_status']?.toString() ?? status,
      sequenceNo: _asInt(layer['layer_number']),
      status: status,
      role: layer['layer_type']?.toString() ?? '',
      layerName: layer['layer_name']?.toString(),
      canApprove: signatory['can_approve'] == true,
      canReject: signatory['can_reject'] == true,
      canOverrideApprove: signatory['can_override_approve'] == true,
      canOverrideReject: signatory['can_override_reject'] == true,
      sequenceApproverInformation: SequenceApproverInformation(
        id: signatory['employee_id']?.toString() ?? '',
        fullName: signatory['employee_name']?.toString() ?? '',
        departmentName: layer['department']?.toString(),
        designationTitle: signatory['designation']?.toString(),
        comments: signatory['comments']?.toString() ?? '',
        layerStatus: status,
      ),
      actionByInformation: ActionByInformation.fromJson(const {}),
      actionAt: actionDate == null
          ? 'N/A'
          : DateFormat('dd-MM-yyyy hh:mm a').format(actionDate),
      extraInformation: ExtraInformation.fromJson(const {}),
    );
  }

  /// The layers of a leave request's `approvals`, keyed by layer number.
  static Map<int, List<SignatoryDetailModel>> leaveLayersFromJson(
    dynamic approvals,
  ) {
    final layers = <int, List<SignatoryDetailModel>>{};
    if (approvals is! List) return layers;
    for (final layer in approvals.whereType<Map<String, dynamic>>()) {
      final signatories = layer['all_signatories'];
      if (signatories is! List) continue;
      final entries = signatories
          .whereType<Map<String, dynamic>>()
          .map(
            (signatory) => SignatoryDetailModel.fromLeaveJson(layer, signatory),
          )
          .toList(growable: false);
      if (entries.isEmpty) continue;
      layers[_asInt(layer['layer_number'])] = entries;
    }
    return layers;
  }

  /// This entry with its action flags narrowed. Used where the server's flag is
  /// necessary but not sufficient - leave also enforces approve / reject /
  /// override feature permissions on its endpoints.
  SignatoryDetailModel copyWithFlags({
    bool? canApprove,
    bool? canReject,
    bool? canOverrideApprove,
    bool? canOverrideReject,
  }) {
    return SignatoryDetailModel(
      pk: pk,
      layerFinalStatus: layerFinalStatus,
      sequenceNo: sequenceNo,
      status: status,
      role: role,
      layerName: layerName,
      canApprove: canApprove ?? this.canApprove,
      canReject: canReject ?? this.canReject,
      canOverrideApprove: canOverrideApprove ?? this.canOverrideApprove,
      canOverrideReject: canOverrideReject ?? this.canOverrideReject,
      sequenceApproverInformation: sequenceApproverInformation,
      actionByInformation: actionByInformation,
      actionAt: actionAt,
      extraInformation: extraInformation,
    );
  }

  @override
  String toString() {
    return '\n{\n\tpk: $pk,\n\tlayerFinalStatus: $layerFinalStatus,\n\tsequenceNo: $sequenceNo,\n\tstatus: $status,\n\trole: $role,\n\tsequenceApproverInformation: $sequenceApproverInformation,\n\tcanApprove: $canApprove,\n\tcanReject: $canReject,\n\t canOverrideApprove: $canOverrideApprove,\n\tcanOverrideReject: $canOverrideReject,\n\tactionByInformation: $actionByInformation,\n\tactionAt: $actionAt,\n\textraInformation: $extraInformation\n}';
  }
}

/// An ERP record's `signatory_details`: the signatories of each approval layer,
/// by layer number. Anything else in it is ignored.
Map<int, List<SignatoryDetailModel>> erpSignatoryLayers(dynamic value) {
  final layers = <int, List<SignatoryDetailModel>>{};
  for (final entry in _asMap(value).entries) {
    final layer = int.tryParse(entry.key);
    final entries = entry.value;
    if (layer == null || entries is! List) continue;
    layers[layer] = entries
        .whereType<Map>()
        .map((e) => SignatoryDetailModel.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }
  return layers;
}

/// Where a chain stands as a whole.
///
/// HRM reports it (`overall_status`); ERP records and leave do not, so it is
/// read off the last layer - the one that decides the request - which is what
/// the web falls back to too. [reported] wins when it says anything.
String signatoryOverallStatus(
  Map<int, List<SignatoryDetailModel>> layers, {
  String? reported,
}) {
  final given = reported?.trim() ?? '';
  if (given.isNotEmpty) return given;
  if (layers.isEmpty) return 'Pending';

  final last = layers[(layers.keys.toList()..sort()).last] ?? const [];
  if (last.isEmpty) return 'Pending';
  final status = last.first.layerFinalStatus.trim();
  return status.isNotEmpty ? status : last.first.status;
}

/// One earlier approval round of a record, as it stood when the record was
/// rejected and sent round again. Same layer shape as the live chain, minus the
/// action flags (nothing in a past round can be acted on).
class SignatoryHistoryRound {
  final int round;
  final Map<int, List<SignatoryDetailModel>> layers;

  const SignatoryHistoryRound({required this.round, required this.layers});

  factory SignatoryHistoryRound.fromJson(Map<String, dynamic> json) {
    final layers = <int, List<SignatoryDetailModel>>{};
    for (final entry in _asMap(json['layers']).entries) {
      final layer = int.tryParse(entry.key);
      final value = entry.value;
      if (layer == null || value is! List) continue;
      layers[layer] = value
          .whereType<Map<String, dynamic>>()
          .map(SignatoryDetailModel.fromJson)
          .toList(growable: false);
    }
    return SignatoryHistoryRound(round: _asInt(json['round']), layers: layers);
  }
}

/// A details response's `signatory_history`: the record's *earlier* approval
/// rounds, newest first. Shown from the response itself - there is no endpoint
/// behind it. It arrives paginated (`count`, `results`, ...) but only its first
/// page is ever sent with the record, which is all the web shows too.
class SignatoryHistory {
  final List<SignatoryHistoryRound> rounds;

  const SignatoryHistory({required this.rounds});

  /// Null when the response carried no history at all (the feature does not
  /// have one); an empty history when it carried one with nothing in it.
  static SignatoryHistory? tryParse(dynamic json) {
    if (json is! Map) return null;
    final results = json['results'];
    return SignatoryHistory(
      rounds: results is List
          ? results
                .whereType<Map<String, dynamic>>()
                .map(SignatoryHistoryRound.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

/// `signatory_details` of an HRM record.
///
/// HRM relays ERP's layer-number map under `data` and adds what a decision
/// needs: the `task_type` key HRM registered the workflow under and, for
/// overrides, ERP's content-type id with HRM's own object id (HRM tasks are
/// mirrored in ERP, so these are not the record's primary key or ERP's model
/// name). Approve and reject only need each entry's `pk`.
class HrmSignatoryDetails {
  final String overallStatus;
  final String taskType;
  final int? taskContentTypeId;
  final String taskObjectId;
  final Map<int, List<SignatoryDetailModel>> layers;

  const HrmSignatoryDetails({
    required this.overallStatus,
    required this.taskType,
    this.taskContentTypeId,
    required this.taskObjectId,
    required this.layers,
  });

  factory HrmSignatoryDetails.fromJson(Map<String, dynamic> json) {
    final layers = <int, List<SignatoryDetailModel>>{};
    for (final entry in _asMap(json['data']).entries) {
      final layer = int.tryParse(entry.key);
      final value = entry.value;
      if (layer == null || value is! List) continue;
      layers[layer] = value
          .whereType<Map<String, dynamic>>()
          .map(SignatoryDetailModel.fromJson)
          .toList(growable: false);
    }
    return HrmSignatoryDetails(
      overallStatus: json['overall_status']?.toString() ?? '',
      taskType: json['task_type']?.toString() ?? '',
      taskContentTypeId: json['task_content_type_id'] == null
          ? null
          : _asInt(json['task_content_type_id']),
      taskObjectId: json['task_object_id']?.toString() ?? '',
      layers: layers,
    );
  }
}

class CanApprove {
  final bool canAction;
  final String message;

  CanApprove({required this.canAction, required this.message});

  factory CanApprove.fromJson(Map<String, dynamic> json) {
    return CanApprove(canAction: jsonBool(json['can_action']), message: jsonString(json['message']));
  }

  @override
  String toString() {
    return '{\n\tcanAction: $canAction,\n\tmessage: $message\n}';
  }
}

class CanOverride {
  final bool canOverride;
  final String reason;

  CanOverride({required this.canOverride, required this.reason});

  factory CanOverride.fromJson(Map<String, dynamic> json) {
    return CanOverride(
      canOverride: jsonBool(json['can_override']),
      reason: jsonString(json['reason']),
    );
  }

  @override
  String toString() {
    return '{\n\tcanOverride: $canOverride,\n\treason: $reason\n}';
  }
}

class SequenceApproverInformation {
  final String id;
  final String fullName;
  final String? departmentName;
  final String? designationTitle;
  final String comments;
  final String layerStatus;

  SequenceApproverInformation({
    required this.id,
    required this.fullName,
    required this.departmentName,
    required this.designationTitle,
    required this.comments,
    required this.layerStatus,
  });

  factory SequenceApproverInformation.fromJson(Map<String, dynamic> json) {
    return SequenceApproverInformation(
      id: json['id']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? '',
      departmentName: json['department_name']?.toString(),
      designationTitle: json['designation_title']?.toString(),
      comments: json['comments']?.toString() ?? '',
      layerStatus: json['layer_status']?.toString() ?? '',
    );
  }

  @override
  String toString() {
    return '{\n\tid: $id,\n\tfullName: $fullName,\n\tdepartmentName: $departmentName,\n\tdesignationTitle: $designationTitle,\n\tcomments: $comments,\n\tlayerStatus: $layerStatus\n}';
  }
}

class ActionByInformation {
  final String? fullName;
  final String? id;
  final String? departmentName;
  final String? designationTitle;

  ActionByInformation({
    required this.fullName,
    required this.id,
    required this.departmentName,
    required this.designationTitle,
  });

  factory ActionByInformation.fromJson(Map<String, dynamic> json) {
    return ActionByInformation(
      id: json['id']?.toString(),
      fullName: json['full_name']?.toString(),
      departmentName: json['department_name']?.toString(),
      designationTitle: json['designation_title']?.toString(),
    );
  }

  @override
  String toString() {
    return '{\n\tfullName: $fullName,\n\tid: $id,\n\tdepartmentName: $departmentName,\n\tdesignationTitle: $designationTitle\n}';
  }
}

class ExtraInformation {
  final String originalApproverEmployeeId;
  final String originalApproverName;
  final String originalApproverCompany;
  final String? originalActionByEmployeeId;
  final String? originalActionByName;

  ExtraInformation({
    required this.originalApproverEmployeeId,
    required this.originalApproverName,
    required this.originalApproverCompany,
    required this.originalActionByEmployeeId,
    required this.originalActionByName,
  });

  factory ExtraInformation.fromJson(Map<String, dynamic> json) {
    return ExtraInformation(
      originalApproverEmployeeId:
          json['original_approver_employee_id']?.toString() ?? '',
      originalApproverName: json['original_approver_name']?.toString() ?? '',
      originalApproverCompany:
          json['original_approver_company']?.toString() ?? '',
      originalActionByEmployeeId: json['original_action_by_employee_id']
          ?.toString(),
      originalActionByName: json['original_action_by_name']?.toString(),
    );
  }

  @override
  String toString() {
    return '\n{\n\toriginalApproverEmployeeId: $originalApproverEmployeeId,\n\toriginalApproverName: $originalApproverName,\n\toriginalApproverCompany: $originalApproverCompany,\n\toriginalActionByEmployeeId: $originalActionByEmployeeId,\n\toriginalActionByName: $originalActionByName\n}';
  }
}
