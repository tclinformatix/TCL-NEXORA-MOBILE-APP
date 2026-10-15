import '../signatory_details_model.dart';
import '../utils_paginated_list_model.dart';

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

Map<String, String> _stringMapFromJson(dynamic raw) {
  if (raw is! Map) return const {};
  return raw.map(
    (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
  );
}

enum EmployeeLeaveBulkAction {
  approve('approve'),
  reject('reject');

  const EmployeeLeaveBulkAction(this.apiValue);

  final String apiValue;
}

/// A decision on one signatory row of a leave request's approval chain.
///
/// Leave decides per `approval_id`, not per request, and does so on its own
/// endpoints (not ERP's signatory engine): the four share one body and differ
/// only in route and in what the server requires of the caller.
enum EmployeeLeaveApprovalAction { approve, reject, overrideApprove, overrideReject }

class EmployeeLeaveCompanyModel {
  final int id;
  final String name;
  final String shortName;

  const EmployeeLeaveCompanyModel({
    required this.id,
    required this.name,
    required this.shortName,
  });

  factory EmployeeLeaveCompanyModel.fromJson(Map<String, dynamic> json) {
    return EmployeeLeaveCompanyModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      shortName: json['short_name']?.toString() ?? '',
    );
  }
}

class EmployeeLeaveLocationModel {
  final int id;
  final String name;
  final String locationCode;

  const EmployeeLeaveLocationModel({
    required this.id,
    required this.name,
    required this.locationCode,
  });

  String get displayName =>
      locationCode.isEmpty ? name : '$name ($locationCode)';

  factory EmployeeLeaveLocationModel.fromJson(Map<String, dynamic> json) {
    return EmployeeLeaveLocationModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      locationCode: json['location_code']?.toString() ?? '',
    );
  }
}

class EmployeeLeaveEmployeeOptionModel {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String departmentName;
  final String designationTitle;

  const EmployeeLeaveEmployeeOptionModel({
    required this.employeeId,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    required this.departmentName,
    required this.designationTitle,
  });

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.trim().isNotEmpty).join(' ');

  String get displayName =>
      fullName.isEmpty ? employeeId : '$fullName ($employeeId)';

  factory EmployeeLeaveEmployeeOptionModel.fromJson(Map<String, dynamic> json) {
    return EmployeeLeaveEmployeeOptionModel(
      employeeId: json['employee_id']?.toString() ?? '',
      firstName: json['employee_first_name']?.toString() ?? '',
      middleName: json['employee_middle_name']?.toString() ?? '',
      lastName: json['employee_last_name']?.toString() ?? '',
      departmentName: json['employee_department__name']?.toString() ?? '',
      designationTitle: json['employee_designation__title']?.toString() ?? '',
    );
  }
}

class EmployeeLeavePolicyOptionModel {
  final int id;
  final String leaveType;

  const EmployeeLeavePolicyOptionModel({
    required this.id,
    required this.leaveType,
  });

  factory EmployeeLeavePolicyOptionModel.fromJson(Map<String, dynamic> json) {
    return EmployeeLeavePolicyOptionModel(
      id: _asInt(json['id']),
      leaveType: json['leave_type']?.toString() ?? '',
    );
  }
}

class EmployeeLeaveStatusOption {
  final String key;
  final String label;

  const EmployeeLeaveStatusOption({required this.key, required this.label});
}

List<EmployeeLeaveStatusOption> employeeLeaveStatusOptionsFromMap(
  Map<String, String> statuses,
) {
  return statuses.entries
      .map(
        (entry) =>
            EmployeeLeaveStatusOption(key: entry.key, label: entry.value),
      )
      .toList(growable: false);
}

class EmployeeLeaveUtilsResponse {
  final List<EmployeeLeaveCompanyModel> companies;
  final Map<String, String> statuses;
  final UtilsPaginatedList<EmployeeLeaveLocationModel>? locations;
  final UtilsPaginatedList<EmployeeLeaveEmployeeOptionModel>? employees;
  final UtilsPaginatedList<EmployeeLeavePolicyOptionModel>? leavePolicies;

  const EmployeeLeaveUtilsResponse({
    required this.companies,
    required this.statuses,
    this.locations,
    this.employees,
    this.leavePolicies,
  });

