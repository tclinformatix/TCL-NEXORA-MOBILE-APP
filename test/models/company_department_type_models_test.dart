import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_department_type_models.dart';

void main() {
  group('DepartmentTypeUtilsResponse', () {
    test('reads the companies and drops a row without an id', () {
      final utils = DepartmentTypeUtilsResponse.fromJson({
        'companies': [
          {'id': 1, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
          {'id': '2', 'name': 'Apex Textiles'},
          {'name': 'No id'},
        ],
      });

      expect(utils.companies.map((c) => c.id), [1, 2]);
      expect(utils.companies.first.shortName, 'TCL');
    });

    test('an absent or malformed list is empty', () {
      expect(DepartmentTypeUtilsResponse.fromJson({}).companies, isEmpty);
      expect(
        DepartmentTypeUtilsResponse.fromJson({'companies': 'nope'}).companies,
        isEmpty,
      );
    });
  });

  group('DepartmentTypeModel', () {
    test('reads a list row', () {
      final model = DepartmentTypeModel.fromJson({
        'id': 7,
        'company': 1,
        'company_name': 'Tanvir Constructions',
        'department_type': 'Engineering',
        'description': 'Builds things',
        'created_at': '2025-03-14T10:30:00Z',
        'updated_at': '2025-03-15T10:30:00Z',
      });

      expect(model.id, 7);
      expect(model.companyId, 1);
      expect(model.companyName, 'Tanvir Constructions');
      expect(model.departmentType, 'Engineering');
      expect(model.description, 'Builds things');
      expect(model.createdAt, isNotNull);
      expect(model.updatedAt, isNotNull);
    });

    test('is defensive about missing and mistyped fields', () {
      final model = DepartmentTypeModel.fromJson({
        'id': '12',
        'company': '3',
        'department_type': null,
      });

      expect(model.id, 12);
      expect(model.companyId, 3);
      expect(model.departmentType, '');
      expect(model.description, '');
      expect(model.createdAt, isNull);
    });
  });

  group('DepartmentTypeListResponseModel', () {
    test('reads the paging fields and the rows', () {
      final response = DepartmentTypeListResponseModel.fromJson({
        'count': 41,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [
          {'id': 1, 'department_type': 'A'},
          'junk',
          {'id': 2, 'department_type': 'B'},
        ],
      });

      expect(response.count, 41);
      expect(response.totalPages, 3);
      expect(response.currentPage, 2);
      expect(response.results.map((t) => t.departmentType), ['A', 'B']);
    });

    test('defaults to one page of nothing', () {
      final response = DepartmentTypeListResponseModel.fromJson({});

      expect(response.totalPages, 1);
      expect(response.currentPage, 1);
      expect(response.results, isEmpty);
    });
  });

  group('DepartmentTypeFormData', () {
    const data = DepartmentTypeFormData(
      companyId: 4,
      departmentType: 'Sales',
      description: 'Revenue',
    );

    test('create sends the company, the type and the description', () {
      expect(data.toJson(), {
        'company': 4,
        'department_type': 'Sales',
        'description': 'Revenue',
      });
    });

    test('update leaves the company out', () {
      expect(data.toJson(forUpdate: true), {
        'department_type': 'Sales',
        'description': 'Revenue',
      });
    });
  });

  test('DepartmentTypeHistoryByIdData reads the model name and id', () {
    final data = DepartmentTypeHistoryByIdData.fromJson({
      'model_name': 'DepartmentType',
      'record_id': 5,
    });

    expect(data.modelName, 'DepartmentType');
    expect(data.recordId, '5');
  });
}
