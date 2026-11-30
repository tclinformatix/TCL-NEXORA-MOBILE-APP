import 'package:flutter/widgets.dart' show IconData;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../utils/api_endpoints.dart';
import 'employee_common_models.dart';

/// What the Employee Details page shows and edits. The employee's record is
/// split into twelve [EmployeeSubsection]s (the backend keeps each in its own
/// table, behind its own `…/{id}/detail|update|delete|history/` routes), which
/// the page groups into eight [EmployeeSection]s the user switches between, as
/// the web's tabs do.

/// One record of an employee: where the backend keeps it, what it is called and
/// whether an employee can do without it.
enum EmployeeSubsection {
  employment(null, 'Employment', Icons.badge_rounded, false),
  personal(
    'personal-information',
    'Personal Information',
    Icons.person_rounded,
    false,
  ),
  nationality(
    'nationality-information',
    'Nationality & ID',
    Icons.public_rounded,
    false,
  ),
  contact(
    'contact-information',
    'Contact & Address',
    Icons.contact_phone_rounded,
    false,
  ),
  emergency(
    'emergency-contact-information',
    'Emergency Contacts',
    Icons.emergency_rounded,
    true,
  ),
  education(
    'educational-information',
    'Education',
    Icons.school_rounded,
    false,
  ),
  experience(
    'work-experience-information',
    'Work Experience',
    Icons.work_history_rounded,
    true,
  ),
  bank('bank-information', 'Bank Details', Icons.account_balance_rounded, true),
  salary('salary-structure', 'Salary Structure', Icons.payments_rounded, false),
  schedule('work-schedule', 'Work Schedule', Icons.schedule_rounded, false),
  medical(
    'medical-history-information',
    'Medical History',
    Icons.medical_services_rounded,
    true,
  ),
  police(
    'police-case-information',
    'Police Case',
    Icons.local_police_rounded,
    true,
  );

  /// The router segment after `/employee/`; null for the employee's own record.
  final String? slug;
  final String label;
  final IconData icon;

  /// An employee can have none of it (and it can be removed from them).
  final bool isOptional;

  const EmployeeSubsection(this.slug, this.label, this.icon, this.isOptional);

  String get _base => slug == null
      ? ApiEndpoints.employeesBaseUrl
      : '${ApiEndpoints.employeesBaseUrl}/$slug';

  /// `…/{id}/history/` — the audit trail of one record (`audit-view`).
  String historyEndpoint(String recordId) => '$_base/$recordId/history/';

  /// `…/model-history/` — the audit trail of every record of the kind
  /// (`audit-view-model`).
  String get modelHistoryEndpoint => '$_base/model-history/';

  /// What the audit-history sheets call the record.
  String get historyTitle => '$label History';

  /// What the whole-model audit history is called.
  String get auditTitle => '$label Audit History';

  /// The name the backend knows the model by, for the audit sheet.
  String get modelName => switch (this) {
    employment => 'Employee',
    personal => 'Personal Information',
    nationality => 'Nationality Information',
    contact => 'Contact Information',
    emergency => 'Emergency Contact',
    education => 'Educational Information',
    experience => 'Work Experience',
    bank => 'Bank Information',
    salary => 'Salary Structure',
    schedule => 'Work Schedule',
    medical => 'Medical History',
    police => 'Police Case',
  };
}

/// The sections of the page (its tabs), each a group of subsections.
enum EmployeeSection {
  basic('Basic Info', Icons.badge_rounded, [
    EmployeeSubsection.employment,
    EmployeeSubsection.personal,
  ]),
  nationality('Nationality & ID', Icons.public_rounded, [
    EmployeeSubsection.nationality,
  ]),
  contact('Contact & Address', Icons.contact_phone_rounded, [
    EmployeeSubsection.contact,
    EmployeeSubsection.emergency,
  ]),
  educationCareer('Education & Career', Icons.school_rounded, [
    EmployeeSubsection.education,
    EmployeeSubsection.experience,
  ]),
  bank('Bank Details', Icons.account_balance_rounded, [
    EmployeeSubsection.bank,
  ]),
  salary('Salary Structure', Icons.payments_rounded, [
    EmployeeSubsection.salary,
  ]),
  schedule('Work Schedule', Icons.schedule_rounded, [
    EmployeeSubsection.schedule,
  ]),
  compliance('Compliance & Health', Icons.health_and_safety_rounded, [
    EmployeeSubsection.medical,
    EmployeeSubsection.police,
  ]),

