class VoucherModelBasic {
  final String uuid;
  final String companyUuid;
  final String voucherTypeUuid;
  final String voucherTypeCode;
  final String voucherTypeName;
  final DateTime date;
  final String periodUuid;
  final String periodName;
  final String voucherNumber;
  final String status;
  final String currencyCode;
  final int lineCount;
  final double totalDebit;
  final double totalCredit;
  final bool canBeResubmitted;

  VoucherModelBasic({
    required this.uuid,
    required this.companyUuid,
    required this.voucherTypeUuid,
    required this.voucherTypeCode,
    required this.voucherTypeName,
    required this.date,
    required this.periodUuid,
    required this.periodName,
    required this.voucherNumber,
    required this.status,
    required this.currencyCode,
    required this.lineCount,
    required this.totalDebit,
    required this.totalCredit,
    required this.canBeResubmitted
  });

  factory VoucherModelBasic.fromJson(Map<String, dynamic> json) {
    return VoucherModelBasic(
      uuid: json['id']?.toString() ?? '',
      companyUuid: json['company']?.toString() ?? '',
      voucherTypeUuid: json['journal']?.toString() ?? '',
      voucherTypeCode: json['journal_code']?.toString() ?? '',
      voucherTypeName: json['journal_name']?.toString() ?? '',
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      periodUuid: json['period']?.toString() ?? '',
      periodName: json['period_name']?.toString() ?? '',
      voucherNumber: json['doc_no']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      currencyCode: json['currency_code']?.toString() ?? '',
      lineCount: json['line_count'] ?? 0,
      totalDebit: json['total_debit']?.toDouble() ?? 0.0,
      totalCredit: json['total_credit']?.toDouble() ?? 0.0,
      canBeResubmitted: json['can_be_resubmitted'] ?? false,
    );
  }
}

class VoucherEntriesResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<VoucherModelBasic> results;

  VoucherEntriesResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.results
  });

  factory VoucherEntriesResponse.fromJson(Map<String, dynamic> json) {
    return VoucherEntriesResponse(
      count: json['count'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
      currentPage: json['current_page'] ?? 0,
      next: json['next'],
      previous: json['previous'],
      results: (json['results'] as List).map((e) => VoucherModelBasic.fromJson(e)).toList(growable: false),
    );
  }
}

class VoucherDetailModel {
  final String uuid;
  final String companyUuid;
  final String voucherTypeUuid;
  final String voucherTypeCode;
  final String voucherTypeName;
  final DateTime date;
  final String periodUuid;
  final String periodName;
  final String voucherNumber;
  final String status;
  final String reference;
  final String narration;
  final int currencyId;
  final String currencyCode;
  final String? externalModelContentType;
  final String? externalId;
  final String? externalObjectDisplay;
  final String? externalModelName;
  final String? reversalOf;
  final String coaEntityType;
  final String coaEntityId;
  final String coaEntityName;
  final String referenceId;
  final List<VoucherLineModel> lines;
  final Map<int, List<SignatoryDetailModel>> signatoryDetails;

  VoucherDetailModel({
    required this.uuid,
    required this.companyUuid,
    required this.voucherTypeUuid,
    required this.voucherTypeCode,
    required this.voucherTypeName,
    required this.date,
    required this.periodUuid,
    required this.periodName,
    required this.voucherNumber,
    required this.status,
    required this.reference,
    required this.narration,
    required this.currencyId,
    required this.currencyCode,
    required this.externalModelContentType,
    required this.externalId,
    required this.externalObjectDisplay,
    required this.externalModelName,
    required this.reversalOf,
    required this.coaEntityType,
    required this.coaEntityId,
    required this.coaEntityName,
    required this.referenceId,
    required this.lines,
    required this.signatoryDetails
  });

  factory VoucherDetailModel.fromJson(Map<String, dynamic> json) {
    return VoucherDetailModel(
      uuid: json['id'],
      companyUuid: json['company'],
      voucherTypeUuid: json['journal'],
      voucherTypeCode: json['journal_code'],
      voucherTypeName: json['journal_name'],
      date: DateTime.parse(json['date']).toLocal(),
      periodUuid: json['period'],
      periodName: json['period_name'],
      voucherNumber: json['doc_no'],
      status: json['status'],
      reference: json['reference'],
      narration: json['narration'],
      currencyId: json['currency'],
      currencyCode: json['currency_code'],
      externalModelContentType: json['external_model_content_type'],
      externalId: json['external_id'],
      externalObjectDisplay: json['external_object_display'],
      externalModelName: json['external_model_name'],
      reversalOf: json['reversal_of'],
      coaEntityType: json['coa_entity_type'],
      coaEntityId: json['coa_entity_id'],
      coaEntityName: json['coa_entity_name'],
      referenceId: json['reference_id'],
      lines: (json['lines'] as List).map((x) => VoucherLineModel.fromJson(x)).toList(),
      signatoryDetails: (json['signatory_details'] as Map).map((key, value) {
        return MapEntry(
          int.parse(key),
          (value as List).map((x) {
            return SignatoryDetailModel.fromJson(x);
          }).toList()
        );
      })
    );
  }
}

class VoucherLineModel {
  final String uuid;
  final int lineNumber;
  final int accountNumber;
  final String accountCode;
  final String accountName;
  final String costCenter;
  final String costCenterName;
  final String description;
  final double? debit;
  final double? credit;

  VoucherLineModel({
    required this.uuid,
    required this.lineNumber,
    required this.accountNumber,
    required this.accountCode,
    required this.accountName,
    required this.costCenter,
    required this.costCenterName,
    required this.description,
    required this.debit,
    required this.credit
  });

  factory VoucherLineModel.fromJson(Map<String, dynamic> json) {
    return VoucherLineModel(
      uuid: json['id'],
      lineNumber: json['line_no'],
      accountNumber: json['account'],
      accountCode: json['account_code'],
      accountName: json['account_name'],
      costCenter: json['cost_center'],
      costCenterName: json['cost_center_name'],
      description: json['description'],
      debit: double.tryParse(json['debit']),
      credit: double.tryParse(json['credit']),
    );
  }
}

class SignatoryDetailModel {
  final int pk;
  final String layerFinalStatus;
  final int sequenceNo;
  final String status;
  final String role;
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
      sequenceApproverInformation: SequenceApproverInformation.fromJson(json['sequence_approver_informtion']),
      actionByInformation: ActionByInformation.fromJson(json['action_by_information']),
      actionAt: json['action_at'],
      extraInformation: ExtraInformation.fromJson(json['extra_informations'])
    );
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
}