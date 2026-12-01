import '../utils_paginated_list_model.dart';
import 'manual_attendance_models.dart' show ManualAttendanceLeavePolicyModel;

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic value, [double fallback = 0]) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? fallback;

DateTime _asDate(dynamic value) =>
    DateTime.tryParse(value?.toString() ?? '') ?? DateTime(1970);

Map<String, dynamic> _asJsonMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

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
/// populated when its corresponding query-param flag was requested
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

  AttendanceRecordRegularizationDetailsModel({
    required this.appliedForRegularization,
    this.link,
  });

  factory AttendanceRecordRegularizationDetailsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceRecordRegularizationDetailsModel(
      appliedForRegularization:
          json['applied_for_regularization'] as bool? ?? false,
      link: json['link']?.toString(),
    );
  }
}

AttendanceRecordLeaveDetailsModel? _leaveDetails(Map<String, dynamic> json) {
  final raw = json['leave_details'];
  return raw is Map<String, dynamic>
      ? AttendanceRecordLeaveDetailsModel.fromJson(raw)
      : null;
}

AttendanceRecordRegularizationDetailsModel? _regularizationDetails(
  Map<String, dynamic> json,
) {
  final raw = json['regularization_details'];
  return raw is Map<String, dynamic>
      ? AttendanceRecordRegularizationDetailsModel.fromJson(raw)
      : null;
}

/// The `leave` object embedded in a manual-attendance list item's
/// `attendance_record`. Only populated for employees currently on leave —
/// an empty object otherwise (parsed as `null`). Not present at all in the
/// `/attendance-records/` list response.
class AttendanceRecordLeaveModel {
  final int? id;
  final String? leaveTypeName;

  AttendanceRecordLeaveModel({this.id, this.leaveTypeName});

  factory AttendanceRecordLeaveModel.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordLeaveModel(
      id: json['id'] == null ? null : _asInt(json['id']),
      leaveTypeName: json['leave_type_name']?.toString(),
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
  final int? leaveId;
  final bool isLocked;

  /// `provisional` when the punch data behind the row may be incomplete.
  final String? dataConfidence;
  final String? provisionalReason;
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

  /// Only ever populated by the manual-attendance list response, for an
  /// employee currently on leave. Always `null` for `/attendance-records/`.
  final AttendanceRecordLeaveModel? leave;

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
    this.dataConfidence,
    this.provisionalReason,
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
    this.regularizationDetails,
    this.leave,
  });

  bool get isProvisional => dataConfidence == 'provisional';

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
      leaveId: json['leave_id'] as int?,
      isLocked: json['is_locked'] as bool? ?? false,
      dataConfidence: json['data_confidence']?.toString(),
      provisionalReason: json['provisional_reason']?.toString(),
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
      designation: json['designation'] as String?,
      employeeDepartment: json['employee_department'] as String?,
      employeeLocation: json['employee_location'] as String?,
      leaveDetails: _leaveDetails(json),
      regularizationDetails: _regularizationDetails(json),
      leave:
          json['leave'] is Map<String, dynamic> &&
              (json['leave'] as Map).isNotEmpty
          ? AttendanceRecordLeaveModel.fromJson(json['leave'])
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

// ── Attendance Analytics ─────────────────────────────────────────────────────

class AttendanceAnalyticsDayModel {
  final String date;
  final String weekday;
  final bool isLocked;
  final bool isHoliday;
  final String? holidayName;
  final Map<String, dynamic>? holidayInfo;

  const AttendanceAnalyticsDayModel({
    required this.date,
    required this.weekday,
    required this.isLocked,
    required this.isHoliday,
    this.holidayName,
    this.holidayInfo,
  });

  factory AttendanceAnalyticsDayModel.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsDayModel(
      date: json['date']?.toString() ?? '',
      weekday: json['weekday']?.toString() ?? '',
      isLocked: json['is_locked'] as bool? ?? false,
      isHoliday: json['is_holiday'] as bool? ?? false,
      holidayName: json['holiday_name']?.toString(),
      holidayInfo: json['holiday_info'] is Map
          ? _asJsonMap(json['holiday_info'])
          : null,
    );
  }
}

class AttendanceAnalyticsHeadcountModel {
  final int total;
  final int scheduled;
  final int attended;
  final int present;
  final int absent;
  final int late;
  final int halfDay;
  final int onLeave;
  final int exchangedLeave;
  final int holiday;

  const AttendanceAnalyticsHeadcountModel({
    required this.total,
    required this.scheduled,
    required this.attended,
    required this.present,
    required this.absent,
    required this.late,
    required this.halfDay,
    required this.onLeave,
    required this.exchangedLeave,
    required this.holiday,
  });

  factory AttendanceAnalyticsHeadcountModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceAnalyticsHeadcountModel(
      total: _asInt(json['total']),
      scheduled: _asInt(json['scheduled']),
      attended: _asInt(json['attended']),
      present: _asInt(json['present']),
      absent: _asInt(json['absent']),
      late: _asInt(json['late']),
      halfDay: _asInt(json['half_day']),
      onLeave: _asInt(json['on_leave']),
      exchangedLeave: _asInt(json['exchanged_leave']),
      holiday: _asInt(json['holiday']),
    );
  }
}