  /// Who manages the employee and who they manage. It reads no record of the
  /// employee's own: the org chart has its own endpoint and permission
  /// (`employee-hierarchy`), so the tab is only offered to those who may see it.
  reporting('Reporting', Icons.account_tree_rounded, []);

  final String label;
  final IconData icon;
  final List<EmployeeSubsection> subsections;

  const EmployeeSection(this.label, this.icon, this.subsections);
}

/// The route argument of Employee Details when it should open on a section other
/// than the first (a bare employee ID opens on Basic Info).
class EmployeeDetailsArgs {
  final String employeeId;
  final EmployeeSection section;

  const EmployeeDetailsArgs(
    this.employeeId, {
    this.section = EmployeeSection.basic,
  });
}

// ── Documents ───────────────────────────────────────────────────────────────

/// A document stored on an employee: where to fetch it and what it is called.
class EmployeeDocument {
  final String url;
  final String name;

  const EmployeeDocument({required this.url, required this.name});

  /// Null when the record has no document in the field.
  static EmployeeDocument? fromUrl(dynamic url) {
    final text = employeeNullableString(url);
    if (text == null) return null;
    return EmployeeDocument(url: text, name: employeeFileName(text) ?? text);
  }

  String get extension {
    final dot = name.lastIndexOf('.');
    return dot <= 0 || dot == name.length - 1
        ? ''
        : name.substring(dot + 1).toLowerCase();
  }
}

// ── Records ─────────────────────────────────────────────────────────────────

class EmployeePersonalInfo {
  final String gender;
  final String genderLabel;
  final String fathersName;
  final String mothersName;
  final String maritalStatus;
  final String maritalLabel;
  final String? spouseName;
  final String? bloodGroup;
  final String? religion;
  final String? religionLabel;
  final DateTime? dateOfBirth;
  final int? age;

  const EmployeePersonalInfo({
    this.gender = '',
    this.genderLabel = '',
    this.fathersName = '',
    this.mothersName = '',
    this.maritalStatus = '',
    this.maritalLabel = '',
    this.spouseName,
    this.bloodGroup,
    this.religion,
    this.religionLabel,
    this.dateOfBirth,
    this.age,
  });

  factory EmployeePersonalInfo.fromJson(Map<String, dynamic> json) {
    return EmployeePersonalInfo(
      gender: employeeString(json['employee_gender']),
      genderLabel: employeeString(json['employee_gender_display']),
      fathersName: employeeString(json['employee_fathers_name']),
      mothersName: employeeString(json['employee_mothers_name']),
      maritalStatus: employeeString(json['employee_marital_status']),
      maritalLabel: employeeString(json['employee_marital_status_display']),
      spouseName: employeeNullableString(json['employee_spouse_name']),
      bloodGroup: employeeNullableString(json['employee_blood_group']),
      religion: employeeNullableString(json['employee_religion']),
      religionLabel: employeeNullableString(json['employee_religion_display']),
      dateOfBirth: employeeDate(json['employee_date_of_birth']),
      age: json['employee_age'] == null
          ? null
          : employeeInt(json['employee_age']),
    );
  }
}

class EmployeeContactInfo {
  final String personalContact;
  final String? alternativeContact;
  final String? officeContact;
  final String personalEmail;
  final String? officeEmail;
  final String presentAddress;
  final String permanentAddress;

  const EmployeeContactInfo({
    this.personalContact = '',
    this.alternativeContact,
    this.officeContact,
    this.personalEmail = '',
    this.officeEmail,
    this.presentAddress = '',
    this.permanentAddress = '',
  });

  factory EmployeeContactInfo.fromJson(Map<String, dynamic> json) {
    return EmployeeContactInfo(
      personalContact: employeeString(json['employee_personal_contact_no']),
      alternativeContact: employeeNullableString(
        json['employee_alternative_contact_no'],
      ),
      officeContact: employeeNullableString(json['employee_office_contact_no']),
      personalEmail: employeeString(json['employee_personal_email']),
      officeEmail: employeeNullableString(json['employee_office_email']),
      presentAddress: employeeString(json['employee_present_address']),
      permanentAddress: employeeString(json['employee_permanent_address']),
    );
  }
}

