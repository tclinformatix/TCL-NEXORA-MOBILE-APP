import '../utils_paginated_list_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

int? _asNullableInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  return int.tryParse(v.toString());
}

String _asString(dynamic v) => v?.toString() ?? '';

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

List<int> _asIntList(dynamic v) => v is List
    ? List.unmodifiable(v.map(_asNullableInt).whereType<int>())
    : const [];

List<String> _asStringList(dynamic v) => v is List
    ? List.unmodifiable(v.map(_asString).where((s) => s.isNotEmpty))
    : const [];

// ── Utils ───────────────────────────────────────────────────────────────────

/// A company the user may scope the list to (`companies` in the static utils).
class CompanyDepartmentCompany {
  final int id;
  final String name;
  final String shortName;

  const CompanyDepartmentCompany({
    required this.id,
    required this.name,
    this.shortName = '',
  });

  factory CompanyDepartmentCompany.fromJson(Map<String, dynamic> json) {
    return CompanyDepartmentCompany(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
    );
  }
}

/// `?static=true`: the companies the user can see.
class CompanyDepartmentUtilsResponse {
  final List<CompanyDepartmentCompany> companies;

  const CompanyDepartmentUtilsResponse({this.companies = const []});

  factory CompanyDepartmentUtilsResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['companies'];
    return CompanyDepartmentUtilsResponse(
      companies: raw is List
          ? List.unmodifiable(
              raw
                  .whereType<Map<String, dynamic>>()
                  .map(CompanyDepartmentCompany.fromJson)
                  .where((c) => c.id != 0),
            )
          : const [],
    );
  }
}

/// The company-scoped lists the department `utils` endpoint can return, with
/// the names it uses for each: the flag that asks for it, the response key, the
/// `…_page` query param its `next` URL pages on, and the param that searches it.
enum DepartmentOptionList {
  locations(
    flag: 'location',
    key: 'locations',
    pageKey: 'locations_page',
    searchKey: 'location_search',
  ),
  parentDepartments(
    flag: 'department',
    key: 'parent_departments',
    pageKey: 'parent_departments_page',
    searchKey: 'department_search',
  ),
  departmentTypes(
    flag: 'department_type',
    key: 'department_types',
    pageKey: 'department_types_page',
    searchKey: 'department_type_search',
  ),
  employees(
    flag: 'employee',
    key: 'employees',
    pageKey: 'employees_page',
    searchKey: 'employee_search',
  ),
  designations(
    flag: 'designation',
    key: 'designations',
    pageKey: 'designations_page',
    searchKey: 'designation_search',
  );

  final String flag;
  final String key;
  final String pageKey;
  final String searchKey;

  const DepartmentOptionList({
    required this.flag,
    required this.key,
    required this.pageKey,
    required this.searchKey,
  });
}

/// A location a department can sit in.
class DepartmentLocationOption {
  final int id;
  final String name;
  final String locationCode;

  const DepartmentLocationOption({
    required this.id,
    required this.name,
    this.locationCode = '',
  });

  String get label => locationCode.isEmpty ? name : '$name ($locationCode)';

  factory DepartmentLocationOption.fromJson(Map<String, dynamic> json) {
    return DepartmentLocationOption(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      locationCode: _asString(json['location_code']),
    );
  }
}

/// A department a new one can sit under. A name alone is not an identifier
/// (departments are per location, so "Store" can exist many times), so the
/// location comes with it.
class DepartmentParentOption {
  final int id;
  final String name;
  final String departmentCode;
  final String locationName;

  const DepartmentParentOption({
    required this.id,
    required this.name,
    this.departmentCode = '',
    this.locationName = '',
  });

  String get label => departmentCode.isEmpty ? name : '$name ($departmentCode)';

  factory DepartmentParentOption.fromJson(Map<String, dynamic> json) {
    return DepartmentParentOption(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      departmentCode: _asString(json['department_code']),
      locationName: _asString(json['location__name']),
    );
  }
}

/// A department type a department can be given (the type is `department_type`
/// on the wire, its name `department_type` inside the option).
class DepartmentTypeChoice {
  final int id;
  final String name;
  final String description;

  const DepartmentTypeChoice({
    required this.id,
    required this.name,
    this.description = '',
  });

  factory DepartmentTypeChoice.fromJson(Map<String, dynamic> json) {
    return DepartmentTypeChoice(
      id: _asInt(json['id']),
      name: _asString(json['department_type'] ?? json['name']),
      description: _asString(json['description']),
    );
  }
}

/// A designation an assigned employee can be given with the move.
class DepartmentDesignationOption {
  final int id;
  final String title;
  final String designationCode;

  const DepartmentDesignationOption({
    required this.id,
    required this.title,
    this.designationCode = '',
  });

  String get label =>
      designationCode.isEmpty ? title : '$title ($designationCode)';

  factory DepartmentDesignationOption.fromJson(Map<String, dynamic> json) {
    return DepartmentDesignationOption(
      id: _asInt(json['id']),
      title: _asString(json['title']),
      designationCode: _asString(json['designation_code']),
    );
  }
}

