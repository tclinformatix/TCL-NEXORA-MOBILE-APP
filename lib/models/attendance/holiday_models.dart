import '../utils_paginated_list_model.dart';

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.cast<String, dynamic>();
  return const {};
}

Map<String, String> _asStringMap(dynamic value) {
  if (value is! Map) return const {};
  return value.map(
    (key, item) => MapEntry(key.toString(), item?.toString() ?? ''),
  );
}

class HolidayCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const HolidayCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory HolidayCompanyModel.fromJson(Map<String, dynamic> json) {
    return HolidayCompanyModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

class HolidayLocationModel {
  final int id;
  final String name;
  final String? code;

  const HolidayLocationModel({required this.id, required this.name, this.code});

  factory HolidayLocationModel.fromJson(Map<String, dynamic> json) {
    return HolidayLocationModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      code: json['location_code']?.toString(),
    );
  }
}

class HolidayDepartmentModel {
  final int id;
  final String name;
  final String? code;
  final int? locationId;
  final String? locationName;

  const HolidayDepartmentModel({
    required this.id,
    required this.name,
    this.code,
    this.locationId,
    this.locationName,
  });

  factory HolidayDepartmentModel.fromJson(Map<String, dynamic> json) {
    return HolidayDepartmentModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      code: json['department_code']?.toString(),
      locationId: json['location__id'] == null
          ? null
          : _asInt(json['location__id']),
      locationName: json['location__name']?.toString(),
    );
  }
}

class HolidayDesignationModel {
  final int id;
  final String title;
  final String? code;

  const HolidayDesignationModel({
    required this.id,
    required this.title,
    this.code,
  });

  factory HolidayDesignationModel.fromJson(Map<String, dynamic> json) {
    return HolidayDesignationModel(
      id: _asInt(json['id']),
      title: json['title']?.toString() ?? '',
      code: json['designation_code']?.toString(),
    );
  }
}

class HolidayEmployeeOptionModel {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String? department;
  final String? designation;

  const HolidayEmployeeOptionModel({
    required this.employeeId,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    this.department,
    this.designation,
  });

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.trim().isNotEmpty).join(' ');

  factory HolidayEmployeeOptionModel.fromJson(Map<String, dynamic> json) {
    return HolidayEmployeeOptionModel(
      employeeId: json['employee_id']?.toString() ?? '',
      firstName: json['employee_first_name']?.toString() ?? '',
      middleName: json['employee_middle_name']?.toString() ?? '',
      lastName: json['employee_last_name']?.toString() ?? '',
      department: json['employee_department__name']?.toString(),
      designation: json['employee_designation__title']?.toString(),
    );
  }
}

List<HolidayCompanyModel> _companiesFromJson(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map<String, dynamic>>()
      .map(HolidayCompanyModel.fromJson)
      .toList(growable: false);
}

class CompanyHolidayUtilsResponse {
  final List<HolidayCompanyModel> companies;
  final UtilsPaginatedList<HolidayLocationModel>? locations;

  const CompanyHolidayUtilsResponse({required this.companies, this.locations});

  factory CompanyHolidayUtilsResponse.fromJson(Map<String, dynamic> json) {
    return CompanyHolidayUtilsResponse(
      companies: _companiesFromJson(json['companies']),
      locations: json['locations'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['locations'],
              HolidayLocationModel.fromJson,
            ),
    );
  }
}

class EmployeeHolidayUtilsResponse {
  final List<HolidayCompanyModel> companies;
  final Map<String, String> dayChoices;
  final UtilsPaginatedList<HolidayLocationModel>? locations;
  final UtilsPaginatedList<HolidayDepartmentModel>? departments;
  final UtilsPaginatedList<HolidayDesignationModel>? designations;
  final UtilsPaginatedList<HolidayEmployeeOptionModel>? employees;

  const EmployeeHolidayUtilsResponse({
    required this.companies,
    required this.dayChoices,
    this.locations,
    this.departments,
    this.designations,
    this.employees,
  });

  factory EmployeeHolidayUtilsResponse.fromJson(Map<String, dynamic> json) {
    return EmployeeHolidayUtilsResponse(
      companies: _companiesFromJson(json['companies']),
      dayChoices: _asStringMap(json['day_choices']),
      locations: json['locations'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['locations'],
              HolidayLocationModel.fromJson,
            ),
      departments: json['departments'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['departments'],
              HolidayDepartmentModel.fromJson,
            ),
      designations: json['designations'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['designations'],
              HolidayDesignationModel.fromJson,
            ),
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList.fromJson(
              json['employees'],
              HolidayEmployeeOptionModel.fromJson,
            ),
    );
  }
}

