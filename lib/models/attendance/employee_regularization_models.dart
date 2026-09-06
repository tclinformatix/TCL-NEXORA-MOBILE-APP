import '../signatory_details_model.dart';

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.cast<String, dynamic>();
  return const <String, dynamic>{};
}

String? _nullableString(dynamic value) {
  final text = value?.toString();
  return text == null || text.isEmpty ? null : text;
}

class EmployeeRegularizationCompanyModel {
  final int id;
  final String name;
  final String shortName;

  const EmployeeRegularizationCompanyModel({
    required this.id,
    required this.name,
    required this.shortName,
  });

  factory EmployeeRegularizationCompanyModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeRegularizationCompanyModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      shortName: json['short_name']?.toString() ?? '',
    );
  }
}

class EmployeeRegularizationUtilsModel {
  final List<EmployeeRegularizationCompanyModel> companies;
  final Map<String, String> attendanceChoices;
  final Map<String, String> statusChoices;

  const EmployeeRegularizationUtilsModel({
    required this.companies,
    required this.attendanceChoices,
    required this.statusChoices,
  });

  factory EmployeeRegularizationUtilsModel.fromJson(Map<String, dynamic> json) {
    Map<String, String> choices(dynamic value) =>
        _asMap(value).map((key, value) => MapEntry(key, value.toString()));

    final companies = json['companies'];
    return EmployeeRegularizationUtilsModel(
      companies: companies is List
          ? companies
                .map(_asMap)
                .map(EmployeeRegularizationCompanyModel.fromJson)
                .toList(growable: false)
          : const [],
      attendanceChoices: choices(json['attendance_choices']),
      statusChoices: choices(json['status']),
    );
  }
}

class EmployeeRegularizationListItemModel {
  final int id;
  final EmployeeRegularizationEmployeeDetailsModel employeeDetails;
  final EmployeeRegularizationAttendanceDetailsModel attendanceDetails;
  final EmployeeRegularizationRequestDetailsModel regularizationDetails;
  final bool canDelete;

  const EmployeeRegularizationListItemModel({
    required this.id,
    required this.employeeDetails,
    required this.attendanceDetails,
    required this.regularizationDetails,
    required this.canDelete,
  });

  String get employeeId => employeeDetails.employeeId;
  String get employeeFullName => employeeDetails.employeeFullName;
  String? get employeeDesignation => employeeDetails.employeeDesignation;
  String? get employeeDepartment => employeeDetails.employeeDepartment;
  String get date => regularizationDetails.date;
  String? get requestedCheckInTime =>
      regularizationDetails.requestedCheckInTime;
  String? get requestedCheckOutTime =>
      regularizationDetails.requestedCheckOutTime;
  String get requestedStatus => regularizationDetails.requestedStatus;
  String get status => regularizationDetails.status;
  String? get reason => regularizationDetails.reason;
  DateTime? get createdAt => regularizationDetails.createdAt;

  factory EmployeeRegularizationListItemModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeRegularizationListItemModel(
      id: _asInt(json['id']),
      employeeDetails: EmployeeRegularizationEmployeeDetailsModel.fromJson(
        _asMap(json['employee_details']),
      ),
      attendanceDetails: EmployeeRegularizationAttendanceDetailsModel.fromJson(
        _asMap(json['attendance_details']),
      ),
      regularizationDetails: EmployeeRegularizationRequestDetailsModel.fromJson(
        _asMap(json['regularization_details']),
      ),
      canDelete: json['can_delete'] as bool? ?? false,
    );
  }
}

class EmployeeRegularizationListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final String? next;
  final String? previous;
  final List<EmployeeRegularizationListItemModel> results;

  const EmployeeRegularizationListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    this.next,
    this.previous,
    required this.results,
  });

  factory EmployeeRegularizationListResponseModel.fromJson(dynamic json) {
    final map = _asMap(json);
    final rawResults = map['results'];
    final results = rawResults is List
        ? rawResults
              .map(_asMap)
              .map(EmployeeRegularizationListItemModel.fromJson)
              .toList(growable: false)
        : const <EmployeeRegularizationListItemModel>[];

    return EmployeeRegularizationListResponseModel(
      count: _asInt(map['count'], results.length),
      totalPages: _asInt(map['total_pages'], 1),
      currentPage: _asInt(map['current_page'], 1),
      pageSize: _asInt(map['page_size'], results.length),
      next: _nullableString(map['next']),
      previous: _nullableString(map['previous']),
      results: results,
    );
  }
}