/// One emergency contact (`…/{contact id}/…`; the list is keyed by employee).
class EmployeeEmergencyContact {
  final int id;
  final String name;
  final String relationship;
  final String relationshipLabel;
  final String number;
  final String? address;

  const EmployeeEmergencyContact({
    required this.id,
    required this.name,
    this.relationship = '',
    this.relationshipLabel = '',
    this.number = '',
    this.address,
  });

  factory EmployeeEmergencyContact.fromJson(Map<String, dynamic> json) {
    final relationship = employeeString(
      json['employee_emergency_contact_relationship'],
    );
    final label = employeeString(
      json['employee_emergency_contact_relationship_display'],
    );
    return EmployeeEmergencyContact(
      id: employeeInt(json['id']),
      name: employeeString(json['employee_emergency_contact_name']),
      relationship: relationship,
      relationshipLabel: label.isEmpty ? relationship : label,
      number: employeeString(json['employee_emergency_contact_no']),
      address: employeeNullableString(
        json['employee_emergency_contact_address'],
      ),
    );
  }
}

class EmployeeEducationInfo {
  final String degree;
  final String degreeLabel;
  final String institution;

  /// By the request field of the certificate (`employee_ssc_certificate`…).
  final Map<String, EmployeeDocument> certificates;

  const EmployeeEducationInfo({
    this.degree = '',
    this.degreeLabel = '',
    this.institution = '',
    this.certificates = const {},
  });

  factory EmployeeEducationInfo.fromJson(Map<String, dynamic> json) {
    final certificates = <String, EmployeeDocument>{};
    for (final slot in employeeCertificateFields) {
      final document = EmployeeDocument.fromUrl(json['${slot}_url']);
      if (document != null) certificates[slot] = document;
    }
    final degree = employeeString(json['employee_highest_achieved_degree']);
    final label = employeeString(
      json['employee_highest_achieved_degree_display'],
    );
    return EmployeeEducationInfo(
      degree: degree,
      degreeLabel: label.isEmpty ? degree : label,
      institution: employeeString(
        json['employee_highest_achieving_institution_name'],
      ),
      certificates: certificates,
    );
  }
}

/// The request fields of the eight certificates, lowest degree first.
const List<String> employeeCertificateFields = [
  'employee_psc_certificate',
  'employee_jsc_certificate',
  'employee_ssc_certificate',
  'employee_hsc_certificate',
  'employee_diploma_certificate',
  'employee_bachelor_certificate',
  'employee_master_certificate',
  'employee_phd_certificate',
];

class EmployeeExperienceInfo {
  final String organization;
  final String? designation;
  final DateTime? joiningDate;
  final DateTime? leavingDate;
  final int? months;
  final EmployeeDocument? certificate;

  const EmployeeExperienceInfo({
    this.organization = '',
    this.designation,
    this.joiningDate,
    this.leavingDate,
    this.months,
    this.certificate,
  });

  factory EmployeeExperienceInfo.fromJson(Map<String, dynamic> json) {
    return EmployeeExperienceInfo(
      organization: employeeString(json['employee_previous_organization_name']),
      designation: employeeNullableString(
        json['employee_previous_organization_designation'],
      ),
      joiningDate: employeeDate(
        json['employee_previous_organization_joining_date'],
      ),
      leavingDate: employeeDate(
        json['employee_previous_organization_leaving_date'],
      ),
      months: json['total_experience_in_months'] == null
          ? null
          : employeeInt(json['total_experience_in_months']),
      certificate: EmployeeDocument.fromUrl(
        json['employee_previous_organization_experience_certificate_url'],
      ),
    );
  }

  /// `2 years 3 months`, or null when the period is not known.
  String? get duration {
    final total = months;
    if (total == null || total < 0) return null;
    final years = total ~/ 12;
    final rest = total % 12;
    final parts = [
      if (years > 0) '$years ${years == 1 ? 'year' : 'years'}',
      if (rest > 0) '$rest ${rest == 1 ? 'month' : 'months'}',
    ];
    return parts.isEmpty ? 'Less than a month' : parts.join(' ');
  }
}