  factory EmployeeLeaveUtilsResponse.fromJson(Map<String, dynamic> json) {
    final rawCompanies = json['companies'];
    return EmployeeLeaveUtilsResponse(
      companies: rawCompanies is List
          ? rawCompanies
                .whereType<Map<String, dynamic>>()
                .map(EmployeeLeaveCompanyModel.fromJson)
                .toList(growable: false)
          : const [],
      statuses: _stringMapFromJson(json['status']),
      locations: json['locations'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['locations'],
              EmployeeLeaveLocationModel.fromJson,
            ),
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['employees'],
              EmployeeLeaveEmployeeOptionModel.fromJson,
            ),
      leavePolicies: json['leave'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['leave'],
              EmployeeLeavePolicyOptionModel.fromJson,
            ),
    );
  }
}

class EmployeeLeavePersonModel {
  final String employeeId;
  final String fullName;
  final String designation;
  final String department;
  final String workingLocation;

  const EmployeeLeavePersonModel({
    required this.employeeId,
    required this.fullName,
    required this.designation,
    required this.department,
    required this.workingLocation,
  });

  factory EmployeeLeavePersonModel.fromJson(Map<String, dynamic> json) {
    return EmployeeLeavePersonModel(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      designation: json['employee_designation']?.toString() ?? '',
      department: json['employee_department']?.toString() ?? '',
      workingLocation: json['employee_working_location']?.toString() ?? '',
    );
  }
}

class EmployeeLeavePolicyRefModel {
  final int id;
  final String leaveType;

  const EmployeeLeavePolicyRefModel({
    required this.id,
    required this.leaveType,
  });

  factory EmployeeLeavePolicyRefModel.fromJson(Map<String, dynamic> json) {
    return EmployeeLeavePolicyRefModel(
      id: _asInt(json['id']),
      leaveType: json['leave_type']?.toString() ?? '',
    );
  }
}

class EmployeeLeaveRequestListItemModel {
  final int id;
  final EmployeeLeavePersonModel employee;
  final EmployeeLeavePolicyRefModel leavePolicy;
  final DateTime? leaveStartDate;
  final DateTime? leaveEndDate;
  final int leaveDays;
  final String status;
  final DateTime? createdAt;
  final EmployeeLeavePersonModel createdBy;

  const EmployeeLeaveRequestListItemModel({
    required this.id,
    required this.employee,
    required this.leavePolicy,
    required this.leaveStartDate,
    required this.leaveEndDate,
    required this.leaveDays,
    required this.status,
    required this.createdAt,
    required this.createdBy,
  });

  factory EmployeeLeaveRequestListItemModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawEmployee = json['employee'];
    final rawPolicy = json['leave_policy'];
    final rawCreatedBy = json['created_by'];
    return EmployeeLeaveRequestListItemModel(
      id: _asInt(json['id']),
      employee: EmployeeLeavePersonModel.fromJson(
        rawEmployee is Map<String, dynamic> ? rawEmployee : const {},
      ),
      leavePolicy: EmployeeLeavePolicyRefModel.fromJson(
        rawPolicy is Map<String, dynamic> ? rawPolicy : const {},
      ),
      leaveStartDate: DateTime.tryParse(
        json['leave_start_date']?.toString() ?? '',
      ),
      leaveEndDate: DateTime.tryParse(json['leave_end_date']?.toString() ?? ''),
      leaveDays: _asInt(json['leave_days']),
      status: json['status']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      createdBy: EmployeeLeavePersonModel.fromJson(
        rawCreatedBy is Map<String, dynamic> ? rawCreatedBy : const {},
      ),
    );
  }
}

class EmployeeLeaveRequestListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final String? next;
  final String? previous;
  final List<EmployeeLeaveRequestListItemModel> results;

  const EmployeeLeaveRequestListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory EmployeeLeaveRequestListResponse.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    return EmployeeLeaveRequestListResponse(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: rawResults is List
          ? rawResults
                .whereType<Map<String, dynamic>>()
                .map(EmployeeLeaveRequestListItemModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

class EmployeeLeaveBulkActionResultItem {
  final int leaveRequestId;
  final String employeeId;
  final String employeeName;
  final bool success;
  final String message;

  const EmployeeLeaveBulkActionResultItem({
    required this.leaveRequestId,
    required this.employeeId,
    required this.employeeName,
    required this.success,
    required this.message,
  });

  factory EmployeeLeaveBulkActionResultItem.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeLeaveBulkActionResultItem(
      leaveRequestId: _asInt(json['leave_request_id']),
      employeeId: json['employee_id']?.toString() ?? '',
      employeeName: json['employee_name']?.toString() ?? '',
      success: json['success'] as bool? ?? false,
      message: json['message']?.toString() ?? '',
    );
  }
}

class EmployeeLeaveBulkActionResult {
  final EmployeeLeaveBulkAction action;
  final int total;
  final int succeeded;
  final int failed;
  final List<EmployeeLeaveBulkActionResultItem> results;

  const EmployeeLeaveBulkActionResult({
    required this.action,
    required this.total,
    required this.succeeded,
    required this.failed,
    required this.results,
  });

  factory EmployeeLeaveBulkActionResult.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    final action = json['action']?.toString().toLowerCase();
    return EmployeeLeaveBulkActionResult(
      action: action == EmployeeLeaveBulkAction.reject.apiValue
          ? EmployeeLeaveBulkAction.reject
          : EmployeeLeaveBulkAction.approve,
      total: _asInt(json['total']),
      succeeded: _asInt(json['succeeded']),
      failed: _asInt(json['failed']),
      results: rawResults is List
          ? rawResults
                .whereType<Map<String, dynamic>>()
                .map(EmployeeLeaveBulkActionResultItem.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

class EmployeeLeavePolicyDetailModel {
  final int id;
  final String leaveType;
  final int leaveDaysPerYear;
  final String termsAndConditions;
  final bool includeHolidays;
  final int? numberOfDays;
  final bool isSpecialLeave;
  final bool allowDocumentUpload;
  final bool allowPreviousDate;

  const EmployeeLeavePolicyDetailModel({
    required this.id,
    required this.leaveType,
    required this.leaveDaysPerYear,
    required this.termsAndConditions,
    required this.includeHolidays,
    required this.numberOfDays,
    required this.isSpecialLeave,
    required this.allowDocumentUpload,
    required this.allowPreviousDate,
  });

  factory EmployeeLeavePolicyDetailModel.fromJson(Map<String, dynamic> json) {
    return EmployeeLeavePolicyDetailModel(
      id: _asInt(json['id']),
      leaveType: json['leave_type']?.toString() ?? '',
      leaveDaysPerYear: _asInt(json['leave_days_per_year']),
      termsAndConditions: json['terms_and_conditions']?.toString() ?? '',
      includeHolidays: json['include_holidays'] as bool? ?? false,
      numberOfDays: json['number_of_days'] == null
          ? null
          : _asInt(json['number_of_days']),
      isSpecialLeave: json['is_special_leave'] as bool? ?? false,
      allowDocumentUpload: json['allow_document_upload'] as bool? ?? false,
      allowPreviousDate: json['allow_previous_date'] as bool? ?? false,
    );
  }
}

class EmployeeLeaveDocumentModel {
  final int id;
  final String documentUrl;
  final DateTime? uploadedAt;

  const EmployeeLeaveDocumentModel({
    required this.id,
    required this.documentUrl,
    required this.uploadedAt,
  });

  String get fileName {
    final decoded = Uri.tryParse(documentUrl)?.pathSegments.lastOrNull;
    return decoded == null || decoded.isEmpty
        ? 'Document $id'
        : Uri.decodeComponent(decoded);
  }

  factory EmployeeLeaveDocumentModel.fromJson(Map<String, dynamic> json) {
    return EmployeeLeaveDocumentModel(
      id: _asInt(json['id']),
      documentUrl: json['document']?.toString() ?? '',
      uploadedAt: DateTime.tryParse(json['uploaded_at']?.toString() ?? ''),
    );
  }
}

class EmployeeLeaveRequestDetailModel {
  final int id;
  final EmployeeLeavePersonModel employee;
  final EmployeeLeavePolicyDetailModel leavePolicy;
  final DateTime? leaveStartDate;
  final DateTime? leaveEndDate;
  final int leaveDays;
  final String leaveReason;
  final String status;
  final EmployeeLeavePersonModel createdBy;
  final List<EmployeeLeaveDocumentModel> documents;

  /// The request's approval chain by layer number (line manager, department
  /// head, then signatory layers - whichever the policy uses). Leave keeps its
  /// own chain rather than ERP's; each entry's `pk` is its `approval_id`.
  /// The `can_*` flags are the server's raw verdict and are only set on the
  /// approver's view of a request - see [SignatoryDetailModel.fromLeaveJson].
  final Map<int, List<SignatoryDetailModel>> approvals;
  final bool canUpdate;
  final bool canCancel;
  final DateTime? createdAt;

  const EmployeeLeaveRequestDetailModel({
    required this.id,
    required this.employee,
    required this.leavePolicy,
    required this.leaveStartDate,
    required this.leaveEndDate,
    required this.leaveDays,
    required this.leaveReason,
    required this.status,
    required this.createdBy,
    required this.documents,
    this.approvals = const {},
    required this.canUpdate,
    required this.canCancel,
    required this.createdAt,
  });

  factory EmployeeLeaveRequestDetailModel.fromJson(Map<String, dynamic> json) {
    final rawEmployee = json['employee'];
    final rawPolicy = json['leave_policy'];
    final rawCreatedBy = json['created_by'];
    final rawDocuments = json['documents'];
    return EmployeeLeaveRequestDetailModel(
      id: _asInt(json['id']),
      employee: EmployeeLeavePersonModel.fromJson(
        rawEmployee is Map<String, dynamic> ? rawEmployee : const {},
      ),
      leavePolicy: EmployeeLeavePolicyDetailModel.fromJson(
        rawPolicy is Map<String, dynamic> ? rawPolicy : const {},
      ),
      leaveStartDate: DateTime.tryParse(
        json['leave_start_date']?.toString() ?? '',
      ),
      leaveEndDate: DateTime.tryParse(json['leave_end_date']?.toString() ?? ''),
      leaveDays: _asInt(json['leave_days']),
      leaveReason: json['leave_reason']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      createdBy: EmployeeLeavePersonModel.fromJson(
        rawCreatedBy is Map<String, dynamic> ? rawCreatedBy : const {},
      ),
      documents: rawDocuments is List
          ? rawDocuments
                .whereType<Map<String, dynamic>>()
                .map(EmployeeLeaveDocumentModel.fromJson)
                .toList(growable: false)
          : const [],
      approvals: SignatoryDetailModel.leaveLayersFromJson(json['approvals']),
      canUpdate: json['can_update'] as bool? ?? false,
      canCancel: json['can_cancel'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class EmployeeLeaveEligiblePolicyModel {
  final int id;
  final String leaveType;
  final String termsAndConditions;
  final int leaveDaysPerYear;
  final bool allowDocumentUpload;
  final bool allowPreviousDate;

  const EmployeeLeaveEligiblePolicyModel({
    required this.id,
    required this.leaveType,
    required this.termsAndConditions,
    required this.leaveDaysPerYear,
    required this.allowDocumentUpload,
    required this.allowPreviousDate,
  });

  factory EmployeeLeaveEligiblePolicyModel.fromJson(Map<String, dynamic> json) {
    return EmployeeLeaveEligiblePolicyModel(
      id: _asInt(json['id']),
      leaveType: json['leave_type']?.toString() ?? '',
      termsAndConditions: json['terms_and_conditions']?.toString() ?? '',
      leaveDaysPerYear: _asInt(json['leave_days_per_year']),
      allowDocumentUpload: json['allow_document_upload'] as bool? ?? false,
      allowPreviousDate: json['allow_previous_date'] as bool? ?? false,
    );
  }
}

class EmployeeLeavePolicyBreakdownModel {
  final int annualLeaveEntitlement;
  final int carryForwardBalance;
  final int totalUsedDays;
  final int currentLeaveBalance;
  final int pendingLeaveDays;
  final int year;
  final int usableLeaveDays;

  const EmployeeLeavePolicyBreakdownModel({
    required this.annualLeaveEntitlement,
    required this.carryForwardBalance,
    required this.totalUsedDays,
    required this.currentLeaveBalance,
    required this.pendingLeaveDays,
    required this.year,
    required this.usableLeaveDays,
  });

  factory EmployeeLeavePolicyBreakdownModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeLeavePolicyBreakdownModel(
      annualLeaveEntitlement: _asInt(json['annual_leave_entitlement']),
      carryForwardBalance: _asInt(json['carry_forward_balance']),
      totalUsedDays: _asInt(json['total_used_days']),
      currentLeaveBalance: _asInt(json['current_leave_balance']),
      pendingLeaveDays: _asInt(json['pending_leave_days']),
      year: _asInt(json['year']),
      usableLeaveDays: _asInt(json['usable_leave_days']),
    );
  }
}

class EmployeeLeaveRequestPreviewYearModel {
  final int year;
  final int daysInYear;
  final int annualLeaveEntitlement;
  final int carryForwardBalance;
  final int totalUsedDays;
  final int currentLeaveBalance;
  final int pendingLeaveDays;
  final int usableLeaveDays;
  final bool fits;
  final int shortfall;
  final String? reason;

  const EmployeeLeaveRequestPreviewYearModel({
    required this.year,
    required this.daysInYear,
    required this.annualLeaveEntitlement,
    required this.carryForwardBalance,
    required this.totalUsedDays,
    required this.currentLeaveBalance,
    required this.pendingLeaveDays,
    required this.usableLeaveDays,
    required this.fits,
    required this.shortfall,
    required this.reason,
  });

  factory EmployeeLeaveRequestPreviewYearModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeLeaveRequestPreviewYearModel(
      year: _asInt(json['year']),
      daysInYear: _asInt(json['days_in_year']),
      annualLeaveEntitlement: _asInt(json['annual_leave_entitlement']),
      carryForwardBalance: _asInt(json['carry_forward_balance']),
      totalUsedDays: _asInt(json['total_used_days']),
      currentLeaveBalance: _asInt(json['current_leave_balance']),
      pendingLeaveDays: _asInt(json['pending_leave_days']),
      usableLeaveDays: _asInt(json['usable_leave_days']),
      fits: json['fits'] as bool? ?? true,
      shortfall: _asInt(json['shortfall']),
      reason: json['reason']?.toString(),
    );
  }
}

class EmployeeLeaveRequestPreviewModel {
  final int leaveDays;
  final DateTime? leaveStartDate;
  final DateTime? leaveEndDate;
  final bool spansMultipleYears;
  final bool canSubmit;
  final String? blockingReason;
  final int? overlappingRequestId;
  final List<EmployeeLeaveRequestPreviewYearModel> years;

  const EmployeeLeaveRequestPreviewModel({
    required this.leaveDays,
    required this.leaveStartDate,
    required this.leaveEndDate,
    required this.spansMultipleYears,
    required this.canSubmit,
    required this.blockingReason,
    required this.overlappingRequestId,
    required this.years,
  });

  factory EmployeeLeaveRequestPreviewModel.fromJson(Map<String, dynamic> json) {
    final rawYears = json['years'];
    return EmployeeLeaveRequestPreviewModel(
      leaveDays: _asInt(json['leave_days']),
      leaveStartDate: DateTime.tryParse(
        json['leave_start_date']?.toString() ?? '',
      ),
      leaveEndDate: DateTime.tryParse(json['leave_end_date']?.toString() ?? ''),
      spansMultipleYears: json['spans_multiple_years'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? true,
      blockingReason: json['blocking_reason']?.toString(),
      overlappingRequestId: json['overlapping_request_id'] == null
          ? null
          : _asInt(json['overlapping_request_id']),
      years: rawYears is List
          ? rawYears
                .whereType<Map<String, dynamic>>()
                .map(EmployeeLeaveRequestPreviewYearModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

class EmployeeLeaveHistoryByIdData {
  final String? modelName;
  final String? employeeName;

  const EmployeeLeaveHistoryByIdData({this.modelName, this.employeeName});

  factory EmployeeLeaveHistoryByIdData.fromJson(Map<String, dynamic> json) {
    final rawEmployee = json['employee'];
    final nestedName = rawEmployee is Map
        ? rawEmployee['employee_full_name']?.toString()
        : null;
    return EmployeeLeaveHistoryByIdData(
      modelName: json['model_name']?.toString(),
      employeeName:
          json['employee_name']?.toString() ??
          json['employee_full_name']?.toString() ??
          nestedName,
    );
  }
}