class AttendanceAnalyticsRatesModel {
  final double attendanceRate;
  final double absenceRate;
  final double punctualityRate;
  final double halfDayRate;

  const AttendanceAnalyticsRatesModel({
    required this.attendanceRate,
    required this.absenceRate,
    required this.punctualityRate,
    required this.halfDayRate,
  });

  factory AttendanceAnalyticsRatesModel.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsRatesModel(
      attendanceRate: _asDouble(json['attendance_rate']),
      absenceRate: _asDouble(json['absence_rate']),
      punctualityRate: _asDouble(json['punctuality_rate']),
      halfDayRate: _asDouble(json['half_day_rate']),
    );
  }
}

class AttendanceAnalyticsStatusModel {
  final String status;
  final String label;
  final int count;

  const AttendanceAnalyticsStatusModel({
    required this.status,
    required this.label,
    required this.count,
  });

  factory AttendanceAnalyticsStatusModel.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsStatusModel(
      status: json['status']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      count: _asInt(json['count']),
    );
  }
}

class AttendanceAnalyticsLateEmployeeModel {
  final String pk;
  final String employeeId;
  final String name;
  final int lateMinutes;

  const AttendanceAnalyticsLateEmployeeModel({
    required this.pk,
    required this.employeeId,
    required this.name,
    required this.lateMinutes,
  });

  factory AttendanceAnalyticsLateEmployeeModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceAnalyticsLateEmployeeModel(
      pk: json['pk']?.toString() ?? '',
      employeeId: json['employee_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      lateMinutes: _asInt(json['late_minutes']),
    );
  }
}

class AttendanceAnalyticsPunctualityModel {
  final int lateCount;
  final int totalLateMinutes;
  final double averageLateMinutes;
  final List<AttendanceAnalyticsLateEmployeeModel> worstLate;

  const AttendanceAnalyticsPunctualityModel({
    required this.lateCount,
    required this.totalLateMinutes,
    required this.averageLateMinutes,
    required this.worstLate,
  });

  factory AttendanceAnalyticsPunctualityModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceAnalyticsPunctualityModel(
      lateCount: _asInt(json['late_count']),
      totalLateMinutes: _asInt(json['total_late_minutes']),
      averageLateMinutes: _asDouble(json['avg_late_minutes']),
      worstLate: (json['worst_late'] as List? ?? const [])
          .map(
            (item) =>
                AttendanceAnalyticsLateEmployeeModel.fromJson(_asJsonMap(item)),
          )
          .toList(growable: false),
    );
  }
}

class AttendanceAnalyticsShortDayEmployeeModel {
  final String pk;
  final String employeeId;
  final String name;
  final double workhours;

  const AttendanceAnalyticsShortDayEmployeeModel({
    required this.pk,
    required this.employeeId,
    required this.name,
    required this.workhours,
  });

  factory AttendanceAnalyticsShortDayEmployeeModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceAnalyticsShortDayEmployeeModel(
      pk: json['pk']?.toString() ?? '',
      employeeId: json['employee_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      workhours: _asDouble(json['workhours']),
    );
  }
}

class AttendanceAnalyticsHoursModel {
  final double standardWorkHours;
  final double shortDayThreshold;
  final double totalWorkhours;
  final double averageWorkhours;
  final double totalOvertimeHours;
  final int overtimeEmployeeCount;
  final int shortDayCount;
  final List<AttendanceAnalyticsShortDayEmployeeModel> shortestDays;

  const AttendanceAnalyticsHoursModel({
    required this.standardWorkHours,
    required this.shortDayThreshold,
    required this.totalWorkhours,
    required this.averageWorkhours,
    required this.totalOvertimeHours,
    required this.overtimeEmployeeCount,
    required this.shortDayCount,
    required this.shortestDays,
  });

  factory AttendanceAnalyticsHoursModel.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsHoursModel(
      standardWorkHours: _asDouble(json['standard_work_hours']),
      shortDayThreshold: _asDouble(json['short_day_threshold']),
      totalWorkhours: _asDouble(json['total_workhours']),
      averageWorkhours: _asDouble(json['avg_workhours']),
      totalOvertimeHours: _asDouble(json['total_overtime_hours']),
      overtimeEmployeeCount: _asInt(json['overtime_employee_count']),
      shortDayCount: _asInt(json['short_day_count']),
      shortestDays: (json['shortest_days'] as List? ?? const [])
          .map(
            (item) => AttendanceAnalyticsShortDayEmployeeModel.fromJson(
              _asJsonMap(item),
            ),
          )
          .toList(growable: false),
    );
  }
}

class AttendanceAnalyticsCoverageModel {
  final int missingCheckout;
  final int provisional;
  final int unverified;
  final int manualEntries;
  final int regularized;
  final int locked;
  final String? coverageTrackedFrom;
  final bool dayCovered;

