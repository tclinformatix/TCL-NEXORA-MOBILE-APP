import 'package:file_picker/file_picker.dart';

import '../signatory_details_model.dart';
import '../utils_paginated_list_model.dart';
import 'offboarding_common_models.dart';

// Employee Termination Management: HR files, edits and submits a company-initiated
// termination or a mutual agreement. There is no self-service side.

/// A termination reason that needs the explanation written down: the web asks for
/// reason details when it is picked.
const String terminationOtherReason = 'other';

/// The termination types that are agreed with the employee: they need a
/// settlement amount and the employee's acknowledged agreement.
const Set<String> terminationMutualTypes = {
  'mutual_agreement',
  'early_retirement',
  'voluntary_redundancy',
};

/// Whether [type] is one of the agreed (mutual) kinds. The web also treats any
/// key that names "mutual" as one.
bool isTerminationMutualType(String? type) {
  if (type == null || type.isEmpty) return false;
  return terminationMutualTypes.contains(type) ||
      type.toLowerCase().contains('mutual');
}

// What the web's form starts from.
const String terminationDefaultType = 'termination_by_company';
const String terminationDefaultReason = 'performance_issues';
const String terminationDefaultInitiatedBy = 'hr_department';

/// What the termination details route needs: the termination, and the company the
/// list was showing. A termination's details answer carries no company, and the
/// edit form needs one to list the notice-period policies that may be chosen.
class TerminationDetailsArgs {
  final int terminationId;
  final int? companyId;

  const TerminationDetailsArgs({required this.terminationId, this.companyId});
}

/// The three fixed choice lists a termination form offers: type → label,
/// reason → label and initiated-by → label, each in the backend's order.
class TerminationChoices {
  final Map<String, String> types;
  final Map<String, String> reasons;
  final Map<String, String> initiatedBy;

  const TerminationChoices({
    required this.types,
    required this.reasons,
    required this.initiatedBy,
  });

  static const empty = TerminationChoices(
    types: {},
    reasons: {},
    initiatedBy: {},
  );

  bool get isEmpty => types.isEmpty && reasons.isEmpty && initiatedBy.isEmpty;
}

/// Response of `utils/`. `static=true` fills [companies], the three choice maps
/// and [statuses]; `company_id` + `termination_policy=true` fills [policies]; HR's
/// `employee=true` fills [employees].
class TerminationUtilsResponse {
  final List<OffboardingCompanyModel> companies;

  /// Termination type key → label.
  final Map<String, String> types;

  /// Termination reason key → label.
  final Map<String, String> reasons;

  /// Initiated-by key → label.
  final Map<String, String> initiatedBy;

  /// Request status key → label.
  final Map<String, String> statuses;
  final UtilsPaginatedList<OffboardingNoticePolicyOption>? policies;
  final UtilsPaginatedList<OffboardingEmployeeOption>? employees;

  const TerminationUtilsResponse({
    required this.companies,
    required this.types,
    required this.reasons,
    required this.initiatedBy,
    required this.statuses,
    this.policies,
    this.employees,
  });

  TerminationChoices get choices => TerminationChoices(
    types: types,
    reasons: reasons,
    initiatedBy: initiatedBy,
  );

  factory TerminationUtilsResponse.fromJson(Map<String, dynamic> json) {
    return TerminationUtilsResponse(
      companies: offboardingCompanies(json['companies']),
      types: offboardingLabelMap(json['termination_type']),
      reasons: offboardingLabelMap(json['termination_reason']),
      initiatedBy: offboardingLabelMap(json['initiated_by']),
      statuses: offboardingLabelMap(json['status']),
      policies: json['termination_policy'] is Map<String, dynamic>
          ? UtilsPaginatedList.fromJson(
              json['termination_policy'],
              OffboardingNoticePolicyOption.fromJson,
            )
          : null,
      employees: json['employees'] is Map<String, dynamic>
          ? UtilsPaginatedList.fromJson(
              json['employees'],
              OffboardingEmployeeOption.fromJson,
            )
          : null,
    );
  }
}

/// One row of `fetch/`.
class TerminationListItemModel {
  final int id;
  final OffboardingEmployeeModel employee;
  final String type;
  final String typeDisplay;
  final String reason;
  final String reasonDisplay;
  final String initiatedBy;
  final String initiatedByDisplay;
  final String status;
  final String statusDisplay;
  final DateTime? initiationDate;
  final String noticePeriodTypeDisplay;
  final DateTime? lastWorkingDay;
  final DateTime? effectiveDate;
  final bool canEdit;

  const TerminationListItemModel({
    required this.id,
    required this.employee,
    required this.type,
    required this.typeDisplay,
    required this.reason,
    required this.reasonDisplay,
    required this.initiatedBy,
    required this.initiatedByDisplay,
    required this.status,
    required this.statusDisplay,
    required this.initiationDate,
    required this.noticePeriodTypeDisplay,
    required this.lastWorkingDay,
    required this.effectiveDate,
    required this.canEdit,
  });

