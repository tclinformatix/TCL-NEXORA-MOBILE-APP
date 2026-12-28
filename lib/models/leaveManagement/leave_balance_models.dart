import '../utils_paginated_list_model.dart';

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

class LeaveBalanceCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const LeaveBalanceCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory LeaveBalanceCompanyModel.fromJson(Map<String, dynamic> json) {
    return LeaveBalanceCompanyModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

class LeaveBalanceEmployeeOptionModel {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String departmentName;
  final String designationTitle;

  const LeaveBalanceEmployeeOptionModel({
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

  factory LeaveBalanceEmployeeOptionModel.fromJson(Map<String, dynamic> json) {
    return LeaveBalanceEmployeeOptionModel(
      employeeId: json['employee_id']?.toString() ?? '',
      firstName: json['employee_first_name']?.toString() ?? '',
      middleName: json['employee_middle_name']?.toString() ?? '',
      lastName: json['employee_last_name']?.toString() ?? '',
      departmentName: json['employee_department__name']?.toString() ?? '',
      designationTitle: json['employee_designation__title']?.toString() ?? '',
    );
  }
}

class LeaveBalancePolicyOptionModel {
  final int id;
  final String leaveType;

  const LeaveBalancePolicyOptionModel({
    required this.id,
    required this.leaveType,
  });

  factory LeaveBalancePolicyOptionModel.fromJson(Map<String, dynamic> json) {
    return LeaveBalancePolicyOptionModel(
      id: _asInt(json['id']),
      leaveType: json['leave_type']?.toString() ?? '',
    );
  }
}

class LeaveBalanceUtilsModel {
  final List<LeaveBalanceCompanyModel> companies;
  final UtilsPaginatedList<LeaveBalancePolicyOptionModel>? leavePolicies;
  final UtilsPaginatedList<LeaveBalanceEmployeeOptionModel>? employees;

  const LeaveBalanceUtilsModel({
    required this.companies,
    this.leavePolicies,
    this.employees,
  });

  factory LeaveBalanceUtilsModel.fromJson(Map<String, dynamic> json) {
    final rawCompanies = json['companies'];
    return LeaveBalanceUtilsModel(
      companies: rawCompanies is List
          ? rawCompanies
                .whereType<Map<String, dynamic>>()
                .map(LeaveBalanceCompanyModel.fromJson)
                .toList(growable: false)
          : const [],
      leavePolicies: json['leave'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['leave'],
              LeaveBalancePolicyOptionModel.fromJson,
            ),
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['employees'],
              LeaveBalanceEmployeeOptionModel.fromJson,
            ),
    );
  }
}

class LeaveBalanceEmployeeModel {
  final String employeeId;
  final String fullName;
  final String designation;
  final String department;

  const LeaveBalanceEmployeeModel({
    required this.employeeId,
    required this.fullName,
    required this.designation,
    required this.department,
  });

  factory LeaveBalanceEmployeeModel.fromJson(Map<String, dynamic> json) {
    return LeaveBalanceEmployeeModel(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      designation: json['employee_designation']?.toString() ?? '',
      department: json['employee_department']?.toString() ?? '',
    );
  }
}

class LeaveBalancePolicySummaryModel {
  final int id;
  final String leaveType;
  final bool isActive;

  const LeaveBalancePolicySummaryModel({
    required this.id,
    required this.leaveType,
    required this.isActive,
  });

  factory LeaveBalancePolicySummaryModel.fromJson(Map<String, dynamic> json) {
    return LeaveBalancePolicySummaryModel(
      id: _asInt(json['id']),
      leaveType: json['leave_type']?.toString() ?? '',
      isActive: json['is_active'] as bool? ?? false,
    );
  }
}

class LeaveBalanceListItemModel {
  final int id;
  final LeaveBalanceEmployeeModel employee;
  final LeaveBalancePolicySummaryModel leavePolicy;
  final int year;
  final double totalUsedDays;
  final double carryForwardBalance;
  final double leaveBalance;
  final double availableBalance;
  final DateTime? createdAt;

  const LeaveBalanceListItemModel({
    required this.id,
    required this.employee,
    required this.leavePolicy,
    required this.year,
    required this.totalUsedDays,
    required this.carryForwardBalance,
    required this.leaveBalance,
    required this.availableBalance,
    this.createdAt,
  });