  const AttendanceAnalyticsCoverageModel({
    required this.missingCheckout,
    required this.provisional,
    required this.unverified,
    required this.manualEntries,
    required this.regularized,
    required this.locked,
    this.coverageTrackedFrom,
    required this.dayCovered,
  });

  factory AttendanceAnalyticsCoverageModel.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsCoverageModel(
      missingCheckout: _asInt(json['missing_checkout']),
      provisional: _asInt(json['provisional']),
      unverified: _asInt(json['unverified']),
      manualEntries: _asInt(json['manual_entries']),
      regularized: _asInt(json['regularized']),
      locked: _asInt(json['locked']),
      coverageTrackedFrom: json['coverage_tracked_from']?.toString(),
      dayCovered: json['day_covered'] as bool? ?? false,
    );
  }
}

class AttendanceAnalyticsBreakdownModel {
  final int? id;
  final String name;
  final int total;
  final int scheduled;
  final int attended;
  final int absent;
  final int late;
  final int onLeave;
  final double attendanceRate;
  final double absenceRate;

  const AttendanceAnalyticsBreakdownModel({
    this.id,
    required this.name,
    required this.total,
    required this.scheduled,
    required this.attended,
    required this.absent,
    required this.late,
    required this.onLeave,
    required this.attendanceRate,
    required this.absenceRate,
  });

  factory AttendanceAnalyticsBreakdownModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceAnalyticsBreakdownModel(
      id: json['id'] == null ? null : _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      total: _asInt(json['total']),
      scheduled: _asInt(json['scheduled']),
      attended: _asInt(json['attended']),
      absent: _asInt(json['absent']),
      late: _asInt(json['late']),
      onLeave: _asInt(json['on_leave']),
      attendanceRate: _asDouble(json['attendance_rate']),
      absenceRate: _asDouble(json['absence_rate']),
    );
  }
}

class AttendanceAnalyticsTrendModel {
  final String date;
  final int scheduled;
  final int attended;
  final int absent;
  final int late;
  final double attendanceRate;

  const AttendanceAnalyticsTrendModel({
    required this.date,
    required this.scheduled,
    required this.attended,
    required this.absent,
    required this.late,
    required this.attendanceRate,
  });

  factory AttendanceAnalyticsTrendModel.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsTrendModel(
      date: json['date']?.toString() ?? '',
      scheduled: _asInt(json['scheduled']),
      attended: _asInt(json['attended']),
      absent: _asInt(json['absent']),
      late: _asInt(json['late']),
      attendanceRate: _asDouble(json['attendance_rate']),
    );
  }
}

class AttendanceAnalyticsModel {
  final AttendanceAnalyticsDayModel day;
  final AttendanceAnalyticsHeadcountModel headcount;
  final AttendanceAnalyticsRatesModel rates;
  final List<AttendanceAnalyticsStatusModel> statusBreakdown;
  final AttendanceAnalyticsPunctualityModel punctuality;
  final AttendanceAnalyticsHoursModel hours;
  final AttendanceAnalyticsCoverageModel coverage;
  final List<AttendanceAnalyticsBreakdownModel> departmentBreakdown;
  final List<AttendanceAnalyticsBreakdownModel> locationBreakdown;
  final List<AttendanceAnalyticsTrendModel> trend;

  const AttendanceAnalyticsModel({
    required this.day,
    required this.headcount,
    required this.rates,
    required this.statusBreakdown,
    required this.punctuality,
    required this.hours,
    required this.coverage,
    required this.departmentBreakdown,
    required this.locationBreakdown,
    required this.trend,
  });

