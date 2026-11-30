import 'package:file_picker/file_picker.dart';

import 'employee_common_models.dart';
import 'employee_details_models.dart';

/// Add Employee is one multipart `create-employee/` call that the backend runs as
/// a single transaction (basic information, personal, contact, one emergency
/// contact, education, work experience, nationality, medical, police case, bank,
/// work schedule and salary structure — all or nothing). The form is split into
/// the web's eleven steps and held in an [AddEmployeeDraft]; each step validates
/// itself the way the serializers will, so the API is not the validator.

/// The steps, in the order the web lists them: the seven the employee cannot be
/// created without, then four optional ones.
enum AddEmployeeStep {
  basic('Basic Info', 'Company, placement and dates', true),
  personal('Personal', 'Date of birth, gender and marital status', true),
  contact('Contact', 'Phones, emails, addresses and emergency contacts', true),
  education('Education', 'Highest degree and certificates', true),
  nationality('Nationality', 'National ID, passport and documents', true),
  salary('Salary Structure', 'Pay structure and optional overrides', true),
  schedule('Work Schedule', 'Shift and whether it is current', true),
  experience('Experience', 'Previous employment', false),
  bank('Bank Info', 'Account details for payroll', false),
  medical('Medical History', 'Conditions and allergies', false),
  police('Police Case', 'Background legal record', false);

  final String label;
  final String description;
  final bool isRequired;

  const AddEmployeeStep(this.label, this.description, this.isRequired);
}

/// How a step stands, for its chip: [complete] (done, or an optional step with
/// something filled in), [incomplete] (a required step still to do, or any step
/// with a problem) and [empty] (an optional step nothing was entered in).
///
/// [modified] is the Edit form's: the step has changes not saved yet.
enum AddEmployeeStepState { complete, incomplete, empty, modified }

// ── Choices ─────────────────────────────────────────────────────────────────

/// The choice lists of the form, from the five `…/utils/?static=true` routes.
/// The built-in [defaults] are the model's own lists, used for any list the
/// server did not answer, so the form is usable offline of a utils failure.
class AddEmployeeChoices {
  final Map<String, String> genders;
  final Map<String, String> maritalStatuses;
  final Map<String, String> religions;
  final Map<String, String> bloodGroups;
  final Map<String, String> qualifications;
  final Map<String, String> nationalities;
  final Map<String, String> accountTypes;
  final Map<String, String> relationships;

  const AddEmployeeChoices({
    required this.genders,
    required this.maritalStatuses,
    required this.religions,
    required this.bloodGroups,
    required this.qualifications,
    required this.nationalities,
    required this.accountTypes,
    required this.relationships,
  });

  static const AddEmployeeChoices defaults = AddEmployeeChoices(
    genders: {
      'male': 'Male',
      'female': 'Female',
      'other': 'Other',
      'prefer_not_to_say': 'Prefer Not to Say',
    },
    maritalStatuses: {
      'Single': 'Single',
      'Married': 'Married',
      'Divorced': 'Divorced',
      'Widowed': 'Widowed',
      'Widower': 'Widower',
    },
    religions: {
      'Islam': 'Islam',
      'Hinduism': 'Hinduism',
      'Christian': 'Christian',
      'Buddhism': 'Buddhism',
    },
    bloodGroups: {
      'A+': 'A+',
      'A-': 'A-',
      'B+': 'B+',
      'B-': 'B-',
      'AB+': 'AB+',
      'AB-': 'AB-',
      'O+': 'O+',
      'O-': 'O-',
    },
    qualifications: {
      'PSC': 'PSC',
      'JSC': 'JSC',
      'SSC': 'SSC',
      'HSC': 'HSC',
      'Diploma': 'Diploma',
      'Bachelor': 'Bachelor',
      'Master': 'Master',
      'PhD': 'PhD',
    },
    nationalities: {
      'Bangladeshi': 'Bangladeshi',
      'Indian': 'Indian',
      'Emirati': 'Emirati',
      'Nepali': 'Nepali',
      'Bhutanese': 'Bhutanese',
      'Sri Lankan': 'Sri Lankan',
      'Pakistani': 'Pakistani',
      'Afghani': 'Afghani',
      'Other': 'Other',
    },
    accountTypes: {
      'Savings': 'Savings',
      'Salary': 'Salary',
      'Joint': 'Joint',
      'Business': 'Business',
      'Corporate': 'Corporate',
      'NRI': 'NRI',
      'Student': 'Student',
      'Zero Balance': 'Zero Balance',
      'Recurring Deposit': 'Recurring Deposit',
      'Current': 'Current',
      'Fixed Deposit': 'Fixed Deposit',
    },
    relationships: {
      'Father': 'Father',
      'Mother': 'Mother',
      'Brother': 'Brother',
      'Sister': 'Sister',
      'Spouse': 'Spouse',
      'Friend': 'Friend',
      'Others': 'Others',
    },
  );

  AddEmployeeChoices copyWith({
    Map<String, String>? genders,
    Map<String, String>? maritalStatuses,
    Map<String, String>? religions,
    Map<String, String>? bloodGroups,
    Map<String, String>? qualifications,
    Map<String, String>? nationalities,
    Map<String, String>? accountTypes,
    Map<String, String>? relationships,
  }) {
    return AddEmployeeChoices(
      genders: _nonEmpty(genders, this.genders),
      maritalStatuses: _nonEmpty(maritalStatuses, this.maritalStatuses),
      religions: _nonEmpty(religions, this.religions),
      bloodGroups: _nonEmpty(bloodGroups, this.bloodGroups),
      qualifications: _nonEmpty(qualifications, this.qualifications),
      nationalities: _nonEmpty(nationalities, this.nationalities),
      accountTypes: _nonEmpty(accountTypes, this.accountTypes),
      relationships: _nonEmpty(relationships, this.relationships),
    );
  }

