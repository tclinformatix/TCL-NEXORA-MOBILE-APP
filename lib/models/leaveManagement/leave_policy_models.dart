int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

class LeavePolicyCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const LeavePolicyCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory LeavePolicyCompanyModel.fromJson(Map<String, dynamic> json) {
    return LeavePolicyCompanyModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

class LeavePolicyUtilsModel {
  final List<LeavePolicyCompanyModel> companies;

  const LeavePolicyUtilsModel({required this.companies});

  factory LeavePolicyUtilsModel.fromJson(Map<String, dynamic> json) {
    final raw = json['companies'];
    return LeavePolicyUtilsModel(
      companies: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(LeavePolicyCompanyModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

class LeavePolicyCompanyRefModel {
  final int id;
  final String name;

  const LeavePolicyCompanyRefModel({required this.id, required this.name});

  factory LeavePolicyCompanyRefModel.fromJson(Map<String, dynamic> json) {
    return LeavePolicyCompanyRefModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
    );
  }
}

class LeavePolicyListItemModel {
  final int id;
  final LeavePolicyCompanyRefModel company;
  final String leaveType;
  final int leaveDaysPerYear;
  final bool isPaid;
  final bool includeEarnedLeave;
  final bool isSpecialLeave;
  final bool isActive;
  final DateTime? createdAt;

  const LeavePolicyListItemModel({
    required this.id,
    required this.company,
    required this.leaveType,
    required this.leaveDaysPerYear,
    required this.isPaid,
    required this.includeEarnedLeave,
    required this.isSpecialLeave,
    required this.isActive,
    this.createdAt,
  });

  factory LeavePolicyListItemModel.fromJson(Map<String, dynamic> json) {
    final company = json['company'];
    return LeavePolicyListItemModel(
      id: _asInt(json['id']),
      company: LeavePolicyCompanyRefModel.fromJson(
        company is Map<String, dynamic> ? company : const {},
      ),
      leaveType: json['leave_type']?.toString() ?? '',
      leaveDaysPerYear: _asInt(json['leave_days_per_year']),
      isPaid: json['is_paid'] as bool? ?? false,
      includeEarnedLeave: json['include_earned_leave'] as bool? ?? false,
      isSpecialLeave: json['is_special_leave'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class LeavePolicyListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final String? next;
  final String? previous;
  final List<LeavePolicyListItemModel> results;

  const LeavePolicyListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory LeavePolicyListResponseModel.fromJson(Map<String, dynamic> json) {
    final raw = json['results'];
    return LeavePolicyListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(LeavePolicyListItemModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

class LeavePolicyDetailModel {
  final int id;
  final int companyId;
  final String companyName;
  final String leaveType;
  final int leaveDaysPerYear;

  /// Share of the unused days (available less pending) that carries into next
  /// year, 0-100. 0 carries nothing.
  final int maxCarryForwardPercentage;
  final bool isPaid;
  final String termsAndConditions;
  final bool includeHolidays;
  final bool isDepartmentLeadFirstSignatory;
  final bool isLineManagerFirstSignatory;
  final bool skipLineManagerIfInSignatory;
  final bool skipDepartmentLeadIfInSignatory;
  final bool includeEarnedLeave;
  final int? employeeEligibility;
  final int? encashmentRequestsPerYear;
  final int? numberOfDays;
  final int? leaveEarnedForNumberOfDays;
  final double? encashmentPolicy;
  final int? maxEarnedLeaveBalance;
  final bool isSpecialLeave;
  final bool isActive;
  final bool allowDocumentUpload;
  final bool allowPreviousDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const LeavePolicyDetailModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.leaveType,
    required this.leaveDaysPerYear,
    required this.maxCarryForwardPercentage,
    required this.isPaid,
    required this.termsAndConditions,
    required this.includeHolidays,
    required this.isDepartmentLeadFirstSignatory,
    required this.isLineManagerFirstSignatory,
    required this.skipLineManagerIfInSignatory,
    required this.skipDepartmentLeadIfInSignatory,
    required this.includeEarnedLeave,
    required this.employeeEligibility,
    required this.encashmentRequestsPerYear,
    required this.numberOfDays,
    required this.leaveEarnedForNumberOfDays,
    required this.encashmentPolicy,
    required this.maxEarnedLeaveBalance,
    required this.isSpecialLeave,
    required this.isActive,
    required this.allowDocumentUpload,
    required this.allowPreviousDate,
    this.createdAt,
    this.updatedAt,
  });

  factory LeavePolicyDetailModel.fromJson(Map<String, dynamic> json) {
    int? nullableInt(String key) =>
        json[key] == null ? null : _asInt(json[key]);

    return LeavePolicyDetailModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: json['company_name']?.toString() ?? '',
      leaveType: json['leave_type']?.toString() ?? '',
      leaveDaysPerYear: _asInt(json['leave_days_per_year']),
      maxCarryForwardPercentage: _asInt(json['max_carry_forward_percentage']),
      isPaid: json['is_paid'] as bool? ?? false,
      termsAndConditions: json['terms_and_conditions']?.toString() ?? '',
      includeHolidays: json['include_holidays'] as bool? ?? false,
      isDepartmentLeadFirstSignatory:
          json['is_department_lead_first_signatory'] as bool? ?? false,
      isLineManagerFirstSignatory:
          json['is_line_manager_first_signatory'] as bool? ?? false,
      skipLineManagerIfInSignatory:
          json['skip_line_manager_if_in_signatory'] as bool? ?? false,
      skipDepartmentLeadIfInSignatory:
          json['skip_department_lead_if_in_signatory'] as bool? ?? false,
      includeEarnedLeave: json['include_earned_leave'] as bool? ?? false,
      employeeEligibility: nullableInt('employee_eligibilty'),
      encashmentRequestsPerYear: nullableInt('encashment_requests_per_year'),
      numberOfDays: nullableInt('number_of_days'),
      leaveEarnedForNumberOfDays: nullableInt(
        'leave_earned_for_number_of_days',
      ),
      encashmentPolicy: json['encashment_policy'] == null
          ? null
          : _asDouble(json['encashment_policy']),
      maxEarnedLeaveBalance: nullableInt('max_earned_leave_balance'),
      isSpecialLeave: json['is_special_leave'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
      allowDocumentUpload: json['allow_document_upload'] as bool? ?? false,
      allowPreviousDate: json['allow_previous_date'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

class LeavePolicyHistoryByIdData {
  final String? modelName;
  final String? leaveType;

  const LeavePolicyHistoryByIdData({this.modelName, this.leaveType});

  factory LeavePolicyHistoryByIdData.fromJson(Map<String, dynamic> json) {
    final module = json['module_data'];
    final source = module is Map<String, dynamic> ? module : json;
    return LeavePolicyHistoryByIdData(
      modelName: json['model_name']?.toString(),
      leaveType:
          source['leave_type']?.toString() ??
          source['name']?.toString() ??
          json['object_display']?.toString(),
    );
  }
}

class LeavePolicyStatusOption {
  final bool value;
  final String label;

  const LeavePolicyStatusOption(this.value, this.label);
}
