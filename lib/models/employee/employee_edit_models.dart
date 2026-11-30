import 'package:file_picker/file_picker.dart';

import 'add_employee_models.dart';
import 'employee_common_models.dart';
import 'employee_details_models.dart';
import 'employee_list_models.dart';

/// Edit Employee works on the same [AddEmployeeDraft] as Add Employee: the
/// records of an existing employee are poured into the draft ([applyEmployee]
/// and its siblings), the same step widgets edit it, and each step is saved on
/// its own — [editFields] and [editFiles] are what one step sends, where Add
/// sends the whole draft in one call.
extension AddEmployeeDraftEdit on AddEmployeeDraft {
  // ── Reading the records into the draft ────────────────────────────────────

  void applyEmployee(EmployeeDetail detail) {
    employeeId = detail.employeeId;
    firstName = detail.firstName;
    middleName = detail.middleName;
    lastName = detail.lastName;
    companyId = detail.companyId;
    appointmentLocationId = detail.appointmentLocationId;
    workingLocationId = detail.workingLocationId;
    salaryLocationId = detail.salaryLocationId;
    departmentId = detail.departmentId;
    designationId = detail.designationId;
    status = detail.status.isEmpty ? status : detail.status;
    hiringDate = detail.hiringDate;
    joiningDate = detail.joiningDate;
    exitDate = detail.exitDate;
    existingPhotoUrl = detail.photoUrl;
    photo = null;
  }

  void applyPersonal(EmployeePersonalInfo info) {
    gender = info.gender;
    fathersName = info.fathersName;
    mothersName = info.mothersName;
    maritalStatus = info.maritalStatus;
    spouseName = info.spouseName ?? '';
    bloodGroup = info.bloodGroup;
    religion = info.religion;
    dateOfBirth = info.dateOfBirth;
  }

  void applyContact(EmployeeContactInfo info) {
    personalContact = info.personalContact;
    alternativeContact = info.alternativeContact ?? '';
    officeContact = info.officeContact ?? '';
    personalEmail = info.personalEmail;
    officeEmail = info.officeEmail ?? '';
    presentAddress = info.presentAddress;
    permanentAddress = info.permanentAddress;
    permanentSameAsPresent = false;
  }

  void applyEducation(EmployeeEducationInfo info) {
    degree = info.degree;
    institution = info.institution;
    certificates.clear();
    for (final field in employeeCertificateFields) {
      existingDocuments.remove(field);
    }
    existingDocuments.addAll(info.certificates);
  }

  void applyExperience(EmployeeExperienceInfo info) {
    previousOrganization = info.organization;
    previousDesignation = info.designation ?? '';
    previousJoiningDate = info.joiningDate;
    previousLeavingDate = info.leavingDate;
    experienceCertificate = null;
    _setExisting(employeeExperienceCertificateField, info.certificate);
  }

  void applyNationality(EmployeeNationalityInfo info) {
    nationality = info.nationality;
    nationalId = info.nationalId ?? '';
    passportNumber = info.passportNumber ?? '';
    ssn = info.ssn ?? '';
    birthCertificateNumber = info.birthCertificateNumber ?? '';
    nationalIdCopy = null;
    passportCopy = null;
    otherDocument = null;
    _setExisting(employeeNationalIdCopyField, info.nationalIdCopy);
    _setExisting(employeePassportCopyField, info.passportCopy);
    _setExisting(employeeOtherDocumentField, info.otherDocument);
  }

  void applyBank(EmployeeBankInfo info) {
    bankName = info.bankName;
    branchName = info.branchName;
    accountNumber = info.accountNumber;
    accountType = info.accountType;
    accountHolder = info.accountHolder;
    bankAddress = info.bankAddress ?? '';
  }

  void applyMedical(EmployeeMedicalInfo info) {
    asthma = info.asthma;
    diabetes = info.diabetes;
    heartDisease = info.heartDisease;
    epilepsy = info.epilepsy;
    kidneyDisease = info.kidneyDisease;
    bloodPressure = info.bloodPressure;
    allergy = info.allergy ?? '';
  }

  void applyPolice(EmployeePoliceCaseInfo info) {
    policeCase = info.hasCase;
    policeDescription = info.description ?? '';
  }

  void applySalary(EmployeeSalaryAssignment info) {
    salaryStructureId = info.structureId;
    effectiveFrom = info.effectiveFrom;
    effectiveTo = info.effectiveTo;
    customBaseSalary = _plain(info.customBaseSalary);
    customHourlyRate = _plain(info.customHourlyRate);
    salaryRemarks = info.remarks ?? '';
  }

  void applySchedule(EmployeeScheduleInfo info) {
    workShiftId = info.workshiftId;
    scheduleIsCurrent = info.isCurrent;
    scheduleEffectiveFrom = info.effectiveFrom;
    scheduleEffectiveTo = info.effectiveTo;
  }

  void _setExisting(String field, EmployeeDocument? document) {
    if (document == null) {
      existingDocuments.remove(field);
    } else {
      existingDocuments[field] = document;
    }
  }

  static String _plain(double? value) {
    if (value == null || value <= 0) return '';
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }

  // ── What one step sends ───────────────────────────────────────────────────