  static Map<String, String> _nonEmpty(
    Map<String, String>? incoming,
    Map<String, String> current,
  ) => incoming == null || incoming.isEmpty ? current : incoming;
}

// ── Options ─────────────────────────────────────────────────────────────────

/// One salary structure of the company (`salary-structure/utils/?salary_structure=true`).
class EmployeeSalaryStructureOption {
  final int id;
  final String name;
  final String? baseSalaryText;
  final String? hourlyRateText;

  const EmployeeSalaryStructureOption({
    required this.id,
    required this.name,
    this.baseSalaryText,
    this.hourlyRateText,
  });

  factory EmployeeSalaryStructureOption.fromJson(Map<String, dynamic> json) {
    return EmployeeSalaryStructureOption(
      id: employeeInt(json['id']),
      name: employeeString(json['structure_name']),
      baseSalaryText: employeeNullableString(json['base_salary']),
      hourlyRateText: employeeNullableString(json['hourly_rate']),
    );
  }

  /// A structure pays either a base salary or an hourly rate. An override has to
  /// be of the same kind, which the backend enforces.
  bool get isBaseSalary => (employeeNumber(baseSalaryText) ?? 0) > 0;
  bool get isHourlyRate => (employeeNumber(hourlyRateText) ?? 0) > 0;

  /// `"Grade A (Base: 25000.00)"`, the web's label.
  String get label {
    final title = name.isEmpty ? 'Structure #$id' : name;
    final base = baseSalaryText == null ? '' : ' (Base: $baseSalaryText)';
    final hourly = hourlyRateText == null ? '' : ' (Hourly: $hourlyRateText)';
    return '$title$base$hourly';
  }
}

/// One work shift (`workshifts/get-workshifts/`). A shift with no company,
/// location or department listed applies everywhere.
class EmployeeWorkShiftOption {
  final int id;
  final String name;
  final String startTime;
  final String endTime;
  final bool flexibleHours;
  final bool isNightShift;
  final List<int> companyIds;
  final List<int> locationIds;
  final List<int> departmentIds;

  const EmployeeWorkShiftOption({
    required this.id,
    required this.name,
    this.startTime = '',
    this.endTime = '',
    this.flexibleHours = false,
    this.isNightShift = false,
    this.companyIds = const [],
    this.locationIds = const [],
    this.departmentIds = const [],
  });

  factory EmployeeWorkShiftOption.fromJson(Map<String, dynamic> json) {
    return EmployeeWorkShiftOption(
      id: employeeInt(json['id']),
      name: employeeString(json['name']),
      startTime: _clock(json['start_time']),
      endTime: _clock(json['end_time']),
      flexibleHours: employeeBool(json['flexible_hours']),
      isNightShift: employeeBool(json['is_night_shift']),
      companyIds: _ids(json['company']),
      locationIds: _ids(json['location']),
      departmentIds: _ids(json['department']),
    );
  }

  /// `"Day Shift (09:00 - 17:00) - Flexible Hours"`, the web's label.
  String get label {
    final title = name.isEmpty ? 'Shift' : name;
    final times = startTime.isEmpty && endTime.isEmpty
        ? ''
        : ' ($startTime - $endTime)';
    return '$title$times${flexibleHours ? ' - Flexible Hours' : ''}'
        '${isNightShift ? ' - Night Shift' : ''}';
  }

  /// `09:00:00` → `09:00`.
  static String _clock(dynamic v) {
    final text = employeeString(v);
    return text.length >= 5 ? text.substring(0, 5) : text;
  }

  /// A scope field is a list of ids, a list of `{id}` objects or one id.
  static List<int> _ids(dynamic v) {
    if (v == null) return const [];
    final items = v is List ? v : [v];
    return items
        .map(
          (item) =>
              item is Map ? employeeInt(item['id'], -1) : employeeInt(item, -1),
        )
        .where((id) => id >= 0)
        .toList(growable: false);
  }

  /// The shifts to offer an employee of this company / location / department,
  /// as the web narrows them: by company first (falling back to every shift when
  /// the company has none), then by location and department (falling back to
  /// the company's). A shift that names no scope fits everything.
  static List<EmployeeWorkShiftOption> forContext(
    List<EmployeeWorkShiftOption> all, {
    int? companyId,
    int? locationId,
    int? departmentId,
  }) {
    if (all.isEmpty) return const [];
    bool fits(List<int> ids, int? id) =>
        id == null || ids.isEmpty || ids.contains(id);

    final ofCompany = companyId == null
        ? all
        : all.where((s) => fits(s.companyIds, companyId)).toList();
    if (ofCompany.isEmpty) return all;

    final specific = ofCompany
        .where(
          (s) =>
              fits(s.locationIds, locationId) &&
              fits(s.departmentIds, departmentId),
        )
        .toList();
    return specific.isNotEmpty ? specific : ofCompany;
  }
}

// ── Emergency contacts ──────────────────────────────────────────────────────

/// The most emergency contacts an employee may have (the backend's limit).
const int employeeMaxEmergencyContacts = 5;

class EmergencyContactDraft {
  /// Identifies the card across edits and removals; never sent.
  final int key;
  String name;
  String relationship;
  String number;
  String address;

  EmergencyContactDraft({
    required this.key,
    this.name = '',
    this.relationship = '',
    this.number = '',
    this.address = '',
  });

  bool get isBlank =>
      name.trim().isEmpty && number.trim().isEmpty && address.trim().isEmpty;