class EmployeeNationalityInfo {
  final String nationality;
  final String nationalityLabel;
  final String? nationalId;
  final String? passportNumber;
  final String? ssn;
  final String? birthCertificateNumber;
  final EmployeeDocument? nationalIdCopy;
  final EmployeeDocument? passportCopy;
  final EmployeeDocument? otherDocument;

  const EmployeeNationalityInfo({
    this.nationality = '',
    this.nationalityLabel = '',
    this.nationalId,
    this.passportNumber,
    this.ssn,
    this.birthCertificateNumber,
    this.nationalIdCopy,
    this.passportCopy,
    this.otherDocument,
  });

  factory EmployeeNationalityInfo.fromJson(Map<String, dynamic> json) {
    final nationality = employeeString(json['employee_nationality']);
    final label = employeeString(json['employee_nationality_display']);
    return EmployeeNationalityInfo(
      nationality: nationality,
      nationalityLabel: label.isEmpty ? nationality : label,
      nationalId: employeeNullableString(json['employee_national_id']),
      passportNumber: employeeNullableString(json['employee_passport_number']),
      ssn: employeeNullableString(json['employe_ssn']),
      birthCertificateNumber: employeeNullableString(
        json['employee_birth_certificate_number'],
      ),
      nationalIdCopy: EmployeeDocument.fromUrl(
        json['employee_national_id_scanned_copy_url'],
      ),
      passportCopy: EmployeeDocument.fromUrl(
        json['employee_passport_scanned_copy_url'],
      ),
      otherDocument: EmployeeDocument.fromUrl(
        json['employee_other_nationality_document_url'],
      ),
    );
  }
}

class EmployeeBankInfo {
  final String bankName;
  final String branchName;
  final String? bankAddress;
  final String accountHolder;
  final String accountNumber;
  final String accountType;
  final String accountTypeLabel;

  const EmployeeBankInfo({
    this.bankName = '',
    this.branchName = '',
    this.bankAddress,
    this.accountHolder = '',
    this.accountNumber = '',
    this.accountType = '',
    this.accountTypeLabel = '',
  });

  factory EmployeeBankInfo.fromJson(Map<String, dynamic> json) {
    final type = employeeString(json['account_type']);
    final label = employeeString(json['account_type_display']);
    return EmployeeBankInfo(
      bankName: employeeString(json['bank_name']),
      branchName: employeeString(json['branch_name']),
      bankAddress: employeeNullableString(json['bank_address']),
      accountHolder: employeeString(json['account_holder_name']),
      accountNumber: employeeString(json['account_number']),
      accountType: type,
      accountTypeLabel: label.isEmpty ? type : label,
    );
  }
}

class EmployeeMedicalInfo {
  final bool asthma;
  final bool diabetes;
  final bool heartDisease;
  final bool epilepsy;
  final bool kidneyDisease;
  final bool bloodPressure;
  final String? allergy;
  final String? bloodGroup;

  const EmployeeMedicalInfo({
    this.asthma = false,
    this.diabetes = false,
    this.heartDisease = false,
    this.epilepsy = false,
    this.kidneyDisease = false,
    this.bloodPressure = false,
    this.allergy,
    this.bloodGroup,
  });

  factory EmployeeMedicalInfo.fromJson(Map<String, dynamic> json) {
    return EmployeeMedicalInfo(
      asthma: employeeBool(json['asthma_history']),
      diabetes: employeeBool(json['diabetes_history']),
      heartDisease: employeeBool(json['heart_disease_history']),
      epilepsy: employeeBool(json['epilepsy_history']),
      kidneyDisease: employeeBool(json['kidney_disease_history']),
      bloodPressure: employeeBool(json['blood_pressure_history']),
      allergy: employeeNullableString(json['allergy_history']),
      bloodGroup: employeeNullableString(json['employee_blood_group']),
    );
  }

  /// The conditions reported, by name.
  List<String> get conditions => [
    if (asthma) 'Asthma',
    if (diabetes) 'Diabetes',
    if (heartDisease) 'Heart Disease',
    if (epilepsy) 'Epilepsy',
    if (kidneyDisease) 'Kidney Disease',
    if (bloodPressure) 'Blood Pressure',
  ];

  bool get hasAnything => conditions.isNotEmpty || allergy != null;
}