class EmployeeRegularizationEmployeeDetailsModel {
  final String employeeId;
  final String employeeFullName;
  final String? employeeDesignation;
  final String? employeeDepartment;

  const EmployeeRegularizationEmployeeDetailsModel({
    required this.employeeId,
    required this.employeeFullName,
    this.employeeDesignation,
    this.employeeDepartment,
  });

  factory EmployeeRegularizationEmployeeDetailsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeRegularizationEmployeeDetailsModel(
      employeeId: json['employee_id']?.toString() ?? '',
      employeeFullName: json['employee_full_name']?.toString() ?? '',
      employeeDesignation: _nullableString(json['employee_designation']),
      employeeDepartment: _nullableString(json['employee_department']),
    );
  }
}

class EmployeeRegularizationAttendanceDetailsModel {
  final String date;
  final String? checkInTime;
  final String? checkOutTime;
  final String status;
  final String? checkInLocation;
  final String? checkOutLocation;

  const EmployeeRegularizationAttendanceDetailsModel({
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    required this.status,
    this.checkInLocation,
    this.checkOutLocation,
  });

  factory EmployeeRegularizationAttendanceDetailsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeRegularizationAttendanceDetailsModel(
      date: json['date']?.toString() ?? '',
      checkInTime: _nullableString(json['check_in_time']),
      checkOutTime: _nullableString(json['check_out_time']),
      status: json['status']?.toString() ?? '',
      checkInLocation: _nullableString(json['check_in_location']),
      checkOutLocation: _nullableString(json['check_out_location']),
    );
  }
}

class EmployeeRegularizationLeaveTypeModel {
  final int? id;
  final String? leaveType;
  final num leaveDaysPerYear;

  const EmployeeRegularizationLeaveTypeModel({
    this.id,
    this.leaveType,
    required this.leaveDaysPerYear,
  });

  factory EmployeeRegularizationLeaveTypeModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeRegularizationLeaveTypeModel(
      id: json['id'] == null ? null : _asInt(json['id']),
      leaveType: _nullableString(json['leave_type']),
      leaveDaysPerYear: json['leave_days_per_year'] as num? ?? 0,
    );
  }
}

class EmployeeRegularizationRequestDetailsModel {
  final String date;
  final String? requestedCheckInTime;
  final String? requestedCheckOutTime;
  final String requestedStatus;
  final String status;
  final String? reason;
  final EmployeeRegularizationLeaveTypeModel? requestedLeaveType;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const EmployeeRegularizationRequestDetailsModel({
    required this.date,
    this.requestedCheckInTime,
    this.requestedCheckOutTime,
    required this.requestedStatus,
    required this.status,
    this.reason,
    this.requestedLeaveType,
    this.createdAt,
    this.updatedAt,
  });

  factory EmployeeRegularizationRequestDetailsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final leave = json['requested_leave_type'];
    return EmployeeRegularizationRequestDetailsModel(
      date: json['date']?.toString() ?? '',
      requestedCheckInTime: _nullableString(json['requested_check_in_time']),
      requestedCheckOutTime: _nullableString(json['requested_check_out_time']),
      requestedStatus: json['requested_status']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      reason: _nullableString(json['reason']),
      requestedLeaveType: leave is Map
          ? EmployeeRegularizationLeaveTypeModel.fromJson(_asMap(leave))
          : null,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

class EmployeeRegularizationApprovalDetailsModel {
  final DateTime? approvedCheckInTime;
  final DateTime? approvedCheckOutTime;
  final String approvedRequestedStatus;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? reviewerComments;

  const EmployeeRegularizationApprovalDetailsModel({
    this.approvedCheckInTime,
    this.approvedCheckOutTime,
    required this.approvedRequestedStatus,
    this.reviewedBy,
    this.reviewedAt,
    this.reviewerComments,
  });

  factory EmployeeRegularizationApprovalDetailsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeRegularizationApprovalDetailsModel(
      approvedCheckInTime: DateTime.tryParse(
        json['approved_check_in_time']?.toString() ?? '',
      ),
      approvedCheckOutTime: DateTime.tryParse(
        json['approved_check_out_time']?.toString() ?? '',
      ),
      approvedRequestedStatus:
          json['approved_requested_status']?.toString() ??
          json['approved_status']?.toString() ??
          '',
      reviewedBy: _nullableString(json['reviewed_by']),
      reviewedAt: DateTime.tryParse(json['reviewed_at']?.toString() ?? ''),
      reviewerComments: _nullableString(json['reviewer_comments']),
    );
  }
}

class EmployeeRegularizationSignatoryDetailsModel {
  final bool success;
  final String taskType;
  final int? taskContentTypeId;
  final String taskObjectId;
  final Map<int, List<SignatoryDetailModel>> layers;