  Map<String, String> toFields({String? employeeId}) {
    final trimmedAddress = address.trim();
    return {
      if (employeeId != null) 'employee_id': employeeId,
      'employee_emergency_contact_name': name.trim(),
      'employee_emergency_contact_relationship': relationship,
      'employee_emergency_contact_no': number.trim(),
      if (trimmedAddress.isNotEmpty)
        'employee_emergency_contact_address': trimmedAddress,
    };
  }
}

// ── Documents ───────────────────────────────────────────────────────────────

/// A document slot of the form: the request field it is sent under and its label.
class EmployeeDocumentSlot {
  final String field;
  final String label;

  const EmployeeDocumentSlot(this.field, this.label);
}

/// The certificates of the education step, lowest degree first.
const List<EmployeeDocumentSlot> employeeCertificateSlots = [
  EmployeeDocumentSlot('employee_psc_certificate', 'PSC Certificate'),
  EmployeeDocumentSlot('employee_jsc_certificate', 'JSC Certificate'),
  EmployeeDocumentSlot('employee_ssc_certificate', 'SSC Certificate'),
  EmployeeDocumentSlot('employee_hsc_certificate', 'HSC Certificate'),
  EmployeeDocumentSlot('employee_diploma_certificate', 'Diploma Certificate'),
  EmployeeDocumentSlot('employee_bachelor_certificate', 'Bachelor Certificate'),
  EmployeeDocumentSlot('employee_master_certificate', 'Master Certificate'),
  EmployeeDocumentSlot('employee_phd_certificate', 'PhD Certificate'),
];

const String employeePhotoField = 'employee_photo';
const String employeeExperienceCertificateField =
    'employee_previous_organization_experience_certificate';
const String employeeNationalIdCopyField = 'employee_national_id_scanned_copy';
const String employeePassportCopyField = 'employee_passport_scanned_copy';
const String employeeOtherDocumentField = 'employee_other_nationality_document';

// ── Validation helpers ──────────────────────────────────────────────────────

/// Strips what people paste into a phone number: spaces, hyphens, brackets.
String normalizeEmployeePhone(String value) =>
    value.replaceAll(RegExp(r'[\s\-()]'), '');

final RegExp _phonePattern = RegExp(r'^\+?[0-9]{6,20}$');
final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _accountNumberPattern = RegExp(r'^[0-9]+(-[0-9]+)*$');
final RegExp _passportPattern = RegExp(r'^[A-Z0-9]{6,30}$');

bool isValidEmployeePhone(String value) =>
    _phonePattern.hasMatch(normalizeEmployeePhone(value));

bool isValidEmployeeEmail(String value) => _emailPattern.hasMatch(value.trim());

/// A national ID without the spaces and hyphens people type into it.
String normalizeEmployeeNationalId(String value) =>
    value.replaceAll(RegExp(r'[\s-]'), '');

/// Valid Bangladeshi National ID lengths.
const List<int> bangladeshiNationalIdLengths = [10, 13, 17];

/// The youngest an employee may be, in years.
const int employeeMinimumAge = 18;

/// Marital statuses that go with a spouse; the backend drops the name for any
/// other.
const Set<String> employeeSpouseStatuses = {
  'Married',
  'Divorced',
  'Widowed',
  'Widower',
};

/// A police case must be described in at least this many characters.
const int employeeMinimumCaseDescription = 10;

/// An allergy must be described in at least this many characters.
const int employeeMinimumAllergyDescription = 3;

int employeeAgeOn(DateTime birthDate, DateTime today) {
  var age = today.year - birthDate.year;
  if (today.month < birthDate.month ||
      (today.month == birthDate.month && today.day < birthDate.day)) {
    age--;
  }
  return age;
}

// ── The draft ───────────────────────────────────────────────────────────────

/// Everything entered in the Add Employee form. The widgets read and write it
/// through the provider; it knows nothing of them.
class AddEmployeeDraft {
  // Basic information
  String employeeId = '';
  String firstName = '';
  String middleName = '';
  String lastName = '';
  int? companyId;
  int? appointmentLocationId;
  int? workingLocationId;
  int? salaryLocationId;
  int? departmentId;
  int? designationId;
  String status = 'Active';
  DateTime? hiringDate;
  DateTime? joiningDate;

  /// The date that goes with an exit [status] (resigned, terminated, retired,
  /// inactive); meaningless for any other.
  DateTime? exitDate;
  PlatformFile? photo;

  // Personal information
  String gender = 'male';
  String fathersName = '';
  String mothersName = '';
  String maritalStatus = 'Single';
  String spouseName = '';
  String? bloodGroup;
  String? religion = 'Islam';
  DateTime? dateOfBirth;

  // Contact information
  String personalContact = '';
  String alternativeContact = '';
  String officeContact = '';
  String personalEmail = '';
  String officeEmail = '';
  String presentAddress = '';
  String permanentAddress = '';
  bool permanentSameAsPresent = false;
  final List<EmergencyContactDraft> emergencyContacts = [
    EmergencyContactDraft(key: 0),
  ];
  int _nextContactKey = 1;

  // Education
  String degree = 'Bachelor';
  String institution = '';
  final Map<String, PlatformFile> certificates = {};

  // Work experience (optional)
  String previousOrganization = '';
  String previousDesignation = '';
  DateTime? previousJoiningDate;
  DateTime? previousLeavingDate;
  PlatformFile? experienceCertificate;

  // Nationality
  String nationality = 'Bangladeshi';
  String nationalId = '';
  String passportNumber = '';
  String ssn = '';
  String birthCertificateNumber = '';
  PlatformFile? nationalIdCopy;
  PlatformFile? passportCopy;
  PlatformFile? otherDocument;

  // Bank (optional)
  String bankName = '';
  String branchName = '';
  String accountNumber = '';
  String accountType = 'Salary';
  String accountHolder = '';
  String bankAddress = '';

