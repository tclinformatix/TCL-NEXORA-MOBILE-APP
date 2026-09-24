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