  factory LeaveBalanceListItemModel.fromJson(Map<String, dynamic> json) {
    final rawEmployee = json['employee'];
    final rawPolicy = json['leave_policy'];
    return LeaveBalanceListItemModel(
      id: _asInt(json['id']),
      employee: LeaveBalanceEmployeeModel.fromJson(
        rawEmployee is Map<String, dynamic> ? rawEmployee : const {},
      ),
      leavePolicy: LeaveBalancePolicySummaryModel.fromJson(
        rawPolicy is Map<String, dynamic> ? rawPolicy : const {},
      ),
      year: _asInt(json['year']),
      totalUsedDays: _asDouble(json['total_used_days']),
      carryForwardBalance: _asDouble(json['carry_forward_balance']),
      leaveBalance: _asDouble(json['leave_balance']),
      availableBalance: _asDouble(json['available_balance']),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class LeaveBalanceListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final String? next;
  final String? previous;
  final List<LeaveBalanceListItemModel> results;

  const LeaveBalanceListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory LeaveBalanceListResponseModel.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    return LeaveBalanceListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: rawResults is List
          ? rawResults
                .whereType<Map<String, dynamic>>()
                .map(LeaveBalanceListItemModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

class LeaveBalancePolicyDetailModel {
  final int id;
  final String leaveType;
  final double leaveDaysPerYear;
  final int maxCarryForwardPercentage;
  final bool includeEarnedLeave;
  final bool isSpecialLeave;
  final bool isActive;

  const LeaveBalancePolicyDetailModel({
    required this.id,
    required this.leaveType,
    required this.leaveDaysPerYear,
    required this.maxCarryForwardPercentage,
    required this.includeEarnedLeave,
    required this.isSpecialLeave,
    required this.isActive,
  });

  factory LeaveBalancePolicyDetailModel.fromJson(Map<String, dynamic> json) {
    return LeaveBalancePolicyDetailModel(
      id: _asInt(json['id']),
      leaveType: json['leave_type']?.toString() ?? '',
      leaveDaysPerYear: _asDouble(json['leave_days_per_year']),
      maxCarryForwardPercentage: _asInt(json['max_carry_forward_percentage']),
      includeEarnedLeave: json['include_earned_leave'] as bool? ?? false,
      isSpecialLeave: json['is_special_leave'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
    );
  }
}

class LeaveBalanceDetailModel {
  final int id;
  final int companyId;
  final LeaveBalanceEmployeeModel employee;
  final LeaveBalancePolicyDetailModel leavePolicy;
  final double availableBalance;
  final int year;
  final double totalUsedDays;
  final double leaveBalance;
  final double carryForwardBalance;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const LeaveBalanceDetailModel({
    required this.id,
    required this.companyId,
    required this.employee,
    required this.leavePolicy,
    required this.availableBalance,
    required this.year,
    required this.totalUsedDays,
    required this.leaveBalance,
    required this.carryForwardBalance,
    this.createdAt,
    this.updatedAt,
  });

  factory LeaveBalanceDetailModel.fromJson(Map<String, dynamic> json) {
    final rawEmployee = json['employee'];
    final rawPolicy = json['leave_policy'];
    return LeaveBalanceDetailModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company_id']),
      employee: LeaveBalanceEmployeeModel.fromJson(
        rawEmployee is Map<String, dynamic> ? rawEmployee : const {},
      ),
      leavePolicy: LeaveBalancePolicyDetailModel.fromJson(
        rawPolicy is Map<String, dynamic> ? rawPolicy : const {},
      ),
      availableBalance: _asDouble(json['available_balance']),
      year: _asInt(json['year']),
      totalUsedDays: _asDouble(json['total_used_days']),
      leaveBalance: _asDouble(json['leave_balance']),
      carryForwardBalance: _asDouble(json['carry_forward_balance']),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

class LeaveBalanceHistoryByIdData {
  final String? modelName;
  final String? employeeName;
  final String? leaveType;
  final int? year;

  const LeaveBalanceHistoryByIdData({
    this.modelName,
    this.employeeName,
    this.leaveType,
    this.year,
  });

  factory LeaveBalanceHistoryByIdData.fromJson(Map<String, dynamic> json) {
    final module = json['module_data'];
    final source = module is Map<String, dynamic> ? module : json;
    final rawEmployee = source['employee'];
    final rawPolicy = source['leave_policy'];
    return LeaveBalanceHistoryByIdData(
      modelName: json['model_name']?.toString(),
      employeeName: rawEmployee is Map<String, dynamic>
          ? rawEmployee['employee_full_name']?.toString()
          : source['employee_name']?.toString(),
      leaveType: rawPolicy is Map<String, dynamic>
          ? rawPolicy['leave_type']?.toString()
          : source['leave_type']?.toString(),
      year: source['year'] == null ? null : _asInt(source['year']),
    );
  }
}