  // Medical history (optional)
  bool asthma = false;
  bool diabetes = false;
  bool heartDisease = false;
  bool epilepsy = false;
  bool kidneyDisease = false;
  bool bloodPressure = false;
  String allergy = '';

  // Police case (optional)
  bool policeCase = false;
  String policeDescription = '';

  // Salary structure
  int? salaryStructureId;
  DateTime? effectiveFrom;
  DateTime? effectiveTo;
  String customBaseSalary = '';
  String customHourlyRate = '';
  String salaryRemarks = '';

  // Work schedule
  int? workShiftId;
  bool scheduleIsCurrent = true;

  // Edit only: the form works on an employee that exists, so the schedule has
  // a period of its own (Add shares the salary's), the emergency contacts are
  // kept one by one outside the form, and documents already on file are shown.
  bool separateSchedulePeriod = false;
  DateTime? scheduleEffectiveFrom;
  DateTime? scheduleEffectiveTo;
  bool validatesEmergencyContacts = true;
  String? existingPhotoUrl;
  final Map<String, EmployeeDocument> existingDocuments = {};

  EmergencyContactDraft addEmergencyContact() {
    final contact = EmergencyContactDraft(key: _nextContactKey++);
    emergencyContacts.add(contact);
    return contact;
  }

  void removeEmergencyContact(int key) {
    if (emergencyContacts.length <= 1) return;
    emergencyContacts.removeWhere((contact) => contact.key == key);
  }

  /// The date an exit status asks for, if [status] is one.
  String? get exitDateLabel => employeeExitDateLabel(status);

  bool get hasSpouse => employeeSpouseStatuses.contains(maritalStatus);

  // ── Step state ────────────────────────────────────────────────────────────

  /// Whether the user entered anything in an optional step.
  bool isFilled(AddEmployeeStep step) {
    switch (step) {
      case AddEmployeeStep.experience:
        return previousOrganization.trim().isNotEmpty ||
            previousDesignation.trim().isNotEmpty ||
            previousJoiningDate != null ||
            previousLeavingDate != null ||
            experienceCertificate != null;
      case AddEmployeeStep.bank:
        return bankName.trim().isNotEmpty ||
            branchName.trim().isNotEmpty ||
            accountNumber.trim().isNotEmpty ||
            accountHolder.trim().isNotEmpty ||
            bankAddress.trim().isNotEmpty;
      case AddEmployeeStep.medical:
        return asthma ||
            diabetes ||
            heartDisease ||
            epilepsy ||
            kidneyDisease ||
            bloodPressure ||
            allergy.trim().isNotEmpty;
      case AddEmployeeStep.police:
        return policeCase || policeDescription.trim().isNotEmpty;
      default:
        return true;
    }
  }

  AddEmployeeStepState stateOf(
    AddEmployeeStep step, {
    EmployeeSalaryStructureOption? structure,
  }) {
    final hasProblem = problemIn(step, structure: structure) != null;
    if (step.isRequired) {
      return hasProblem
          ? AddEmployeeStepState.incomplete
          : AddEmployeeStepState.complete;
    }
    if (hasProblem) return AddEmployeeStepState.incomplete;
    return isFilled(step)
        ? AddEmployeeStepState.complete
        : AddEmployeeStepState.empty;
  }

  /// Whether every required step is in order — what enables Create Employee.
  bool allRequiredComplete({EmployeeSalaryStructureOption? structure}) {
    for (final step in AddEmployeeStep.values) {
      if (!step.isRequired) continue;
      if (problemIn(step, structure: structure) != null) return false;
    }
    return true;
  }

  /// The first problem in the optional steps that were filled in (an empty
  /// optional step is fine, a half-filled one is not).
  String? optionalProblem() {
    for (final step in AddEmployeeStep.values) {
      if (step.isRequired) continue;
      final problem = problemIn(step);
      if (problem != null) return problem;
    }
    return null;
  }

  /// Empties an optional step, which is what Skip means.
  void clearStep(AddEmployeeStep step) {
    switch (step) {
      case AddEmployeeStep.experience:
        previousOrganization = '';
        previousDesignation = '';
        previousJoiningDate = null;
        previousLeavingDate = null;
        experienceCertificate = null;
      case AddEmployeeStep.bank:
        bankName = '';
        branchName = '';
        accountNumber = '';
        accountType = 'Salary';
        accountHolder = '';
        bankAddress = '';
      case AddEmployeeStep.medical:
        asthma = false;
        diabetes = false;
        heartDisease = false;
        epilepsy = false;
        kidneyDisease = false;
        bloodPressure = false;
        allergy = '';
      case AddEmployeeStep.police:
        policeCase = false;
        policeDescription = '';
      default:
        break;
    }
  }

  // ── Validation ────────────────────────────────────────────────────────────

  static String _missing(List<String> labels) =>
      'Please fill in required fields: ${labels.join(', ')}';

  /// What is wrong with [step], or null. Mirrors the web's tab check where the
  /// backend agrees, and the serializers where they are stricter. [structure] is
  /// the selected salary structure (the override has to match its kind).
  String? problemIn(
    AddEmployeeStep step, {
    EmployeeSalaryStructureOption? structure,
    DateTime? today,
  }) {
    final now = today ?? employeeToday();
    switch (step) {
      case AddEmployeeStep.basic:
        return _basicProblem();
      case AddEmployeeStep.personal:
        return _personalProblem(now);
      case AddEmployeeStep.contact:
        return _contactProblem();
      case AddEmployeeStep.education:
        return _educationProblem();
      case AddEmployeeStep.nationality:
        return _nationalityProblem();
      case AddEmployeeStep.salary:
        return _salaryProblem(structure);
      case AddEmployeeStep.schedule:
        return _scheduleProblem(now);
      case AddEmployeeStep.experience:
        return _experienceProblem(now);
      case AddEmployeeStep.bank:
        return _bankProblem();
      case AddEmployeeStep.medical:
        return _medicalProblem();
      case AddEmployeeStep.police:
        return _policeProblem();
    }
  }

