import '../signatory_details_model.dart';
import '../utils_paginated_list_model.dart';
import '../salary/bonus_record_models.dart' show BonusEmployeeOption;
import '../salary/salary_structure_models.dart' show isHourlySalaryType;
import '../salary/salary_type_common_models.dart';

// The models of the two salary increment features, which share their
// responses: Employee Salary Increment Management (HR, `salary-increment-
// management/`) and My Salary Increment Requests (the employee,
// `salary-appraisal/`).

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double? _asNullableDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

double _asDouble(dynamic v, [double fallback = 0]) =>
    _asNullableDouble(v) ?? fallback;

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

bool _asBool(dynamic v) => v == true || v?.toString().toLowerCase() == 'true';

Map<String, dynamic> _map(dynamic v) =>
    v is Map<String, dynamic> ? v : const {};

List<Map<String, dynamic>> _maps(dynamic raw) =>
    (raw as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);

// ── Status ──────────────────────────────────────────────────────────────────

const String salaryIncrementDraft = 'draft';
const String salaryIncrementPending = 'pending';
const String salaryIncrementApproved = 'approved';
const String salaryIncrementRejected = 'rejected';
const String salaryIncrementCancelled = 'cancelled';

/// The statuses, used until (and unless) the utils endpoint sends the real
/// list.
const List<SalaryTypeChoice> defaultSalaryIncrementStatuses = [
  SalaryTypeChoice(salaryIncrementDraft, 'Draft'),
  SalaryTypeChoice(salaryIncrementPending, 'Pending'),
  SalaryTypeChoice(salaryIncrementApproved, 'Approved'),
  SalaryTypeChoice(salaryIncrementRejected, 'Rejected'),
  SalaryTypeChoice(salaryIncrementCancelled, 'Cancelled'),
];

/// An increment a user raises is limited to this percentage by the backend.
const double salaryIncrementMaxPercentage = 1000;

// ── Employee / references ───────────────────────────────────────────────────

/// The employee a request is for, as `employee_details` names them.
class SalaryIncrementEmployee {
  final String employeeId;
  final String fullName;
  final String status;
  final String department;
  final String designation;

  const SalaryIncrementEmployee({
    required this.employeeId,
    required this.fullName,
    required this.status,
    required this.department,
    required this.designation,
  });

  factory SalaryIncrementEmployee.fromJson(Map<String, dynamic> json) {
    return SalaryIncrementEmployee(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name'] as String? ?? '',
      status: json['employee_status'] as String? ?? '',
      department: json['employee_department_name'] as String? ?? '',
      designation: json['employee_designation_name'] as String? ?? '',
    );
  }

  String get displayName => fullName.isEmpty ? employeeId : fullName;
}

/// A designation, salary structure, location or department a request names:
/// its id and what to call it.
class SalaryIncrementRef {
  final int id;
  final String label;

  const SalaryIncrementRef({required this.id, required this.label});

  /// Null when the response carries none (an employee without a department,
  /// a final value never set).
  static SalaryIncrementRef? tryParse(dynamic raw, String labelKey) {
    if (raw is! Map<String, dynamic>) return null;
    final label = raw[labelKey]?.toString() ?? '';
    return SalaryIncrementRef(id: _asInt(raw['id']), label: label);
  }
}

/// An option of the utils lists a request is made from: a company's
/// designations, active salary structures, locations and departments.
class SalaryIncrementOption {
  final int id;
  final String label;

  /// A second line: a code, the structure's pay or a department's location.
  final String? caption;

  const SalaryIncrementOption({
    required this.id,
    required this.label,
    this.caption,
  });

  factory SalaryIncrementOption.designation(Map<String, dynamic> json) {
    final code = json['designation_code']?.toString() ?? '';
    return SalaryIncrementOption(
      id: _asInt(json['id']),
      label: json['title'] as String? ?? '',
      caption: code.isEmpty ? null : code,
    );
  }