  factory AttendanceAnalyticsModel.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsModel(
      day: AttendanceAnalyticsDayModel.fromJson(_asJsonMap(json['day'])),
      headcount: AttendanceAnalyticsHeadcountModel.fromJson(
        _asJsonMap(json['headcount']),
      ),
      rates: AttendanceAnalyticsRatesModel.fromJson(_asJsonMap(json['rates'])),
      statusBreakdown: (json['status_breakdown'] as List? ?? const [])
          .map(
            (item) => AttendanceAnalyticsStatusModel.fromJson(_asJsonMap(item)),
          )
          .toList(growable: false),
      punctuality: AttendanceAnalyticsPunctualityModel.fromJson(
        _asJsonMap(json['punctuality']),
      ),
      hours: AttendanceAnalyticsHoursModel.fromJson(_asJsonMap(json['hours'])),
      coverage: AttendanceAnalyticsCoverageModel.fromJson(
        _asJsonMap(json['coverage']),
      ),
      departmentBreakdown: (json['department_breakdown'] as List? ?? const [])
          .map(
            (item) =>
                AttendanceAnalyticsBreakdownModel.fromJson(_asJsonMap(item)),
          )
          .toList(growable: false),
      locationBreakdown: (json['location_breakdown'] as List? ?? const [])
          .map(
            (item) =>
                AttendanceAnalyticsBreakdownModel.fromJson(_asJsonMap(item)),
          )
          .toList(growable: false),
      trend: (json['trend'] as List? ?? const [])
          .map(
            (item) => AttendanceAnalyticsTrendModel.fromJson(_asJsonMap(item)),
          )
          .toList(growable: false),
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

// ── Attendance Employee Report Models ─────────────────────────────────────────────────

class ReportEmployeeInfoModel {
  final String employeeId;
  final String fullName;
  final String firstName;
  final String lastName;
  final String? department;
  final String company;

  ReportEmployeeInfoModel({
    required this.employeeId,
    required this.fullName,
    required this.firstName,
    required this.lastName,
    this.department,
    required this.company,
  });

  factory ReportEmployeeInfoModel.fromJson(Map<String, dynamic> json) {
    return ReportEmployeeInfoModel(
      employeeId: json['employee_id'] as String? ?? 'N/A',
      fullName: json['full_name'] as String? ?? 'N/A',
      firstName: json['first_name'] as String? ?? 'N/A',
      lastName: json['last_name'] as String? ?? 'N/A',
      department: json['department'] as String?,
      company: json['company'] as String? ?? 'N/A',
    );
  }
}

class ReportPeriodModel {
  final String? month;
  final DateTime fromDate;
  final DateTime toDate;
  final int totalDays;
  final int workingDays;
  final int weekends;
  final int holidays;

  ReportPeriodModel({
    this.month,
    required this.fromDate,
    required this.toDate,
    required this.totalDays,
    required this.workingDays,
    required this.weekends,
    required this.holidays,
  });

  factory ReportPeriodModel.fromJson(Map<String, dynamic> json) {
    return ReportPeriodModel(
      month: json['month']?.toString(),
      fromDate: _asDate(json['start_date'] ?? json['week_start']),
      toDate: _asDate(json['end_date'] ?? json['week_end']),
      totalDays: _asInt(json['total_days']),
      workingDays: _asInt(json['working_days']),
      weekends: _asInt(json['weekends']),
      holidays: _asInt(json['holidays']),
    );
  }
}

class AttendanceWorkScheduleModel {
  final double dutyDurationHours;
  final String shiftStart;
  final String shiftEnd;
  final bool isNightShift;

  AttendanceWorkScheduleModel({
    required this.dutyDurationHours,
    required this.shiftStart,
    required this.shiftEnd,
    required this.isNightShift,
  });

  factory AttendanceWorkScheduleModel.fromJson(Map<String, dynamic> json) {
    return AttendanceWorkScheduleModel(
      dutyDurationHours: _asDouble(json['duty_duration_hours']),
      shiftStart: json['shift_start']?.toString() ?? 'N/A',
      shiftEnd: json['shift_end']?.toString() ?? 'N/A',
      isNightShift: json['is_night_shift'] as bool? ?? false,
    );
  }
}

class AttendanceRecordSummaryModelNew {
  final int totalDays;
  final int workingDays;
  final int weekends;
  final int holidays;
  final int presentDays;
  final int absentDays;
  final int lateDays;
  final int halfDays;
  final int onLeaveDays;
  final int noRecordDays;
  final String attendancePercentage;

  AttendanceRecordSummaryModelNew({
    required this.totalDays,
    required this.workingDays,
    required this.weekends,
    required this.holidays,
    required this.presentDays,
    required this.absentDays,
    required this.lateDays,
    required this.halfDays,
    required this.onLeaveDays,
    required this.noRecordDays,
    required this.attendancePercentage,
  });

  factory AttendanceRecordSummaryModelNew.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordSummaryModelNew(
      totalDays: _asInt(json['total_days']),
      workingDays: _asInt(json['working_days']),
      weekends: _asInt(json['weekends']),
      holidays: _asInt(json['holidays']),
      presentDays: _asInt(json['present_days']),
      absentDays: _asInt(json['absent_days']),
      lateDays: _asInt(json['late_days']),
      halfDays: _asInt(json['half_days']),
      onLeaveDays: _asInt(json['on_leave_days']),
      noRecordDays: _asInt(json['no_record_days']),
      attendancePercentage: json['attendance_percentage']?.toString() ?? '0%',
    );
  }
}

class AttendanceTimeSummaryModel {
  final double totalWorkedHours;
  final double totalRegularHours;
  final double totalOvertimeHours;
  final double totalLateHours;
  final int lateDaysCount;
  final double averageDailyHours;

  AttendanceTimeSummaryModel({
    required this.totalWorkedHours,
    required this.totalRegularHours,
    required this.totalOvertimeHours,
    required this.totalLateHours,
    required this.lateDaysCount,
    required this.averageDailyHours,
  });

  factory AttendanceTimeSummaryModel.fromJson(Map<String, dynamic> json) {
    return AttendanceTimeSummaryModel(
      totalWorkedHours: _asDouble(json['total_worked_hours']),
      totalRegularHours: _asDouble(json['total_regular_hours']),
      totalOvertimeHours: _asDouble(json['total_overtime_hours']),
      totalLateHours: _asDouble(json['total_late_hours']),
      lateDaysCount: _asInt(json['late_days_count']),
      averageDailyHours: _asDouble(json['average_daily_hours']),
    );
  }
}

class HolidayModel {
  final DateTime date;
  final String name;
  final String type;