  String? _basicProblem() {
    final missing = <String>[
      if (employeeId.trim().isEmpty) 'Employee ID',
      if (firstName.trim().isEmpty) 'First Name',
      if (companyId == null) 'Company',
      if (appointmentLocationId == null) 'Appointment Location',
      if (workingLocationId == null) 'Working Location',
      if (departmentId == null) 'Department',
      if (designationId == null) 'Designation',
      if (status.isEmpty) 'Employment Status',
      if (hiringDate == null) 'Hiring Date',
      if (joiningDate == null) 'Joining Date',
      if (exitDateLabel != null && exitDate == null) exitDateLabel!,
    ];
    if (missing.isNotEmpty) return _missing(missing);

    final hired = hiringDate!;
    final joined = joiningDate!;
    if (joined.isBefore(hired)) {
      return 'Joining date cannot be earlier than the hiring date';
    }
    final exit = exitDate;
    if (exitDateLabel != null && exit != null && exit.isBefore(joined)) {
      return '$exitDateLabel cannot be earlier than the joining date';
    }
    return null;
  }

  String? _personalProblem(DateTime today) {
    final missing = <String>[
      if (gender.isEmpty) 'Gender',
      if (fathersName.trim().isEmpty) "Father's Name",
      if (mothersName.trim().isEmpty) "Mother's Name",
      if (maritalStatus.isEmpty) 'Marital Status',
      if (dateOfBirth == null) 'Date of Birth',
    ];
    if (missing.isNotEmpty) return _missing(missing);

    final birth = dateOfBirth!;
    if (birth.isAfter(today)) return 'Date of birth cannot be in the future';
    if (employeeAgeOn(birth, today) < employeeMinimumAge) {
      return 'The employee must be at least $employeeMinimumAge years old';
    }
    return null;
  }

  String? _contactProblem() {
    final missing = <String>[
      if (personalContact.trim().isEmpty) 'Personal Contact Number',
      if (personalEmail.trim().isEmpty) 'Personal Email',
      if (presentAddress.trim().isEmpty) 'Present Address',
      if (permanentAddress.trim().isEmpty) 'Permanent Address',
    ];
    if (missing.isNotEmpty) return _missing(missing);

    const phoneHint = 'a valid phone number (6-20 digits, optional leading +)';
    if (!isValidEmployeePhone(personalContact)) {
      return 'Personal contact must be $phoneHint';
    }
    if (alternativeContact.trim().isNotEmpty &&
        !isValidEmployeePhone(alternativeContact)) {
      return 'Alternative contact must be $phoneHint';
    }
    if (officeContact.trim().isNotEmpty &&
        !isValidEmployeePhone(officeContact)) {
      return 'Office contact must be $phoneHint';
    }
    final numbers = [
      personalContact,
      alternativeContact,
      officeContact,
    ].where((n) => n.trim().isNotEmpty).map(normalizeEmployeePhone).toList();
    if (numbers.length != numbers.toSet().length) {
      return 'Personal, alternative and office contact numbers must be different';
    }
    if (!isValidEmployeeEmail(personalEmail)) {
      return 'Please enter a valid personal email address';
    }
    if (officeEmail.trim().isNotEmpty && !isValidEmployeeEmail(officeEmail)) {
      return 'Please enter a valid office email address';
    }
    return validatesEmergencyContacts ? _emergencyContactsProblem() : null;
  }

  String? _emergencyContactsProblem() {
    if (emergencyContacts.isEmpty) {
      return 'At least one emergency contact is required';
    }
    if (emergencyContacts.length > employeeMaxEmergencyContacts) {
      return 'An employee can have at most $employeeMaxEmergencyContacts emergency contacts';
    }
    final own = {
      normalizeEmployeePhone(personalContact),
      if (alternativeContact.trim().isNotEmpty)
        normalizeEmployeePhone(alternativeContact),
    };
    final seen = <String>{};
    for (var i = 0; i < emergencyContacts.length; i++) {
      final contact = emergencyContacts[i];
      final n = i + 1;
      if (contact.name.trim().isEmpty) {
        return 'Emergency contact #$n: name is required';
      }
      if (contact.relationship.isEmpty) {
        return 'Emergency contact #$n: relationship is required';
      }
      if (contact.number.trim().isEmpty) {
        return 'Emergency contact #$n: contact number is required';
      }
      if (!isValidEmployeePhone(contact.number)) {
        return 'Emergency contact #$n must have a valid phone number (6-20 digits)';
      }
      final normalized = normalizeEmployeePhone(contact.number);
      if (own.contains(normalized)) {
        return "Emergency contact #$n cannot use the employee's own number";
      }
      if (!seen.add(normalized)) {
        return 'Emergency contact #$n repeats another contact\'s number';
      }
      if (contact.relationship == 'Others' && contact.address.trim().isEmpty) {
        return "Emergency contact #$n: address is required when the relationship is 'Others'";
      }
    }
    return null;
  }

  String? _educationProblem() {
    final missing = <String>[
      if (degree.isEmpty) 'Highest Degree',
      if (institution.trim().isEmpty) 'Institution Name',
    ];
    return missing.isEmpty ? null : _missing(missing);
  }