  factory SalaryIncrementOption.structure(Map<String, dynamic> json) {
    final base = _asNullableDouble(json['base_salary']);
    final hourly = _asNullableDouble(json['hourly_rate']);
    return SalaryIncrementOption(
      id: _asInt(json['id']),
      label: json['structure_name'] as String? ?? '',
      caption: base != null
          ? 'Base ${base.toStringAsFixed(2)}'
          : hourly != null
          ? 'Hourly ${hourly.toStringAsFixed(2)}'
          : null,
    );
  }

  factory SalaryIncrementOption.location(Map<String, dynamic> json) {
    final code = json['location_code']?.toString() ?? '';
    return SalaryIncrementOption(
      id: _asInt(json['id']),
      label: json['name'] as String? ?? '',
      caption: code.isEmpty ? null : code,
    );
  }

  /// Departments are per location, so a name alone repeats; the location is
  /// what tells them apart.
  factory SalaryIncrementOption.department(Map<String, dynamic> json) {
    final location = json['location__name']?.toString() ?? '';
    return SalaryIncrementOption(
      id: _asInt(json['id']),
      label: json['name'] as String? ?? '',
      caption: location.isEmpty ? null : location,
    );
  }

  factory SalaryIncrementOption.fromRef(SalaryIncrementRef ref) =>
      SalaryIncrementOption(id: ref.id, label: ref.label);

  /// `"Dhaka Office (DHK)"`-style single line.
  String get display => caption == null ? label : '$label ($caption)';
}

// ── List ────────────────────────────────────────────────────────────────────

class SalaryIncrementListItem {
  final int id;
  final SalaryIncrementEmployee? employee;
  final String status;
  final String statusDisplay;
  final double currentSalary;
  final double incrementPercentage;
  final double finalSalary;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool createdByHr;
  final bool isApplied;
  final DateTime? createdAt;
  final bool canEdit;

  const SalaryIncrementListItem({
    required this.id,
    required this.employee,
    required this.status,
    required this.statusDisplay,
    required this.currentSalary,
    required this.incrementPercentage,
    required this.finalSalary,
    required this.effectiveFrom,
    required this.effectiveTo,
    required this.createdByHr,
    required this.isApplied,
    required this.createdAt,
    required this.canEdit,
  });

  factory SalaryIncrementListItem.fromJson(Map<String, dynamic> json) {
    final employee = json['employee_details'];
    final status = json['status'] as String? ?? '';
    return SalaryIncrementListItem(
      id: _asInt(json['id']),
      employee: employee is Map<String, dynamic>
          ? SalaryIncrementEmployee.fromJson(employee)
          : null,
      status: status,
      statusDisplay: json['status_display'] as String? ?? status,
      currentSalary: _asDouble(json['current_salary']),
      incrementPercentage: _asDouble(json['increment_percentage']),
      finalSalary: _asDouble(json['final_salary']),
      effectiveFrom: _asDate(json['effective_from']),
      effectiveTo: _asDate(json['effective_to']),
      createdByHr: _asBool(json['created_by_hr']),
      isApplied: _asBool(json['is_applied']),
      createdAt: _asDate(json['created_at']),
      canEdit: _asBool(json['can_edit']),
    );
  }
}

class SalaryIncrementListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryIncrementListItem> results;

  const SalaryIncrementListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryIncrementListResponse.fromJson(Map<String, dynamic> json) {
    return SalaryIncrementListResponse(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: _maps(
        json['results'],
      ).map(SalaryIncrementListItem.fromJson).toList(growable: false),
    );
  }
}

// ── Details ─────────────────────────────────────────────────────────────────

/// What `{pk}/details/` sends back (also the answer to create, update and
/// submit). The current designation, structure, location and department are
/// live: once the increment is applied they read the same as the finals.
class SalaryIncrementDetailModel {
  final int id;
  final SalaryIncrementEmployee? employee;
  final String status;
  final String statusDisplay;
  final bool createdByHr;
  final double currentSalary;
  final double incrementPercentage;
  final double finalIncrement;
  final double finalSalary;