  factory TerminationListItemModel.fromJson(Map<String, dynamic> json) {
    return TerminationListItemModel(
      id: offboardingInt(json['id']),
      employee: OffboardingEmployeeModel.fromJson(
        offboardingMap(json['employee_details']),
      ),
      type: json['termination_type']?.toString() ?? '',
      typeDisplay: json['termination_type_display']?.toString() ?? '',
      reason: json['termination_reason']?.toString() ?? '',
      reasonDisplay: json['termination_reason_display']?.toString() ?? '',
      initiatedBy: json['initiated_by']?.toString() ?? '',
      initiatedByDisplay: json['initiated_by_display']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      statusDisplay: json['status_display']?.toString() ?? '',
      initiationDate: offboardingDate(json['initiation_date']),
      noticePeriodTypeDisplay:
          json['notice_period_type_display']?.toString() ?? '',
      lastWorkingDay: offboardingDate(json['last_working_day']),
      effectiveDate: offboardingDate(json['effective_date']),
      canEdit: json['can_edit'] as bool? ?? false,
    );
  }

  String get typeLabel => typeDisplay.isEmpty ? type : typeDisplay;
  String get reasonLabel => reasonDisplay.isEmpty ? reason : reasonDisplay;
  String get initiatedByLabel =>
      initiatedByDisplay.isEmpty ? initiatedBy : initiatedByDisplay;
}

class TerminationListResponse {
  final OffboardingPageInfo page;
  final List<TerminationListItemModel> results;

  const TerminationListResponse({required this.page, required this.results});

  factory TerminationListResponse.fromJson(Map<String, dynamic> json) {
    return TerminationListResponse(
      page: OffboardingPageInfo.fromJson(json),
      results: offboardingResults(json, TerminationListItemModel.fromJson),
    );
  }
}

/// `{id}/details/` response; create, update and submit return the same shape.
/// It carries no company, so the details page is told which company's policies
/// the edit form may offer.
class TerminationDetailModel {
  final int id;
  final OffboardingEmployeeModel employee;
  final String type;
  final String typeDisplay;
  final String reason;
  final String reasonDisplay;
  final String? reasonDetails;
  final String initiatedBy;
  final String initiatedByDisplay;

  /// The username of the HR account that filed it.
  final String? initiatedByUser;
  final String status;
  final String statusDisplay;
  final DateTime? initiationDate;
  final int? noticePeriodTypeId;
  final String noticePeriodTypeDisplay;
  final int? noticePeriodPolicyDays;
  final int? standardNoticePeriodDays;
  final int? actualNoticePeriodDays;
  final DateTime? noticePeriodStartDate;
  final DateTime? lastWorkingDay;

  /// The day after the last working day (the same day with no notice).
  final DateTime? effectiveDate;
  final double? paymentInLieuAmount;
  final String? letterUrl;
  final String? supportingDocumentUrl;
  final double? settlementAmount;
  final bool employeeAgreement;
  final DateTime? employeeAgreementDate;
  final String? employeeComments;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;
  final bool canEdit;
  final bool canCancel;
  final bool canSubmit;

  const TerminationDetailModel({
    required this.id,
    required this.employee,
    required this.type,
    required this.typeDisplay,
    required this.reason,
    required this.reasonDisplay,
    required this.reasonDetails,
    required this.initiatedBy,
    required this.initiatedByDisplay,
    required this.initiatedByUser,
    required this.status,
    required this.statusDisplay,
    required this.initiationDate,
    required this.noticePeriodTypeId,
    required this.noticePeriodTypeDisplay,
    required this.noticePeriodPolicyDays,
    required this.standardNoticePeriodDays,
    required this.actualNoticePeriodDays,
    required this.noticePeriodStartDate,
    required this.lastWorkingDay,
    required this.effectiveDate,
    required this.paymentInLieuAmount,
    required this.letterUrl,
    required this.supportingDocumentUrl,
    required this.settlementAmount,
    required this.employeeAgreement,
    required this.employeeAgreementDate,
    required this.employeeComments,
    required this.createdAt,
    required this.updatedAt,
    required this.signatoryDetails,
    required this.signatoryHistory,
    required this.canEdit,
    required this.canCancel,
    required this.canSubmit,
  });