  HolidayModel({required this.date, required this.name, required this.type});

  factory HolidayModel.fromJson(Map<String, dynamic> json) {
    return HolidayModel(
      date: _asDate(json['date']),
      name: json['name']?.toString() ?? 'Holiday',
      type: json['type']?.toString() ?? 'unknown',
    );
  }
}

class HolidayDetailsModel {
  final int totalHolidays;
  final List<HolidayModel> holidayList;

  HolidayDetailsModel({required this.totalHolidays, required this.holidayList});

  factory HolidayDetailsModel.fromJson(Map<String, dynamic> json) {
    return HolidayDetailsModel(
      totalHolidays: _asInt(json['total_holidays']),
      holidayList: (json['holiday_list'] as List? ?? const [])
          .map((element) => HolidayModel.fromJson(_asJsonMap(element)))
          .toList(growable: false),
    );
  }
}

class WeekendDetailsModel {
  final int totalWeekends;
  final List<DateTime> weekendDates;

  WeekendDetailsModel({
    required this.totalWeekends,
    required this.weekendDates,
  });

  factory WeekendDetailsModel.fromJson(Map<String, dynamic> json) {
    return WeekendDetailsModel(
      totalWeekends: _asInt(json['total_weekends']),
      weekendDates: (json['weekend_dates'] as List? ?? const [])
          .map(_asDate)
          .toList(growable: false),
    );
  }
}

class BaseAttendanceDataModel {
  final String clockIn;
  final String clockOut;
  final double totalWorkedHours;
  final double regularHours;
  final double overtimeHours;
  final int lateMinutes;
  final String status;
  final String notes;
  final String checkInLocation;
  final String checkOutLocation;

  /// A request for this day that is still awaiting a decision.
  final AttendanceRecordLeaveDetailsModel? leaveDetails;
  final AttendanceRecordRegularizationDetailsModel? regularizationDetails;

  BaseAttendanceDataModel({
    required this.clockIn,
    required this.clockOut,
    required this.totalWorkedHours,
    required this.regularHours,
    required this.overtimeHours,
    required this.lateMinutes,
    required this.status,
    required this.notes,
    required this.checkInLocation,
    required this.checkOutLocation,
    this.leaveDetails,
    this.regularizationDetails,
  });

  factory BaseAttendanceDataModel.fromJson(Map<String, dynamic> json) {
    return BaseAttendanceDataModel(
      clockIn: json['clock_in']?.toString() ?? 'N/A',
      clockOut: json['clock_out']?.toString() ?? 'N/A',
      totalWorkedHours: _asDouble(json['total_worked_hours']),
      regularHours: _asDouble(json['regular_hours']),
      overtimeHours: _asDouble(json['overtime_hours']),
      lateMinutes: _asInt(json['late_minutes']),
      status: json['status']?.toString() ?? 'No Record',
      notes: json['notes']?.toString() ?? '',
      checkInLocation: json['check_in_location']?.toString() ?? 'N/A',
      checkOutLocation: json['check_out_location']?.toString() ?? 'N/A',
      leaveDetails: _leaveDetails(json),
      regularizationDetails: _regularizationDetails(json),
    );
  }
}

class DailyAttendanceDataModel extends BaseAttendanceDataModel {
  final double lateHours;

  DailyAttendanceDataModel({
    required super.clockIn,
    required super.clockOut,
    required super.totalWorkedHours,
    required super.regularHours,
    required super.overtimeHours,
    required super.lateMinutes,
    required super.status,
    required super.notes,
    required super.checkInLocation,
    required super.checkOutLocation,
    super.leaveDetails,
    super.regularizationDetails,
    required this.lateHours,
  });

  factory DailyAttendanceDataModel.fromJson(Map<String, dynamic> json) {
    return DailyAttendanceDataModel(
      clockIn: json['clock_in']?.toString() ?? 'N/A',
      clockOut: json['clock_out']?.toString() ?? 'N/A',
      totalWorkedHours: _asDouble(json['total_worked_hours']),
      regularHours: _asDouble(json['regular_hours']),
      overtimeHours: _asDouble(json['overtime_hours']),
      lateMinutes: _asInt(json['late_minutes']),
      status: json['status']?.toString() ?? 'No Record',
      notes: json['notes']?.toString() ?? '',
      checkInLocation: json['check_in_location']?.toString() ?? 'N/A',
      checkOutLocation: json['check_out_location']?.toString() ?? 'N/A',
      lateHours: _asDouble(json['late_hours']),
      leaveDetails: _leaveDetails(json),
      regularizationDetails: _regularizationDetails(json),
    );
  }
}

class WeeklyMonthlyAttendanceDataModel extends BaseAttendanceDataModel {
  final DateTime date;
  final String weekday;
  final String dutyDurationHours;
  final bool isWeekend;
  final bool isHoliday;
  final bool isNonWorkingDay;
  final dynamic holidayInfo;

