import '../utils_paginated_list_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

Map<String, String> _asStringMap(dynamic raw) {
  if (raw is! Map) return const {};
  return raw.map(
    (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
  );
}

// ── Utils Models ──────────────────────────────────────────────────────────────

class AttendanceRecordsCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  AttendanceRecordsCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory AttendanceRecordsCompanyModel.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordsCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

class AttendanceRecordsLocationModel {
  final int id;
  final String name;
  final String? locationCode;

  AttendanceRecordsLocationModel({
    required this.id,
    required this.name,
    this.locationCode,
  });

  factory AttendanceRecordsLocationModel.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordsLocationModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      locationCode: json['location_code']?.toString(),
    );
  }
}

class AttendanceRecordsDepartmentModel {
  final int id;
  final String name;
  final String? departmentCode;

  AttendanceRecordsDepartmentModel({
    required this.id,
    required this.name,
    this.departmentCode,
  });

  factory AttendanceRecordsDepartmentModel.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordsDepartmentModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      departmentCode: json['department_code']?.toString(),
    );
  }
}

/// Response of `GET /attendance-records/utils/`. Each field is only
/// populated when its corresponding query-param flag was requested — see
/// `lib/screens/attendance/attendance_records_api_doc.txt`.
class AttendanceRecordsUtilsResponse {
  final List<AttendanceRecordsCompanyModel> companies;
  final Map<String, String> employeeStatusChoices;
  final Map<String, String> statusChoices;
  final Map<String, String> methodChoices;
  final UtilsPaginatedList<AttendanceRecordsLocationModel>? locations;
  final UtilsPaginatedList<AttendanceRecordsDepartmentModel>? departments;

  AttendanceRecordsUtilsResponse({
    required this.companies,
    required this.employeeStatusChoices,
    required this.statusChoices,
    required this.methodChoices,
    this.locations,
    this.departments,
  });

  factory AttendanceRecordsUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>?;
    return AttendanceRecordsUtilsResponse(
      companies: (companiesRaw ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AttendanceRecordsCompanyModel.fromJson)
          .toList(growable: false),
      employeeStatusChoices: _asStringMap(json['employee_status']),
      statusChoices: _asStringMap(json['status']),
      // NOTE: the API doc's sample response spells this key `method_choide`
      // (not `method_choice`) — kept verbatim since it's what the backend
      // actually returns.
      methodChoices: _asStringMap(json['method_choide']),
      locations: json['locations'] != null
          ? UtilsPaginatedList.fromJson(
              json['locations'],
              AttendanceRecordsLocationModel.fromJson,
            )
          : null,
      departments: json['departments'] != null
          ? UtilsPaginatedList.fromJson(
              json['departments'],
              AttendanceRecordsDepartmentModel.fromJson,
            )
          : null,
    );
  }
}

// ── List Models ──────────────────────────────────────────────────────────────

class AttendanceRecordUserRefModel {
  final String? employeeId;
  final String? employeeFullName;
  final String? employeeDesignation;
  final String? employeeDepartment;

  AttendanceRecordUserRefModel({
    this.employeeId,
    this.employeeFullName,
    this.employeeDesignation,
    this.employeeDepartment,
  });

  factory AttendanceRecordUserRefModel.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordUserRefModel(
      employeeId: json['employee_id']?.toString(),
      employeeFullName: json['employee_full_name']?.toString(),
      employeeDesignation: json['employee_designation']?.toString(),
      employeeDepartment: json['employee_department']?.toString(),
    );
  }

  bool get isEmpty => employeeId == null && employeeFullName == null;
}

class AttendanceRecordLeaveDetailsModel {
  final bool appliedForLeave;
  final String? link;

  AttendanceRecordLeaveDetailsModel({required this.appliedForLeave, this.link});

  factory AttendanceRecordLeaveDetailsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceRecordLeaveDetailsModel(
      appliedForLeave: json['applied_for_leave'] as bool? ?? false,
      link: json['link']?.toString(),
    );
  }
}

class AttendanceRecordRegularizationDetailsModel {
  final bool appliedForRegularization;
  final String? link;

  AttendanceRecordRegularizationDetailsModel({required this.appliedForRegularization, this.link});