  final SalaryIncrementRef? currentDesignation;
  final SalaryIncrementRef? currentSalaryStructure;
  final SalaryIncrementRef? currentWorkingLocation;
  final SalaryIncrementRef? currentDepartment;

  final SalaryIncrementRef? finalDesignation;
  final SalaryIncrementRef? finalSalaryStructure;
  final SalaryIncrementRef? finalWorkingLocation;
  final SalaryIncrementRef? finalDepartment;

  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final String? remarks;
  final bool isApplied;
  final DateTime? appliedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;

  final bool canEdit;
  final bool canCancel;
  final bool canSubmit;

  const SalaryIncrementDetailModel({
    required this.id,
    required this.employee,
    required this.status,
    required this.statusDisplay,
    required this.createdByHr,
    required this.currentSalary,
    required this.incrementPercentage,
    required this.finalIncrement,
    required this.finalSalary,
    required this.currentDesignation,
    required this.currentSalaryStructure,
    required this.currentWorkingLocation,
    required this.currentDepartment,
    required this.finalDesignation,
    required this.finalSalaryStructure,
    required this.finalWorkingLocation,
    required this.finalDepartment,
    required this.effectiveFrom,
    required this.effectiveTo,
    required this.remarks,
    required this.isApplied,
    required this.appliedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.signatoryDetails,
    required this.signatoryHistory,
    required this.canEdit,
    required this.canCancel,
    required this.canSubmit,
  });

  factory SalaryIncrementDetailModel.fromJson(Map<String, dynamic> json) {
    final employee = json['employee_details'];
    final status = json['status'] as String? ?? '';
    final signatories = json['signatory_details'];
    final remarks = json['remarks']?.toString().trim();
    return SalaryIncrementDetailModel(
      id: _asInt(json['id']),
      employee: employee is Map<String, dynamic>
          ? SalaryIncrementEmployee.fromJson(employee)
          : null,
      status: status,
      statusDisplay: json['status_display'] as String? ?? status,
      createdByHr: _asBool(json['created_by_hr']),
      currentSalary: _asDouble(json['current_salary']),
      incrementPercentage: _asDouble(json['increment_percentage']),
      finalIncrement: _asDouble(json['final_increment']),
      finalSalary: _asDouble(json['final_salary']),
      currentDesignation: SalaryIncrementRef.tryParse(
        json['current_designation_details'],
        'title',
      ),
      currentSalaryStructure: SalaryIncrementRef.tryParse(
        json['current_salary_structure_details'],
        'structure_name',
      ),
      currentWorkingLocation: SalaryIncrementRef.tryParse(
        json['current_working_location_details'],
        'name',
      ),
      currentDepartment: SalaryIncrementRef.tryParse(
        json['current_department_details'],
        'name',
      ),
      finalDesignation: SalaryIncrementRef.tryParse(
        json['final_designation_details'],
        'title',
      ),
      finalSalaryStructure: SalaryIncrementRef.tryParse(
        json['final_salary_structure_details'],
        'structure_name',
      ),
      finalWorkingLocation: SalaryIncrementRef.tryParse(
        json['final_working_location_details'],
        'name',
      ),
      finalDepartment: SalaryIncrementRef.tryParse(
        json['final_department_details'],
        'name',
      ),
      effectiveFrom: _asDate(json['effective_from']),
      effectiveTo: _asDate(json['effective_to']),
      remarks: remarks == null || remarks.isEmpty ? null : remarks,
      isApplied: _asBool(json['is_applied']),
      appliedAt: _asDate(json['applied_at']),
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
      signatoryDetails: signatories is Map<String, dynamic>
          ? HrmSignatoryDetails.fromJson(signatories)
          : null,
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      canEdit: _asBool(json['can_edit']),
      canCancel: _asBool(json['can_cancel']),
      canSubmit: _asBool(json['can_submit']),
    );
  }