/// An active employee of the company, for the assign picker.
class DepartmentEmployeeOption {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String departmentName;
  final String designationTitle;

  const DepartmentEmployeeOption({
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

  factory DepartmentEmployeeOption.fromJson(Map<String, dynamic> json) {
    return DepartmentEmployeeOption(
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
class CompanyDepartmentOptionsResponse {
  final UtilsPaginatedList<DepartmentLocationOption>? locations;
  final UtilsPaginatedList<DepartmentParentOption>? parentDepartments;
  final UtilsPaginatedList<DepartmentTypeChoice>? departmentTypes;
  final UtilsPaginatedList<DepartmentEmployeeOption>? employees;
  final UtilsPaginatedList<DepartmentDesignationOption>? designations;

  const CompanyDepartmentOptionsResponse({
    this.locations,
    this.parentDepartments,
    this.departmentTypes,
    this.employees,
    this.designations,
  });

  static UtilsPaginatedList<T>? _list<T>(
    Map<String, dynamic> json,
    DepartmentOptionList list,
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

  factory CompanyDepartmentOptionsResponse.fromJson(Map<String, dynamic> json) {
    return CompanyDepartmentOptionsResponse(
      locations: _list(
        json,
        DepartmentOptionList.locations,
        DepartmentLocationOption.fromJson,
      ),
      parentDepartments: _list(
        json,
        DepartmentOptionList.parentDepartments,
        DepartmentParentOption.fromJson,
      ),
      departmentTypes: _list(
        json,
        DepartmentOptionList.departmentTypes,
        DepartmentTypeChoice.fromJson,
      ),
      employees: _list(
        json,
        DepartmentOptionList.employees,
        DepartmentEmployeeOption.fromJson,
      ),
      designations: _list(
        json,
        DepartmentOptionList.designations,
        DepartmentDesignationOption.fromJson,
      ),
    );
  }
}

// ── Company department (list row) ───────────────────────────────────────────

/// A department as `fetch-all/` sends it.
class CompanyDepartmentListItem {
  final int id;
  final String name;
  final String departmentCode;
  final String departmentIdPrefix;
  final int companyId;
  final String companyName;
  final int? locationId;
  final String locationName;
  final int? parentDepartmentId;
  final String parentDepartmentName;
  final List<int> departmentTypeIds;
  final List<String> departmentTypeNames;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyDepartmentListItem({
    required this.id,
    required this.name,
    this.departmentCode = '',
    this.departmentIdPrefix = '',
    required this.companyId,
    this.companyName = '',
    this.locationId,
    this.locationName = '',
    this.parentDepartmentId,
    this.parentDepartmentName = '',
    this.departmentTypeIds = const [],
    this.departmentTypeNames = const [],
    this.createdAt,
    this.updatedAt,
  });

  factory CompanyDepartmentListItem.fromJson(Map<String, dynamic> json) {
    return CompanyDepartmentListItem(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      departmentCode: _asString(json['department_code']),
      departmentIdPrefix: _asString(json['department_id_prefix']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      locationId: _asNullableInt(json['location']),
      locationName: _asString(json['location_name']),
      parentDepartmentId: _asNullableInt(json['parent_department']),
      parentDepartmentName: _asString(json['parent_department_name']),
      departmentTypeIds: _asIntList(json['department_type']),
      departmentTypeNames: _asStringList(json['department_type_names']),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

class CompanyDepartmentListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<CompanyDepartmentListItem> results;

  const CompanyDepartmentListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory CompanyDepartmentListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return CompanyDepartmentListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(CompanyDepartmentListItem.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Company department (details) ────────────────────────────────────────────

/// One employee assigned to a department, as the details response lists them.
class DepartmentEmployee {
  final String employeeId;
  final String name;
  final String firstName;
  final String lastName;
  final String status;
  final String designationTitle;
  final String workingLocationName;
  final DateTime? joiningDate;

  const DepartmentEmployee({
    required this.employeeId,
    this.name = '',
    this.firstName = '',
    this.lastName = '',
    this.status = '',
    this.designationTitle = '',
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

  /// The terms the details tab's local search matches: code, name,
  /// designation and working location, as the web's does.
  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return employeeId.toLowerCase().contains(needle) ||
        displayName.toLowerCase().contains(needle) ||
        designationTitle.toLowerCase().contains(needle) ||
        workingLocationName.toLowerCase().contains(needle);
  }

  factory DepartmentEmployee.fromJson(Map<String, dynamic> json) {
    final designation = json['designation'];
    final location = json['working_location'];
    return DepartmentEmployee(
      employeeId: _asString(json['employee_id']),
      name: _asString(json['name']),
      firstName: _asString(json['first_name']),
      lastName: _asString(json['last_name']),
      status: _asString(json['status']),
      designationTitle: designation is Map
          ? _asString(designation['title'])
          : '',
      workingLocationName: location is Map ? _asString(location['name']) : '',
      joiningDate: _asDate(json['joining_date']),
    );
  }
}

/// A department as `{pk}/details/` sends it: the list row plus the description
/// and **every** assigned employee (never paginated).
class CompanyDepartmentDetailModel {
  final int id;
  final String name;
  final String departmentCode;
  final String departmentIdPrefix;
  final int companyId;
  final String companyName;
  final int? locationId;
  final String locationName;
  final int? parentDepartmentId;
  final String parentDepartmentName;
  final List<int> departmentTypeIds;
  final List<String> departmentTypeNames;
  final String description;
  final int employeeCount;
  final List<DepartmentEmployee> employees;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyDepartmentDetailModel({
    required this.id,
    required this.name,
    this.departmentCode = '',
    this.departmentIdPrefix = '',
    required this.companyId,
    this.companyName = '',
    this.locationId,
    this.locationName = '',
    this.parentDepartmentId,
    this.parentDepartmentName = '',
    this.departmentTypeIds = const [],
    this.departmentTypeNames = const [],
    this.description = '',
    this.employeeCount = 0,
    this.employees = const [],
    this.createdAt,
    this.updatedAt,
  });

  factory CompanyDepartmentDetailModel.fromJson(Map<String, dynamic> json) {
    final employeesRaw = json['employees'];
    final employees = employeesRaw is List
        ? List<DepartmentEmployee>.unmodifiable(
            employeesRaw.whereType<Map<String, dynamic>>().map(
              DepartmentEmployee.fromJson,
            ),
          )
        : const <DepartmentEmployee>[];
    return CompanyDepartmentDetailModel(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      departmentCode: _asString(json['department_code']),
      departmentIdPrefix: _asString(json['department_id_prefix']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      locationId: _asNullableInt(json['location']),
      locationName: _asString(json['location_name']),
      parentDepartmentId: _asNullableInt(json['parent_department']),
      parentDepartmentName: _asString(json['parent_department_name']),
      departmentTypeIds: _asIntList(json['department_type']),
      departmentTypeNames: _asStringList(json['department_type_names']),
      description: _asString(json['description']),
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
/// Create sends every field; an update leaves the company out (a department
/// never moves company) but sends the rest, so an emptied location or parent
/// is cleared (`null`) and an emptied description is cleared (`''`).
class CompanyDepartmentFormData {
  final int companyId;
  final String name;

  /// A whole number kept as the text the API stores (`CharField`); `0` is valid.
  final String departmentIdPrefix;
  final int? locationId;
  final int? parentDepartmentId;
  final List<int> departmentTypeIds;
  final String description;

  const CompanyDepartmentFormData({
    required this.companyId,
    required this.name,
    this.departmentIdPrefix = '0',
    this.locationId,
    this.parentDepartmentId,
    required this.departmentTypeIds,
    this.description = '',
  });

  Map<String, dynamic> toJson({bool forUpdate = false}) => {
    if (!forUpdate) 'company': companyId,
    'name': name,
    'department_id_prefix': departmentIdPrefix,
    'location': locationId,
    'parent_department': parentDepartmentId,
    'department_type': departmentTypeIds,
    'description': description,
  };
}

// ── Assign / remove results ─────────────────────────────────────────────────

/// An employee the server left alone, with why.
class DepartmentSkippedEmployee {
  final String employeeId;
  final String name;
  final String reason;

  const DepartmentSkippedEmployee({
    required this.employeeId,
    this.name = '',
    this.reason = '',
  });

  factory DepartmentSkippedEmployee.fromJson(Map<String, dynamic> json) {
    return DepartmentSkippedEmployee(
      employeeId: _asString(json['employee_id']),
      name: _asString(json['name']),
      reason: _asString(json['reason']),
    );
  }
}

/// What `bulk-assign/` and `remove-employees/` answer: they work employee by
/// employee, so some can be skipped while the call still succeeds.
class DepartmentEmployeeActionResult {
  final String message;
  final int totalRequested;
  final int succeeded;
  final List<DepartmentSkippedEmployee> skipped;

  const DepartmentEmployeeActionResult({
    this.message = '',
    this.totalRequested = 0,
    this.succeeded = 0,
    this.skipped = const [],
  });

  bool get hasSkipped => skipped.isNotEmpty;

  /// [succeededKey] is `successfully_updated` for an assignment and
  /// `successfully_removed` for a removal.
  factory DepartmentEmployeeActionResult.fromJson(
    Map<String, dynamic> json, {
    required String succeededKey,
  }) {
    final skippedRaw = json['skipped_employees'];
    return DepartmentEmployeeActionResult(
      message: _asString(json['message']),
      totalRequested: _asInt(json['total_requested']),
      succeeded: _asInt(json[succeededKey]),
      skipped: skippedRaw is List
          ? List.unmodifiable(
              skippedRaw.whereType<Map<String, dynamic>>().map(
                DepartmentSkippedEmployee.fromJson,
              ),
            )
          : const [],
    );
  }
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: the model name and id.
class CompanyDepartmentHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const CompanyDepartmentHistoryByIdData({this.modelName, this.recordId});

  factory CompanyDepartmentHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return CompanyDepartmentHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