class EmployeePoliceCaseInfo {
  final bool hasCase;
  final String? description;

  const EmployeePoliceCaseInfo({this.hasCase = false, this.description});

  factory EmployeePoliceCaseInfo.fromJson(Map<String, dynamic> json) {
    return EmployeePoliceCaseInfo(
      hasCase: employeeBool(json['police_case_history']),
      description: employeeNullableString(json['police_case_description']),
    );
  }
}

/// The salary structure assigned to the employee, with the figure it resolves
/// to (the structure's own, or the override).
class EmployeeSalaryAssignment {
  final int id;
  final int? structureId;
  final String structureName;
  final String? companyName;
  final String? gradeName;
  final String? structureDescription;
  final String? structureBaseSalaryText;
  final String? structureHourlyRateText;
  final bool isHourly;
  final double? baseSalary;
  final double? hourlyRate;
  final double? customBaseSalary;
  final double? customHourlyRate;
  final bool isOverridden;
  final double? monthlyAmount;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isActive;
  final String? remarks;

  const EmployeeSalaryAssignment({
    required this.id,
    this.structureId,
    this.structureName = '',
    this.companyName,
    this.gradeName,
    this.structureDescription,
    this.structureBaseSalaryText,
    this.structureHourlyRateText,
    this.isHourly = false,
    this.baseSalary,
    this.hourlyRate,
    this.customBaseSalary,
    this.customHourlyRate,
    this.isOverridden = false,
    this.monthlyAmount,
    this.effectiveFrom,
    this.effectiveTo,
    this.isActive = true,
    this.remarks,
  });

  factory EmployeeSalaryAssignment.fromJson(Map<String, dynamic> json) {
    final structure = employeeMap(json['salary_structure_details']);
    return EmployeeSalaryAssignment(
      id: employeeInt(json['id']),
      structureId: json['salary_structure'] == null
          ? null
          : employeeInt(json['salary_structure']),
      structureName: employeeString(structure['structure_name']),
      companyName: employeeNullableString(structure['company_name']),
      gradeName: employeeNullableString(structure['salary_grade']),
      structureDescription: employeeNullableString(structure['description']),
      structureBaseSalaryText: employeeNullableString(structure['base_salary']),
      structureHourlyRateText: employeeNullableString(structure['hourly_rate']),
      isHourly: employeeString(json['salary_type']) == 'HOURLY_RATE',
      baseSalary: employeeNumber(json['base_salary']),
      hourlyRate: employeeNumber(json['hourly_rate']),
      customBaseSalary: employeeNumber(json['custom_base_salary']),
      customHourlyRate: employeeNumber(json['custom_hourly_rate']),
      isOverridden: employeeBool(json['is_overridden']),
      monthlyAmount: employeeNumber(json['monthly_salary_amount']),
      effectiveFrom: employeeDate(json['effective_from']),
      effectiveTo: employeeDate(json['effective_to']),
      isActive: json['is_active'] == null
          ? true
          : employeeBool(json['is_active']),
      remarks: employeeNullableString(json['remarks']),
    );
  }

  /// What the employee is paid: the monthly salary, or the hourly rate.
  double? get amount => isHourly ? hourlyRate : (baseSalary ?? monthlyAmount);
}

/// The work schedule: which shift, over what period, and whether it is the
/// one in force.
class EmployeeScheduleInfo {
  final int id;
  final int? workshiftId;
  final String shiftName;
  final String? startTime;
  final String? endTime;
  final int? breakMinutes;
  final int? graceMinutes;
  final bool flexibleHours;
  final bool nightShift;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isCurrent;

  const EmployeeScheduleInfo({
    required this.id,
    this.workshiftId,
    this.shiftName = '',
    this.startTime,
    this.endTime,
    this.breakMinutes,
    this.graceMinutes,
    this.flexibleHours = false,
    this.nightShift = false,
    this.effectiveFrom,
    this.effectiveTo,
    this.isCurrent = false,
  });