  String? _nationalityProblem() {
    if (nationality.isEmpty) return _missing(['Nationality']);

    final id = normalizeEmployeeNationalId(nationalId);
    final passport = passportNumber.trim().toUpperCase();
    final hasOtherNumber =
        ssn.trim().isNotEmpty || birthCertificateNumber.trim().isNotEmpty;
    if (id.isEmpty && passport.isEmpty && !hasOtherNumber) {
      return 'At least one identity document (National ID, Passport Number, SSN or Birth Certificate Number) is required';
    }
    if (id.isNotEmpty) {
      if (!RegExp(r'^[0-9]+$').hasMatch(id)) {
        return 'National ID must contain digits only';
      }
      if (nationality == 'Bangladeshi' &&
          !bangladeshiNationalIdLengths.contains(id.length)) {
        return 'A Bangladeshi National ID must be 10, 13 or 17 digits long';
      }
    }
    if (passport.isNotEmpty && !_passportPattern.hasMatch(passport)) {
      return 'Passport number must be 6-30 letters or digits';
    }
    if (nationalIdCopy != null && id.isEmpty) {
      return 'The National ID number is required when its scanned copy is uploaded';
    }
    if (passportCopy != null && passport.isEmpty) {
      return 'The passport number is required when its scanned copy is uploaded';
    }
    return null;
  }

  String? _salaryProblem(EmployeeSalaryStructureOption? structure) {
    final missing = <String>[
      if (salaryStructureId == null) 'Salary Structure',
      if (effectiveFrom == null) 'Effective From',
    ];
    if (missing.isNotEmpty) return _missing(missing);

    final from = effectiveFrom!;
    final to = effectiveTo;
    if (to != null && to.isBefore(from)) {
      return 'Effective to date cannot be earlier than the effective from date';
    }

    final base = employeeNumber(customBaseSalary.trim());
    final hourly = employeeNumber(customHourlyRate.trim());
    if (customBaseSalary.trim().isNotEmpty && base == null) {
      return 'Custom base salary must be a number';
    }
    if (customHourlyRate.trim().isNotEmpty && hourly == null) {
      return 'Custom hourly rate must be a number';
    }
    if ((base ?? 0) < 0) return 'Custom base salary cannot be negative';
    if ((hourly ?? 0) < 0) return 'Custom hourly rate cannot be negative';
    final overridesBase = (base ?? 0) > 0;
    final overridesHourly = (hourly ?? 0) > 0;
    if (overridesBase && overridesHourly) {
      return 'Provide either a custom base salary or a custom hourly rate, not both';
    }
    if (structure != null) {
      if (structure.isBaseSalary && overridesHourly) {
        return "'${structure.name}' is a base salary structure; override the base salary instead";
      }
      if (structure.isHourlyRate && overridesBase) {
        return "'${structure.name}' is an hourly rate structure; override the hourly rate instead";
      }
    }
    return null;
  }

  String? _scheduleProblem(DateTime today) {
    if (workShiftId == null) return _missing(['Work Shift']);
    if (separateSchedulePeriod) {
      final from = scheduleEffectiveFrom;
      if (from == null) return _missing(['Effective From']);
      final to = scheduleEffectiveTo;
      if (to != null && to.isBefore(from)) {
        return 'Effective to date cannot be earlier than the effective from date';
      }
      if (scheduleIsCurrent && to != null && to.isBefore(today)) {
        return 'A schedule whose effective to date has passed cannot be the current one';
      }
      return null;
    }
    // The create call carries one effective period, which both the salary
    // structure and the work schedule read.
    if (effectiveFrom == null) {
      return 'The work schedule starts on the salary Effective From date; set it in the Salary Structure step';
    }
    final to = effectiveTo;
    if (scheduleIsCurrent && to != null && to.isBefore(today)) {
      return 'A schedule whose effective to date has passed cannot be the current one';
    }
    return null;
  }

  String? _experienceProblem(DateTime today) {
    if (!isFilled(AddEmployeeStep.experience)) return null;
    if (previousOrganization.trim().isEmpty) {
      return 'Previous organization name is required when any previous employment detail is provided';
    }
    final joined = previousJoiningDate;
    final left = previousLeavingDate;
    if (left != null && joined == null) {
      return 'Previous job joining date is required when a leaving date is provided';
    }
    if (joined != null && joined.isAfter(today)) {
      return 'Previous job joining date cannot be in the future';
    }
    if (left != null && left.isAfter(today)) {
      return 'Previous job leaving date cannot be in the future';
    }
    if (joined != null && left != null && left.isBefore(joined)) {
      return 'Previous job leaving date cannot be before the joining date';
    }
    return null;
  }

  String? _bankProblem() {
    if (!isFilled(AddEmployeeStep.bank)) return null;
    final missing = <String>[
      if (bankName.trim().isEmpty) 'Bank Name',
      if (branchName.trim().isEmpty) 'Branch Name',
      if (accountNumber.trim().isEmpty) 'Account Number',
      if (accountHolder.trim().isEmpty) 'Account Holder Name',
    ];
    if (missing.isNotEmpty) return _missing(missing);

    final number = accountNumber.replaceAll(RegExp(r'\s'), '');
    final digits = number.replaceAll(RegExp(r'\D'), '').length;
    if (!_accountNumberPattern.hasMatch(number) ||
        digits < 6 ||
        number.length > 50) {
      return 'Enter a valid account number (6-50 digits, hyphens allowed)';
    }
    return null;
  }

  String? _medicalProblem() {
    final text = allergy.trim();
    if (text.isNotEmpty && text.length < employeeMinimumAllergyDescription) {
      return 'Describe the allergy in at least $employeeMinimumAllergyDescription characters, or leave it empty';
    }
    return null;
  }

  String? _policeProblem() {
    if (!policeCase) return null;
    final text = policeDescription.trim();
    if (text.isEmpty) {
      return 'A description is required when a police case history is declared';
    }
    if (text.length < employeeMinimumCaseDescription) {
      return 'Describe the case in at least $employeeMinimumCaseDescription characters';
    }
    return null;
  }

