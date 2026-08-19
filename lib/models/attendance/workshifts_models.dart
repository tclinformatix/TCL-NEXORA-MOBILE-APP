import '../utils_paginated_list_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

// ── Utils Models ──────────────────────────────────────────────────────────────

class WorkshiftsUtilsCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  WorkshiftsUtilsCompanyModel({required this.id, required this.name, this.shortName});

  factory WorkshiftsUtilsCompanyModel.fromJson(Map<String, dynamic> json) {
    return WorkshiftsUtilsCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

class WorkshiftLocationModel {
  final int id;
  final String name;
  final String? locationCode;

  WorkshiftLocationModel({required this.id, required this.name, this.locationCode});

  factory WorkshiftLocationModel.fromJson(Map<String, dynamic> json) {
    return WorkshiftLocationModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      locationCode: json['location_code']?.toString(),
    );
  }
}

class WorkshiftDepartmentModel {
  final int id;
  final String name;
  final String? departmentCode;

  WorkshiftDepartmentModel({required this.id, required this.name, this.departmentCode});

  factory WorkshiftDepartmentModel.fromJson(Map<String, dynamic> json) {
    return WorkshiftDepartmentModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      departmentCode: json['department_code']?.toString(),
    );
  }
}

/// Response of `GET /workshifts/utils/`. Each field is only populated when
/// its corresponding query-param flag was requested — see
/// `lib/screens/attendance/workshifts_api_doc.txt`.
class WorkshiftsUtilsResponse {
  final List<WorkshiftsUtilsCompanyModel> companies;
  final UtilsPaginatedList<WorkshiftLocationModel>? locations;
  final UtilsPaginatedList<WorkshiftDepartmentModel>? departments;

  WorkshiftsUtilsResponse({required this.companies, this.locations, this.departments});

  factory WorkshiftsUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>?;
    return WorkshiftsUtilsResponse(
      companies: (companiesRaw ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(WorkshiftsUtilsCompanyModel.fromJson)
          .toList(growable: false),
      locations: json['locations'] != null
          ? UtilsPaginatedList.fromJson(json['locations'], WorkshiftLocationModel.fromJson)
          : null,
      departments: json['departments'] != null
          ? UtilsPaginatedList.fromJson(json['departments'], WorkshiftDepartmentModel.fromJson)
          : null,
    );
  }
}

// ── Shared reference model (company/department/location as embedded in the
// list & detail responses) ───────────────────────────────────────────────────

class WorkshiftEntityRefModel {
  final int id;
  final String name;

  WorkshiftEntityRefModel({required this.id, required this.name});

  factory WorkshiftEntityRefModel.fromJson(Map<String, dynamic> json) {
    return WorkshiftEntityRefModel(id: _asInt(json['id']), name: json['name'] as String? ?? '');
  }
}

List<WorkshiftEntityRefModel> _refListFromJson(dynamic raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map<String, dynamic>>().map(WorkshiftEntityRefModel.fromJson).toList(growable: false);
}

// ── List Model ────────────────────────────────────────────────────────────────

class WorkshiftListItemModel {
  final int id;
  final List<WorkshiftEntityRefModel> companies;
  final List<WorkshiftEntityRefModel> departments;
  final List<WorkshiftEntityRefModel> locations;
  final String name;
  final String startTime;
  final String endTime;
  final DateTime? createdAt;

  WorkshiftListItemModel({
    required this.id,
    required this.companies,
    required this.departments,
    required this.locations,
    required this.name,
    required this.startTime,
    required this.endTime,
    this.createdAt,
  });

  factory WorkshiftListItemModel.fromJson(Map<String, dynamic> json) {
    return WorkshiftListItemModel(
      id: _asInt(json['id']),
      companies: _refListFromJson(json['company']),
      departments: _refListFromJson(json['department']),
      locations: _refListFromJson(json['location']),
      name: json['name'] as String? ?? '',
      startTime: json['start_time']?.toString() ?? '',
      endTime: json['end_time']?.toString() ?? '',
      createdAt: json['created_at'] == null ? null : DateTime.tryParse(json['created_at'].toString()),
    );
  }
}

class WorkshiftsListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<WorkshiftListItemModel> results;

  WorkshiftsListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory WorkshiftsListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return WorkshiftsListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw.whereType<Map<String, dynamic>>().map(WorkshiftListItemModel.fromJson).toList(growable: false),
    );
  }
}

// ── Detail Model (also used to build the create/update payload) ──────────────

