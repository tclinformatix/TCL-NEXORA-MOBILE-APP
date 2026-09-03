import 'attendance_records_models.dart';
import '../utils_paginated_list_model.dart';

export 'attendance_records_models.dart' show AttendanceRecordListItemModel;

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

Map<String, dynamic> _asJsonMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

// ── Utils Models ──────────────────────────────────────────────────────────────

class ManualAttendanceCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  ManualAttendanceCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory ManualAttendanceCompanyModel.fromJson(Map<String, dynamic> json) {
    return ManualAttendanceCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

class ManualAttendanceLocationModel {
  final int id;
  final String name;
  final String? locationCode;

  ManualAttendanceLocationModel({
    required this.id,
    required this.name,
    this.locationCode,
  });

  factory ManualAttendanceLocationModel.fromJson(Map<String, dynamic> json) {
    return ManualAttendanceLocationModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      locationCode: json['location_code']?.toString(),
    );
  }
}

class ManualAttendanceDepartmentModel {
  final int id;
  final String name;
  final String? departmentCode;

  ManualAttendanceDepartmentModel({
    required this.id,
    required this.name,
    this.departmentCode,
  });

  factory ManualAttendanceDepartmentModel.fromJson(Map<String, dynamic> json) {
    return ManualAttendanceDepartmentModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      departmentCode: json['department_code']?.toString(),
    );
  }
}

class ManualAttendanceEmployeeRefModel {
  final String employeeId;
  final String firstName;
  final String? middleName;
  final String lastName;
  final String? department;
  final String? designation;

  ManualAttendanceEmployeeRefModel({
    required this.employeeId,
    required this.firstName,
    this.middleName,
    required this.lastName,
    this.department,
    this.designation,
  });

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((e) => e != null && e.isNotEmpty).join(' ').trim();

  factory ManualAttendanceEmployeeRefModel.fromJson(Map<String, dynamic> json) {
    return ManualAttendanceEmployeeRefModel(
      employeeId: json['employee_id']?.toString() ?? '',
      firstName: json['employee_first_name']?.toString() ?? '',
      middleName: json['employee_middle_name']?.toString(),
      lastName: json['employee_last_name']?.toString() ?? '',
      department: json['employee_department__name']?.toString(),
      designation: json['employee_designation__title']?.toString(),
    );
  }
}

class ManualAttendanceLeavePolicyModel {
  final int id;
  final String leaveType;

  ManualAttendanceLeavePolicyModel({required this.id, required this.leaveType});

  factory ManualAttendanceLeavePolicyModel.fromJson(Map<String, dynamic> json) {
    return ManualAttendanceLeavePolicyModel(
      id: _asInt(json['id']),
      leaveType: json['leave_type']?.toString() ?? '',
    );
  }
}

/// Response of `GET /manual-attendance/utils/`. Each field is only populated
/// when its corresponding query-param flag was requested — see
/// `lib/screens/attendance/manual_attendance_api_doc.txt`.
class ManualAttendanceUtilsResponse {
  final List<ManualAttendanceCompanyModel> companies;
  final Map<String, String> statusChoices;
  final UtilsPaginatedList<ManualAttendanceLocationModel>? locations;
  final UtilsPaginatedList<ManualAttendanceDepartmentModel>? departments;
  final UtilsPaginatedList<ManualAttendanceEmployeeRefModel>? employees;
  final UtilsPaginatedList<ManualAttendanceLeavePolicyModel>? leavePolicies;

  ManualAttendanceUtilsResponse({
    required this.companies,
    required this.statusChoices,
    this.locations,
    this.departments,
    this.employees,
    this.leavePolicies,
  });