class CompanyHolidayListItemModel {
  final int id;
  final int companyId;
  final String companyName;
  final int locationId;
  final String locationName;
  final String name;
  final DateTime? date;
  final DateTime? endDate;
  final DateTime? createdAt;

  const CompanyHolidayListItemModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.locationId,
    required this.locationName,
    required this.name,
    this.date,
    this.endDate,
    this.createdAt,
  });

  factory CompanyHolidayListItemModel.fromJson(Map<String, dynamic> json) {
    final company = _asMap(json['company'] ?? json['company_info']);
    final location = _asMap(json['location'] ?? json['location_info']);
    return CompanyHolidayListItemModel(
      id: _asInt(json['id']),
      companyId: _asInt(company['id'] ?? json['company']),
      companyName: company['name']?.toString() ?? '',
      locationId: _asInt(location['id'] ?? json['location']),
      locationName: location['name']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      date: DateTime.tryParse(json['date']?.toString() ?? ''),
      endDate: DateTime.tryParse(json['end_date']?.toString() ?? ''),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class CompanyHolidayListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<CompanyHolidayListItemModel> results;

  const CompanyHolidayListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory CompanyHolidayListResponseModel.fromJson(Map<String, dynamic> json) {
    final results = json['results'] as List<dynamic>? ?? const [];
    return CompanyHolidayListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: results
          .whereType<Map<String, dynamic>>()
          .map(CompanyHolidayListItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

class HolidayUserDetailsModel {
  final String employeeId;
  final String name;
  final String department;
  final String designation;

  const HolidayUserDetailsModel({
    required this.employeeId,
    required this.name,
    required this.department,
    required this.designation,
  });

  factory HolidayUserDetailsModel.fromJson(Map<String, dynamic> json) {
    return HolidayUserDetailsModel(
      employeeId: json['employee_id']?.toString() ?? '',
      name:
          (json['employee_full_name'] ?? json['employee_name'])?.toString() ??
          '',
      department:
          (json['employee_department'] ?? json['department'])?.toString() ?? '',
      designation:
          (json['employee_designation'] ?? json['designation'])?.toString() ??
          '',
    );
  }
}

class CompanyHolidayDetailModel {
  final int id;
  final int companyId;
  final String companyName;
  final int locationId;
  final String locationName;
  final String name;
  final DateTime? date;
  final DateTime? endDate;
  final String description;
  final bool isRecurringWeekly;
  final bool isRecurringMonthly;
  final bool isRecurringYearly;
  final int recurringWeekly;
  final int recurringMonthly;
  final int recurringYearly;
  final String? nonWorkingDays;
  final String recurrenceDisplay;
  final HolidayUserDetailsModel? createdBy;
  final HolidayUserDetailsModel? updatedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyHolidayDetailModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.locationId,
    required this.locationName,
    required this.name,
    this.date,
    this.endDate,
    required this.description,
    required this.isRecurringWeekly,
    required this.isRecurringMonthly,
    required this.isRecurringYearly,
    required this.recurringWeekly,
    required this.recurringMonthly,
    required this.recurringYearly,
    this.nonWorkingDays,
    required this.recurrenceDisplay,
    this.createdBy,
    this.updatedBy,
    this.createdAt,
    this.updatedAt,
  });

  factory CompanyHolidayDetailModel.fromJson(Map<String, dynamic> json) {
    final company = _asMap(json['company_info'] ?? json['company']);
    final location = _asMap(json['location_info'] ?? json['location']);
    final createdBy = _asMap(json['created_by_info']);
    final updatedBy = _asMap(json['updated_by_info']);
    return CompanyHolidayDetailModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company'] ?? company['id']),
      companyName: company['name']?.toString() ?? '',
      locationId: _asInt(json['location'] ?? location['id']),
      locationName: location['name']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      date: DateTime.tryParse(json['date']?.toString() ?? ''),
      endDate: DateTime.tryParse(json['end_date']?.toString() ?? ''),
      description: json['description']?.toString() ?? '',
      isRecurringWeekly: json['is_recurring_weekly'] as bool? ?? false,
      isRecurringMonthly: json['is_recurring_monthly'] as bool? ?? false,
      isRecurringYearly: json['is_recurring_yearly'] as bool? ?? false,
      recurringWeekly: _asInt(json['recurring_weekly']),
      recurringMonthly: _asInt(json['recurring_monthly']),
      recurringYearly: _asInt(json['recurring_yearly']),
      nonWorkingDays: json['non_working_days']?.toString(),
      recurrenceDisplay: json['recurrence_display']?.toString() ?? '',
      createdBy: createdBy.isEmpty
          ? null
          : HolidayUserDetailsModel.fromJson(createdBy),
      updatedBy: updatedBy.isEmpty
          ? null
          : HolidayUserDetailsModel.fromJson(updatedBy),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

class EmployeeHolidayDetailsModel {
  final String employeeName;
  final String designation;
  final String department;
  final String location;
  final String company;
  final int companyId;

  const EmployeeHolidayDetailsModel({
    required this.employeeName,
    required this.designation,
    required this.department,
    required this.location,
    required this.company,
    required this.companyId,
  });

  factory EmployeeHolidayDetailsModel.fromJson(Map<String, dynamic> json) {
    return EmployeeHolidayDetailsModel(
      employeeName: json['employee_name']?.toString() ?? '',
      designation: json['designation']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      company: json['company']?.toString() ?? '',
      companyId: _asInt(json['company_id']),
    );
  }
}

class EmployeeSpecificHolidayModel {
  final int id;
  final String employeeId;
  final EmployeeHolidayDetailsModel employeeDetails;
  final List<String> holidayDays;
  final HolidayUserDetailsModel? createdBy;
  final HolidayUserDetailsModel? updatedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const EmployeeSpecificHolidayModel({
    required this.id,
    required this.employeeId,
    required this.employeeDetails,
    required this.holidayDays,
    this.createdBy,
    this.updatedBy,
    this.createdAt,
    this.updatedAt,
  });

  factory EmployeeSpecificHolidayModel.fromJson(Map<String, dynamic> json) {
    final days = json['holiday_days'] as List<dynamic>? ?? const [];
    final createdBy = _asMap(json['created_by_details']);
    final updatedBy = _asMap(json['updated_by_details']);
    return EmployeeSpecificHolidayModel(
      id: _asInt(json['id']),
      employeeId: json['employee']?.toString() ?? '',
      employeeDetails: EmployeeHolidayDetailsModel.fromJson(
        _asMap(json['employee_details']),
      ),
      holidayDays: days.map((day) => day.toString()).toList(growable: false),
      createdBy: createdBy.isEmpty
          ? null
          : HolidayUserDetailsModel.fromJson(createdBy),
      updatedBy: updatedBy.isEmpty
          ? null
          : HolidayUserDetailsModel.fromJson(updatedBy),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

class EmployeeHolidayListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<EmployeeSpecificHolidayModel> results;

  const EmployeeHolidayListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory EmployeeHolidayListResponseModel.fromJson(Map<String, dynamic> json) {
    final results = json['results'] as List<dynamic>? ?? const [];
    return EmployeeHolidayListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: results
          .whereType<Map<String, dynamic>>()
          .map(EmployeeSpecificHolidayModel.fromJson)
          .toList(growable: false),
    );
  }
}

class EmployeeHolidayBulkResult {
  final List<Map<String, dynamic>> successes;
  final List<Map<String, dynamic>> errors;
  final int totalProcessed;
  final int successful;
  final int failed;

  const EmployeeHolidayBulkResult({
    required this.successes,
    required this.errors,
    required this.totalProcessed,
    required this.successful,
    required this.failed,
  });

  factory EmployeeHolidayBulkResult.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> maps(dynamic value) {
      if (value is! List) return const [];
      return value.map(_asMap).where((item) => item.isNotEmpty).toList();
    }

    return EmployeeHolidayBulkResult(
      successes: maps(json['success']),
      errors: maps(json['errors']),
      totalProcessed: _asInt(json['total_processed']),
      successful: _asInt(json['successful']),
      failed: _asInt(json['failed']),
    );
  }
}

class CompanyHolidayHistoryData {
  final String? name;

  const CompanyHolidayHistoryData({this.name});

  factory CompanyHolidayHistoryData.fromJson(Map<String, dynamic> json) {
    final data = _asMap(json['module_data']);
    return CompanyHolidayHistoryData(
      name: (data['name'] ?? json['name'] ?? json['object_display'])
          ?.toString(),
    );
  }
}

class EmployeeHolidayHistoryData {
  final String? name;

  const EmployeeHolidayHistoryData({this.name});

  factory EmployeeHolidayHistoryData.fromJson(Map<String, dynamic> json) {
    final data = _asMap(json['module_data']);
    return EmployeeHolidayHistoryData(
      name:
          (data['employee_name'] ??
                  data['employee'] ??
                  json['employee_name'] ??
                  json['object_display'])
              ?.toString(),
    );
  }
}