  factory AttendanceRecordRegularizationDetailsModel.fromJson(
      Map<String, dynamic> json,
      ) {
    return AttendanceRecordRegularizationDetailsModel(
      appliedForRegularization: json['applied_for_regularization'] as bool? ?? false,
      link: json['link']?.toString(),
    );
  }
}

class AttendanceRecordListItemModel {
  final int id;
  final String employee;
  final String employeeName;
  final String date;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String status;
  final String? checkInMethod;
  final String? checkOutMethod;
  final String? checkInLocation;
  final String? checkOutLocation;
  final int lateMinutes;
  final String workhours;
  final String overtimeHours;
  final bool isRegularized;
  final String? notes;
  final String? displayNotes;
  final String? manuallyAttendanceNotes;
  final String? leaveId;
  final bool isLocked;
  final DateTime? lockedAt;
  final String? lockedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final AttendanceRecordUserRefModel? createdBy;
  final AttendanceRecordUserRefModel? updatedBy;
  final String? designation;
  final String? employeeDepartment;
  final String? employeeLocation;
  final AttendanceRecordLeaveDetailsModel? leaveDetails;
  final AttendanceRecordRegularizationDetailsModel? regularizationDetails;

  AttendanceRecordListItemModel({
    required this.id,
    required this.employee,
    required this.employeeName,
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    required this.status,
    this.checkInMethod,
    this.checkOutMethod,
    this.checkInLocation,
    this.checkOutLocation,
    required this.lateMinutes,
    required this.workhours,
    required this.overtimeHours,
    required this.isRegularized,
    this.notes,
    this.displayNotes,
    this.manuallyAttendanceNotes,
    this.leaveId,
    required this.isLocked,
    this.lockedAt,
    this.lockedBy,
    this.createdAt,
    this.updatedAt,
    this.createdBy,
    this.updatedBy,
    this.designation,
    this.employeeDepartment,
    this.employeeLocation,
    this.leaveDetails,
    this.regularizationDetails
  });

  factory AttendanceRecordListItemModel.fromJson(Map<String, dynamic> json) {
    final createdByRaw = json['created_by'];
    final updatedByRaw = json['updated_by'];

    return AttendanceRecordListItemModel(
      id: _asInt(json['id']),
      employee: json['employee'] as String? ?? '',
      employeeName: json['employee_name'] as String? ?? '',
      date: json['date'] as String? ?? '',
      checkInTime: DateTime.tryParse(json['check_in_time']?.toString() ?? ''),
      checkOutTime: DateTime.tryParse(json['check_out_time']?.toString() ?? ''),
      status: json['status'] as String? ?? '',
      checkInMethod: json['check_in_method']?.toString(),
      checkOutMethod: json['check_out_method']?.toString(),
      checkInLocation: json['check_in_location']?.toString(),
      checkOutLocation: json['check_out_location']?.toString(),
      lateMinutes: _asInt(json['late_minutes']),
      workhours: json['workhours']?.toString() ?? '0',
      overtimeHours: json['overtime_hours']?.toString() ?? '0',
      isRegularized: json['is_regularized'] as bool? ?? false,
      notes: json['notes']?.toString(),
      displayNotes: json['display_notes']?.toString(),
      manuallyAttendanceNotes: json['manually_attendance_notes']?.toString(),
      leaveId: json['leave_id']?.toString(),
      isLocked: json['is_locked'] as bool? ?? false,
      lockedAt: json['locked_at'] == null
          ? null
          : DateTime.tryParse(json['locked_at'].toString()),
      lockedBy: json['locked_by']?.toString(),
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'].toString()),
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.tryParse(json['updated_at'].toString()),
      createdBy: createdByRaw is Map<String, dynamic> && createdByRaw.isNotEmpty
          ? AttendanceRecordUserRefModel.fromJson(createdByRaw)
          : null,
      updatedBy: updatedByRaw is Map<String, dynamic> && updatedByRaw.isNotEmpty
          ? AttendanceRecordUserRefModel.fromJson(updatedByRaw)
          : null,
      designation: json['designation']?.toString(),
      employeeDepartment: json['employee_department']?.toString(),
      employeeLocation: json['employee_location']?.toString(),
      leaveDetails: json['leave_details'] is Map<String, dynamic>
          ? AttendanceRecordLeaveDetailsModel.fromJson(json['leave_details'])
          : null,
      regularizationDetails: json['regularization_details'] is Map<String, dynamic>
          ? AttendanceRecordRegularizationDetailsModel.fromJson(json['regularization_details'])
          : null,
    );
  }
}

