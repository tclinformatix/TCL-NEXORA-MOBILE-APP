import 'employee_common_models.dart';

/// One row of Employee List (`fetch-employees/`): the minimum the grid needs.
class EmployeeListItem {
  final String employeeId;
  final String fullName;
  final String? photoUrl;
  final String? contactNumber;
  final String departmentName;
  final String designationName;
  final String workingLocationName;
  final String status;
  final DateTime? joiningDate;

  const EmployeeListItem({
    required this.employeeId,
    required this.fullName,
    this.photoUrl,
    this.contactNumber,
    this.departmentName = '',
    this.designationName = '',
    this.workingLocationName = '',
    this.status = '',
    this.joiningDate,
  });

  factory EmployeeListItem.fromJson(Map<String, dynamic> json) {
    return EmployeeListItem(
      employeeId: employeeString(json['employee_id']),
      fullName: employeeString(json['employee_full_name']),
      photoUrl: employeeNullableString(json['employee_photo_url']),
      contactNumber: employeeNullableString(json['employee_contact_number']),
      departmentName: employeeString(json['employee_department_name']),
      designationName: employeeString(json['employee_designation_name']),
      workingLocationName: employeeString(
        json['employee_working_location_name'],
      ),
      status: employeeString(json['employee_status']),
      joiningDate: employeeDate(json['employee_joining_date']),
    );
  }

  /// The name, or the ID when the backend sent none.
  String get displayName => fullName.isEmpty ? employeeId : fullName;

  /// `"Jane Doe (EMP-001)"`.
  String get label => fullName.isEmpty ? employeeId : '$fullName ($employeeId)';

  /// Up to two letters for an avatar without a photo: first and last name.
  String get initials => employeeInitials(displayName);
}

String employeeInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  final list = parts.toList();
  if (list.length == 1) {
    final only = list.first;
    return (only.length >= 2 ? only.substring(0, 2) : only).toUpperCase();
  }
  return (list.first.substring(0, 1) + list.last.substring(0, 1)).toUpperCase();
}

/// `employee-basic-utils/?static=true`: the companies the user may see and the
/// employment statuses.
class EmployeeListUtils {
  final List<EmployeeCompanyOption> companies;
  final Map<String, String> statuses;

  const EmployeeListUtils({required this.companies, required this.statuses});

  factory EmployeeListUtils.fromJson(Map<String, dynamic> json) {
    final statuses = employeeLabelMap(json['status']);
    return EmployeeListUtils(
      companies: employeeCompanies(json['companies']),
      statuses: statuses.isEmpty ? employeeDefaultStatuses : statuses,
    );
  }
}

// ── Scope lookups (location → department, designation) ─────────────────────

/// One location from `employee-basic-utils/?company_id=…&location=true`.
class EmployeeLocationOption {
  final int id;
  final String name;
  final String? code;

  const EmployeeLocationOption({
    required this.id,
    required this.name,
    this.code,
  });

  factory EmployeeLocationOption.fromJson(Map<String, dynamic> json) {
    return EmployeeLocationOption(
      id: employeeInt(json['id']),
      name: employeeString(json['name']),
      code: employeeNullableString(json['location_code']),
    );
  }

  /// `"Head Office - HO"`, the web's label.
  String get label => code == null ? name : '$name - $code';
}

class EmployeeDepartmentOption {
  final int id;
  final String name;
  final String? code;

  const EmployeeDepartmentOption({
    required this.id,
    required this.name,
    this.code,
  });

  factory EmployeeDepartmentOption.fromJson(Map<String, dynamic> json) {
    return EmployeeDepartmentOption(
      id: employeeInt(json['id']),
      name: employeeString(json['name']),
      code: employeeNullableString(json['department_code']),
    );
  }

  String get label => code == null ? name : '$name ($code)';
}

class EmployeeDesignationOption {
  final int id;
  final String title;
  final String? code;

  const EmployeeDesignationOption({
    required this.id,
    required this.title,
    this.code,
  });

  factory EmployeeDesignationOption.fromJson(Map<String, dynamic> json) {
    return EmployeeDesignationOption(
      id: employeeInt(json['id']),
      title: employeeString(json['title']),
      code: employeeNullableString(json['designation_code']),
    );
  }

  String get label => code == null ? title : '$title ($code)';
}

// ── Detail ──────────────────────────────────────────────────────────────────

/// One emergency contact of the detail answer.
class EmployeeEmergencyContactSummary {
  final int id;
  final String name;
  final String relationship;
  final String number;

  const EmployeeEmergencyContactSummary({
    required this.id,
    required this.name,
    required this.relationship,
    required this.number,
  });

