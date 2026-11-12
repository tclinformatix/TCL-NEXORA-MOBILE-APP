// "My Regularization Request" is the self-service counterpart of Employee
// Regularization (HR review) — same underlying record, different endpoints
// (create/update/delete/submit belong to the requesting employee instead of
// HR). The API doc confirms the list/detail JSON shapes are identical to
// Employee Regularization's, so this feature reuses those models
// (`EmployeeRegularizationListItemModel`, `EmployeeRegularizationDetailModel`,
// etc. from `employee_regularization_models.dart`) rather than duplicating
// them. Only the pieces unique to this feature — utils' static data, the
// paginated leave-policy options, and the fetch-attendance response — get
// their own models here.

import '../utils_paginated_list_model.dart';
import 'employee_regularization_models.dart';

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

/// Statuses an employee cannot ask to be regularized *to*: leave and half-day
/// come from an approved leave application, not from a regularization (the
/// web hides them in its create and edit modals).
const myRegularizationUnrequestableStatuses = {'on_leave', 'half_day'};

/// [choices] without [myRegularizationUnrequestableStatuses] — what the create
/// and edit forms offer. Labels elsewhere (an existing request that already
/// holds one of those statuses) keep using the full map.
List<MapEntry<String, String>> myRegularizationRequestableChoices(
  Map<String, String> choices,
) => choices.entries
    .where((e) => !myRegularizationUnrequestableStatuses.contains(e.key))
    .toList(growable: false);

class MyRegularizationRequestUtilsModel {
  final List<EmployeeRegularizationCompanyModel> companies;
  final Map<String, String> attendanceChoices;
  final Map<String, String> statusChoices;

  const MyRegularizationRequestUtilsModel({
    required this.companies,
    required this.attendanceChoices,
    required this.statusChoices,
  });

  factory MyRegularizationRequestUtilsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    Map<String, String> choices(dynamic value) =>
        _asMap(value).map((key, value) => MapEntry(key, value.toString()));

    final companies = json['companies'];
    return MyRegularizationRequestUtilsModel(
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

class MyRegularizationLeaveOptionModel {
  final int id;
  final String leaveType;

  const MyRegularizationLeaveOptionModel({
    required this.id,
    required this.leaveType,
  });

  factory MyRegularizationLeaveOptionModel.fromJson(Map<String, dynamic> json) {
    return MyRegularizationLeaveOptionModel(
      id: _asInt(json['id']),
      leaveType: json['leave_type']?.toString() ?? '',
    );
  }
}

typedef MyRegularizationLeaveOptionsList =
    UtilsPaginatedList<MyRegularizationLeaveOptionModel>;

/// The one-day attendance record returned by `fetch-attendance`, used both
/// to preview "Current Attendance" in the create form and to source the
/// `attendance_record_id` the create request needs.
class MyRegularizationAttendanceModel {
  final int id;
  final String employeeId;
  final String employeeName;
  final String date;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String status;
  final String? checkInLocation;
  final String? checkOutLocation;
  final bool isRegularized;
  final bool isLocked;
  final bool appliedForRegularization;

  const MyRegularizationAttendanceModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    required this.status,
    this.checkInLocation,
    this.checkOutLocation,
    required this.isRegularized,
    required this.isLocked,
    required this.appliedForRegularization,
  });

  factory MyRegularizationAttendanceModel.fromJson(Map<String, dynamic> json) {
    final regularizationDetails = _asMap(json['regularization_details']);
    return MyRegularizationAttendanceModel(
      id: _asInt(json['id']),
      employeeId: json['employee']?.toString() ?? '',
      employeeName: json['employee_name']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      checkInTime: DateTime.tryParse(json['check_in_time']?.toString() ?? ''),
      checkOutTime: DateTime.tryParse(json['check_out_time']?.toString() ?? ''),
      status: json['status']?.toString() ?? '',
      checkInLocation: _nullableString(json['check_in_location']),
      checkOutLocation: _nullableString(json['check_out_location']),
      isRegularized: json['is_regularized'] as bool? ?? false,
      isLocked: json['is_locked'] as bool? ?? false,
      appliedForRegularization:
          regularizationDetails['applied_for_regularization'] as bool? ?? false,
    );
  }
}
