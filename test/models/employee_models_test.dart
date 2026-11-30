import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/employee/add_employee_models.dart';
import 'package:nexora/models/employee/employee_bulk_models.dart';
import 'package:nexora/models/employee/employee_common_models.dart';
import 'package:nexora/models/employee/employee_edit_models.dart';
import 'package:nexora/models/employee/employee_export_models.dart';
import 'package:nexora/models/employee/employee_list_models.dart';

import '../helpers/employee_fixtures.dart';

final DateTime _today = DateTime(2026, 10, 26);

AddEmployeeDraft _valid() {
  final draft = AddEmployeeDraft();
  fillValidEmployee(draft);
  return draft;
}

String? _problem(
  AddEmployeeDraft draft,
  AddEmployeeStep step, {
  EmployeeSalaryStructureOption? structure,
}) => draft.problemIn(step, structure: structure, today: _today);

void main() {
  group('list models', () {
    test('a row is read from the fetch-employees shape', () {
      final item = EmployeeListItem.fromJson(
        employeeRowJson(photo: 'https://cdn.test/jane.png'),
      );

      expect(item.employeeId, 'EMP-001');
      expect(item.fullName, 'Jane Doe');
      expect(item.photoUrl, 'https://cdn.test/jane.png');
      expect(item.contactNumber, '01711111111');
      expect(item.departmentName, 'Kitchen');
      expect(item.designationName, 'Cook');
      expect(item.workingLocationName, 'Head Office');
      expect(item.status, 'Active');
      expect(item.joiningDate, DateTime(2024, 3, 1));
      expect(item.label, 'Jane Doe (EMP-001)');
    });

    test('a row with no name falls back to the id', () {
      final item = EmployeeListItem.fromJson({'employee_id': 'EMP-9'});

      expect(item.displayName, 'EMP-9');
      expect(item.label, 'EMP-9');
      expect(item.photoUrl, isNull);
      expect(item.contactNumber, isNull);
      expect(item.joiningDate, isNull);
    });

    test('initials are the first and last name', () {
      expect(employeeInitials('Jane Doe'), 'JD');
      expect(employeeInitials('Jane Mary Doe'), 'JD');
      expect(employeeInitials('jane'), 'JA');
      expect(employeeInitials('  '), '?');
    });

    test('the static utils fall back to the default statuses', () {
      final utils = EmployeeListUtils.fromJson({
        'companies': [
          {'id': 7, 'name': 'Acme Ltd'},
        ],
      });

      expect(utils.companies.single.name, 'Acme Ltd');
      expect(utils.statuses, employeeDefaultStatuses);
    });

    test('the static utils keep the backend\'s status labels', () {
      final utils = EmployeeListUtils.fromJson({
        'companies': <dynamic>[],
        'status': {'Active': 'Working', 'Retired': 'Retired'},
      });

      expect(utils.statuses, {'Active': 'Working', 'Retired': 'Retired'});
    });

    test('the lookups label an option with its code', () {
      expect(
        EmployeeLocationOption.fromJson({
          'id': 1,
          'name': 'Head Office',
          'location_code': 'HO',
        }).label,
        'Head Office - HO',
      );
      expect(
        EmployeeDepartmentOption.fromJson({
          'id': 2,
          'name': 'Kitchen',
          'department_code': 'KIT',
        }).label,
        'Kitchen (KIT)',
      );
      expect(
        EmployeeDesignationOption.fromJson({
          'id': 3,
          'title': 'Cook',
          'designation_code': 'CK',
        }).label,
        'Cook (CK)',
      );
      expect(
        EmployeeLocationOption.fromJson({'id': 1, 'name': 'Depot'}).label,
        'Depot',
      );
    });

    test('a page carries its rows and its counts', () {
      final page = EmployeePage.fromJson({
        'count': 45,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [employeeRowJson(), employeeRowJson(id: 'EMP-002')],
      }, EmployeeListItem.fromJson);

      expect(page.results, hasLength(2));
      expect(page.page.count, 45);
      expect(page.page.totalPages, 3);
      expect(page.page.currentPage, 2);
      expect(page.page.pageSize, 20);
    });

    test('a page with no results is empty, not an error', () {
      final page = EmployeePage.fromJson(
        const <String, dynamic>{},
        EmployeeListItem.fromJson,
      );

      expect(page.results, isEmpty);
      expect(page.page.totalPages, 1);
      expect(page.page.currentPage, 1);
    });

    test('the detail names the emergency contacts and the exit date', () {
      final detail = employeeDetail(
        status: 'Resigned',
        resignedDate: '2026-09-30',
      );

      expect(detail.companyName, 'Acme Ltd');
      expect(detail.officeEmail, 'jane@acme.test');
      expect(detail.emergencyContacts.single.name, 'Rahim Doe');
      expect(detail.emergencyContacts.single.relationship, 'Father');
      expect(detail.exitDate, DateTime(2026, 9, 30));
    });

    test('an active employee has no exit date', () {
      expect(employeeDetail().exitDate, isNull);
    });

    test('only an exit status carries a date label', () {
      expect(employeeExitDateLabel('Resigned'), 'Resignation Date');
      expect(employeeExitDateLabel('Terminated'), 'Termination Date');
      expect(employeeExitDateLabel('Retired'), 'Retirement Date');
      expect(employeeExitDateLabel('Inactive'), 'Inactive Date');
      expect(employeeExitDateLabel('Active'), isNull);
      expect(employeeExitDateLabel('On Leave'), isNull);
    });
  });

  group('export models', () {
    test('the options read the report types and the column catalogue', () {
      final options = EmployeeExportOptions.fromJson({
        'export_report_types': {
          'employee_summary': 'Employee Summary',
          'employee_custom': 'Custom Report',
        },
        'export_custom_columns': {
          'max_columns': 5,
          'fixed_columns': ['Employee ID'],
          'groups': [
            {
              'key': 'employee_bank_information',
              'label': 'Employee Bank Information',
              'columns': [
                {
                  'key': 'employee_bank_information.bank_name',
                  'label': 'Bank Name',
                },
              ],
            },
          ],
        },
      });

      expect(options.reportTypes.keys, ['employee_summary', 'employee_custom']);
      expect(options.customColumns.maxColumns, 5);
      expect(options.customColumns.fixedColumns, ['Employee ID']);
      expect(
        options.customColumns
            .column('employee_bank_information.bank_name')
            ?.label,
        'Bank Name',
      );
      expect(
        options.customColumns.groupLabelOf(
          'employee_bank_information.bank_name',
        ),
        'Bank Information',
      );
      expect(options.customColumns.column('nope'), isNull);
    });

    test('a catalogue the server left out is empty', () {
      final options = EmployeeExportOptions.fromJson({
        'export_report_types': {'employee_summary': 'Employee Summary'},
      });

      expect(options.customColumns.groups, isEmpty);
      expect(options.customColumns.maxColumns, 10);
    });

    test('a summary export sends only what is set', () {
      const request = EmployeeExportRequest(
        companyId: 7,
        reportType: 'employee_summary',
        format: EmployeeExportFormat.pdf,
        // Columns belong to the custom report; they are ignored here.
        columns: ['employee_bank_information.bank_name'],
      );

      expect(request.toQuery(), {
        'company_id': '7',
        'report_type': 'employee_summary',
        'export_format': 'pdf',
      });
    });

    test('a custom export sends its columns in the order picked', () {
      final request = EmployeeExportRequest(
        companyId: 7,
        reportType: employeeCustomReportType,
        format: EmployeeExportFormat.excel,
        columns: const ['b.two', 'a.one'],
        locationIds: const [1, 2],
        departmentIds: const [3],
        statuses: const ['Active', 'Resigned'],
        hiringStartDate: DateTime(2025, 1, 1),
        hiringEndDate: DateTime(2025, 12, 31),
      );

      expect(request.toQuery(), {
        'company_id': '7',
        'report_type': 'employee_custom',
        'export_format': 'excel',
        'columns': 'b.two,a.one',
        'location_ids': '1,2',
        'department_ids': '3',
        'statuses': 'Active,Resigned',
        'hiring_start_date': '2025-01-01',
        'hiring_end_date': '2025-12-31',
      });
    });

    test('the file is named for the report and the day', () {
      const request = EmployeeExportRequest(
        companyId: 7,
        reportType: 'employee_summary',
        format: EmployeeExportFormat.excel,
      );

      expect(
        request.fileName(DateTime(2026, 10, 26)),
        'employee_summary_2026-10-26.xlsx',
      );
    });
  });

  group('bulk models', () {
    test('a job\'s stage follows its status', () {
      EmployeeBulkStage stageOf(String status) => bulkJob(status: status).stage;

      for (final working in ['QUEUED', 'PARSING', 'VALIDATING', 'COMMITTING']) {
        expect(stageOf(working), EmployeeBulkStage.working, reason: working);
      }
      expect(stageOf('VALIDATED'), EmployeeBulkStage.review);
      expect(stageOf('COMPLETED'), EmployeeBulkStage.done);
      expect(stageOf('PARTIAL'), EmployeeBulkStage.done);
      expect(stageOf('FAILED'), EmployeeBulkStage.failed);
      expect(stageOf('CANCELLED'), EmployeeBulkStage.failed);
      expect(stageOf('SOMETHING_NEW'), EmployeeBulkStage.choose);
    });

    test('only a validated job waits for the user', () {
      expect(bulkJob(status: 'VALIDATED').isAwaitingConfirmation, isTrue);
      expect(bulkJob(status: 'QUEUED').isAwaitingConfirmation, isFalse);
      expect(bulkJob(status: 'COMPLETED').isTerminal, isTrue);
      expect(bulkJob(status: 'VALIDATED').isTerminal, isFalse);
      expect(bulkJob(status: 'COMMITTING').isWorking, isTrue);
    });

    test('a job reads its counts and its history extras', () {
      final job = bulkJob(
        status: 'VALIDATED',
        total: 10,
        valid: 8,
        invalid: 2,
        filename: 'staff.xlsx',
        createdBy: 'Admin User',
        stale: true,
        message: 'Checked 10 rows',
        progress: 100,
      );

      expect(job.totalRows, 10);
      expect(job.validRows, 8);
      expect(job.invalidRows, 2);
      expect(job.originalFilename, 'staff.xlsx');
      expect(job.createdByName, 'Admin User');
      expect(job.isStale, isTrue);
      expect(job.statusMessage, 'Checked 10 rows');
      expect(job.progressPercent, 100);
      expect(job.createdAt, DateTime(2026, 10, 20, 9, 30));
    });

    test('an error report is assumed when rows were rejected or failed', () {
      expect(bulkJob(invalid: 1).hasErrorReport, isTrue);
      expect(bulkJob(failed: 1).hasErrorReport, isTrue);
      expect(bulkJob(valid: 4).hasErrorReport, isFalse);
      // The history says so itself.
      expect(
        bulkJob(invalid: 1, hasErrorReport: false).hasErrorReport,
        isFalse,
      );
      expect(bulkJob(hasErrorReport: true).hasErrorReport, isTrue);
    });

    test('rows needing attention are those rejected or failed', () {
      expect(bulkJob(invalid: 2).hasRowProblems, isTrue);
      expect(bulkJob(failed: 1).hasRowProblems, isTrue);
      expect(bulkJob(valid: 5, committed: 5).hasRowProblems, isFalse);
    });

    test('a row explains itself with the check\'s errors first', () {
      expect(bulkRow().problems, ['Department not found']);
      expect(bulkRow(errors: const [], commitError: 'Duplicate ID').problems, [
        'Duplicate ID',
      ]);
      expect(
        bulkRow(
          errors: const ['Bad phone', 'Bad email'],
          commitError: 'ignored',
        ).problems,
        ['Bad phone', 'Bad email'],
      );
      expect(bulkRow(errors: const []).problems, isEmpty);
    });

    test('a page reads its pagination', () {
      final page = EmployeeBulkPage.fromJson({
        'data': [
          {'id': 'a', 'status': 'COMPLETED'},
          {'id': 'b', 'status': 'FAILED'},
        ],
        'pagination': {'current_page': 1, 'total_pages': 3, 'total_count': 25},
      }, EmployeeBulkJob.fromJson);

      expect(page.items.map((j) => j.id), ['a', 'b']);
      expect(page.totalPages, 3);
      expect(page.totalCount, 25);
      expect(page.hasNext, isTrue);
    });

    test('the options list the upload types and their instructions', () {
      final specs = employeeBulkSpecs([
        {
          'key': 'employee_create',
          'label': 'Employees',
          'prepopulates': true,
          'instructions': ['One row per employee'],
        },
        'not a map',
      ]);

      expect(specs, hasLength(1));
      expect(specs.single.key, 'employee_create');
      expect(specs.single.prepopulates, isTrue);
      expect(specs.single.instructions, ['One row per employee']);
      expect(employeeBulkSpecs(null), isEmpty);
    });
  });

  group('work shifts and salary structures', () {
    const everywhere = EmployeeWorkShiftOption(id: 1, name: 'Anywhere');
    const acmeOnly = EmployeeWorkShiftOption(
      id: 2,
      name: 'Acme',
      companyIds: [7],
    );
    const factoryKitchen = EmployeeWorkShiftOption(
      id: 3,
      name: 'Factory Kitchen',
      companyIds: [7],
      locationIds: [2],
      departmentIds: [1],
    );
    const otherCompany = EmployeeWorkShiftOption(
      id: 4,
      name: 'Beta',
      companyIds: [8],
    );
    const all = [everywhere, acmeOnly, factoryKitchen, otherCompany];

    List<int> ids(List<EmployeeWorkShiftOption> shifts) =>
        shifts.map((s) => s.id).toList();

    test('a shift naming no scope fits everyone', () {
      expect(
        ids(EmployeeWorkShiftOption.forContext(all, companyId: 7)),
        containsAll([1, 2, 3]),
      );
    });

    test('another company\'s shift is not offered', () {
      expect(
        ids(EmployeeWorkShiftOption.forContext(all, companyId: 7)),
        isNot(contains(4)),
      );
    });

    test('a location and department narrow to the shifts that name them', () {
      expect(
        ids(
          EmployeeWorkShiftOption.forContext(
            all,
            companyId: 7,
            locationId: 2,
            departmentId: 1,
          ),
        ),
        [1, 2, 3],
      );
      // Elsewhere, the shift tied to the factory kitchen is not offered.
      expect(
        ids(
          EmployeeWorkShiftOption.forContext(
            all,
            companyId: 7,
            locationId: 3,
            departmentId: 2,
          ),
        ),
        [1, 2],
      );
    });

    test('a company with no shifts is offered every shift', () {
      expect(
        ids(
          EmployeeWorkShiftOption.forContext(const [
            otherCompany,
          ], companyId: 7),
        ),
        [4],
      );
      expect(
        EmployeeWorkShiftOption.forContext(const [], companyId: 7),
        isEmpty,
      );
    });

    test('a shift reads its scope and its label', () {
      final shift = EmployeeWorkShiftOption.fromJson({
        'id': 5,
        'name': 'Night',
        'start_time': '22:00:00',
        'end_time': '06:00:00',
        'flexible_hours': true,
        'is_night_shift': true,
        'company': [
          {'id': 7},
        ],
        'location': 2,
        'department': [1, 3],
      });

      expect(shift.startTime, '22:00');
      expect(shift.companyIds, [7]);
      expect(shift.locationIds, [2]);
      expect(shift.departmentIds, [1, 3]);
      expect(
        shift.label,
        'Night (22:00 - 06:00) - Flexible Hours - Night Shift',
      );
    });

    test('a structure pays a base salary or an hourly rate', () {
      final base = EmployeeSalaryStructureOption.fromJson({
        'id': 1,
        'structure_name': 'Grade A',
        'base_salary': '25000.00',
        'hourly_rate': '0.00',
      });
      final hourly = EmployeeSalaryStructureOption.fromJson({
        'id': 2,
        'structure_name': 'Crew',
        'base_salary': null,
        'hourly_rate': '150.00',
      });

      expect(base.isBaseSalary, isTrue);
      expect(base.isHourlyRate, isFalse);
      expect(hourly.isBaseSalary, isFalse);
      expect(hourly.isHourlyRate, isTrue);
      expect(hourly.label, 'Crew (Hourly: 150.00)');
    });
  });

  group('add employee: step by step', () {
    test('an empty form lists what the basic step lacks', () {
      expect(
        _problem(AddEmployeeDraft(), AddEmployeeStep.basic),
        'Please fill in required fields: Employee ID, First Name, Company, '
        'Appointment Location, Working Location, Department, Designation, '
        'Hiring Date, Joining Date',
      );
    });

    test('joining before hiring is refused', () {
      final draft = _valid()..joiningDate = DateTime(2025, 12, 1);

      expect(
        _problem(draft, AddEmployeeStep.basic),
        'Joining date cannot be earlier than the hiring date',
      );
    });

    test('an exit status asks for its date', () {
      final draft = _valid()..status = 'Resigned';

      expect(
        _problem(draft, AddEmployeeStep.basic),
        'Please fill in required fields: Resignation Date',
      );

      draft.exitDate = DateTime(2026, 1, 1);
      expect(
        _problem(draft, AddEmployeeStep.basic),
        'Resignation Date cannot be earlier than the joining date',
      );

      draft.exitDate = DateTime(2026, 6, 1);
      expect(_problem(draft, AddEmployeeStep.basic), isNull);
    });

    test('the personal step needs the parents and the birth date', () {
      final draft = AddEmployeeDraft();

      expect(
        _problem(draft, AddEmployeeStep.personal),
        "Please fill in required fields: Father's Name, Mother's Name, "
        'Date of Birth',
      );
    });

    test('the employee has to be 18', () {
      final draft = _valid()..dateOfBirth = DateTime(2010, 1, 1);
      expect(
        _problem(draft, AddEmployeeStep.personal),
        'The employee must be at least 18 years old',
      );

      draft.dateOfBirth = DateTime(2008, 10, 27);
      expect(_problem(draft, AddEmployeeStep.personal), isNotNull);

      draft.dateOfBirth = DateTime(2008, 10, 26);
      expect(_problem(draft, AddEmployeeStep.personal), isNull);
    });

    test('a birth date cannot be in the future', () {
      final draft = _valid()..dateOfBirth = DateTime(2027, 1, 1);

      expect(
        _problem(draft, AddEmployeeStep.personal),
        'Date of birth cannot be in the future',
      );
    });

    test('contact numbers must be phone numbers', () {
      final draft = _valid()..personalContact = '12ab';
      expect(
        _problem(draft, AddEmployeeStep.contact),
        'Personal contact must be a valid phone number '
        '(6-20 digits, optional leading +)',
      );

      draft
        ..personalContact = '+880 1712-345678'
        ..alternativeContact = '123';
      expect(
        _problem(draft, AddEmployeeStep.contact),
        'Alternative contact must be a valid phone number '
        '(6-20 digits, optional leading +)',
      );
    });

    test('the three numbers must differ, however they are written', () {
      final draft = _valid()
        ..personalContact = '01712345678'
        ..alternativeContact = '0171-234 5678';

      expect(
        _problem(draft, AddEmployeeStep.contact),
        'Personal, alternative and office contact numbers must be different',
      );
    });

    test('emails are checked', () {
      final draft = _valid()..personalEmail = 'not-an-email';
      expect(
        _problem(draft, AddEmployeeStep.contact),
        'Please enter a valid personal email address',
      );

      draft
        ..personalEmail = 'ok@example.com'
        ..officeEmail = 'broken@';
      expect(
        _problem(draft, AddEmployeeStep.contact),
        'Please enter a valid office email address',
      );
    });

    test('an emergency contact needs a name, a relationship and a number', () {
      final draft = _valid();
      final contact = draft.emergencyContacts.first;

      contact.name = '';
      expect(
        _problem(draft, AddEmployeeStep.contact),
        'Emergency contact #1: name is required',
      );
      contact
        ..name = 'Karim'
        ..relationship = '';
      expect(
        _problem(draft, AddEmployeeStep.contact),
        'Emergency contact #1: relationship is required',
      );
      contact
        ..relationship = 'Father'
        ..number = '';
      expect(
        _problem(draft, AddEmployeeStep.contact),
        'Emergency contact #1: contact number is required',
      );
    });

    test('an emergency contact cannot use the employee\'s own number', () {
      final draft = _valid();
      draft.emergencyContacts.first.number = '0171 234 5678';

      expect(
        _problem(draft, AddEmployeeStep.contact),
        "Emergency contact #1 cannot use the employee's own number",
      );
    });

    test('two emergency contacts cannot share a number', () {
      final draft = _valid();
      draft.addEmergencyContact()
        ..name = 'Amina'
        ..relationship = 'Mother'
        ..number = '01898765432';

      expect(
        _problem(draft, AddEmployeeStep.contact),
        "Emergency contact #2 repeats another contact's number",
      );
    });

    test('the relationship "Others" needs an address', () {
      final draft = _valid();
      draft.emergencyContacts.first.relationship = 'Others';

      expect(
        _problem(draft, AddEmployeeStep.contact),
        "Emergency contact #1: address is required when the relationship is 'Others'",
      );

      draft.emergencyContacts.first.address = 'Next door';
      expect(_problem(draft, AddEmployeeStep.contact), isNull);
    });

    test('there are at most five emergency contacts', () {
      final draft = _valid();
      for (var i = 0; i < 5; i++) {
        draft.addEmergencyContact()
          ..name = 'Contact $i'
          ..relationship = 'Friend'
          ..number = '0181000000$i';
      }

      expect(
        _problem(draft, AddEmployeeStep.contact),
        'An employee can have at most 5 emergency contacts',
      );
    });

    test('the first emergency contact cannot be removed', () {
      final draft = _valid();
      draft.removeEmergencyContact(draft.emergencyContacts.first.key);

      expect(draft.emergencyContacts, hasLength(1));
    });

    test('education needs a degree and an institution', () {
      final draft = _valid()..institution = ' ';

      expect(
        _problem(draft, AddEmployeeStep.education),
        'Please fill in required fields: Institution Name',
      );
    });

    test('an identity document is required', () {
      final draft = _valid()..nationalId = '';

      expect(
        _problem(draft, AddEmployeeStep.nationality),
        'At least one identity document (National ID, Passport Number, SSN or '
        'Birth Certificate Number) is required',
      );

      draft.ssn = '123-45-6789';
      expect(_problem(draft, AddEmployeeStep.nationality), isNull);
    });

    test('a birth certificate number alone identifies the employee', () {
      final draft = _valid()
        ..nationalId = ''
        ..birthCertificateNumber = ' 19905551234567890 ';

      expect(_problem(draft, AddEmployeeStep.nationality), isNull);
      expect(
        draft.editFields(
          AddEmployeeStep.nationality,
        )['employee_birth_certificate_number'],
        '19905551234567890',
      );

      draft.birthCertificateNumber = '  ';
      expect(_problem(draft, AddEmployeeStep.nationality), isNotNull);
      expect(
        draft.editFields(
          AddEmployeeStep.nationality,
        )['employee_birth_certificate_number'],
        isNull,
      );
    });

    test('a national ID is digits, and the right length for a Bangladeshi', () {
      final draft = _valid()..nationalId = 'ABC1234567';
      expect(
        _problem(draft, AddEmployeeStep.nationality),
        'National ID must contain digits only',
      );

      draft.nationalId = '12345';
      expect(
        _problem(draft, AddEmployeeStep.nationality),
        'A Bangladeshi National ID must be 10, 13 or 17 digits long',
      );

      // The length rule is Bangladesh's own.
      draft.nationality = 'Indian';
      expect(_problem(draft, AddEmployeeStep.nationality), isNull);

      draft
        ..nationality = 'Bangladeshi'
        ..nationalId = '1234 5678 90123';
      expect(_problem(draft, AddEmployeeStep.nationality), isNull);
    });

    test('a passport number is letters and digits', () {
      final draft = _valid()
        ..nationalId = ''
        ..passportNumber = 'ab12';

      expect(
        _problem(draft, AddEmployeeStep.nationality),
        'Passport number must be 6-30 letters or digits',
      );

      draft.passportNumber = 'ab123456';
      expect(_problem(draft, AddEmployeeStep.nationality), isNull);
    });

    test('a scanned copy needs the number it is a copy of', () {
      final draft = _valid()
        ..nationalId = ''
        ..passportNumber = 'AB123456'
        ..nationalIdCopy = TestEmployeeFile('nid.pdf');

      expect(
        _problem(draft, AddEmployeeStep.nationality),
        'The National ID number is required when its scanned copy is uploaded',
      );

      draft
        ..nationalIdCopy = null
        ..passportNumber = ''
        ..ssn = '123'
        ..passportCopy = TestEmployeeFile('passport.pdf');
      expect(
        _problem(draft, AddEmployeeStep.nationality),
        'The passport number is required when its scanned copy is uploaded',
      );
    });

    test('salary needs a structure and a start date', () {
      final draft = AddEmployeeDraft();

      expect(
        _problem(draft, AddEmployeeStep.salary),
        'Please fill in required fields: Salary Structure, Effective From',
      );
    });

    test('the effective period runs forwards', () {
      final draft = _valid()..effectiveTo = DateTime(2026, 1, 1);

      expect(
        _problem(draft, AddEmployeeStep.salary),
        'Effective to date cannot be earlier than the effective from date',
      );
    });

    test('a salary override is one number, and not both', () {
      final draft = _valid()..customBaseSalary = 'abc';
      expect(
        _problem(draft, AddEmployeeStep.salary),
        'Custom base salary must be a number',
      );

      draft
        ..customBaseSalary = '30000'
        ..customHourlyRate = '100';
      expect(
        _problem(draft, AddEmployeeStep.salary),
        'Provide either a custom base salary or a custom hourly rate, not both',
      );
    });

    test('an override has to be of the structure\'s kind', () {
      const base = EmployeeSalaryStructureOption(
        id: 11,
        name: 'Grade A',
        baseSalaryText: '25000.00',
      );
      const hourly = EmployeeSalaryStructureOption(
        id: 12,
        name: 'Crew',
        hourlyRateText: '150.00',
      );
      final draft = _valid()..customHourlyRate = '120';

      expect(
        _problem(draft, AddEmployeeStep.salary, structure: base),
        "'Grade A' is a base salary structure; override the base salary instead",
      );

      draft
        ..customHourlyRate = ''
        ..customBaseSalary = '30000';
      expect(
        _problem(draft, AddEmployeeStep.salary, structure: hourly),
        "'Crew' is an hourly rate structure; override the hourly rate instead",
      );
      expect(_problem(draft, AddEmployeeStep.salary, structure: base), isNull);
    });

    test('the schedule needs a shift', () {
      final draft = _valid()..workShiftId = null;

      expect(
        _problem(draft, AddEmployeeStep.schedule),
        'Please fill in required fields: Work Shift',
      );
    });

    test('the schedule borrows the salary period, so it needs its start', () {
      final draft = _valid()..effectiveFrom = null;

      expect(
        _problem(draft, AddEmployeeStep.schedule),
        contains('Effective From'),
      );
    });

    test('a schedule that has ended cannot be the current one', () {
      final draft = _valid()
        ..effectiveTo = DateTime(2026, 3, 1)
        ..scheduleIsCurrent = true;

      expect(
        _problem(draft, AddEmployeeStep.schedule),
        'A schedule whose effective to date has passed cannot be the current one',
      );

      draft.scheduleIsCurrent = false;
      expect(_problem(draft, AddEmployeeStep.schedule), isNull);
    });
  });

  group('add employee: optional steps', () {
    test('an untouched optional step is fine and empty', () {
      final draft = _valid();

      for (final step in AddEmployeeStep.values.where((s) => !s.isRequired)) {
        expect(_problem(draft, step), isNull, reason: step.name);
        expect(draft.isFilled(step), isFalse, reason: step.name);
        expect(draft.stateOf(step), AddEmployeeStepState.empty);
      }
    });

    test('previous employment needs the organization', () {
      final draft = _valid()..previousDesignation = 'Chef';

      expect(
        _problem(draft, AddEmployeeStep.experience),
        'Previous organization name is required when any previous '
        'employment detail is provided',
      );
    });

    test('previous employment dates make sense', () {
      final draft = _valid()
        ..previousOrganization = 'Old Co'
        ..previousLeavingDate = DateTime(2020, 1, 1);
      expect(
        _problem(draft, AddEmployeeStep.experience),
        'Previous job joining date is required when a leaving date is provided',
      );

      draft
        ..previousJoiningDate = DateTime(2021, 1, 1)
        ..previousLeavingDate = DateTime(2020, 1, 1);
      expect(
        _problem(draft, AddEmployeeStep.experience),
        'Previous job leaving date cannot be before the joining date',
      );

      draft
        ..previousJoiningDate = DateTime(2027, 1, 1)
        ..previousLeavingDate = null;
      expect(
        _problem(draft, AddEmployeeStep.experience),
        'Previous job joining date cannot be in the future',
      );

      draft
        ..previousJoiningDate = DateTime(2020, 1, 1)
        ..previousLeavingDate = DateTime(2021, 1, 1);
      expect(_problem(draft, AddEmployeeStep.experience), isNull);
    });

    test('bank details are all or nothing', () {
      final draft = _valid()..bankName = 'City Bank';

      expect(
        _problem(draft, AddEmployeeStep.bank),
        'Please fill in required fields: Branch Name, Account Number, '
        'Account Holder Name',
      );
      expect(
        draft.stateOf(AddEmployeeStep.bank),
        AddEmployeeStepState.incomplete,
      );
    });

    test('an account number is digit groups', () {
      final draft = _valid()
        ..bankName = 'City Bank'
        ..branchName = 'Gulshan'
        ..accountHolder = 'Rahim Uddin'
        ..accountNumber = 'abc';

      expect(
        _problem(draft, AddEmployeeStep.bank),
        'Enter a valid account number (6-50 digits, hyphens allowed)',
      );

      draft.accountNumber = '1234';
      expect(_problem(draft, AddEmployeeStep.bank), isNotNull);

      draft.accountNumber = '1234-5678-90';
      expect(_problem(draft, AddEmployeeStep.bank), isNull);
      expect(
        draft.stateOf(AddEmployeeStep.bank),
        AddEmployeeStepState.complete,
      );
    });

    test('an allergy has to be described', () {
      final draft = _valid()..allergy = 'ab';

      expect(
        _problem(draft, AddEmployeeStep.medical),
        'Describe the allergy in at least 3 characters, or leave it empty',
      );

      draft.allergy = 'Penicillin';
      expect(_problem(draft, AddEmployeeStep.medical), isNull);
    });

    test('a police case has to be described', () {
      final draft = _valid()..policeCase = true;
      expect(
        _problem(draft, AddEmployeeStep.police),
        'A description is required when a police case history is declared',
      );

      draft.policeDescription = 'short';
      expect(
        _problem(draft, AddEmployeeStep.police),
        'Describe the case in at least 10 characters',
      );

      draft.policeDescription = 'A traffic dispute in 2019';
      expect(_problem(draft, AddEmployeeStep.police), isNull);
    });

    test('skipping a step empties it', () {
      final draft = _valid()
        ..previousOrganization = 'Old Co'
        ..bankName = 'City Bank'
        ..accountType = 'Current'
        ..asthma = true
        ..allergy = 'Dust'
        ..policeCase = true
        ..policeDescription = 'A traffic dispute in 2019';

      for (final step in AddEmployeeStep.values.where((s) => !s.isRequired)) {
        draft.clearStep(step);
      }

      for (final step in AddEmployeeStep.values.where((s) => !s.isRequired)) {
        expect(draft.isFilled(step), isFalse, reason: step.name);
      }
      expect(draft.accountType, 'Salary');
    });
  });

  group('add employee: the whole form', () {
    test('a finished form is complete', () {
      final draft = _valid();

      expect(draft.allRequiredComplete(), isTrue);
      for (final step in AddEmployeeStep.values.where((s) => s.isRequired)) {
        expect(draft.stateOf(step), AddEmployeeStepState.complete);
      }
    });

    test('an empty form has every required step to do', () {
      final draft = AddEmployeeDraft();

      expect(draft.allRequiredComplete(), isFalse);
      expect(AddEmployeeStep.values.where((s) => s.isRequired), hasLength(7));
      expect(
        draft.stateOf(AddEmployeeStep.basic),
        AddEmployeeStepState.incomplete,
      );
    });

    test('one required step out of order blocks the whole form', () {
      final draft = _valid()..institution = '';

      expect(draft.allRequiredComplete(), isFalse);
      expect(
        draft.stateOf(AddEmployeeStep.education),
        AddEmployeeStepState.incomplete,
      );
    });

    test('a started optional step that is wrong is flagged', () {
      final draft = _valid()..bankName = 'City Bank';

      expect(draft.optionalProblem(), isNotNull);
      expect(_valid().optionalProblem(), isNull);
    });

    test('same-as-present is a provider concern, spouses a draft one', () {
      final draft = _valid();

      expect(draft.hasSpouse, isFalse);
      draft.maritalStatus = 'Married';
      expect(draft.hasSpouse, isTrue);
      draft.maritalStatus = 'Widower';
      expect(draft.hasSpouse, isTrue);
      draft.maritalStatus = 'Single';
      expect(draft.hasSpouse, isFalse);
    });
  });

  group('add employee: the payload', () {
    test('the basic fields use the backend\'s names', () {
      final fields = _valid().toFields();

      expect(fields['employee_id'], 'TCL-0001');
      expect(fields['employee_first_name'], 'Rahim');
      expect(fields['employee_last_name'], 'Uddin');
      expect(fields['employee_company'], '7');
      expect(fields['employee_appointment_location'], '1');
      expect(fields['employee_working_location'], '2');
      expect(fields['employee_department'], '1');
      expect(fields['employee_designation'], '1');
      expect(fields['employee_status'], 'Active');
      expect(fields['employee_hiring_date'], '2026-01-01');
      expect(fields['employee_joining_date'], '2026-02-01');
    });

    test('empty optional text is not sent', () {
      final fields = _valid().toFields();

      expect(fields.containsKey('employee_middle_name'), isFalse);
      expect(fields.containsKey('employee_salary_location'), isFalse);
      expect(fields.containsKey('employee_blood_group'), isFalse);
      expect(fields.containsKey('employee_alternative_contact_no'), isFalse);
      expect(fields.containsKey('custom_base_salary'), isFalse);
      expect(fields.containsKey('remarks'), isFalse);
    });

    test('values are trimmed', () {
      final draft = _valid()
        ..firstName = '  Rahim  '
        ..nationalId = '1234 567-890';
      final fields = draft.toFields();

      expect(fields['employee_first_name'], 'Rahim');
      expect(fields['employee_national_id'], '1234567890');
    });

    test('religion defaults to Islam and blood group to nothing', () {
      final draft = _valid();

      expect(draft.toFields()['employee_religion'], 'Islam');

      draft.bloodGroup = 'O+';
      expect(draft.toFields()['employee_blood_group'], 'O+');
    });

    test('only the date of the chosen exit status is sent', () {
      final draft = _valid()
        ..status = 'Terminated'
        ..exitDate = DateTime(2026, 6, 1);
      final fields = draft.toFields();

      expect(fields['employee_termination_date'], '2026-06-01');
      expect(fields.containsKey('employee_resigned_date'), isFalse);
      expect(fields.containsKey('employee_retired_date'), isFalse);
      expect(fields.containsKey('employee_inactive_date'), isFalse);

      // An active employee has no exit date, whatever was entered before.
      draft.status = 'Active';
      expect(draft.toFields().keys.where((k) => k.contains('_date')), [
        'employee_hiring_date',
        'employee_joining_date',
        'employee_date_of_birth',
      ]);
    });

    test('a spouse is sent only with a spouse status', () {
      final draft = _valid()..spouseName = 'Fatema';
      expect(draft.toFields().containsKey('employee_spouse_name'), isFalse);

      draft.maritalStatus = 'Married';
      expect(draft.toFields()['employee_spouse_name'], 'Fatema');
    });

    test('the first emergency contact travels in the flat fields', () {
      final draft = _valid();
      draft.addEmergencyContact()
        ..name = 'Amina'
        ..relationship = 'Mother'
        ..number = '01911112222';
      final fields = draft.toFields();

      expect(fields['employee_emergency_contact_name'], 'Karim Uddin');
      expect(fields['employee_emergency_contact_relationship'], 'Father');
      expect(fields['employee_emergency_contact_no'], '01898765432');
      expect(fields.containsKey('employee_emergency_contact_address'), isFalse);
      // The rest are filed after the employee exists.
      expect(draft.extraEmergencyContacts.map((c) => c.name), ['Amina']);
      expect(
        draft.extraEmergencyContacts.single.toFields(employeeId: 'TCL-0001'),
        {
          'employee_id': 'TCL-0001',
          'employee_emergency_contact_name': 'Amina',
          'employee_emergency_contact_relationship': 'Mother',
          'employee_emergency_contact_no': '01911112222',
        },
      );
    });

    test('bank details are sent only when some were entered', () {
      final draft = _valid();
      expect(draft.toFields().containsKey('bank_name'), isFalse);
      expect(draft.toFields().containsKey('account_type'), isFalse);

      draft
        ..bankName = 'City Bank'
        ..branchName = 'Gulshan'
        ..accountHolder = 'Rahim Uddin'
        ..accountNumber = '1234 5678 90';
      final fields = draft.toFields();
      expect(fields['bank_name'], 'City Bank');
      expect(fields['account_number'], '1234567890');
      expect(fields['account_type'], 'Salary');
    });

    test('previous employment is sent only with an organization', () {
      final draft = _valid()..previousDesignation = 'Chef';
      expect(
        draft.toFields().containsKey('employee_previous_organization_name'),
        isFalse,
      );

      draft
        ..previousOrganization = 'Old Co'
        ..previousJoiningDate = DateTime(2020, 1, 1);
      final fields = draft.toFields();
      expect(fields['employee_previous_organization_name'], 'Old Co');
      expect(fields['employee_previous_organization_designation'], 'Chef');
      expect(
        fields['employee_previous_organization_joining_date'],
        '2020-01-01',
      );
    });

    test('the medical and police flags are always sent', () {
      final fields = _valid().toFields();

      for (final flag in [
        'asthma_history',
        'diabetes_history',
        'heart_disease_history',
        'epilepsy_history',
        'kidney_disease_history',
        'blood_pressure_history',
        'police_case_history',
      ]) {
        expect(fields[flag], 'false', reason: flag);
      }
      expect(fields.containsKey('police_case_description'), isFalse);

      final draft = _valid()
        ..asthma = true
        ..policeCase = true
        ..policeDescription = 'A traffic dispute in 2019';
      expect(draft.toFields()['asthma_history'], 'true');
      expect(draft.toFields()['police_case_description'], isNotEmpty);
    });

    test('salary and schedule share the effective period', () {
      final draft = _valid()
        ..effectiveTo = DateTime(2027, 1, 31)
        ..customBaseSalary = '30000.00'
        ..salaryRemarks = 'Negotiated'
        ..scheduleIsCurrent = false;
      final fields = draft.toFields();

      expect(fields['salary_structure'], '11');
      expect(fields['effective_from'], '2026-02-01');
      expect(fields['effective_to'], '2027-01-31');
      expect(fields['custom_base_salary'], '30000.00');
      expect(fields['remarks'], 'Negotiated');
      expect(fields['workshift'], '21');
      expect(fields['is_current'], 'false');
      // The keys the web sends but the backend never reads are not used.
      expect(fields.containsKey('schedule_effective_from'), isFalse);
      expect(fields.containsKey('employee_workshift'), isFalse);
      expect(fields.containsKey('schedule_is_current'), isFalse);
      expect(fields.containsKey('salary_remarks'), isFalse);
    });

    test('the documents go out under their request fields', () {
      final photo = TestEmployeeFile('photo.pdf');
      final bachelor = TestEmployeeFile('bachelor.pdf');
      final nid = TestEmployeeFile('nid.pdf');
      final draft = _valid()
        ..photo = photo
        ..nationalIdCopy = nid;
      draft.certificates['employee_bachelor_certificate'] = bachelor;
      final files = draft.toFiles();

      expect(files['employee_photo'], same(photo));
      expect(files['employee_bachelor_certificate'], same(bachelor));
      expect(files['employee_national_id_scanned_copy'], same(nid));
      expect(files.length, 3);
      expect(_valid().toFiles(), isEmpty);
    });
  });

  group('add employee: a refused create', () {
    test('the flattened error is tidied into words and a step', () {
      final failure = parseEmployeeCreateFailure(
        'message: Validation failed | section: personal_information | '
        'errors.employee_date_of_birth: Age must be at least 18',
      );

      expect(failure.step, AddEmployeeStep.personal);
      expect(
        failure.message,
        'Personal: Date of Birth: Age must be at least 18',
      );
    });

    test('several field errors are joined', () {
      final failure = parseEmployeeCreateFailure(
        'message: Validation failed | section: contact_information | '
        'errors.employee_personal_contact_no: Already in use | '
        'errors.employee_personal_email: Enter a valid email',
      );

      expect(failure.step, AddEmployeeStep.contact);
      expect(
        failure.message,
        'Contact: Personal Contact Number: Already in use; '
        'Personal Email: Enter a valid email',
      );
    });

    test('an unknown field is named from its key', () {
      final failure = parseEmployeeCreateFailure(
        'section: bank_information | errors.some_new_field: Nope',
      );

      expect(failure.step, AddEmployeeStep.bank);
      expect(failure.message, 'Bank Info: Some New Field: Nope');
    });

    test('a refusal that names no field keeps its headline', () {
      final failure = parseEmployeeCreateFailure(
        'message: Employee ID already exists',
      );

      expect(failure.step, isNull);
      expect(failure.message, 'Employee ID already exists');
    });

    test('a plain message passes through', () {
      final failure = parseEmployeeCreateFailure('Something broke');

      expect(failure.step, isNull);
      expect(failure.message, 'Something broke');
    });

    test('an unknown section does not point at a step', () {
      final failure = parseEmployeeCreateFailure(
        'section: mystery | errors.employee_id: Taken',
      );

      expect(failure.step, isNull);
      expect(failure.message, 'Employee ID: Taken');
    });

    test('the work schedule and salary sections point at their steps', () {
      expect(
        parseEmployeeCreateFailure('section: work_schedule | error: x').step,
        AddEmployeeStep.schedule,
      );
      expect(
        parseEmployeeCreateFailure('section: salary_structure | error: x').step,
        AddEmployeeStep.salary,
      );
    });
  });
}
