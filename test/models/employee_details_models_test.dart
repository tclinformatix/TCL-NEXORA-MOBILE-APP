import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/employee/add_employee_models.dart';
import 'package:nexora/models/employee/employee_details_models.dart';
import 'package:nexora/models/employee/employee_edit_models.dart';
import 'package:nexora/models/employee/employee_list_models.dart';

import '../helpers/employee_fixtures.dart';

void main() {
  group('subsections and sections', () {
    test('every record but the employee\'s own has a slug', () {
      for (final subsection in EmployeeSubsection.values) {
        expect(
          subsection.slug == null,
          subsection == EmployeeSubsection.employment,
          reason: subsection.name,
        );
      }
    });

    test('the history routes follow the record\'s own router', () {
      expect(
        EmployeeSubsection.bank.historyEndpoint('EMP-001'),
        '/employee/employee/bank-information/EMP-001/history/',
      );
      expect(
        EmployeeSubsection.bank.modelHistoryEndpoint,
        '/employee/employee/bank-information/model-history/',
      );
      expect(
        EmployeeSubsection.employment.historyEndpoint('EMP-001'),
        '/employee/employee/EMP-001/history/',
      );
      expect(
        EmployeeSubsection.employment.modelHistoryEndpoint,
        '/employee/employee/model-history/',
      );
    });

    test('the sections cover every record exactly once', () {
      final grouped = [
        for (final section in EmployeeSection.values) ...section.subsections,
      ];
      expect(grouped.toSet(), EmployeeSubsection.values.toSet());
      expect(grouped.length, EmployeeSubsection.values.length);
    });

    test('Contact has the contact details and the emergency contacts', () {
      expect(EmployeeSection.contact.subsections, [
        EmployeeSubsection.contact,
        EmployeeSubsection.emergency,
      ]);
    });

    test('the optional records are the ones an employee can do without', () {
      expect(EmployeeSubsection.values.where((s) => s.isOptional).toSet(), {
        EmployeeSubsection.emergency,
        EmployeeSubsection.experience,
        EmployeeSubsection.bank,
        EmployeeSubsection.medical,
        EmployeeSubsection.police,
      });
    });
  });

  group('records', () {
    test('personal information reads the labels and the age', () {
      final record =
          parseEmployeeRecord(
                EmployeeSubsection.personal,
                defaultEmployeeRecords()[EmployeeSubsection.personal]!,
              )
              as EmployeePersonalInfo;

      expect(record.genderLabel, 'Female');
      expect(record.fathersName, 'Rahim Doe');
      expect(record.age, 31);
      expect(record.dateOfBirth, DateTime(1995, 5, 20));
      expect(record.spouseName, isNull);
    });

    test('nationality documents are named after their file', () {
      final record =
          parseEmployeeRecord(
                EmployeeSubsection.nationality,
                defaultEmployeeRecords()[EmployeeSubsection.nationality]!,
              )
              as EmployeeNationalityInfo;

      expect(record.nationalIdCopy?.name, 'nid.pdf');
      expect(record.nationalIdCopy?.extension, 'pdf');
      expect(record.passportCopy, isNull);
    });

    test('education keeps the certificates it has, by field', () {
      final record =
          parseEmployeeRecord(
                EmployeeSubsection.education,
                defaultEmployeeRecords()[EmployeeSubsection.education]!,
              )
              as EmployeeEducationInfo;

      expect(record.degree, 'Bachelor');
      expect(record.certificates.keys, ['employee_ssc_certificate']);
    });

    test('experience says how long in years and months', () {
      EmployeeExperienceInfo months(int total) =>
          EmployeeExperienceInfo(months: total);

      expect(months(27).duration, '2 years 3 months');
      expect(months(12).duration, '1 year');
      expect(months(1).duration, '1 month');
      expect(months(0).duration, 'Less than a month');
      expect(const EmployeeExperienceInfo().duration, isNull);
    });

    test('a salary resolves to the monthly figure or the hourly rate', () {
      final monthly =
          parseEmployeeRecord(
                EmployeeSubsection.salary,
                defaultEmployeeRecords()[EmployeeSubsection.salary]!,
              )
              as EmployeeSalaryAssignment;
      final hourly = EmployeeSalaryAssignment.fromJson({
        'id': 6,
        'salary_type': 'HOURLY_RATE',
        'hourly_rate': '150.00',
        'base_salary': '25000.00',
      });

      expect(monthly.isHourly, isFalse);
      expect(monthly.amount, 25000);
      expect(monthly.structureName, 'Grade A');
      expect(hourly.isHourly, isTrue);
      expect(hourly.amount, 150);
    });

    test('a schedule shows its shift times without the seconds', () {
      final record =
          parseEmployeeRecord(
                EmployeeSubsection.schedule,
                defaultEmployeeRecords()[EmployeeSubsection.schedule]!,
              )
              as EmployeeScheduleInfo;

      expect(record.id, 9);
      expect(record.timeRange, '09:00 – 17:00');
      expect(record.breakMinutes, 60);
      expect(record.isCurrent, isTrue);
    });

    test('medical history lists the conditions reported', () {
      final record = EmployeeMedicalInfo.fromJson({
        'asthma_history': true,
        'blood_pressure_history': true,
        'allergy_history': 'Peanuts',
      });

      expect(record.conditions, ['Asthma', 'Blood Pressure']);
      expect(record.hasAnything, isTrue);
      expect(const EmployeeMedicalInfo().hasAnything, isFalse);
    });

    test('an emergency contact falls back to the raw relationship', () {
      final contact = EmployeeEmergencyContact.fromJson(emergencyContactJson());

      expect(contact.id, 1);
      expect(contact.relationshipLabel, 'Father');
    });

    test('a status change reads both statuses and who made it', () {
      final change = EmployeeStatusChange.fromJson(statusChangeJson());

      expect(change.oldStatus, 'Active');
      expect(change.newStatus, 'Resigned');
      expect(change.newStatusDate, DateTime(2026, 9, 30));
      expect(change.changedBy, 'Admin User');
    });

    test('the employee keeps the ids behind its names', () {
      final employee = EmployeeDetail.fromJson(employeeDetailJson());

      expect(employee.companyId, 7);
      expect(employee.workingLocationId, 2);
      expect(employee.firstName, 'Jane');
      expect(employee.lastName, 'Doe');
    });
  });

  group('payroll statement', () {
    test('asks for the month, year, company, format and employee', () {
      const request = EmployeePayrollExportRequest(
        month: 3,
        year: 2026,
        format: EmployeePayrollFormat.excel,
      );

      expect(request.toQuery(companyId: 7, employeeId: 'EMP-001'), {
        'month': '3',
        'year': '2026',
        'company': '7',
        'file_format': 'excel',
        'employee_id': 'EMP-001',
      });
      expect(
        request.fileName('EMP-001'),
        'payroll_statement_EMP-001_3_2026.xlsx',
      );
    });

    test('a PDF is the other format', () {
      const request = EmployeePayrollExportRequest(
        month: 12,
        year: 2025,
        format: EmployeePayrollFormat.pdf,
      );

      expect(
        request.toQuery(companyId: 7, employeeId: 'E')['file_format'],
        'pdf',
      );
      expect(request.fileName('E'), endsWith('.pdf'));
    });
  });

  group('the draft over an existing employee', () {
    AddEmployeeDraft loaded() {
      final draft = AddEmployeeDraft()
        ..separateSchedulePeriod = true
        ..validatesEmergencyContacts = false
        ..applyEmployee(EmployeeDetail.fromJson(employeeDetailJson()));
      draft
        ..applyPersonal(
          parseEmployeeRecord(
                EmployeeSubsection.personal,
                defaultEmployeeRecords()[EmployeeSubsection.personal]!,
              )
              as EmployeePersonalInfo,
        )
        ..applySchedule(
          parseEmployeeRecord(
                EmployeeSubsection.schedule,
                defaultEmployeeRecords()[EmployeeSubsection.schedule]!,
              )
              as EmployeeScheduleInfo,
        );
      return draft;
    }

    test('is filled from the employee\'s records', () {
      final draft = loaded();

      expect(draft.employeeId, 'EMP-001');
      expect(draft.firstName, 'Jane');
      expect(draft.companyId, 7);
      expect(draft.fathersName, 'Rahim Doe');
      expect(draft.workShiftId, 21);
      expect(draft.scheduleEffectiveFrom, DateTime(2026, 2, 1));
    });

    test(
      'writes only the step\'s own fields, with nulls for what is cleared',
      () {
        final draft = loaded()..maritalStatus = 'Single';

        final fields = draft.editFields(AddEmployeeStep.personal);

        expect(fields['employee_fathers_name'], 'Rahim Doe');
        expect(fields['employee_spouse_name'], isNull);
        expect(fields.containsKey('employee_id'), isFalse);
      },
    );

    test('names the employee only when the record is being filed', () {
      final draft = loaded();

      expect(
        draft.editFields(
          AddEmployeeStep.bank,
          employee: 'EMP-001',
        )['employee_id'],
        'EMP-001',
      );
      expect(
        draft.editFields(
          AddEmployeeStep.schedule,
          employee: 'EMP-001',
        )['employee'],
        'EMP-001',
      );
    });

    test('a change shows in the step\'s signature and nowhere else', () {
      final draft = loaded();
      final personal = draft.editSignature(AddEmployeeStep.personal);
      final bank = draft.editSignature(AddEmployeeStep.bank);

      draft.fathersName = 'Someone Else';

      expect(draft.editSignature(AddEmployeeStep.personal), isNot(personal));
      expect(draft.editSignature(AddEmployeeStep.bank), bank);
    });

    test('the schedule has its own dates when they are separate', () {
      final draft = loaded();

      final fields = draft.editFields(AddEmployeeStep.schedule);

      expect(fields['workshift'], 21);
      expect(fields['effective_from'], '2026-02-01');
      expect(fields['effective_to'], isNull);
    });
  });
}
