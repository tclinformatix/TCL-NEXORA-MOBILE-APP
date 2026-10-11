import '../utils_paginated_list_model.dart';

// Employee Early Payouts (HR) returns the same list / detail / create / update /
// submit shapes as My Early Payouts, so `MyEarlyPayoutListItemModel`,
// `MyEarlyPayoutListResponse`, `MyEarlyPayoutDetailModel`, the utils companies /
// statuses / payroll runs and the payroll breakdown are reused as they are. Only
// the employee lookup and the audit-history module data are specific to it.

String? _nullableString(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

/// One employee of a payroll run (`utils/?company_id=…&payroll_run_id=…&employee=true`).
class EarlyPayoutEmployeeOptionModel {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;

  const EarlyPayoutEmployeeOptionModel({
    required this.employeeId,
    this.firstName = '',
    this.middleName = '',
    this.lastName = '',
  });

  factory EarlyPayoutEmployeeOptionModel.fromJson(Map<String, dynamic> json) {
    return EarlyPayoutEmployeeOptionModel(
      employeeId: json['employee__employee_id']?.toString() ?? '',
      firstName: json['employee__employee_first_name']?.toString() ?? '',
      middleName: json['employee__employee_middle_name']?.toString() ?? '',
      lastName: json['employee__employee_last_name']?.toString() ?? '',
    );
  }

  /// "TCL Informatix Ltd Admin" — the parts that are present, in order.
  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.trim().isNotEmpty).join(' ');

  /// "TCL Informatix Ltd Admin (TCL99999)"
  String get displayName =>
      fullName.isEmpty ? employeeId : '$fullName ($employeeId)';
}

/// The `employee` entry of the utils response (a paginated list), or null when
/// the request didn't ask for it.
UtilsPaginatedList<EarlyPayoutEmployeeOptionModel>? parseEarlyPayoutEmployees(
  Map<String, dynamic> json,
) {
  final raw = json['employee'];
  if (raw is! Map<String, dynamic>) return null;
  return UtilsPaginatedList.fromJson(
    raw,
    EarlyPayoutEmployeeOptionModel.fromJson,
  );
}

/// Module data of `{id}/history/`: what the audit modal's header needs. Parsed
/// defensively — the doc only says "same structure as all other audit history by
/// id responses".
class EarlyPayoutHistoryByIdData {
  final String? modelName;
  final String? employeeName;

  const EarlyPayoutHistoryByIdData({this.modelName, this.employeeName});

  factory EarlyPayoutHistoryByIdData.fromJson(Map<String, dynamic> json) {
    final rawEmployee = json['employee_details'] ?? json['employee'];
    final nestedName = rawEmployee is Map
        ? _nullableString(rawEmployee['employee_full_name'])
        : null;
    return EarlyPayoutHistoryByIdData(
      modelName: _nullableString(json['model_name']),
      employeeName:
          _nullableString(json['employee_name']) ??
          _nullableString(json['employee_full_name']) ??
          nestedName,
    );
  }
}