  /// The fields [step] sends. A value that is cleared travels as null, which the
  /// serializers read as "none". [employee] is added under the key the record
  /// names its employee by, for a record the employee did not have yet.
  Map<String, Object?> editFields(AddEmployeeStep step, {String? employee}) {
    String? text(String value) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    String? date(DateTime? value) =>
        value == null ? null : employeeApiDate(value);

    final key = switch (step) {
      AddEmployeeStep.basic => null,
      AddEmployeeStep.salary || AddEmployeeStep.schedule => 'employee',
      _ => 'employee_id',
    };
    final owner = <String, Object?>{
      if (employee != null && key != null) key: employee,
    };

    switch (step) {
      case AddEmployeeStep.basic:
        final exitField = employeeExitDateFields[status];
        return {
          'employee_first_name': firstName.trim(),
          'employee_middle_name': middleName.trim(),
          'employee_last_name': lastName.trim(),
          'employee_company': companyId,
          'employee_department': departmentId,
          'employee_designation': designationId,
          'employee_appointment_location': appointmentLocationId,
          'employee_working_location': workingLocationId,
          'employee_salary_location': salaryLocationId,
          'employee_status': status,
          'employee_hiring_date': date(hiringDate),
          'employee_joining_date': date(joiningDate),
          ?exitField: date(exitDate),
        };
      case AddEmployeeStep.personal:
        return {
          ...owner,
          'employee_gender': gender,
          'employee_fathers_name': fathersName.trim(),
          'employee_mothers_name': mothersName.trim(),
          'employee_marital_status': maritalStatus,
          'employee_spouse_name': hasSpouse ? text(spouseName) : null,
          'employee_blood_group': bloodGroup,
          'employee_religion': religion,
          'employee_date_of_birth': date(dateOfBirth),
        };
      case AddEmployeeStep.contact:
        return {
          ...owner,
          'employee_personal_contact_no': personalContact.trim(),
          'employee_alternative_contact_no': text(alternativeContact),
          'employee_office_contact_no': text(officeContact),
          'employee_personal_email': personalEmail.trim(),
          'employee_office_email': text(officeEmail),
          'employee_present_address': presentAddress.trim(),
          'employee_permanent_address': permanentAddress.trim(),
        };
      case AddEmployeeStep.education:
        return {
          ...owner,
          'employee_highest_achieved_degree': degree,
          'employee_highest_achieving_institution_name': institution.trim(),
        };
      case AddEmployeeStep.nationality:
        final id = normalizeEmployeeNationalId(nationalId);
        return {
          ...owner,
          'employee_nationality': nationality,
          'employee_national_id': id.isEmpty ? null : id,
          'employee_passport_number': text(passportNumber.toUpperCase()),
          'employe_ssn': text(ssn),
          'employee_birth_certificate_number': text(birthCertificateNumber),
        };
      case AddEmployeeStep.salary:
        return {
          ...owner,
          'salary_structure': salaryStructureId,
          'custom_base_salary': text(customBaseSalary),
          'custom_hourly_rate': text(customHourlyRate),
          'effective_from': date(effectiveFrom),
          'effective_to': date(effectiveTo),
          'remarks': text(salaryRemarks),
        };
      case AddEmployeeStep.schedule:
        return {
          ...owner,
          'workshift': workShiftId,
          'effective_from': date(scheduleEffectiveFrom),
          'effective_to': date(scheduleEffectiveTo),
          'is_current': scheduleIsCurrent,
        };
      case AddEmployeeStep.experience:
        return {
          ...owner,
          'employee_previous_organization_name': previousOrganization.trim(),
          'employee_previous_organization_designation': text(
            previousDesignation,
          ),
          'employee_previous_organization_joining_date': date(
            previousJoiningDate,
          ),
          'employee_previous_organization_leaving_date': date(
            previousLeavingDate,
          ),
        };
      case AddEmployeeStep.bank:
        return {
          ...owner,
          'bank_name': bankName.trim(),
          'branch_name': branchName.trim(),
          'account_number': accountNumber.replaceAll(RegExp(r'\s'), ''),
          'account_type': accountType,
          'account_holder_name': accountHolder.trim(),
          'bank_address': text(bankAddress),
        };
      case AddEmployeeStep.medical:
        return {
          ...owner,
          'asthma_history': asthma,
          'diabetes_history': diabetes,
          'heart_disease_history': heartDisease,
          'epilepsy_history': epilepsy,
          'kidney_disease_history': kidneyDisease,
          'blood_pressure_history': bloodPressure,
          'allergy_history': text(allergy),
        };
      case AddEmployeeStep.police:
        return {
          ...owner,
          'police_case_history': policeCase,
          'police_case_description': policeCase
              ? text(policeDescription)
              : null,
        };
    }
  }

  /// The documents [step] sends: only the ones picked now. A document already
  /// on file stays unless a new one replaces it.
  Map<String, PlatformFile> editFiles(AddEmployeeStep step) {
    final files = <String, PlatformFile>{};
    void put(String field, PlatformFile? file) {
      if (file != null) files[field] = file;
    }

    switch (step) {
      case AddEmployeeStep.basic:
        put(employeePhotoField, photo);
      case AddEmployeeStep.education:
        certificates.forEach(put);
      case AddEmployeeStep.experience:
        put(employeeExperienceCertificateField, experienceCertificate);
      case AddEmployeeStep.nationality:
        put(employeeNationalIdCopyField, nationalIdCopy);
        put(employeePassportCopyField, passportCopy);
        put(employeeOtherDocumentField, otherDocument);
      default:
        break;
    }
    return files;
  }

  /// A fingerprint of what [step] would send, to tell whether it was changed.
  String editSignature(AddEmployeeStep step) {
    final files = editFiles(step);
    return [
      for (final entry in editFields(step).entries)
        '${entry.key}=${entry.value}',
      for (final entry in files.entries)
        '${entry.key}:${entry.value.name}:${entry.value.path}',
    ].join('|');
  }
}