  // ── Payload ───────────────────────────────────────────────────────────────

  /// The text fields of the `create-employee/` call. Optional values left empty
  /// are not sent, so the backend's own defaults apply. The first emergency
  /// contact travels in the flat fields (the only one the call reads); the rest
  /// are [extraEmergencyContacts].
  Map<String, String> toFields() {
    final fields = <String, String>{};
    void put(String key, String? value) {
      final text = value?.trim();
      if (text != null && text.isNotEmpty) fields[key] = text;
    }

    String flag(bool value) => value ? 'true' : 'false';

    // Basic information
    put('employee_id', employeeId);
    put('employee_first_name', firstName);
    put('employee_middle_name', middleName);
    put('employee_last_name', lastName);
    put('employee_company', companyId?.toString());
    put('employee_department', departmentId?.toString());
    put('employee_designation', designationId?.toString());
    put('employee_appointment_location', appointmentLocationId?.toString());
    put('employee_working_location', workingLocationId?.toString());
    put('employee_salary_location', salaryLocationId?.toString());
    put('employee_status', status);
    put('employee_hiring_date', _date(hiringDate));
    put('employee_joining_date', _date(joiningDate));
    final exitField = employeeExitDateFields[status];
    if (exitField != null) put(exitField, _date(exitDate));

    // Personal information
    put('employee_gender', gender);
    put('employee_fathers_name', fathersName);
    put('employee_mothers_name', mothersName);
    put('employee_marital_status', maritalStatus);
    if (hasSpouse) put('employee_spouse_name', spouseName);
    put('employee_blood_group', bloodGroup);
    put('employee_religion', religion);
    put('employee_date_of_birth', _date(dateOfBirth));

    // Contact information
    put('employee_personal_contact_no', personalContact);
    put('employee_alternative_contact_no', alternativeContact);
    put('employee_office_contact_no', officeContact);
    put('employee_personal_email', personalEmail);
    put('employee_office_email', officeEmail);
    put('employee_present_address', presentAddress);
    put('employee_permanent_address', permanentAddress);
    if (emergencyContacts.isNotEmpty) {
      fields.addAll(emergencyContacts.first.toFields());
    }

    // Education
    put('employee_highest_achieved_degree', degree);
    put('employee_highest_achieving_institution_name', institution);

    // Work experience
    if (previousOrganization.trim().isNotEmpty) {
      put('employee_previous_organization_name', previousOrganization);
      put('employee_previous_organization_designation', previousDesignation);
      put(
        'employee_previous_organization_joining_date',
        _date(previousJoiningDate),
      );
      put(
        'employee_previous_organization_leaving_date',
        _date(previousLeavingDate),
      );
    }

    // Nationality
    put('employee_nationality', nationality);
    put('employee_national_id', normalizeEmployeeNationalId(nationalId));
    put('employee_passport_number', passportNumber.toUpperCase());
    put('employe_ssn', ssn);
    put('employee_birth_certificate_number', birthCertificateNumber);

    // Bank information
    if (isFilled(AddEmployeeStep.bank)) {
      put('bank_name', bankName);
      put('branch_name', branchName);
      put('account_number', accountNumber.replaceAll(RegExp(r'\s'), ''));
      put('account_type', accountType);
      put('account_holder_name', accountHolder);
      put('bank_address', bankAddress);
    }

    // Medical history and police case: the flags are always sent.
    fields['asthma_history'] = flag(asthma);
    fields['diabetes_history'] = flag(diabetes);
    fields['heart_disease_history'] = flag(heartDisease);
    fields['epilepsy_history'] = flag(epilepsy);
    fields['kidney_disease_history'] = flag(kidneyDisease);
    fields['blood_pressure_history'] = flag(bloodPressure);
    put('allergy_history', allergy);
    fields['police_case_history'] = flag(policeCase);
    if (policeCase) put('police_case_description', policeDescription);

    // Salary structure and work schedule. The call reads one `effective_from` /
    // `effective_to` pair and gives it to both, which is why the schedule step
    // has no dates of its own.
    put('salary_structure', salaryStructureId?.toString());
    put('effective_from', _date(effectiveFrom));
    put('effective_to', _date(effectiveTo));
    put('custom_base_salary', customBaseSalary);
    put('custom_hourly_rate', customHourlyRate);
    put('remarks', salaryRemarks);
    put('workshift', workShiftId?.toString());
    fields['is_current'] = flag(scheduleIsCurrent);

    return fields;
  }

  /// The documents of the call, by the request field each is sent under.
  Map<String, PlatformFile> toFiles() {
    final files = <String, PlatformFile>{};
    void put(String field, PlatformFile? file) {
      if (file != null) files[field] = file;
    }

    put(employeePhotoField, photo);
    certificates.forEach(put);
    put(employeeExperienceCertificateField, experienceCertificate);
    put(employeeNationalIdCopyField, nationalIdCopy);
    put(employeePassportCopyField, passportCopy);
    put(employeeOtherDocumentField, otherDocument);
    return files;
  }

  /// The emergency contacts after the first, which the create call ignores and
  /// are filed one by one once the employee exists.
  List<EmergencyContactDraft> get extraEmergencyContacts =>
      emergencyContacts.length <= 1 ? const [] : emergencyContacts.sublist(1);

  static String? _date(DateTime? date) =>
      date == null ? null : employeeApiDate(date);
}

// ── Create failures ─────────────────────────────────────────────────────────

/// A refused create, tidied for a toast and pointed at the step that failed.
class EmployeeCreateFailure {
  final String message;

  /// The step the backend says failed, when it names one.
  final AddEmployeeStep? step;

  const EmployeeCreateFailure(this.message, [this.step]);
}