  /// The current and the proposed value of each assignment, in the order the
  /// comparison table shows them.
  List<SalaryIncrementAssignmentChange> get changes => [
    SalaryIncrementAssignmentChange(
      'Designation',
      currentDesignation,
      finalDesignation,
    ),
    SalaryIncrementAssignmentChange(
      'Salary Structure',
      currentSalaryStructure,
      finalSalaryStructure,
    ),
    SalaryIncrementAssignmentChange(
      'Working Location',
      currentWorkingLocation,
      finalWorkingLocation,
    ),
    SalaryIncrementAssignmentChange(
      'Department',
      currentDepartment,
      finalDepartment,
    ),
  ];
}

/// One row of the current-vs-proposed comparison.
class SalaryIncrementAssignmentChange {
  final String label;
  final SalaryIncrementRef? current;
  final SalaryIncrementRef? proposed;

  const SalaryIncrementAssignmentChange(
    this.label,
    this.current,
    this.proposed,
  );

  /// Whether the request moves the employee to something else. Without a
  /// current value (or a proposed one) there is nothing to compare.
  bool get changed {
    final from = current;
    final to = proposed;
    return from != null && to != null && from.id != to.id;
  }
}

// ── Current salary ──────────────────────────────────────────────────────────

/// `current-salary/`: the employee's salary assignment in force today, which a
/// new request starts from. HR's also names the employee's department and
/// designation.
class SalaryIncrementCurrentSalary {
  final String employeeName;
  final String? employeeId;
  final String structureName;
  final String? companyName;

  /// What the employee is paid: a custom figure on the assignment, else the
  /// structure's. A monthly salary, or an hourly rate for an hourly employee.
  final double? baseSalary;
  final double? hourlyRate;
  final String salaryType;
  final DateTime? effectiveFrom;
  final String? department;
  final String? designation;

  /// Where the employee is placed today, with ids — HR's `current-salary/` only,
  /// so the create form can default the four *final* fields to it. `null` when
  /// the response carries none.
  final SalaryIncrementCurrentPlacement? placement;

  const SalaryIncrementCurrentSalary({
    required this.employeeName,
    required this.employeeId,
    required this.structureName,
    required this.companyName,
    required this.baseSalary,
    required this.hourlyRate,
    required this.salaryType,
    required this.effectiveFrom,
    required this.department,
    required this.designation,
    this.placement,
  });

  /// All three `current-salary/` endpoints answer with the salary assignment's
  /// detail, where `employee` is an object (`{employee_id, full_name, …}`).
  /// Only HR's increment management adds the department and designation names;
  /// HR's appraisals carry them in `current_placement` instead.
  factory SalaryIncrementCurrentSalary.fromJson(Map<String, dynamic> json) {
    final structure = _map(json['salary_structure']);
    final employee = json['employee'];
    final placement = json['current_placement'] is Map<String, dynamic>
        ? SalaryIncrementCurrentPlacement.fromJson(
            json['current_placement'] as Map<String, dynamic>,
            // The assignment's own structure stands in when the placement
            // names none.
            fallbackStructure: SalaryIncrementRef.tryParse(
              json['salary_structure'],
              'structure_name',
            ),
          )
        : null;
    return SalaryIncrementCurrentSalary(
      placement: placement,
      employeeName:
          json['employee_full_name'] as String? ??
          _map(employee)['full_name']?.toString() ??
          '',
      employeeId: employee is Map
          ? _map(employee)['employee_id']?.toString()
          : employee?.toString(),
      structureName:
          json['structure_name'] as String? ??
          structure['structure_name'] as String? ??
          '',
      companyName: json['company_name']?.toString(),
      baseSalary:
          _asNullableDouble(json['base_salary']) ??
          _asNullableDouble(structure['base_salary']),
      hourlyRate: _asNullableDouble(json['hourly_rate']),
      salaryType: json['salary_type']?.toString() ?? '',
      effectiveFrom: _asDate(json['effective_from']),
      department:
          json['employee_department']?.toString() ??
          placement?.department?.label,
      designation:
          json['employee_designation']?.toString() ??
          placement?.designation?.label,
    );
  }

