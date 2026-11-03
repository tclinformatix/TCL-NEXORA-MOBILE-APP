import '../utils_paginated_list_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

String _asString(dynamic v) => v?.toString() ?? '';

bool _asBool(dynamic v) {
  if (v is bool) return v;
  final text = v?.toString().toLowerCase();
  return text == 'true' || text == '1';
}

DateTime? _asDateTime(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

/// A calendar date ("2021-03-01"), read as local midnight so no timezone can
/// move it to the neighbouring day.
DateTime? _asDate(dynamic v) {
  final text = v?.toString() ?? '';
  if (text.length < 10) return null;
  final parsed = DateTime.tryParse(text.substring(0, 10));
  return parsed == null
      ? null
      : DateTime(parsed.year, parsed.month, parsed.day);
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// A company the user may scope the list to (`companies` in the static utils).
class CompanyDesignationCompany {
  final int id;
  final String name;
  final String shortName;

  const CompanyDesignationCompany({
    required this.id,
    required this.name,
    this.shortName = '',
  });

  factory CompanyDesignationCompany.fromJson(Map<String, dynamic> json) {
    return CompanyDesignationCompany(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
    );
  }
}

/// `?static=true`: the companies the user can see.
class CompanyDesignationUtilsResponse {
  final List<CompanyDesignationCompany> companies;

  const CompanyDesignationUtilsResponse({this.companies = const []});

  factory CompanyDesignationUtilsResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['companies'];
    return CompanyDesignationUtilsResponse(
      companies: raw is List
          ? List.unmodifiable(
              raw
                  .whereType<Map<String, dynamic>>()
                  .map(CompanyDesignationCompany.fromJson)
                  .where((c) => c.id != 0),
            )
          : const [],
    );
  }
}

/// The company-scoped lists the designation `utils` endpoint can return, with
/// the names it uses for each: the flag that asks for it, the response key, the
/// `…_page` query param its `next` URL pages on, and the param that searches it.
///
/// The designations themselves are not here: `utils` has no flag for them, so
/// a picker of designations pages `fetch-all/` instead.
enum DesignationOptionList {
  departments(
    flag: 'department',
    key: 'departments',
    pageKey: 'departments_page',
    searchKey: 'department_search',
  ),
  employees(
    flag: 'employee',
    key: 'employees',
    pageKey: 'employees_page',
    searchKey: 'employee_search',
  );

  final String flag;
  final String key;
  final String pageKey;
  final String searchKey;

  const DesignationOptionList({
    required this.flag,
    required this.key,
    required this.pageKey,
    required this.searchKey,
  });
}

/// A department the list can be narrowed to. A name alone is not an identifier
/// (departments are per location, so "Store" can exist many times), so the
/// location comes with it.
class DesignationDepartmentOption {
  final int id;
  final String name;
  final String departmentCode;
  final String locationName;

  const DesignationDepartmentOption({
    required this.id,
    required this.name,
    this.departmentCode = '',
    this.locationName = '',
  });

  String get label => departmentCode.isEmpty ? name : '$name ($departmentCode)';

  /// The label with where the department sits, to tell same-named ones apart.
  String get labelWithLocation =>
      locationName.isEmpty ? label : '$label · $locationName';

  factory DesignationDepartmentOption.fromJson(Map<String, dynamic> json) {
    return DesignationDepartmentOption(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      departmentCode: _asString(json['department_code']),
      locationName: _asString(json['location__name']),
    );
  }
}

/// An active employee of the company, for the assign picker.
class DesignationEmployeeOption {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String departmentName;
  final String designationTitle;

  const DesignationEmployeeOption({
    required this.employeeId,
    this.firstName = '',
    this.middleName = '',
    this.lastName = '',
    this.departmentName = '',
    this.designationTitle = '',
  });

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.trim().isNotEmpty).join(' ');

  factory DesignationEmployeeOption.fromJson(Map<String, dynamic> json) {
    return DesignationEmployeeOption(
      employeeId: _asString(json['employee_id']),
      firstName: _asString(json['employee_first_name']),
      middleName: _asString(json['employee_middle_name']),
      lastName: _asString(json['employee_last_name']),
      departmentName: _asString(json['employee_department__name']),
      designationTitle: _asString(json['employee_designation__title']),
    );
  }
}

/// What a company-scoped `utils` call answered: only the lists that were asked
/// for are set.
class CompanyDesignationOptionsResponse {
  final UtilsPaginatedList<DesignationDepartmentOption>? departments;
  final UtilsPaginatedList<DesignationEmployeeOption>? employees;