  factory TerminationDetailModel.fromJson(Map<String, dynamic> json) {
    final signatories = json['signatory_details'];
    int? optionalInt(dynamic v) => v == null ? null : offboardingInt(v);
    return TerminationDetailModel(
      id: offboardingInt(json['id']),
      employee: OffboardingEmployeeModel.fromJson(
        offboardingMap(json['employee_details']),
      ),
      type: json['termination_type']?.toString() ?? '',
      typeDisplay: json['termination_type_display']?.toString() ?? '',
      reason: json['termination_reason']?.toString() ?? '',
      reasonDisplay: json['termination_reason_display']?.toString() ?? '',
      reasonDetails: offboardingNullableString(json['reason_details']),
      initiatedBy: json['initiated_by']?.toString() ?? '',
      initiatedByDisplay: json['initiated_by_display']?.toString() ?? '',
      initiatedByUser: offboardingNullableString(json['initiated_by_user']),
      status: json['status']?.toString() ?? '',
      statusDisplay: json['status_display']?.toString() ?? '',
      initiationDate: offboardingDate(json['initiation_date']),
      noticePeriodTypeId: optionalInt(json['notice_period_type']),
      noticePeriodTypeDisplay:
          json['notice_period_type_display']?.toString() ?? '',
      noticePeriodPolicyDays: optionalInt(json['notice_period_policy_days']),
      standardNoticePeriodDays: optionalInt(
        json['standard_notice_period_days'],
      ),
      actualNoticePeriodDays: optionalInt(json['actual_notice_period_days']),
      noticePeriodStartDate: offboardingDate(json['notice_period_start_date']),
      lastWorkingDay: offboardingDate(json['last_working_day']),
      effectiveDate: offboardingDate(json['effective_date']),
      paymentInLieuAmount: offboardingMoney(json['payment_in_lieu_amount']),
      letterUrl: offboardingNullableString(json['termination_letter']),
      supportingDocumentUrl: offboardingNullableString(
        json['supporting_documents'],
      ),
      settlementAmount: offboardingMoney(json['settlement_amount']),
      employeeAgreement: json['employee_agreement'] as bool? ?? false,
      employeeAgreementDate: offboardingDate(json['employee_agreement_date']),
      employeeComments: offboardingNullableString(json['employee_comments']),
      createdAt: offboardingDate(json['created_at']),
      updatedAt: offboardingDate(json['updated_at']),
      signatoryDetails: signatories is Map<String, dynamic>
          ? HrmSignatoryDetails.fromJson(signatories)
          : null,
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      canEdit: json['can_edit'] as bool? ?? false,
      canCancel: json['can_cancel'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? false,
    );
  }

  String get typeLabel => typeDisplay.isEmpty ? type : typeDisplay;
  String get reasonLabel => reasonDisplay.isEmpty ? reason : reasonDisplay;
  String get initiatedByLabel =>
      initiatedByDisplay.isEmpty ? initiatedBy : initiatedByDisplay;

  bool get isMutual => isTerminationMutualType(type);

  String? get letterFileName => offboardingFileName(letterUrl);
  String? get supportingDocumentFileName =>
      offboardingFileName(supportingDocumentUrl);
}

/// What the create / edit form hands back: the caller does the API call.
///
/// [employeeId] is only set on create (the employee a termination is filed for
/// can't change). [letter] and [supportingDocument] are the files picked in this
/// session, if any.
class TerminationFormData {
  final String? employeeId;
  final String type;
  final String reason;
  final String initiatedBy;
  final String reasonDetails;
  final int policyId;

  /// The agreed notice length; null leaves the policy's own days in force.
  final int? noticeDays;
  final DateTime startDate;
  final double? paymentInLieu;
  final double? settlementAmount;
  final bool employeeAgreement;
  final String employeeComments;
  final PlatformFile? letter;
  final PlatformFile? supportingDocument;

  const TerminationFormData({
    this.employeeId,
    required this.type,
    required this.reason,
    required this.initiatedBy,
    this.reasonDetails = '',
    required this.policyId,
    this.noticeDays,
    required this.startDate,
    this.paymentInLieu,
    this.settlementAmount,
    this.employeeAgreement = false,
    this.employeeComments = '',
    this.letter,
    this.supportingDocument,
  });

  /// The multipart text fields. On create an unset optional field is left out; on
  /// update it is sent empty so clearing it in the form really clears it.
  Map<String, String> toFields({required bool isUpdate}) {
    final days = noticeDays;
    final payment = paymentInLieu;
    final settlement = settlementAmount;
    return {
      if (!isUpdate && employeeId != null && employeeId!.isNotEmpty)
        'employee': employeeId!,
      'termination_type': type,
      'termination_reason': reason,
      'initiated_by': initiatedBy,
      'notice_period_type': policyId.toString(),
      'notice_period_start_date': offboardingApiDate(startDate),
      if (days != null)
        'actual_notice_period_days': days.toString()
      else if (isUpdate)
        'actual_notice_period_days': '',
      if (payment != null)
        'payment_in_lieu_amount': payment.toStringAsFixed(2)
      else if (isUpdate)
        'payment_in_lieu_amount': '',
      if (settlement != null)
        'settlement_amount': settlement.toStringAsFixed(2)
      else if (isUpdate)
        'settlement_amount': '',
      'employee_agreement': employeeAgreement ? 'true' : 'false',
      if (isUpdate || reasonDetails.isNotEmpty) 'reason_details': reasonDetails,
      if (isUpdate || employeeComments.isNotEmpty)
        'employee_comments': employeeComments,
    };
  }
}