  factory EmployeeEmergencyContactSummary.fromJson(Map<String, dynamic> json) {
    return EmployeeEmergencyContactSummary(
      id: employeeInt(json['id']),
      name: employeeString(json['employee_emergency_contact_name']),
      relationship: employeeString(
        json['employee_emergency_contact_relationship'],
      ),
      number: employeeString(json['employee_emergency_contact_no']),
    );
  }
}

/// What `{id}/detail/` says about an employee: the basic information, with the
/// names behind its ids, the first contact number and the emergency contacts.
class EmployeeDetail {
  final String employeeId;
  final String fullName;
  final String firstName;
  final String middleName;
  final String lastName;
  final String? photoUrl;
  final String status;

  /// The ids behind the names, which the edit form fills its dropdowns from.
  final int? companyId;
  final int? departmentId;
  final int? designationId;
  final int? appointmentLocationId;
  final int? workingLocationId;
  final int? salaryLocationId;
  final String companyName;
  final String departmentName;
  final String designationName;
  final String appointmentLocationName;
  final String workingLocationName;
  final String salaryLocationName;
  final String? contactNumber;
  final String? officeEmail;
  final List<EmployeeEmergencyContactSummary> emergencyContacts;
  final DateTime? hiringDate;
  final DateTime? joiningDate;
  final DateTime? resignedDate;
  final DateTime? terminationDate;
  final DateTime? retiredDate;
  final DateTime? inactiveDate;

  const EmployeeDetail({
    required this.employeeId,
    required this.fullName,
    this.firstName = '',
    this.middleName = '',
    this.lastName = '',
    this.photoUrl,
    this.status = '',
    this.companyId,
    this.departmentId,
    this.designationId,
    this.appointmentLocationId,
    this.workingLocationId,
    this.salaryLocationId,
    this.companyName = '',
    this.departmentName = '',
    this.designationName = '',
    this.appointmentLocationName = '',
    this.workingLocationName = '',
    this.salaryLocationName = '',
    this.contactNumber,
    this.officeEmail,
    this.emergencyContacts = const [],
    this.hiringDate,
    this.joiningDate,
    this.resignedDate,
    this.terminationDate,
    this.retiredDate,
    this.inactiveDate,
  });

  factory EmployeeDetail.fromJson(Map<String, dynamic> json) {
    final contacts = json['employee_emergency_contacts'];
    int? id(String key) => json[key] == null ? null : employeeInt(json[key]);
    return EmployeeDetail(
      employeeId: employeeString(json['employee_id']),
      fullName: employeeString(json['employee_full_name']),
      firstName: employeeString(json['employee_first_name']),
      middleName: employeeString(json['employee_middle_name']),
      lastName: employeeString(json['employee_last_name']),
      photoUrl: employeeNullableString(json['employee_photo_url']),
      status: employeeString(json['employee_status']),
      companyId: id('employee_company'),
      departmentId: id('employee_department'),
      designationId: id('employee_designation'),
      appointmentLocationId: id('employee_appointment_location'),
      workingLocationId: id('employee_working_location'),
      salaryLocationId: id('employee_salary_location'),
      companyName: employeeString(json['employee_company_name']),
      departmentName: employeeString(json['employee_department_name']),
      designationName: employeeString(json['employee_designation_name']),
      appointmentLocationName: employeeString(
        json['employee_appointment_location_name'],
      ),
      workingLocationName: employeeString(
        json['employee_working_location_name'],
      ),
      salaryLocationName: employeeString(json['employee_salary_location_name']),
      contactNumber: employeeNullableString(json['employee_contact_number']),
      officeEmail: employeeNullableString(json['employee_email']),
      emergencyContacts: contacts is List
          ? contacts
                .whereType<Map<String, dynamic>>()
                .map(EmployeeEmergencyContactSummary.fromJson)
                .toList(growable: false)
          : const [],
      hiringDate: employeeDate(json['employee_hiring_date']),
      joiningDate: employeeDate(json['employee_joining_date']),
      resignedDate: employeeDate(json['employee_resigned_date']),
      terminationDate: employeeDate(json['employee_termination_date']),
      retiredDate: employeeDate(json['employee_retired_date']),
      inactiveDate: employeeDate(json['employee_inactive_date']),
    );
  }

  String get displayName => fullName.isEmpty ? employeeId : fullName;

  String get initials => employeeInitials(displayName);

  /// The date that goes with an exit [status], when the record has one.
  DateTime? get exitDate => switch (status) {
    'Resigned' => resignedDate,
    'Terminated' => terminationDate,
    'Retired' => retiredDate,
    'Inactive' => inactiveDate,
    _ => null,
  };
}