  factory ManualAttendanceUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>?;
    return ManualAttendanceUtilsResponse(
      companies: (companiesRaw ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ManualAttendanceCompanyModel.fromJson)
          .toList(growable: false),
      statusChoices: _asStringMap(json['status']),
      locations: json['locations'] != null
          ? UtilsPaginatedList.fromJson(
              json['locations'],
              ManualAttendanceLocationModel.fromJson,
            )
          : null,
      departments: json['departments'] != null
          ? UtilsPaginatedList.fromJson(
              json['departments'],
              ManualAttendanceDepartmentModel.fromJson,
            )
          : null,
      employees: json['employees'] != null
          ? UtilsPaginatedList.fromJson(
              json['employees'],
              ManualAttendanceEmployeeRefModel.fromJson,
            )
          : null,
      leavePolicies: json['leave'] != null
          ? UtilsPaginatedList.fromJson(
              json['leave'],
              ManualAttendanceLeavePolicyModel.fromJson,
            )
          : null,
    );
  }
}

// ── List Models ──────────────────────────────────────────────────────────────

class ManualAttendanceNamedRefModel {
  final int? id;
  final String? name;

  ManualAttendanceNamedRefModel({this.id, this.name});

  factory ManualAttendanceNamedRefModel.fromJson(Map<String, dynamic> json) {
    return ManualAttendanceNamedRefModel(
      id: json['id'] == null ? null : _asInt(json['id']),
      // `designation` uses `title` instead of `name`.
      name: (json['name'] ?? json['title'])?.toString(),
    );
  }
}

class ManualAttendanceListItemModel {
  final String employeeId;
  final String fullName;
  final ManualAttendanceNamedRefModel? department;
  final ManualAttendanceNamedRefModel? designation;
  final String? employeeStatus;
  final String? joiningDate;
  final bool isHoliday;

  /// The embedded attendance record for this employee/date — an empty object
  /// in the list response means "no record yet" (→ create), a populated one
  /// means an existing record (→ update). Shares [AttendanceRecordListItemModel]
  /// with the `/attendance-records/` list; the manual payload omits `leave_id`,
  /// `designation`, `employee_department` and `employee_location` (all parse as
  /// `null`) and adds a `leave` object (→ [AttendanceRecordListItemModel.leave]).
  final AttendanceRecordListItemModel? attendanceRecord;

  ManualAttendanceListItemModel({
    required this.employeeId,
    required this.fullName,
    this.department,
    this.designation,
    this.employeeStatus,
    this.joiningDate,
    required this.isHoliday,
    this.attendanceRecord,
  });

  bool get hasRecord => attendanceRecord != null;

  factory ManualAttendanceListItemModel.fromJson(Map<String, dynamic> json) {
    final recordRaw = json['attendance_record'];
    final record = recordRaw is Map<String, dynamic> && recordRaw.isNotEmpty
        ? AttendanceRecordListItemModel.fromJson(recordRaw)
        : null;

    return ManualAttendanceListItemModel(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? '',
      department: json['department'] is Map<String, dynamic>
          ? ManualAttendanceNamedRefModel.fromJson(json['department'])
          : null,
      designation: json['designation'] is Map<String, dynamic>
          ? ManualAttendanceNamedRefModel.fromJson(json['designation'])
          : null,
      employeeStatus: json['status']?.toString(),
      joiningDate: json['joining_date']?.toString(),
      isHoliday: json['is_holiday'] as bool? ?? false,
      attendanceRecord: record,
    );
  }
}

class ManualAttendancePaginatedData {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<ManualAttendanceListItemModel> results;

