import '../utils_paginated_list_model.dart';
import 'employee_leave_management_models.dart';

/// Response of `employee-leave-request/utils/`.
///
/// The list / detail / preview / breakdown responses are byte-compatible with
/// Employee Leave Management's (the only difference is that `employee` /
/// `created_by` carry no `employee_working_location`, which
/// [EmployeeLeavePersonModel] already tolerates), so those models are reused
/// as-is — see `employee_leave_management_models.dart`.
///
/// Unlike Employee Leave Management's utils, the `leave` list here is already
/// scoped to the signed-in employee and carries the full policy shape
/// (terms, quota, document/previous-date flags), so the same list backs both
/// the filter dropdown and the create form's policy picker.
class MyLeaveRequestUtilsResponse {
  final List<EmployeeLeaveCompanyModel> companies;
  final Map<String, String> statuses;
  final UtilsPaginatedList<EmployeeLeaveEligiblePolicyModel>? leavePolicies;

  const MyLeaveRequestUtilsResponse({
    required this.companies,
    required this.statuses,
    this.leavePolicies,
  });

  factory MyLeaveRequestUtilsResponse.fromJson(Map<String, dynamic> json) {
    final rawCompanies = json['companies'];
    final rawStatuses = json['status'];
    return MyLeaveRequestUtilsResponse(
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
      leavePolicies: json['leave'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['leave'],
              EmployeeLeaveEligiblePolicyModel.fromJson,
            ),
    );
  }
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

/// One leave policy's balance for a year, from `employee-leave-request/leave-balance/`.
///
/// Day counts are doubles because balances can be fractional (half days).
class MyLeaveBalanceModel {
  final int id;
  final int year;
  final String policyName;
  final double totalUsedDays;
  final double annualLeaveEntitlement;
  final double carryForwardBalance;
  final double leaveBalance;
  final double pendingLeaveDays;
  final double usableLeaveDays;

  const MyLeaveBalanceModel({
    required this.id,
    required this.year,
    required this.policyName,
    required this.totalUsedDays,
    required this.annualLeaveEntitlement,
    required this.carryForwardBalance,
    required this.leaveBalance,
    required this.pendingLeaveDays,
    required this.usableLeaveDays,
  });

  /// Share of the annual quota that can still be booked right now (0–1).
  double get bookableFraction => annualLeaveEntitlement <= 0
      ? 0
      : (usableLeaveDays / annualLeaveEntitlement).clamp(0, 1).toDouble();

  /// Share of the annual quota already taken (0–1).
  double get utilizedFraction => annualLeaveEntitlement <= 0
      ? 0
      : (totalUsedDays / annualLeaveEntitlement).clamp(0, 1).toDouble();

  factory MyLeaveBalanceModel.fromJson(Map<String, dynamic> json) {
    return MyLeaveBalanceModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      year: json['year'] is int
          ? json['year'] as int
          : int.tryParse(json['year']?.toString() ?? '') ?? 0,
      policyName: json['policy_name']?.toString() ?? '',
      totalUsedDays: _asDouble(json['total_used_days']),
      annualLeaveEntitlement: _asDouble(json['annual_leave_entitlement']),
      carryForwardBalance: _asDouble(json['carry_forward_balance']),
      leaveBalance: _asDouble(json['leave_balance']),
      pendingLeaveDays: _asDouble(json['pending_leave_days']),
      usableLeaveDays: _asDouble(json['usable_leave_days']),
    );
  }

  /// The endpoint returns a bare JSON array; anything else parses as empty.
  static List<MyLeaveBalanceModel> listFromJson(dynamic json) {
    if (json is! List) return const [];
    return json
        .whereType<Map<String, dynamic>>()
        .map(MyLeaveBalanceModel.fromJson)
        .toList(growable: false);
  }
}