  factory EmployeeScheduleInfo.fromJson(Map<String, dynamic> json) {
    final shift = employeeMap(json['workshift_details']);
    return EmployeeScheduleInfo(
      id: employeeInt(json['id']),
      workshiftId: json['workshift'] == null
          ? null
          : employeeInt(json['workshift']),
      shiftName: employeeString(shift['name']),
      startTime: employeeNullableString(shift['start_time']),
      endTime: employeeNullableString(shift['end_time']),
      breakMinutes: shift['break_duration_minutes'] == null
          ? null
          : employeeInt(shift['break_duration_minutes']),
      graceMinutes: shift['grace_period_minutes'] == null
          ? null
          : employeeInt(shift['grace_period_minutes']),
      flexibleHours: employeeBool(shift['flexible_hours']),
      nightShift: employeeBool(shift['is_night_shift']),
      effectiveFrom: employeeDate(json['effective_from']),
      effectiveTo: employeeDate(json['effective_to']),
      isCurrent: employeeBool(json['is_current']),
    );
  }

  /// `09:00 – 17:00` (seconds dropped), or null when the shift has no times.
  String? get timeRange {
    final from = _clock(startTime);
    final to = _clock(endTime);
    return from == null || to == null ? null : '$from – $to';
  }

  static String? _clock(String? time) {
    if (time == null) return null;
    final parts = time.split(':');
    return parts.length < 2 ? time : '${parts[0]}:${parts[1]}';
  }
}

/// One employment status change (`{id}/status-change-history/`).
class EmployeeStatusChange {
  final int id;
  final String? oldStatus;
  final String newStatus;
  final DateTime? oldStatusDate;
  final DateTime? newStatusDate;
  final String changedBy;
  final DateTime? changedAt;
  final String description;

  const EmployeeStatusChange({
    required this.id,
    this.oldStatus,
    this.newStatus = '',
    this.oldStatusDate,
    this.newStatusDate,
    this.changedBy = '',
    this.changedAt,
    this.description = '',
  });

  factory EmployeeStatusChange.fromJson(Map<String, dynamic> json) {
    return EmployeeStatusChange(
      id: employeeInt(json['id']),
      oldStatus: employeeNullableString(json['old_status']),
      newStatus: employeeString(json['new_status']),
      oldStatusDate: employeeDate(json['old_status_date']),
      newStatusDate: employeeDate(json['new_status_date']),
      changedBy: employeeString(json['changed_by_display']),
      changedAt: employeeDate(json['changed_at'])?.toLocal(),
      description: employeeString(json['description']),
    );
  }
}

// ── Payroll export ──────────────────────────────────────────────────────────

enum EmployeePayrollFormat { pdf, excel }

/// A payroll statement of one month for one employee (`export-payroll-doc/`).
class EmployeePayrollExportRequest {
  final int month;
  final int year;
  final EmployeePayrollFormat format;

  const EmployeePayrollExportRequest({
    required this.month,
    required this.year,
    required this.format,
  });

  Map<String, String> toQuery({
    required int companyId,
    required String employeeId,
  }) => {
    'month': '$month',
    'year': '$year',
    'company': '$companyId',
    'file_format': format == EmployeePayrollFormat.excel ? 'excel' : 'pdf',
    'employee_id': employeeId,
  };

  String fileName(String employeeId) =>
      'payroll_statement_${employeeId}_${month}_$year.'
      '${format == EmployeePayrollFormat.excel ? 'xlsx' : 'pdf'}';
}

/// The record of [subsection] a `…/detail/` answer describes, parsed.
Object parseEmployeeRecord(
  EmployeeSubsection subsection,
  Map<String, dynamic> json,
) => switch (subsection) {
  EmployeeSubsection.personal => EmployeePersonalInfo.fromJson(json),
  EmployeeSubsection.nationality => EmployeeNationalityInfo.fromJson(json),
  EmployeeSubsection.contact => EmployeeContactInfo.fromJson(json),
  EmployeeSubsection.education => EmployeeEducationInfo.fromJson(json),
  EmployeeSubsection.experience => EmployeeExperienceInfo.fromJson(json),
  EmployeeSubsection.bank => EmployeeBankInfo.fromJson(json),
  EmployeeSubsection.salary => EmployeeSalaryAssignment.fromJson(json),
  EmployeeSubsection.schedule => EmployeeScheduleInfo.fromJson(json),
  EmployeeSubsection.medical => EmployeeMedicalInfo.fromJson(json),
  EmployeeSubsection.police => EmployeePoliceCaseInfo.fromJson(json),
  _ => json,
};