  // The raw values the report editor works from: the display fields above
  // (capitalised status, `HH:MM:SS` or `--:--:--`) can't be sent back.

  final bool hasRecord;
  final String? rawStatus;
  final bool isLocked;

  /// The policy of the approved leave behind an on-leave day.
  final int? leaveId;
  final String? leaveTypeName;
  final String? clockInHm;
  final String? clockOutHm;

  WeeklyMonthlyAttendanceDataModel({
    required super.clockIn,
    required super.clockOut,
    required super.totalWorkedHours,
    required super.regularHours,
    required super.overtimeHours,
    required super.lateMinutes,
    required super.status,
    required super.notes,
    required super.checkInLocation,
    required super.checkOutLocation,
    super.leaveDetails,
    super.regularizationDetails,
    required this.date,
    required this.weekday,
    required this.dutyDurationHours,
    required this.isWeekend,
    required this.isHoliday,
    required this.isNonWorkingDay,
    this.holidayInfo,
    this.hasRecord = false,
    this.rawStatus,
    this.isLocked = false,
    this.leaveId,
    this.leaveTypeName,
    this.clockInHm,
    this.clockOutHm,
  });

  factory WeeklyMonthlyAttendanceDataModel.fromJson(Map<String, dynamic> json) {
    return WeeklyMonthlyAttendanceDataModel(
      clockIn: json['clock_in']?.toString() ?? 'N/A',
      clockOut: json['clock_out']?.toString() ?? 'N/A',
      totalWorkedHours: _asDouble(json['total_worked_hours']),
      regularHours: _asDouble(json['regular_hours']),
      overtimeHours: _asDouble(json['overtime_hours']),
      lateMinutes: _asInt(json['late_minutes']),
      status: json['status']?.toString() ?? 'No Record',
      notes: json['notes']?.toString() ?? '',
      checkInLocation: json['check_in_location']?.toString() ?? 'N/A',
      checkOutLocation: json['check_out_location']?.toString() ?? 'N/A',
      date: _asDate(json['date']),
      weekday: json['weekday']?.toString() ?? '',
      dutyDurationHours: json['duty_duration_hours']?.toString() ?? '0.00',
      isWeekend: json['is_weekend'] as bool? ?? false,
      isHoliday: json['is_holiday'] as bool? ?? false,
      isNonWorkingDay: json['is_non_working_day'] as bool? ?? false,
      holidayInfo: json['holiday_info'],
      hasRecord: json['has_record'] == true,
      rawStatus: json['raw_status']?.toString(),
      isLocked: json['is_locked'] == true,
      leaveId: int.tryParse(json['leave_id']?.toString() ?? ''),
      leaveTypeName: json['leave_type_name']?.toString(),
      clockInHm: json['clock_in_hm']?.toString(),
      clockOutHm: json['clock_out_hm']?.toString(),
      leaveDetails: _leaveDetails(json),
      regularizationDetails: _regularizationDetails(json),
    );
  }
}

/// One device punch, as the daily report and a record's detail list it.
class AttendancePunchModel {
  final String time;
  final String? dateTime;
  final String? state;
  final String? location;
  final String? terminal;

  const AttendancePunchModel({
    required this.time,
    this.dateTime,
    this.state,
    this.location,
    this.terminal,
  });

  factory AttendancePunchModel.fromJson(Map<String, dynamic> json) {
    return AttendancePunchModel(
      time: json['time']?.toString() ?? '',
      dateTime: json['date_time']?.toString(),
      state: json['punch_state']?.toString(),
      location: json['location']?.toString(),
      terminal: json['terminal']?.toString(),
    );
  }

  static List<AttendancePunchModel> listFrom(dynamic raw) =>
      (raw as List? ?? const [])
          .map((item) => AttendancePunchModel.fromJson(_asJsonMap(item)))
          .toList(growable: false);
}

class AttendanceRecordShiftModel {
  final String? startTime;
  final String? endTime;
  final bool isNightShift;
  final bool is24HourShift;

  /// No work schedule was found, so a default shift was assumed.
  final bool isAssumed;

  /// The punch times the day accepts.
  final String? punchWindowStart;
  final String? punchWindowEnd;

  const AttendanceRecordShiftModel({
    this.startTime,
    this.endTime,
    this.isNightShift = false,
    this.is24HourShift = false,
    this.isAssumed = false,
    this.punchWindowStart,
    this.punchWindowEnd,
  });

  factory AttendanceRecordShiftModel.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordShiftModel(
      startTime: json['start_time']?.toString(),
      endTime: json['end_time']?.toString(),
      isNightShift: json['is_night_shift'] == true,
      is24HourShift: json['is_24_hour_shift'] == true,
      isAssumed: json['source'] == 'default',
      punchWindowStart: json['punch_window_start']?.toString(),
      punchWindowEnd: json['punch_window_end']?.toString(),
    );
  }
}

