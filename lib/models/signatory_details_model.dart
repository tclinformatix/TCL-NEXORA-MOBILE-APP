class SignatoryDetailModel {
  final int pk;
  final String layerFinalStatus;
  final int sequenceNo;
  final String status;
  final String role;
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
    required this.canApprove,
    required this.canReject,
    required this.canOverrideApprove,
    required this.canOverrideReject,
    required this.sequenceApproverInformation,
    required this.actionByInformation,
    required this.actionAt,
    required this.extraInformation
  });

  factory SignatoryDetailModel.fromJson(Map<String, dynamic> json) {
    return SignatoryDetailModel(
        pk: json['pk'],
        layerFinalStatus: json['layer_final_status'],
        sequenceNo: json['sequence_no'],
        status: json['status'],
        role: json['role'],
        canApprove: json['can_approve'],
        canReject: json['can_reject'],
        canOverrideApprove: json['can_override_approve'],
        canOverrideReject: json['can_override_reject'],
        sequenceApproverInformation: SequenceApproverInformation.fromJson(json['sequence_approver_informtion']),
        actionByInformation: ActionByInformation.fromJson(json['action_by_information']),
        actionAt: json['action_at'] ?? 'N/A',
        extraInformation: ExtraInformation.fromJson(json['extra_informations'])
    );
  }

  @override
  String toString() {
    return '\n{\n\tpk: $pk,\n\tlayerFinalStatus: $layerFinalStatus,\n\tsequenceNo: $sequenceNo,\n\tstatus: $status,\n\trole: $role,\n\tsequenceApproverInformation: $sequenceApproverInformation,\n\tcanApprove: $canApprove,\n\tcanReject: $canReject,\n\t canOverrideApprove: $canOverrideApprove,\n\tcanOverrideReject: $canOverrideReject,\n\tactionByInformation: $actionByInformation,\n\tactionAt: $actionAt,\n\textraInformation: $extraInformation\n}';
  }
}

class CanApprove {
  final bool canAction;
  final String message;

  CanApprove({required this.canAction, required this.message});

  factory CanApprove.fromJson(Map<String, dynamic> json) {
    return CanApprove(
        canAction: json['can_action'],
        message: json['message']
    );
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
        canOverride: json['can_override'],
        reason: json['reason']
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
      id: json['id'],
      fullName: json['full_name'],
      departmentName: json['department_name'],
      designationTitle: json['designation_title'],
      comments: json['comments'],
      layerStatus: json['layer_status'],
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
    required this.designationTitle
  });

  factory ActionByInformation.fromJson(Map<String, dynamic> json) {
    return ActionByInformation(
      id: json['id'],
      fullName: json['full_name'],
      departmentName: json['department_name'],
      designationTitle: json['designation_title'],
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
    required this.originalActionByName
  });

  factory ExtraInformation.fromJson(Map<String, dynamic> json) {
    return ExtraInformation(
      originalApproverEmployeeId: json['original_approver_employee_id'],
      originalApproverName: json['original_approver_name'],
      originalApproverCompany: json['original_approver_company'],
      originalActionByEmployeeId: json['original_action_by_employee_id'],
      originalActionByName: json['original_action_by_name'],
    );
  }

  @override
  String toString() {
    return '{\n\toriginalApproverEmployeeId: $originalApproverEmployeeId,\n\toriginalApproverName: $originalApproverName,\n\toriginalApproverCompany: $originalApproverCompany,\n\toriginalActionByEmployeeId: $originalActionByEmployeeId,\n\toriginalActionByName: $originalActionByName\n}';
  }
}