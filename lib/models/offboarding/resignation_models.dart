import 'package:file_picker/file_picker.dart';

import '../signatory_details_model.dart';
import '../utils_paginated_list_model.dart';
import 'offboarding_common_models.dart';

// Employee Resignation Management (HR) and My Resignation Requests (self-service)
// answer with the same list / detail / create / update / cancel / submit shapes,
// so one set of models serves both. Only the employee lookup is HR's.

/// A resignation reason that needs the employee's own words: the web asks for
/// reason details when it is picked.
const String resignationOtherReason = 'other';

/// Response of `utils/`. `static=true` fills [companies], [reasons] and
/// [statuses]; `company_id` + `resignation_policy=true` fills [policies]; HR's
/// `employee=true` fills [employees].
class ResignationUtilsResponse {
  final List<OffboardingCompanyModel> companies;

  /// Resignation reason key → label.
  final Map<String, String> reasons;

  /// Request status key → label.
  final Map<String, String> statuses;
  final UtilsPaginatedList<OffboardingNoticePolicyOption>? policies;
  final UtilsPaginatedList<OffboardingEmployeeOption>? employees;

  const ResignationUtilsResponse({
    required this.companies,
    required this.reasons,
    required this.statuses,
    this.policies,
    this.employees,
  });

  factory ResignationUtilsResponse.fromJson(Map<String, dynamic> json) {
    return ResignationUtilsResponse(
      companies: offboardingCompanies(json['companies']),
      reasons: offboardingLabelMap(json['resignation_reason']),
      statuses: offboardingLabelMap(json['status']),
      policies: json['resignation_policy'] is Map<String, dynamic>
          ? UtilsPaginatedList.fromJson(
              json['resignation_policy'],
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
class ResignationListItemModel {
  final int id;
  final OffboardingEmployeeModel employee;
  final String reason;
  final String reasonDisplay;
  final String status;
  final String statusDisplay;
  final DateTime? submissionDate;
  final int? noticePeriodTypeId;
  final String noticePeriodTypeDisplay;
  final DateTime? lastWorkingDay;
  final bool createdByHr;
  final bool canEdit;

  const ResignationListItemModel({
    required this.id,
    required this.employee,
    required this.reason,
    required this.reasonDisplay,
    required this.status,
    required this.statusDisplay,
    required this.submissionDate,
    required this.noticePeriodTypeId,
    required this.noticePeriodTypeDisplay,
    required this.lastWorkingDay,
    required this.createdByHr,
    required this.canEdit,
  });

  factory ResignationListItemModel.fromJson(Map<String, dynamic> json) {
    return ResignationListItemModel(
      id: offboardingInt(json['id']),
      employee: OffboardingEmployeeModel.fromJson(
        offboardingMap(json['employee_details']),
      ),
      reason: json['resignation_reason']?.toString() ?? '',
      reasonDisplay: json['resignation_reason_display']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      statusDisplay: json['status_display']?.toString() ?? '',
      submissionDate: offboardingDate(json['submission_date']),
      noticePeriodTypeId: json['notice_period_type'] == null
          ? null
          : offboardingInt(json['notice_period_type']),
      noticePeriodTypeDisplay:
          json['notice_period_type_display']?.toString() ?? '',
      lastWorkingDay: offboardingDate(json['last_working_day']),
      createdByHr: json['created_by_hr'] as bool? ?? false,
      canEdit: json['can_edit'] as bool? ?? false,
    );
  }

  /// The reason's label, falling back to its key.
  String get reasonLabel => reasonDisplay.isEmpty ? reason : reasonDisplay;
}

class ResignationListResponse {
  final OffboardingPageInfo page;
  final List<ResignationListItemModel> results;

  const ResignationListResponse({required this.page, required this.results});

  factory ResignationListResponse.fromJson(Map<String, dynamic> json) {
    return ResignationListResponse(
      page: OffboardingPageInfo.fromJson(json),
      results: offboardingResults(json, ResignationListItemModel.fromJson),
    );
  }
}

/// `{id}/details/` response; create, update and submit return the same shape.
class ResignationDetailModel {
  final int id;

  /// The employee's company — it scopes the notice-period policies the edit
  /// form offers.
  final int? companyId;
  final OffboardingEmployeeModel employee;
  final String reason;
  final String reasonDisplay;
  final String? reasonDetails;
  final String status;
  final String statusDisplay;
  final DateTime? submissionDate;
  final int? noticePeriodTypeId;
  final String noticePeriodTypeDisplay;

  /// The days the chosen policy names today.
  final int? noticePeriodPolicyDays;

  /// The days copied from the policy when it was chosen.
  final int? standardNoticePeriodDays;

  /// The days agreed for this employee (0 = leaving at once), overriding the
  /// standard ones; null when none was set.
  final int? actualNoticePeriodDays;
  final DateTime? noticePeriodStartDate;
  final DateTime? lastWorkingDay;
  final double? paymentInLieuAmount;
  final String? letterUrl;
  final String? employeeComments;
  final bool createdByHr;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;
  final bool canEdit;
  final bool canCancel;
  final bool canSubmit;

  const ResignationDetailModel({
    required this.id,
    required this.companyId,
    required this.employee,
    required this.reason,
    required this.reasonDisplay,
    required this.reasonDetails,
    required this.status,
    required this.statusDisplay,
    required this.submissionDate,
    required this.noticePeriodTypeId,
    required this.noticePeriodTypeDisplay,
    required this.noticePeriodPolicyDays,
    required this.standardNoticePeriodDays,
    required this.actualNoticePeriodDays,
    required this.noticePeriodStartDate,
    required this.lastWorkingDay,
    required this.paymentInLieuAmount,
    required this.letterUrl,
    required this.employeeComments,
    required this.createdByHr,
    required this.createdAt,
    required this.updatedAt,
    required this.signatoryDetails,
    required this.signatoryHistory,
    required this.canEdit,
    required this.canCancel,
    required this.canSubmit,
  });

  factory ResignationDetailModel.fromJson(Map<String, dynamic> json) {
    final signatories = json['signatory_details'];
    return ResignationDetailModel(
      id: offboardingInt(json['id']),
      companyId: json['company_id'] == null
          ? null
          : offboardingInt(json['company_id']),
      employee: OffboardingEmployeeModel.fromJson(
        offboardingMap(json['employee_details']),
      ),
      reason: json['resignation_reason']?.toString() ?? '',
      reasonDisplay: json['resignation_reason_display']?.toString() ?? '',
      reasonDetails: offboardingNullableString(json['reason_details']),
      status: json['status']?.toString() ?? '',
      statusDisplay: json['status_display']?.toString() ?? '',
      submissionDate: offboardingDate(json['submission_date']),
      noticePeriodTypeId: json['notice_period_type'] == null
          ? null
          : offboardingInt(json['notice_period_type']),
      noticePeriodTypeDisplay:
          json['notice_period_type_display']?.toString() ?? '',
      noticePeriodPolicyDays: json['notice_period_policy_days'] == null
          ? null
          : offboardingInt(json['notice_period_policy_days']),
      standardNoticePeriodDays: json['standard_notice_period_days'] == null
          ? null
          : offboardingInt(json['standard_notice_period_days']),
      actualNoticePeriodDays: json['actual_notice_period_days'] == null
          ? null
          : offboardingInt(json['actual_notice_period_days']),
      noticePeriodStartDate: offboardingDate(json['notice_period_start_date']),
      lastWorkingDay: offboardingDate(json['last_working_day']),
      paymentInLieuAmount: offboardingMoney(json['payment_in_lieu_amount']),
      letterUrl: offboardingNullableString(json['resignation_letter']),
      employeeComments: offboardingNullableString(json['employee_comments']),
      createdByHr: json['created_by_hr'] as bool? ?? false,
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

  String get reasonLabel => reasonDisplay.isEmpty ? reason : reasonDisplay;

  /// The notice length that applies: the agreed days, else the standard ones.
  int? get effectiveNoticeDays =>
      actualNoticePeriodDays ?? standardNoticePeriodDays;

  /// The attached letter's file name (the last segment of its URL).
  String? get letterFileName => offboardingFileName(letterUrl);
}

/// What the create / edit form hands back: the caller does the API call.
///
/// [employeeId] is only set when HR files a resignation for an employee (the one
/// field the self-service payload leaves out). [letter] is the file picked in
/// this session, if any.
class ResignationFormData {
  final String? employeeId;
  final String reason;
  final String reasonDetails;
  final int policyId;

  /// The notice length in days — the policy's, unless HR agreed another.
  final int noticeDays;
  final DateTime startDate;
  final double? paymentInLieu;
  final String employeeComments;
  final PlatformFile? letter;

  const ResignationFormData({
    this.employeeId,
    required this.reason,
    this.reasonDetails = '',
    required this.policyId,
    required this.noticeDays,
    required this.startDate,
    this.paymentInLieu,
    this.employeeComments = '',
    this.letter,
  });

  /// The multipart text fields. On create an unset optional field is left out; on
  /// update it is sent empty so clearing it in the form really clears it (the
  /// serializer reads `''` as no value).
  Map<String, String> toFields({required bool isUpdate}) {
    final payment = paymentInLieu;
    return {
      if (!isUpdate && employeeId != null && employeeId!.isNotEmpty)
        'employee': employeeId!,
      'resignation_reason': reason,
      'notice_period_type': policyId.toString(),
      'actual_notice_period_days': noticeDays.toString(),
      'notice_period_start_date': offboardingApiDate(startDate),
      if (isUpdate || reasonDetails.isNotEmpty) 'reason_details': reasonDetails,
      if (isUpdate || employeeComments.isNotEmpty)
        'employee_comments': employeeComments,
      if (payment != null)
        'payment_in_lieu_amount': payment.toStringAsFixed(2)
      else if (isUpdate)
        'payment_in_lieu_amount': '',
    };
  }
}