/// One attendance record with its punches (`attendance-records/{id}/detail/`).
class AttendanceRecordDetailModel {
  final String notes;
  final String remarks;
  final int totalPunches;
  final List<AttendancePunchModel> punches;
  final String? firstCheckIn;
  final String? lastCheckOut;
  final AttendanceRecordShiftModel? shift;

  const AttendanceRecordDetailModel({
    this.notes = '',
    this.remarks = '',
    this.totalPunches = 0,
    this.punches = const [],
    this.firstCheckIn,
    this.lastCheckOut,
    this.shift,
  });

  /// There is something to summarise: punches, or the record's own times.
  bool get hasPunchData =>
      punches.isNotEmpty || firstCheckIn != null || lastCheckOut != null;

  factory AttendanceRecordDetailModel.fromJson(Map<String, dynamic> json) {
    String text(String key) => json[key]?.toString().trim() ?? '';
    String? firstOf(String first, String second) =>
        json[first]?.toString() ?? json[second]?.toString();

    // `diplay_notes` is the spelling the endpoint has always returned.
    var notes = text('display_notes');
    if (notes.isEmpty) notes = text('diplay_notes');
    if (notes.isEmpty) notes = text('notes');
    // The server heads the punch block even when there is nothing under it.
    if (notes == 'Punches:') notes = '';

    final punches = AttendancePunchModel.listFrom(json['punches']);
    final shift = json['shift'];
    return AttendanceRecordDetailModel(
      notes: notes,
      remarks: text('manually_attendance_notes'),
      totalPunches: json['total_punches'] == null
          ? punches.length
          : _asInt(json['total_punches']),
      punches: punches,
      firstCheckIn: firstOf('first_check_in', 'check_in_time'),
      lastCheckOut: firstOf('last_check_out', 'check_out_time'),
      shift: shift is Map<String, dynamic>
          ? AttendanceRecordShiftModel.fromJson(shift)
          : null,
    );
  }
}

class EmployeeDailyReportModel {
  final bool strictAttendanceMode;
  final ReportEmployeeInfoModel employeeInfo;
  final DateTime date;
  final String weekday;
  final DailyAttendanceDataModel attendanceData;

  /// The day's punches, or null when the server sends no punch block.
  final List<AttendancePunchModel>? punches;

  /// Why the punches could not be read, which is not the same as none.
  final String? punchError;

  EmployeeDailyReportModel({
    required this.strictAttendanceMode,
    required this.employeeInfo,
    required this.date,
    required this.weekday,
    required this.attendanceData,
    this.punches,
    this.punchError,
  });

  factory EmployeeDailyReportModel.fromJson(Map<String, dynamic> json) {
    final reportDate = _asJsonMap(json['report_date']);
    final punchDetails = json['punch_details'];
    return EmployeeDailyReportModel(
      strictAttendanceMode: json['strict_attendance_mode'] as bool? ?? false,
      employeeInfo: ReportEmployeeInfoModel.fromJson(
        _asJsonMap(json['employee_info']),
      ),
      date: _asDate(reportDate['date']),
      weekday: reportDate['weekday']?.toString() ?? '',
      attendanceData: DailyAttendanceDataModel.fromJson(
        _asJsonMap(json['attendance_data']),
      ),
      punches: punchDetails is Map
          ? AttendancePunchModel.listFrom(punchDetails['all_punch_times'])
          : null,
      punchError: punchDetails is Map
          ? punchDetails['punch_fetch_error']?.toString()
          : null,
    );
  }
}

class EmployeePeriodReportModel {
  final bool strictAttendanceMode;
  final ReportEmployeeInfoModel employeeInfo;
  final ReportPeriodModel reportPeriod;
  final AttendanceWorkScheduleModel workSchedule;
  final AttendanceRecordSummaryModelNew summary;
  final AttendanceTimeSummaryModel timeSummary;
  final HolidayDetailsModel holidayDetails;
  final WeekendDetailsModel weekendDetails;
  final List<WeeklyMonthlyAttendanceDataModel> attendance;

  /// The leave policies an edited day can be put on.
  final List<ManualAttendanceLeavePolicyModel> leavePolicies;

  EmployeePeriodReportModel({
    required this.strictAttendanceMode,
    required this.employeeInfo,
    required this.reportPeriod,
    required this.workSchedule,
    required this.summary,
    required this.timeSummary,
    required this.holidayDetails,
    required this.weekendDetails,
    required this.attendance,
    this.leavePolicies = const [],
  });