class WorkshiftDetailModel {
  final int? id;
  final List<int> companyIds;
  final List<WorkshiftEntityRefModel> companies;
  final List<int> departmentIds;
  final List<WorkshiftEntityRefModel> departments;
  final List<int> locationIds;
  final List<WorkshiftEntityRefModel> locations;
  final String name;
  final String startTime;
  final String endTime;
  final int breakDurationMinutes;
  final bool flexibleHours;
  final int gracePeriodMinutes;
  final bool isNightShift;
  final int repeatLateSchedule;
  final bool is24HourShift;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  WorkshiftDetailModel({
    this.id,
    required this.companyIds,
    this.companies = const [],
    required this.departmentIds,
    this.departments = const [],
    required this.locationIds,
    this.locations = const [],
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.breakDurationMinutes,
    required this.flexibleHours,
    required this.gracePeriodMinutes,
    required this.isNightShift,
    required this.repeatLateSchedule,
    required this.is24HourShift,
    this.createdAt,
    this.updatedAt,
  });

  factory WorkshiftDetailModel.fromJson(Map<String, dynamic> json) {
    final companyIdsRaw = json['company'] as List<dynamic>? ?? const [];
    final departmentIdsRaw = json['department'] as List<dynamic>? ?? const [];
    final locationIdsRaw = json['location'] as List<dynamic>? ?? const [];

    return WorkshiftDetailModel(
      id: json['id'] == null ? null : _asInt(json['id']),
      companyIds: companyIdsRaw.map((e) => _asInt(e)).toList(growable: false),
      companies: _refListFromJson(json['company_details']),
      departmentIds: departmentIdsRaw.map((e) => _asInt(e)).toList(growable: false),
      departments: _refListFromJson(json['department_details']),
      locationIds: locationIdsRaw.map((e) => _asInt(e)).toList(growable: false),
      locations: _refListFromJson(json['location_details']),
      name: json['name'] as String? ?? '',
      startTime: json['start_time']?.toString() ?? '',
      endTime: json['end_time']?.toString() ?? '',
      breakDurationMinutes: _asInt(json['break_duration_minutes']),
      flexibleHours: json['flexible_hours'] as bool? ?? false,
      gracePeriodMinutes: _asInt(json['grace_period_minutes']),
      isNightShift: json['is_night_shift'] as bool? ?? false,
      repeatLateSchedule: _asInt(json['repeat_late_schedule']),
      is24HourShift: json['is_24_hour_shift'] as bool? ?? false,
      createdAt: json['created_at'] == null ? null : DateTime.tryParse(json['created_at'].toString()),
      updatedAt: json['updated_at'] == null ? null : DateTime.tryParse(json['updated_at'].toString()),
    );
  }

  /// NOTE: the API doc's create-request sample uses UUID-looking strings for
  /// `company`/`department`/`location`, but every other workshift endpoint
  /// (utils, fetch-all, details) consistently uses integer ids for these —
  /// so the sample is treated as a documentation placeholder and integers
  /// are sent here. See the workshifts instructions file if this turns out
  /// to be wrong.
  Map<String, dynamic> toJson() {
    return {
      'company': companyIds,
      'department': departmentIds,
      'location': locationIds,
      'name': name,
      'start_time': startTime,
      'end_time': endTime,
      'break_duration_minutes': breakDurationMinutes,
      'flexible_hours': flexibleHours,
      'grace_period_minutes': gracePeriodMinutes,
      'is_night_shift': isNightShift,
      'repeat_late_schedule': repeatLateSchedule,
      'is_24_hour_shift': is24HourShift,
    };
  }
}

// ── Assigned Employees ─────────────────────────────────────────────────────────

class WorkshiftEmployeeModel {
  final String employeeId;
  final String employeeFullName;
  final String? employeeDepartmentName;
  final String? employeeDesignationName;

  WorkshiftEmployeeModel({
    required this.employeeId,
    required this.employeeFullName,
    this.employeeDepartmentName,
    this.employeeDesignationName,
  });

  factory WorkshiftEmployeeModel.fromJson(Map<String, dynamic> json) {
    return WorkshiftEmployeeModel(
      employeeId: json['employee_id'] as String? ?? '',
      employeeFullName: json['employee_full_name'] as String? ?? '',
      employeeDepartmentName: json['employee_department_name'] as String?,
      employeeDesignationName: json['employee_designation_name'] as String?,
    );
  }
}

class WorkshiftEmployeesResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<WorkshiftEmployeeModel> results;

  WorkshiftEmployeesResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory WorkshiftEmployeesResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return WorkshiftEmployeesResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw.whereType<Map<String, dynamic>>().map(WorkshiftEmployeeModel.fromJson).toList(growable: false),
    );
  }
}

// ── Audit History Module Data ─────────────────────────────────────────────────

class WorkshiftsHistoryByIdData {
  final String? modelName;
  final String? name;

  WorkshiftsHistoryByIdData({this.modelName, this.name});

  factory WorkshiftsHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return WorkshiftsHistoryByIdData(
      modelName: json['model_name']?.toString(),
      name: (json['name'] ?? json['workshift_name'] ?? json['shift_name'])?.toString(),
    );
  }
}
