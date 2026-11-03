import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_department_models.dart';

void main() {
  group('CompanyDepartmentUtilsResponse', () {
    test('reads the companies and drops a row without an id', () {
      final utils = CompanyDepartmentUtilsResponse.fromJson({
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
      expect(CompanyDepartmentUtilsResponse.fromJson({}).companies, isEmpty);
    });
  });

  group('DepartmentOptionList', () {
    test('names the flag, key, page param and search param of each list', () {
      expect(DepartmentOptionList.locations.flag, 'location');
      expect(DepartmentOptionList.locations.pageKey, 'locations_page');
      // The parent choices are asked for as `department` but come back as
      // `parent_departments`.
      expect(DepartmentOptionList.parentDepartments.flag, 'department');
      expect(DepartmentOptionList.parentDepartments.key, 'parent_departments');
      expect(
        DepartmentOptionList.parentDepartments.searchKey,
        'department_search',
      );
      expect(DepartmentOptionList.departmentTypes.key, 'department_types');
      expect(DepartmentOptionList.employees.searchKey, 'employee_search');
      expect(DepartmentOptionList.designations.pageKey, 'designations_page');
    });
  });

  group('option rows', () {
    test('a location is labelled with its code', () {
      final location = DepartmentLocationOption.fromJson({
        'id': 1,
        'name': 'Ashulia Plant',
        'location_code': 'TCL-A',
      });

      expect(location.label, 'Ashulia Plant (TCL-A)');
      expect(
        DepartmentLocationOption.fromJson({'id': 2, 'name': 'HQ'}).label,
        'HQ',
      );
    });

    test('a parent keeps the location it sits in', () {
      final parent = DepartmentParentOption.fromJson({
        'id': 3,
        'name': 'Store',
        'department_code': 'DEP-STO',
        'location__id': 4,
        'location__name': 'Ashulia Plant',
      });

      expect(parent.label, 'Store (DEP-STO)');
      expect(parent.locationName, 'Ashulia Plant');
    });

    test('a department type reads either of its name keys', () {
      expect(
        DepartmentTypeChoice.fromJson({'id': 1, 'department_type': 'Eng'}).name,
        'Eng',
      );
      expect(
        DepartmentTypeChoice.fromJson({'id': 1, 'name': 'Fallback'}).name,
        'Fallback',
      );
    });

    test('a designation is labelled with its code', () {
      expect(
        DepartmentDesignationOption.fromJson({
          'id': 5,
          'title': 'Senior Engineer',
          'designation_code': 'SE',
        }).label,
        'Senior Engineer (SE)',
      );
    });

    test('an employee option joins the name parts that exist', () {
      final employee = DepartmentEmployeeOption.fromJson({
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

  group('CompanyDepartmentOptionsResponse', () {
    test('sets only the lists the response carries, with their paging', () {
      final response = CompanyDepartmentOptionsResponse.fromJson({
        'locations': {
          'count': 25,
          'next': 'https://x/utils/?company_id=1&locations_page=2',
          'results': [
            {'id': 1, 'name': 'A'},
          ],
        },
        'department_types': {
          'count': 1,
          'next': null,
          'results': [
            {'id': 3, 'department_type': 'Eng', 'description': ''},
          ],
        },
      });

      expect(response.locations?.results, hasLength(1));
      expect(response.locations?.hasMore, isTrue);
      expect(response.locations?.nextPageQueryParams?['locations_page'], '2');
      expect(response.departmentTypes?.hasMore, isFalse);
      expect(response.parentDepartments, isNull);
      expect(response.employees, isNull);
      expect(response.designations, isNull);
    });

    test('a bare array is read as one page', () {
      final response = CompanyDepartmentOptionsResponse.fromJson({
        'designations': [
          {'id': 1, 'title': 'A'},
          {'id': 2, 'title': 'B'},
        ],
      });

      expect(response.designations?.results.map((d) => d.title), ['A', 'B']);
      expect(response.designations?.hasMore, isFalse);
    });
  });

  group('CompanyDepartmentListItem', () {
    test('reads a list row', () {
      final item = CompanyDepartmentListItem.fromJson({
        'id': 3,
        'name': 'Civil Engineering',
        'department_code': 'DEP-CIV',
        'department_id_prefix': '101',
        'company': 1,
        'company_name': 'Tanvir Constructions',
        'location': 4,
        'location_name': 'Ashulia Plant',
        'parent_department': 2,
        'parent_department_name': 'Operations',
        'department_type': [3, '5'],
        'department_type_names': ['Engineering', 'Works'],
        'created_at': '2025-03-14T10:30:00Z',
      });

      expect(item.id, 3);
      expect(item.departmentCode, 'DEP-CIV');
      expect(item.departmentIdPrefix, '101');
      expect(item.locationId, 4);
      expect(item.parentDepartmentId, 2);
      expect(item.departmentTypeIds, [3, 5]);
      expect(item.departmentTypeNames, ['Engineering', 'Works']);
      expect(item.createdAt, isNotNull);
    });

    test('a department without a location or parent has none', () {
      final item = CompanyDepartmentListItem.fromJson({
        'id': 1,
        'name': 'Store',
        'company': 1,
        'location': null,
        'location_name': null,
        'parent_department': null,
      });

      expect(item.locationId, isNull);
      expect(item.locationName, '');
      expect(item.parentDepartmentId, isNull);
      expect(item.departmentTypeIds, isEmpty);
    });
  });

  group('CompanyDepartmentListResponseModel', () {
    test('reads the paging fields and skips malformed rows', () {
      final response = CompanyDepartmentListResponseModel.fromJson({
        'count': 41,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [
          {'id': 1, 'name': 'A', 'company': 1},
          'junk',
          {'id': 2, 'name': 'B', 'company': 1},
        ],
      });

      expect(response.totalPages, 3);
      expect(response.currentPage, 2);
      expect(response.results.map((d) => d.name), ['A', 'B']);
    });
  });

  group('CompanyDepartmentDetailModel', () {
    test('reads the record with its employees', () {
      final details = CompanyDepartmentDetailModel.fromJson({
        'id': 3,
        'name': 'Civil Engineering',
        'company': 1,
        'description': 'Builds',
        'employee_count': 2,
        'employees': [
          {
            'employee_id': 'EMP-1',
            'name': 'Rahim Uddin',
            'first_name': 'Rahim',
            'last_name': 'Uddin',
            'status': 'Active',
            'designation': {'id': 4, 'title': 'Engineer'},
            'working_location': {'id': 2, 'name': 'Ashulia Plant'},
            'joining_date': '2021-03-01',
          },
          {
            'employee_id': 'EMP-2',
            'designation': null,
            'working_location': null,
          },
        ],
      });

      expect(details.description, 'Builds');
      expect(details.employeeCount, 2);
      final first = details.employees.first;
      expect(first.designationTitle, 'Engineer');
      expect(first.workingLocationName, 'Ashulia Plant');
      expect(first.joiningDate, DateTime(2021, 3, 1));
      expect(details.employees.last.designationTitle, '');
      expect(details.employees.last.joiningDate, isNull);
    });

    test('counts the employees itself when the count is missing', () {
      final details = CompanyDepartmentDetailModel.fromJson({
        'id': 3,
        'name': 'X',
        'company': 1,
        'employees': [
          {'employee_id': 'A'},
          {'employee_id': 'B'},
        ],
      });

      expect(details.employeeCount, 2);
    });

    test('an absent employee list is empty', () {
      final details = CompanyDepartmentDetailModel.fromJson({
        'id': 3,
        'name': 'X',
        'company': 1,
      });

      expect(details.employees, isEmpty);
      expect(details.employeeCount, 0);
    });
  });

  group('DepartmentEmployee', () {
    test('displayName prefers the name, then the parts, then the code', () {
      expect(
        const DepartmentEmployee(
          employeeId: 'E1',
          name: 'Full Name',
        ).displayName,
        'Full Name',
      );
      expect(
        const DepartmentEmployee(
          employeeId: 'E1',
          firstName: 'First',
          lastName: 'Last',
        ).displayName,
        'First Last',
      );
      expect(const DepartmentEmployee(employeeId: 'E1').displayName, 'E1');
    });

    test('the search matches code, name, designation and location', () {
      const employee = DepartmentEmployee(
        employeeId: 'EMP-007',
        name: 'Rahim Uddin',
        designationTitle: 'Site Engineer',
        workingLocationName: 'Ashulia Plant',
      );

      expect(employee.matches(''), isTrue);
      expect(employee.matches('emp-007'), isTrue);
      expect(employee.matches('rahim'), isTrue);
      expect(employee.matches('ENGINEER'), isTrue);
      expect(employee.matches('ashulia'), isTrue);
      expect(employee.matches('finance'), isFalse);
    });
  });

  group('CompanyDepartmentFormData', () {
    const data = CompanyDepartmentFormData(
      companyId: 4,
      name: 'Sales',
      departmentIdPrefix: '12',
      locationId: 9,
      parentDepartmentId: null,
      departmentTypeIds: [1, 2],
      description: 'Revenue',
    );

    test('create sends every field, an empty parent as null', () {
      expect(data.toJson(), {
        'company': 4,
        'name': 'Sales',
        'department_id_prefix': '12',
        'location': 9,
        'parent_department': null,
        'department_type': [1, 2],
        'description': 'Revenue',
      });
    });

    test('update leaves the company out but still clears what was emptied', () {
      final json = data.toJson(forUpdate: true);

      expect(json.containsKey('company'), isFalse);
      expect(json['parent_department'], isNull);
      expect(json.containsKey('parent_department'), isTrue);
      expect(json['department_type'], [1, 2]);
    });
  });

  group('DepartmentEmployeeActionResult', () {
    test('an assignment reads its count and the skipped employees', () {
      final result = DepartmentEmployeeActionResult.fromJson({
        'message': 'Successfully assigned 1 employee(s).',
        'total_requested': 2,
        'successfully_updated': 1,
        'skipped_employees': [
          {'employee_id': 'EMP-2', 'name': 'Karim', 'reason': 'Other company'},
        ],
      }, succeededKey: 'successfully_updated');

      expect(result.succeeded, 1);
      expect(result.totalRequested, 2);
      expect(result.hasSkipped, isTrue);
      expect(result.skipped.single.reason, 'Other company');
    });

    test('a removal reads its own count key', () {
      final result = DepartmentEmployeeActionResult.fromJson({
        'total_requested': 3,
        'successfully_removed': 3,
      }, succeededKey: 'successfully_removed');

      expect(result.succeeded, 3);
      expect(result.hasSkipped, isFalse);
    });
  });

  test('CompanyDepartmentHistoryByIdData reads the model name and id', () {
    final data = CompanyDepartmentHistoryByIdData.fromJson({
      'model_name': 'CompanyDepartment',
      'record_id': 5,
    });

    expect(data.modelName, 'CompanyDepartment');
    expect(data.recordId, '5');
  });
}