  /// Paid per hour (no monthly salary on the assignment).
  bool get isHourly =>
      baseSalary == null &&
      (hourlyRate != null || isHourlySalaryType(salaryType));

  /// The figure the increment is a percentage of.
  double? get amount => isHourly ? hourlyRate : baseSalary;
}

/// `current_placement` of HR's `current-salary/`: the designation, salary
/// structure, working location and department the employee holds today. Any of
/// them may be absent (an employee with no department).
class SalaryIncrementCurrentPlacement {
  final SalaryIncrementRef? designation;
  final SalaryIncrementRef? salaryStructure;
  final SalaryIncrementRef? workingLocation;
  final SalaryIncrementRef? department;

  const SalaryIncrementCurrentPlacement({
    this.designation,
    this.salaryStructure,
    this.workingLocation,
    this.department,
  });

  factory SalaryIncrementCurrentPlacement.fromJson(
    Map<String, dynamic> json, {
    SalaryIncrementRef? fallbackStructure,
  }) {
    return SalaryIncrementCurrentPlacement(
      designation: SalaryIncrementRef.tryParse(json['designation'], 'title'),
      salaryStructure:
          SalaryIncrementRef.tryParse(
            json['salary_structure'],
            'structure_name',
          ) ??
          fallbackStructure,
      workingLocation: SalaryIncrementRef.tryParse(
        json['working_location'],
        'name',
      ),
      department: SalaryIncrementRef.tryParse(json['department'], 'name'),
    );
  }
}

/// The effect of a percentage on a salary, for the form's live preview. Null
/// without a usable percentage or salary.
class SalaryIncrementPreview {
  final double incrementAmount;
  final double finalSalary;

  const SalaryIncrementPreview(this.incrementAmount, this.finalSalary);

  static SalaryIncrementPreview? of({
    required double? salary,
    required double? percentage,
  }) {
    if (salary == null || salary <= 0) return null;
    if (percentage == null || percentage <= 0) return null;
    final amount = salary * percentage / 100;
    return SalaryIncrementPreview(amount, salary + amount);
  }
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// Response of the two utils endpoints: `?static=true` (companies, statuses)
/// and `?company_id=…` with any of the paged lists switched on.
class SalaryIncrementUtilsResponse {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> statuses;
  final UtilsPaginatedList<SalaryIncrementOption>? designations;
  final UtilsPaginatedList<SalaryIncrementOption>? salaryStructures;
  final UtilsPaginatedList<SalaryIncrementOption>? locations;
  final UtilsPaginatedList<SalaryIncrementOption>? departments;
  final UtilsPaginatedList<BonusEmployeeOption>? employees;

  const SalaryIncrementUtilsResponse({
    this.companies = const [],
    this.statuses = const [],
    this.designations,
    this.salaryStructures,
    this.locations,
    this.departments,
    this.employees,
  });

  factory SalaryIncrementUtilsResponse.fromJson(Map<String, dynamic> json) {
    UtilsPaginatedList<T>? paged<T>(
      String key,
      T Function(Map<String, dynamic>) parser,
    ) => json[key] == null
        ? null
        : UtilsPaginatedList<T>.fromJson(json[key], parser);

    return SalaryIncrementUtilsResponse(
      companies: _maps(
        json['companies'],
      ).map(SalaryTypeCompanyModel.fromJson).toList(growable: false),
      statuses: parseSalaryTypeChoices(json['status']),
      designations: paged('designations', SalaryIncrementOption.designation),
      salaryStructures: paged(
        'salary_structure',
        SalaryIncrementOption.structure,
      ),
      locations: paged('locations', SalaryIncrementOption.location),
      departments: paged('departments', SalaryIncrementOption.department),
      employees: paged('employees', BonusEmployeeOption.fromJson),
    );
  }
}
