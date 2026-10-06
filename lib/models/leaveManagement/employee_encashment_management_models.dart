import '../utils_paginated_list_model.dart';
import 'employee_leave_management_models.dart';
import 'my_encashment_request_models.dart';

// Employee Encashment Management (HR) returns the same list / detail / create /
// update / submit shapes as My Encashment Requests, so `MyEncashmentListItemModel`,
// `MyEncashmentListResponse`, `MyEncashmentDetailModel` and `MyEncashableModel`
// are reused as they are. Only the utils lookups (companies, employees) and the
// audit-history module data are specific to this feature. Companies and employee
// options share their JSON with Employee Leave Management's utils, so those
// models are reused too.

/// Response of `leave-encashment-management/utils/`. `static=true` fills
/// [companies] and [statuses]; `employee=true` fills [employees];
/// `encashable=true` fills [encashable].
class EmployeeEncashmentUtilsResponse {
  final List<EmployeeLeaveCompanyModel> companies;
  final Map<String, String> statuses;
  final UtilsPaginatedList<EmployeeLeaveEmployeeOptionModel>? employees;
  final MyEncashableModel? encashable;

  const EmployeeEncashmentUtilsResponse({
    this.companies = const [],
    this.statuses = const {},
    this.employees,
    this.encashable,
  });

  factory EmployeeEncashmentUtilsResponse.fromJson(Map<String, dynamic> json) {
    final rawCompanies = json['companies'];
    final rawStatuses = json['status'];
    final rawEncashable = json['encashable'];
    return EmployeeEncashmentUtilsResponse(
      companies: rawCompanies is List
          ? rawCompanies
                .whereType<Map<String, dynamic>>()
                .map(EmployeeLeaveCompanyModel.fromJson)
                .toList(growable: false)
          : const [],
      statuses: rawStatuses is Map
          ? rawStatuses.map(
              (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
            )
          : const {},
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['employees'],
              EmployeeLeaveEmployeeOptionModel.fromJson,
            ),
      encashable: rawEncashable is Map<String, dynamic>
          ? MyEncashableModel.fromJson(rawEncashable)
          : null,
    );
  }
}

/// Module data of `{id}/history/`: what the audit modal's header needs.
class EmployeeEncashmentHistoryByIdData {
  final String? modelName;
  final String? employeeName;

  const EmployeeEncashmentHistoryByIdData({this.modelName, this.employeeName});

  factory EmployeeEncashmentHistoryByIdData.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawEmployee = json['employee_details'] ?? json['employee'];
    final nestedName = rawEmployee is Map
        ? rawEmployee['employee_full_name']?.toString()
        : null;
    return EmployeeEncashmentHistoryByIdData(
      modelName: json['model_name']?.toString(),
      employeeName:
          json['employee_name']?.toString() ??
          json['employee_full_name']?.toString() ??
          nestedName,
    );
  }
}
