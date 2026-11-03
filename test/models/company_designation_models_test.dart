import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_designation_models.dart';

void main() {
  group('CompanyDesignationUtilsResponse', () {
    test('reads the companies and drops a row without an id', () {
      final utils = CompanyDesignationUtilsResponse.fromJson({
        'companies': [
          {'id': 1, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
          {'id': '2', 'name': 'Apex Textiles'},
          {'name': 'No id'},
        ],
      });

      expect(utils.companies.map((c) => c.id), [1, 2]);
      expect(utils.companies.first.shortName, 'TCL');
    });

    test('an absent list is empty', () {
      expect(CompanyDesignationUtilsResponse.fromJson({}).companies, isEmpty);
    });
  });

  group('DesignationOptionList', () {
    test('names the flag, key, page param and search param of each list', () {
      expect(DesignationOptionList.departments.flag, 'department');
      expect(DesignationOptionList.departments.key, 'departments');
      expect(DesignationOptionList.departments.pageKey, 'departments_page');
      expect(DesignationOptionList.departments.searchKey, 'department_search');
      expect(DesignationOptionList.employees.flag, 'employee');
      expect(DesignationOptionList.employees.pageKey, 'employees_page');
      expect(DesignationOptionList.employees.searchKey, 'employee_search');
    });
  });

  group('option rows', () {
    test(
      'a department is labelled with its code, and its place on request',
      () {
        final department = DesignationDepartmentOption.fromJson({
          'id': 3,
          'name': 'Store',
          'department_code': 'DEP-STO',
          'location__id': 4,
          'location__name': 'Ashulia Plant',
        });

        expect(department.label, 'Store (DEP-STO)');
        expect(department.labelWithLocation, 'Store (DEP-STO) · Ashulia Plant');
        expect(
          DesignationDepartmentOption.fromJson({'id': 2, 'name': 'HQ'}).label,
          'HQ',
        );
      },
    );

    test('an employee option joins the name parts that exist', () {
      final employee = DesignationEmployeeOption.fromJson({
        'employee_id': 'EMP-1',
        'employee_first_name': 'Tania',
        'employee_middle_name': '',
        'employee_last_name': 'Sultana',
        'employee_department__name': null,
        'employee_designation__title': 'Clerk',
      });

      expect(employee.fullName, 'Tania Sultana');
      expect(employee.departmentName, '');
      expect(employee.designationTitle, 'Clerk');
    });
  });

  group('CompanyDesignationOptionsResponse', () {
    test('sets only the lists the response carries, with their paging', () {
      final response = CompanyDesignationOptionsResponse.fromJson({
        'departments': {
          'count': 25,
          'next': 'https://x/utils/?company_id=1&departments_page=2',
          'results': [
            {'id': 1, 'name': 'A'},
          ],
        },
      });

      expect(response.departments?.results, hasLength(1));
      expect(response.departments?.hasMore, isTrue);
      expect(
        response.departments?.nextPageQueryParams?['departments_page'],
        '2',
      );
      expect(response.employees, isNull);
    });

    test('a bare array is read as one page', () {
      final response = CompanyDesignationOptionsResponse.fromJson({
        'employees': [
          {'employee_id': 'A'},
          {'employee_id': 'B'},
        ],
      });

      expect(response.employees?.results.map((e) => e.employeeId), ['A', 'B']);
      expect(response.employees?.hasMore, isFalse);
    });
  });

  group('CompanyDesignationListItem', () {
    test('reads a list row', () {
      final item = CompanyDesignationListItem.fromJson({
        'id': 3,
        'title': 'Chief Executive',
        'designation_code': 'DSG-CEO',
        'designation_weight': 100,
        'is_management': true,
        'is_executive': true,
        'description': 'Leads',
        'company': 1,
        'company_name': 'Tanvir Constructions',
        'employee_count': 4,
        'created_at': '2025-03-14T10:30:00Z',
      });

      expect(item.id, 3);
      expect(item.designationCode, 'DSG-CEO');
      expect(item.designationWeight, 100);
      expect(item.isManagement, isTrue);
      expect(item.isExecutive, isTrue);
      expect(item.employeeCount, 4);
      expect(item.label, 'Chief Executive (DSG-CEO)');
      expect(item.createdAt, isNotNull);
    });

    test('missing fields fall back to their defaults', () {
      final item = CompanyDesignationListItem.fromJson({
        'id': '1',
        'title': 'Clerk',
        'company': '1',
        'designation_code': null,
      });

      expect(item.designationCode, '');
      expect(item.label, 'Clerk');
      expect(item.designationWeight, 0);
      expect(item.isManagement, isFalse);
      expect(item.isExecutive, isFalse);
      expect(item.employeeCount, 0);
    });
  });

  group('CompanyDesignationListResponseModel', () {
    test('reads the paging fields and skips malformed rows', () {
      final response = CompanyDesignationListResponseModel.fromJson({
        'count': 41,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [
          {'id': 1, 'title': 'A', 'company': 1},
          'junk',
          {'id': 2, 'title': 'B', 'company': 1},
        ],
      });

      expect(response.totalPages, 3);
      expect(response.currentPage, 2);
      expect(response.results.map((d) => d.title), ['A', 'B']);
    });
  });

  group('CompanyDesignationDetailModel', () {
    test('reads the record with its employees', () {
      final details = CompanyDesignationDetailModel.fromJson({
        'id': 3,
        'title': 'Chief Executive',
        'company': 1,
        'description': 'Leads',
        'employee_count': 2,
        'employees': [
          {
            'employee_id': 'EMP-1',
            'name': 'Rahim Uddin',
            'first_name': 'Rahim',
            'last_name': 'Uddin',
            'status': 'Active',
            'department': {'id': 4, 'name': 'Civil'},
            'working_location': {'id': 2, 'name': 'Ashulia Plant'},
            'joining_date': '2021-03-01',
          },
          {
            'employee_id': 'EMP-2',
            'department': null,
            'working_location': null,
          },
        ],
      });

      expect(details.description, 'Leads');
      expect(details.employeeCount, 2);
      final first = details.employees.first;
      expect(first.departmentName, 'Civil');
      expect(first.workingLocationName, 'Ashulia Plant');
      expect(first.joiningDate, DateTime(2021, 3, 1));
      expect(details.employees.last.departmentName, '');
      expect(details.employees.last.joiningDate, isNull);
    });

    test('the count is the server\'s, which can exceed the active list', () {
      // `employee_count` counts employees of any status; the list holds the
      // active ones.
      final details = CompanyDesignationDetailModel.fromJson({
        'id': 3,
        'title': 'X',
        'company': 1,
        'employee_count': 5,
        'employees': [
          {'employee_id': 'A'},
        ],
      });

      expect(details.employeeCount, 5);
      expect(details.employees, hasLength(1));
    });

    test('counts the employees itself when the count is missing', () {
      final details = CompanyDesignationDetailModel.fromJson({
        'id': 3,
        'title': 'X',
        'company': 1,
        'employees': [
          {'employee_id': 'A'},
          {'employee_id': 'B'},
        ],
      });

      expect(details.employeeCount, 2);
    });

    test('an absent employee list is empty', () {
      final details = CompanyDesignationDetailModel.fromJson({
        'id': 3,
        'title': 'X',
        'company': 1,
      });

      expect(details.employees, isEmpty);
      expect(details.employeeCount, 0);
    });
  });

  group('DesignationEmployee', () {
    test('displayName prefers the name, then the parts, then the code', () {
      expect(
        const DesignationEmployee(
          employeeId: 'E1',
          name: 'Full Name',
        ).displayName,
        'Full Name',
      );
      expect(
        const DesignationEmployee(
          employeeId: 'E1',
          firstName: 'First',
          lastName: 'Last',
        ).displayName,
        'First Last',
      );
      expect(const DesignationEmployee(employeeId: 'E1').displayName, 'E1');
    });

    test('the search matches code, name, department and location', () {
      const employee = DesignationEmployee(
        employeeId: 'EMP-007',
        name: 'Rahim Uddin',
        departmentName: 'Civil Engineering',
        workingLocationName: 'Ashulia Plant',
      );

      expect(employee.matches(''), isTrue);
      expect(employee.matches('emp-007'), isTrue);
      expect(employee.matches('rahim'), isTrue);
      expect(employee.matches('CIVIL'), isTrue);
      expect(employee.matches('ashulia'), isTrue);
      expect(employee.matches('finance'), isFalse);
    });
  });

  group('CompanyDesignationFormData', () {
    const data = CompanyDesignationFormData(
      companyId: 4,
      title: 'Lead Engineer',
      designationWeight: 10,
      isManagement: true,
      isExecutive: false,
      description: 'Leads',
    );

    test('create sends every field', () {
      expect(data.toJson(), {
        'company': 4,
        'title': 'Lead Engineer',
        'designation_weight': 10,
        'is_management': true,
        'is_executive': false,
        'description': 'Leads',
      });
    });

    test('update leaves the company out but still clears what was emptied', () {
      final json = const CompanyDesignationFormData(
        companyId: 4,
        title: 'Lead Engineer',
      ).toJson(forUpdate: true);

      expect(json.containsKey('company'), isFalse);
      expect(json['description'], '');
      expect(json['is_management'], isFalse);
      expect(json['designation_weight'], 0);
    });
  });

  group('DesignationEmployeeActionResult', () {
    test(
      'an assignment counts what was updated and keeps what was skipped',
      () {
        final result = DesignationEmployeeActionResult.fromAssignJson({
          'message': 'Successfully assigned Lead to 1 employees',
          'updated_employees': [
            {'employee_id': 'EMP-1', 'name': 'Rahim'},
          ],
          'skipped_employees': [
            {
              'employee_id': 'EMP-2',
              'name': 'Karim',
              'reason':
                  'Employee and designation belong to different companies',
            },
          ],
        }, totalRequested: 3);

        expect(result.succeeded, 1);
        // The route does not say how many were asked for: it is what was sent.
        expect(result.totalRequested, 3);
        expect(result.hasSkipped, isTrue);
        expect(result.skipped.single.employeeId, 'EMP-2');
        expect(result.message, contains('Successfully assigned'));
      },
    );

    test('an answer with neither list is nothing done', () {
      final result = DesignationEmployeeActionResult.fromAssignJson(
        const {},
        totalRequested: 2,
      );

      expect(result.succeeded, 0);
      expect(result.hasSkipped, isFalse);
    });
  });

  test('CompanyDesignationHistoryByIdData reads the model name and id', () {
    final data = CompanyDesignationHistoryByIdData.fromJson({
      'model_name': 'Designation',
      'record_id': 5,
    });

    expect(data.modelName, 'Designation');
    expect(data.recordId, '5');
  });
}