  const CompanyDesignationOptionsResponse({this.departments, this.employees});

  static UtilsPaginatedList<T>? _list<T>(
    Map<String, dynamic> json,
    DesignationOptionList list,
    T Function(Map<String, dynamic>) parser,
  ) {
    final raw = json[list.key];
    if (raw == null) return null;
    // A bare array is read too, as a single page.
    if (raw is List) {
      return UtilsPaginatedList<T>(
        count: raw.length,
        next: null,
        results: raw.whereType<Map<String, dynamic>>().map(parser).toList(),
      );
    }
    return UtilsPaginatedList<T>.fromJson(raw, parser);
  }

  factory CompanyDesignationOptionsResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return CompanyDesignationOptionsResponse(
      departments: _list(
        json,
        DesignationOptionList.departments,
        DesignationDepartmentOption.fromJson,
      ),
      employees: _list(
        json,
        DesignationOptionList.employees,
        DesignationEmployeeOption.fromJson,
      ),
    );
  }
}

// ── Company designation (list row) ──────────────────────────────────────────

/// A designation as `fetch-all/` sends it.
class CompanyDesignationListItem {
  final int id;
  final String title;
  final String designationCode;

  /// Seniority: a higher weight ranks higher.
  final int designationWeight;
  final bool isManagement;
  final bool isExecutive;
  final String description;
  final int companyId;
  final String companyName;
  final int employeeCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyDesignationListItem({
    required this.id,
    required this.title,
    this.designationCode = '',
    this.designationWeight = 0,
    this.isManagement = false,
    this.isExecutive = false,
    this.description = '',
    required this.companyId,
    this.companyName = '',
    this.employeeCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  /// "Title (CODE)", the way a picker names it.
  String get label =>
      designationCode.isEmpty ? title : '$title ($designationCode)';

  factory CompanyDesignationListItem.fromJson(Map<String, dynamic> json) {
    return CompanyDesignationListItem(
      id: _asInt(json['id']),
      title: _asString(json['title']),
      designationCode: _asString(json['designation_code']),
      designationWeight: _asInt(json['designation_weight']),
      isManagement: _asBool(json['is_management']),
      isExecutive: _asBool(json['is_executive']),
      description: _asString(json['description']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      employeeCount: _asInt(json['employee_count']),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

class CompanyDesignationListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<CompanyDesignationListItem> results;

  const CompanyDesignationListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory CompanyDesignationListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return CompanyDesignationListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(CompanyDesignationListItem.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Company designation (details) ───────────────────────────────────────────

/// One active employee holding a designation, as the details response lists
/// them.
class DesignationEmployee {
  final String employeeId;
  final String name;
  final String firstName;
  final String lastName;
  final String status;
  final String departmentName;
  final String workingLocationName;
  final DateTime? joiningDate;

  const DesignationEmployee({
    required this.employeeId,
    this.name = '',
    this.firstName = '',
    this.lastName = '',
    this.status = '',
    this.departmentName = '',
    this.workingLocationName = '',
    this.joiningDate,
  });

  /// The full name, built from the parts when the server sent none.
  String get displayName {
    if (name.trim().isNotEmpty) return name.trim();
    final built = [
      firstName,
      lastName,
    ].where((part) => part.trim().isNotEmpty).join(' ');
    return built.isEmpty ? employeeId : built;
  }

  /// The terms the details tab's local search matches: code, name, department
  /// and working location, as the web's does.
  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return employeeId.toLowerCase().contains(needle) ||
        displayName.toLowerCase().contains(needle) ||
        departmentName.toLowerCase().contains(needle) ||
        workingLocationName.toLowerCase().contains(needle);
  }

  factory DesignationEmployee.fromJson(Map<String, dynamic> json) {
    final department = json['department'];
    final location = json['working_location'];
    return DesignationEmployee(
      employeeId: _asString(json['employee_id']),
      name: _asString(json['name']),
      firstName: _asString(json['first_name']),
      lastName: _asString(json['last_name']),
      status: _asString(json['status']),
      departmentName: department is Map ? _asString(department['name']) : '',
      workingLocationName: location is Map ? _asString(location['name']) : '',
      joiningDate: _asDate(json['joining_date']),
    );
  }
}

/// A designation as `{pk}/details/` sends it: the list row plus **every**
/// active employee holding it (never paginated).
///
/// [employeeCount] counts employees of any status, while [employees] lists the
/// active ones only, so the two can differ.
class CompanyDesignationDetailModel {
  final int id;
  final String title;
  final String designationCode;
  final int designationWeight;
  final bool isManagement;
  final bool isExecutive;
  final String description;
  final int companyId;
  final String companyName;
  final int employeeCount;
  final List<DesignationEmployee> employees;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyDesignationDetailModel({
    required this.id,
    required this.title,
    this.designationCode = '',
    this.designationWeight = 0,
    this.isManagement = false,
    this.isExecutive = false,
    this.description = '',
    required this.companyId,
    this.companyName = '',
    this.employeeCount = 0,
    this.employees = const [],
    this.createdAt,
    this.updatedAt,
  });

  factory CompanyDesignationDetailModel.fromJson(Map<String, dynamic> json) {
    final employeesRaw = json['employees'];
    final employees = employeesRaw is List
        ? List<DesignationEmployee>.unmodifiable(
            employeesRaw.whereType<Map<String, dynamic>>().map(
              DesignationEmployee.fromJson,
            ),
          )
        : const <DesignationEmployee>[];
    return CompanyDesignationDetailModel(
      id: _asInt(json['id']),
      title: _asString(json['title']),
      designationCode: _asString(json['designation_code']),
      designationWeight: _asInt(json['designation_weight']),
      isManagement: _asBool(json['is_management']),
      isExecutive: _asBool(json['is_executive']),
      description: _asString(json['description']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      employeeCount: _asInt(json['employee_count'], employees.length),
      employees: employees,
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

// ── Form payload ────────────────────────────────────────────────────────────

/// What the create / edit / bulk-create forms hand back.
///
/// Create sends every field; an update leaves the company out (a designation
/// never moves company) but sends the rest, so an emptied description is
/// cleared.
class CompanyDesignationFormData {
  final int companyId;
  final String title;
  final int designationWeight;
  final bool isManagement;
  final bool isExecutive;
  final String description;

  const CompanyDesignationFormData({
    required this.companyId,
    required this.title,
    this.designationWeight = 0,
    this.isManagement = false,
    this.isExecutive = false,
    this.description = '',
  });

  Map<String, dynamic> toJson({bool forUpdate = false}) => {
    if (!forUpdate) 'company': companyId,
    'title': title,
    'designation_weight': designationWeight,
    'is_management': isManagement,
    'is_executive': isExecutive,
    'description': description,
  };
}

// ── Assign / remove results ─────────────────────────────────────────────────

/// An employee the server (or the removal) left alone, with why.
class DesignationSkippedEmployee {
  final String employeeId;
  final String name;
  final String reason;

  const DesignationSkippedEmployee({
    required this.employeeId,
    this.name = '',
    this.reason = '',
  });

  factory DesignationSkippedEmployee.fromJson(Map<String, dynamic> json) {
    return DesignationSkippedEmployee(
      employeeId: _asString(json['employee_id']),
      name: _asString(json['name']),
      reason: _asString(json['reason']),
    );
  }
}

/// What assigning or removing employees came to. Both work employee by
/// employee, so some can be left alone while the call still goes through.
class DesignationEmployeeActionResult {
  final String message;
  final int totalRequested;
  final int succeeded;
  final List<DesignationSkippedEmployee> skipped;

  const DesignationEmployeeActionResult({
    this.message = '',
    this.totalRequested = 0,
    this.succeeded = 0,
    this.skipped = const [],
  });

  bool get hasSkipped => skipped.isNotEmpty;

  /// `bulk-assign/` answers the employees it assigned and the ones it skipped,
  /// but not how many were asked for: [totalRequested] is what was sent.
  factory DesignationEmployeeActionResult.fromAssignJson(
    Map<String, dynamic> json, {
    required int totalRequested,
  }) {
    final updated = json['updated_employees'];
    final skippedRaw = json['skipped_employees'];
    return DesignationEmployeeActionResult(
      message: _asString(json['message']),
      totalRequested: totalRequested,
      succeeded: updated is List ? updated.length : 0,
      skipped: skippedRaw is List
          ? List.unmodifiable(
              skippedRaw.whereType<Map<String, dynamic>>().map(
                DesignationSkippedEmployee.fromJson,
              ),
            )
          : const [],
    );
  }
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: the model name and id.
class CompanyDesignationHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const CompanyDesignationHistoryByIdData({this.modelName, this.recordId});

  factory CompanyDesignationHistoryByIdData.fromJson(
    Map<String, dynamic> json,
  ) {
    return CompanyDesignationHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