  ManualAttendancePaginatedData({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory ManualAttendancePaginatedData.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return ManualAttendancePaginatedData(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(ManualAttendanceListItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

class ManualAttendanceListResponseModel {
  final int totalEmployees;
  final ManualAttendancePaginatedData paginatedData;

  ManualAttendanceListResponseModel({
    required this.totalEmployees,
    required this.paginatedData,
  });

  factory ManualAttendanceListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return ManualAttendanceListResponseModel(
      totalEmployees: _asInt(json['total_employees']),
      paginatedData: json['paginated_data'] is Map<String, dynamic>
          ? ManualAttendancePaginatedData.fromJson(json['paginated_data'])
          : ManualAttendancePaginatedData(
              count: 0,
              totalPages: 1,
              currentPage: 1,
              pageSize: 20,
              results: const [],
            ),
    );
  }
}

// ── Audit History Module Data ─────────────────────────────────────────────────

class ManualAttendanceHistoryByIdData {
  final String? modelName;
  final String? employeeName;
  final String? date;

  ManualAttendanceHistoryByIdData({
    this.modelName,
    this.employeeName,
    this.date,
  });

  factory ManualAttendanceHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return ManualAttendanceHistoryByIdData(
      modelName: json['model_name']?.toString(),
      employeeName: (json['employee_name'] ?? json['employee_full_name'])
          ?.toString(),
      date: json['date']?.toString(),
    );
  }
}

// ── Bulk Update Result ────────────────────────────────────────────────────────

class ManualAttendanceBulkUpdateError {
  final String? employeeId;
  final String? date;
  final String error;

  ManualAttendanceBulkUpdateError({
    this.employeeId,
    this.date,
    required this.error,
  });

  factory ManualAttendanceBulkUpdateError.fromJson(Map<String, dynamic> json) {
    return ManualAttendanceBulkUpdateError(
      employeeId: json['employee_id']?.toString(),
      date: json['date']?.toString(),
      error: json['error']?.toString() ?? 'Unknown error',
    );
  }

  String get display {
    final who = [
      if (employeeId != null && employeeId!.isNotEmpty) employeeId,
      if (date != null && date!.isNotEmpty) date,
    ].join(' · ');
    return who.isEmpty ? error : '$who — $error';
  }
}

class ManualAttendanceBulkUpdateResult {
  final int totalEmployees;
  final int totalCreated;
  final int totalUpdated;
  final int errorsCount;
  final List<ManualAttendanceBulkUpdateError> errors;
  final String? message;

  ManualAttendanceBulkUpdateResult({
    required this.totalEmployees,
    required this.totalCreated,
    required this.totalUpdated,
    required this.errorsCount,
    required this.errors,
    this.message,
  });

  bool get hasErrors => errors.isNotEmpty || errorsCount > 0;

  factory ManualAttendanceBulkUpdateResult.fromJson(Map<String, dynamic> json) {
    final summary = _asJsonMap(json['summary']);
    final errorsRaw = json['errors'];
    return ManualAttendanceBulkUpdateResult(
      totalEmployees: _asInt(summary['total_employees']),
      totalCreated: _asInt(summary['total_created']),
      totalUpdated: _asInt(summary['total_updated']),
      errorsCount: _asInt(summary['errors_count']),
      errors: errorsRaw is List
          ? errorsRaw
                .whereType<Map<String, dynamic>>()
                .map(ManualAttendanceBulkUpdateError.fromJson)
                .toList(growable: false)
          : const [],
      message: json['message']?.toString(),
    );
  }
}

// ── Bulk Upload Result ────────────────────────────────────────────────────────

class ManualAttendanceBulkUploadResult {
  final String? message;
  final String? error;
  final List<String> errors;
  final int? totalCreated;
  final int? totalUpdated;

  ManualAttendanceBulkUploadResult({
    this.message,
    this.error,
    this.errors = const [],
    this.totalCreated,
    this.totalUpdated,
  });

  bool get hasError =>
      (error != null && error!.isNotEmpty) || errors.isNotEmpty;

  factory ManualAttendanceBulkUploadResult.fromJson(Map<String, dynamic> json) {
    final summary = _asJsonMap(json['summary']);
    final errorsRaw = json['errors'];
    return ManualAttendanceBulkUploadResult(
      message: json['message']?.toString(),
      error: json['error']?.toString(),
      errors: errorsRaw is List
          ? errorsRaw.map((e) => e.toString()).toList(growable: false)
          : const [],
      totalCreated: summary['total_created'] == null
          ? null
          : _asInt(summary['total_created']),
      totalUpdated: summary['total_updated'] == null
          ? null
          : _asInt(summary['total_updated']),
    );
  }
}