class AttendanceRecordsPaginatedData {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<AttendanceRecordListItemModel> results;

  AttendanceRecordsPaginatedData({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory AttendanceRecordsPaginatedData.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return AttendanceRecordsPaginatedData(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(AttendanceRecordListItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

class AttendanceRecordsSummaryModel {
  final int totalRecords;
  final int presentCount;
  final int lateCount;
  final int halfDayCount;
  final int onLeaveCount;
  final int holidayCount;
  final int exchangedLeaveCount;
  final int absentCount;

  AttendanceRecordsSummaryModel({
    required this.totalRecords,
    required this.presentCount,
    required this.lateCount,
    required this.halfDayCount,
    required this.onLeaveCount,
    required this.holidayCount,
    required this.exchangedLeaveCount,
    required this.absentCount,
  });

  factory AttendanceRecordsSummaryModel.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordsSummaryModel(
      totalRecords: _asInt(json['total_records']),
      presentCount: _asInt(json['present_count']),
      lateCount: _asInt(json['late_count']),
      halfDayCount: _asInt(json['half_day_count']),
      onLeaveCount: _asInt(json['on_leave_count']),
      holidayCount: _asInt(json['holiday_count']),
      exchangedLeaveCount: _asInt(json['exchanged_leave_count']),
      absentCount: _asInt(json['absent_count']),
    );
  }

  factory AttendanceRecordsSummaryModel.empty() =>
      AttendanceRecordsSummaryModel(
        totalRecords: 0,
        presentCount: 0,
        lateCount: 0,
        halfDayCount: 0,
        onLeaveCount: 0,
        holidayCount: 0,
        exchangedLeaveCount: 0,
        absentCount: 0,
      );
}

class AttendanceRecordsListResponseModel {
  final String date;
  final bool isLocked;
  final String? weekday;
  final bool isHoliday;
  final String? holidayName;
  final Map<String, dynamic>? holidayInfo;
  final AttendanceRecordsPaginatedData paginatedData;
  final AttendanceRecordsSummaryModel summary;

  AttendanceRecordsListResponseModel({
    required this.date,
    required this.isLocked,
    this.weekday,
    required this.isHoliday,
    this.holidayName,
    this.holidayInfo,
    required this.paginatedData,
    required this.summary,
  });

  factory AttendanceRecordsListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceRecordsListResponseModel(
      date: json['date'] as String? ?? '',
      isLocked: json['is_locked'] as bool? ?? false,
      weekday: json['weekday']?.toString(),
      isHoliday: json['is_holiday'] as bool? ?? false,
      holidayName: json['holiday_name']?.toString(),
      holidayInfo: json['holiday_info'] is Map<String, dynamic>
          ? json['holiday_info'] as Map<String, dynamic>
          : null,
      paginatedData: json['paginated_data'] is Map<String, dynamic>
          ? AttendanceRecordsPaginatedData.fromJson(json['paginated_data'])
          : AttendanceRecordsPaginatedData(
              count: 0,
              totalPages: 1,
              currentPage: 1,
              pageSize: 20,
              results: const [],
            ),
      summary: json['summary'] is Map<String, dynamic>
          ? AttendanceRecordsSummaryModel.fromJson(json['summary'])
          : AttendanceRecordsSummaryModel.empty(),
    );
  }
}

// ── Audit History Module Data ─────────────────────────────────────────────────

class AttendanceRecordsHistoryByIdData {
  final String? modelName;
  final String? employeeName;
  final String? date;

  AttendanceRecordsHistoryByIdData({
    this.modelName,
    this.employeeName,
    this.date,
  });

  factory AttendanceRecordsHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordsHistoryByIdData(
      modelName: json['model_name']?.toString(),
      employeeName: (json['employee_name'] ?? json['employee_full_name'])
          ?.toString(),
      date: json['date']?.toString(),
    );
  }
}