  factory EmployeePeriodReportModel.fromJson(Map<String, dynamic> json) {
    final rawAttendance =
        json['daily_attendance'] ?? json['detailed_attendance'];
    return EmployeePeriodReportModel(
      strictAttendanceMode: json['strict_attendance_mode'] as bool? ?? false,
      employeeInfo: ReportEmployeeInfoModel.fromJson(
        _asJsonMap(json['employee_info']),
      ),
      reportPeriod: ReportPeriodModel.fromJson(
        _asJsonMap(json['report_period']),
      ),
      workSchedule: AttendanceWorkScheduleModel.fromJson(
        _asJsonMap(json['work_schedule']),
      ),
      summary: AttendanceRecordSummaryModelNew.fromJson(
        _asJsonMap(json['summary']),
      ),
      timeSummary: AttendanceTimeSummaryModel.fromJson(
        _asJsonMap(json['time_summary']),
      ),
      holidayDetails: HolidayDetailsModel.fromJson(
        _asJsonMap(json['holiday_details']),
      ),
      weekendDetails: WeekendDetailsModel.fromJson(
        _asJsonMap(json['weekend_details']),
      ),
      attendance: (rawAttendance as List? ?? const [])
          .map(
            (item) =>
                WeeklyMonthlyAttendanceDataModel.fromJson(_asJsonMap(item)),
          )
          .toList(growable: false),
      leavePolicies:
          (json['employee_eligible_leave_policies'] as List? ?? const [])
              .map(
                (item) =>
                    ManualAttendanceLeavePolicyModel.fromJson(_asJsonMap(item)),
              )
              .toList(growable: false),
    );
  }
}

// ── Ingestion Health ─────────────────────────────────────────────────────────

class AttendanceIngestHealthIssueModel {
  final String code;
  final String severity;
  final String message;
  final String? adminHint;

  AttendanceIngestHealthIssueModel({
    required this.code,
    required this.severity,
    required this.message,
    this.adminHint,
  });

  factory AttendanceIngestHealthIssueModel.fromJson(Map<String, dynamic> json) {
    return AttendanceIngestHealthIssueModel(
      code: json['code']?.toString() ?? '',
      severity: json['severity']?.toString() ?? 'ok',
      message: json['message']?.toString() ?? '',
      adminHint: json['admin_hint']?.toString(),
    );
  }
}

class AttendanceIngestHealthCompanyModel {
  final String companyId;
  final String companyName;
  final bool configured;
  final bool enabled;
  final String severity;
  final List<AttendanceIngestHealthIssueModel> issues;
  final DateTime? lastPollAt;
  final String? lastPollAge;
  final DateTime? lastReconcileAt;
  final String? lastReconcileAge;
  final int consecutiveFailures;
  final int? punchesToday;
  final String? detail;

  AttendanceIngestHealthCompanyModel({
    required this.companyId,
    required this.companyName,
    required this.configured,
    required this.enabled,
    required this.severity,
    required this.issues,
    this.lastPollAt,
    this.lastPollAge,
    this.lastReconcileAt,
    this.lastReconcileAge,
    required this.consecutiveFailures,
    this.punchesToday,
    this.detail,
  });

  bool get hasIssues => issues.isNotEmpty;

  factory AttendanceIngestHealthCompanyModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceIngestHealthCompanyModel(
      companyId: json['company_id']?.toString() ?? '',
      companyName: json['company_name']?.toString() ?? '',
      configured: json['configured'] as bool? ?? false,
      enabled: json['enabled'] as bool? ?? false,
      severity: json['severity']?.toString() ?? 'ok',
      issues: (json['issues'] as List? ?? const [])
          .map(
            (item) =>
                AttendanceIngestHealthIssueModel.fromJson(_asJsonMap(item)),
          )
          .toList(growable: false),
      lastPollAt: json['last_poll_at'] != null
          ? DateTime.tryParse(json['last_poll_at'].toString())
          : null,
      lastPollAge: json['last_poll_age']?.toString(),
      lastReconcileAt: json['last_reconcile_at'] != null
          ? DateTime.tryParse(json['last_reconcile_at'].toString())
          : null,
      lastReconcileAge: json['last_reconcile_age']?.toString(),
      consecutiveFailures: _asInt(json['consecutive_failures']),
      punchesToday: json['punches_today'] != null
          ? _asInt(json['punches_today'])
          : null,
      detail: json['detail']?.toString(),
    );
  }
}

class AttendanceIngestHealthResponseModel {
  final String severity;
  final bool healthy;
  final DateTime? checkedAt;
  final List<AttendanceIngestHealthCompanyModel> companies;

  AttendanceIngestHealthResponseModel({
    required this.severity,
    required this.healthy,
    this.checkedAt,
    required this.companies,
  });

  /// A user is scoped to a single company/location, so the response's
  /// `companies` list is expected to contain at most one entry.
  AttendanceIngestHealthCompanyModel? get company => companies.firstOrNull;

  factory AttendanceIngestHealthResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceIngestHealthResponseModel(
      severity: json['severity']?.toString() ?? 'ok',
      healthy: json['healthy'] as bool? ?? true,
      checkedAt: json['checked_at'] != null
          ? DateTime.tryParse(json['checked_at'].toString())
          : null,
      companies: (json['companies'] as List? ?? const [])
          .map(
            (item) =>
                AttendanceIngestHealthCompanyModel.fromJson(_asJsonMap(item)),
          )
          .toList(growable: false),
    );
  }

  factory AttendanceIngestHealthResponseModel.empty() =>
      AttendanceIngestHealthResponseModel(
        severity: 'ok',
        healthy: true,
        companies: const [],
      );
}