  const EmployeeRegularizationSignatoryDetailsModel({
    required this.success,
    required this.taskType,
    this.taskContentTypeId,
    required this.taskObjectId,
    required this.layers,
  });

  factory EmployeeRegularizationSignatoryDetailsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final data = _asMap(json['data']);
    final layers = <int, List<SignatoryDetailModel>>{};
    for (final entry in data.entries) {
      final layer = int.tryParse(entry.key.toString());
      if (layer == null || entry.value is! List) continue;
      layers[layer] = (entry.value as List)
          .map(_asMap)
          .map(SignatoryDetailModel.fromJson)
          .toList(growable: false);
    }

    return EmployeeRegularizationSignatoryDetailsModel(
      success: json['success'] as bool? ?? false,
      taskType: json['task_type']?.toString() ?? '',
      taskContentTypeId: json['task_content_type_id'] == null
          ? null
          : _asInt(json['task_content_type_id']),
      taskObjectId: json['task_object_id']?.toString() ?? '',
      layers: layers,
    );
  }
}

class EmployeeRegularizationDetailModel {
  final int id;
  final EmployeeRegularizationEmployeeDetailsModel employeeDetails;
  final EmployeeRegularizationAttendanceDetailsModel attendanceDetails;
  final EmployeeRegularizationRequestDetailsModel regularizationDetails;
  final EmployeeRegularizationApprovalDetailsModel? approvalDetails;
  final EmployeeRegularizationSignatoryDetailsModel? signatoryDetails;
  final Map<String, dynamic> signatoryHistory;
  final bool canEdit;
  final bool canHrEdit;
  final bool canDelete;
  final bool canSubmit;

  const EmployeeRegularizationDetailModel({
    required this.id,
    required this.employeeDetails,
    required this.attendanceDetails,
    required this.regularizationDetails,
    this.approvalDetails,
    this.signatoryDetails,
    required this.signatoryHistory,
    required this.canEdit,
    required this.canHrEdit,
    required this.canDelete,
    required this.canSubmit,
  });

  factory EmployeeRegularizationDetailModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final approval = json['approval_details'];
    final signatories = json['signatory_details'];
    return EmployeeRegularizationDetailModel(
      id: _asInt(json['id']),
      employeeDetails: EmployeeRegularizationEmployeeDetailsModel.fromJson(
        _asMap(json['employee_details']),
      ),
      attendanceDetails: EmployeeRegularizationAttendanceDetailsModel.fromJson(
        _asMap(json['attendance_details']),
      ),
      regularizationDetails: EmployeeRegularizationRequestDetailsModel.fromJson(
        _asMap(json['regularization_details']),
      ),
      approvalDetails: approval is Map
          ? EmployeeRegularizationApprovalDetailsModel.fromJson(
              _asMap(approval),
            )
          : null,
      signatoryDetails: signatories is Map
          ? EmployeeRegularizationSignatoryDetailsModel.fromJson(
              _asMap(signatories),
            )
          : null,
      signatoryHistory: _asMap(json['signatory_history']),
      canEdit: json['can_edit'] as bool? ?? false,
      canHrEdit: json['can_hr_edit'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? false,
    );
  }
}

class EmployeeRegularizationHistoryDataModel {
  final int? id;
  final String? employeeId;
  final String? date;

  const EmployeeRegularizationHistoryDataModel({
    this.id,
    this.employeeId,
    this.date,
  });

  factory EmployeeRegularizationHistoryDataModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final module = _asMap(json['module_data']);
    return EmployeeRegularizationHistoryDataModel(
      id: (module['id'] ?? json['id']) == null
          ? null
          : _asInt(module['id'] ?? json['id']),
      employeeId: _nullableString(module['employee_id'] ?? json['employee_id']),
      date: _nullableString(module['date'] ?? json['date']),
    );
  }
}