/// The backend section a failed create names → the step that holds its fields.
const Map<String, AddEmployeeStep> _sectionSteps = {
  'basic_information': AddEmployeeStep.basic,
  'personal_information': AddEmployeeStep.personal,
  'contact_information': AddEmployeeStep.contact,
  'emergency_contact_information': AddEmployeeStep.contact,
  'educational_information': AddEmployeeStep.education,
  'work_experience': AddEmployeeStep.experience,
  'nationality_information': AddEmployeeStep.nationality,
  'medical_history': AddEmployeeStep.medical,
  'police_case_information': AddEmployeeStep.police,
  'bank_information': AddEmployeeStep.bank,
  'work_schedule': AddEmployeeStep.schedule,
  'salary_structure': AddEmployeeStep.salary,
};

const Map<String, String> _createFieldLabels = {
  'employee_id': 'Employee ID',
  'employee_first_name': 'First Name',
  'employee_middle_name': 'Middle Name',
  'employee_last_name': 'Last Name',
  'employee_company': 'Company',
  'employee_department': 'Department',
  'employee_designation': 'Designation',
  'employee_appointment_location': 'Appointment Location',
  'employee_working_location': 'Working Location',
  'employee_salary_location': 'Salary Location',
  'employee_status': 'Employment Status',
  'employee_hiring_date': 'Hiring Date',
  'employee_joining_date': 'Joining Date',
  'employee_resigned_date': 'Resignation Date',
  'employee_termination_date': 'Termination Date',
  'employee_retired_date': 'Retirement Date',
  'employee_inactive_date': 'Inactive Date',
  'employee_photo': 'Photo',
  'employee_gender': 'Gender',
  'employee_fathers_name': "Father's Name",
  'employee_mothers_name': "Mother's Name",
  'employee_marital_status': 'Marital Status',
  'employee_spouse_name': 'Spouse Name',
  'employee_blood_group': 'Blood Group',
  'employee_religion': 'Religion',
  'employee_date_of_birth': 'Date of Birth',
  'employee_personal_contact_no': 'Personal Contact Number',
  'employee_alternative_contact_no': 'Alternative Contact Number',
  'employee_office_contact_no': 'Office Contact Number',
  'employee_personal_email': 'Personal Email',
  'employee_office_email': 'Office Email',
  'employee_present_address': 'Present Address',
  'employee_permanent_address': 'Permanent Address',
  'employee_emergency_contact_name': 'Emergency Contact Name',
  'employee_emergency_contact_relationship': 'Emergency Contact Relationship',
  'employee_emergency_contact_no': 'Emergency Contact Number',
  'employee_emergency_contact_address': 'Emergency Contact Address',
  'employee_highest_achieved_degree': 'Highest Degree',
  'employee_highest_achieving_institution_name': 'Institution Name',
  'employee_previous_organization_name': 'Previous Organization',
  'employee_previous_organization_designation': 'Previous Designation',
  'employee_previous_organization_joining_date': 'Previous Joining Date',
  'employee_previous_organization_leaving_date': 'Previous Leaving Date',
  'employee_nationality': 'Nationality',
  'employee_national_id': 'National ID',
  'employee_passport_number': 'Passport Number',
  'employe_ssn': 'SSN',
  'employee_birth_certificate_number': 'Birth Certificate Number',
  'bank_name': 'Bank Name',
  'branch_name': 'Branch Name',
  'account_number': 'Account Number',
  'account_type': 'Account Type',
  'account_holder_name': 'Account Holder Name',
  'bank_address': 'Bank Address',
  'allergy_history': 'Allergy History',
  'police_case_description': 'Police Case Description',
  'salary_structure': 'Salary Structure',
  'effective_from': 'Effective From',
  'effective_to': 'Effective To',
  'custom_base_salary': 'Custom Base Salary',
  'custom_hourly_rate': 'Custom Hourly Rate',
  'workshift': 'Work Shift',
  'is_current': 'Current Schedule',
};

String _createFieldLabel(String key) {
  final last = key.split('.').last;
  final known = _createFieldLabels[last];
  if (known != null) return known;
  final words = last
      .replaceFirst(RegExp(r'^employee_'), '')
      .split('_')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1));
  return words.join(' ');
}

/// Reads the message of a refused `create-employee/`. The backend raises
/// `{message, section, errors: {field: […]}}` and the API flattens it into
/// `"message: … | section: … | errors.field: …"`; this keeps what the user can
/// act on (the field, in words, and what is wrong with it) and the step it is in.
EmployeeCreateFailure parseEmployeeCreateFailure(String raw) {
  String? headline;
  String? section;
  final details = <String>[];

  for (final piece in raw.split(' | ')) {
    final part = piece.trim();
    if (part.isEmpty) continue;
    if (part.startsWith('message: ')) {
      headline = part.substring('message: '.length);
    } else if (part.startsWith('section: ')) {
      section = part.substring('section: '.length).trim();
    } else if (part.startsWith('errors.')) {
      final rest = part.substring('errors.'.length);
      final colon = rest.indexOf(': ');
      details.add(
        colon > 0
            ? '${_createFieldLabel(rest.substring(0, colon))}: ${rest.substring(colon + 2)}'
            : rest,
      );
    } else if (part.startsWith('errors: ')) {
      details.add(part.substring('errors: '.length));
    } else if (part.startsWith('error: ')) {
      details.add(part.substring('error: '.length));
    } else {
      details.add(part);
    }
  }

  final step = section == null ? null : _sectionSteps[section];
  if (details.isEmpty) {
    return EmployeeCreateFailure(headline ?? raw, step);
  }
  final prefix = step == null ? '' : '${step.label}: ';
  return EmployeeCreateFailure('$prefix${details.join('; ')}', step);
}
