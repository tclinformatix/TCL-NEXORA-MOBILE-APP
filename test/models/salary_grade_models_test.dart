import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salary/salary_grade_models.dart';

import '../helpers/salary_grade_fixtures.dart';

void main() {
  group('SalaryGradeModel', () {
    test('reads the string Decimals the serializer sends', () {
      final grade = SalaryGradeModel.fromJson(
        salaryGradeJson(
          id: 4,
          name: 'Senior Level',
          code: 'GRADE-SEN',
          min: '40000.50',
          max: '60000.00',
          description: 'Mid-career engineers.',
        ),
      );

      expect(grade.id, 4);
      expect(grade.gradeName, 'Senior Level');
      expect(grade.gradeCode, 'GRADE-SEN');
      expect(grade.minSalary, 40000.5);
      expect(grade.maxSalary, 60000);
      expect(grade.description, 'Mid-career engineers.');
      expect(grade.isActive, isTrue);
      expect(grade.company?.id, 7);
      expect(grade.company?.name, 'Tanvir Constructions');
      expect(grade.company?.shortName, 'TCL');
      expect(grade.createdAt, isNotNull);
      expect(grade.updatedAt, isNotNull);
    });

    test('accepts plain numbers and numeric strings for ids and money', () {
      final grade = SalaryGradeModel.fromJson({
        'id': '9',
        'grade_name': 'A',
        'grade_code': 'A-1',
        'min_salary': 100,
        'max_salary': 250.75,
        'is_active': false,
      });

      expect(grade.id, 9);
      expect(grade.minSalary, 100);
      expect(grade.maxSalary, 250.75);
      expect(grade.isActive, isFalse);
    });

    test('a sparse row still parses, with nothing invented', () {
      final grade = SalaryGradeModel.fromJson(const {});

      expect(grade.id, 0);
      expect(grade.gradeName, '');
      expect(grade.gradeCode, '');
      expect(grade.minSalary, 0);
      expect(grade.description, '');
      expect(grade.isActive, isFalse);
      expect(grade.company, isNull);
      expect(grade.createdAt, isNull);
      expect(grade.updatedAt, isNull);
    });
  });

  group('SalaryGradesListResponseModel', () {
    test('reads the pagination envelope and its rows', () {
      final response = SalaryGradesListResponseModel.fromJson({
        'count': 45,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'next': 'https://example.test/?page=3',
        'previous': 'https://example.test/?page=1',
        'results': [
          salaryGradeJson(id: 1),
          salaryGradeJson(id: 2),
          'not a row',
        ],
      });

      expect(response.count, 45);
      expect(response.totalPages, 3);
      expect(response.currentPage, 2);
      expect(response.pageSize, 20);
      expect(response.results.map((g) => g.id), [1, 2]);
    });

    test('an empty response is one empty page', () {
      final response = SalaryGradesListResponseModel.fromJson(const {});

      expect(response.results, isEmpty);
      expect(response.totalPages, 1);
      expect(response.currentPage, 1);
    });
  });

  group('SalaryGradesUtilsResponse', () {
    test('lists the companies', () {
      final utils = SalaryGradesUtilsResponse.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
          {'id': 8, 'name': 'Tanvir Textiles'},
        ],
      });

      expect(utils.companies.map((c) => c.name), [
        'Tanvir Constructions',
        'Tanvir Textiles',
      ]);
      expect(utils.companies.last.shortName, isNull);
    });

    test('no companies key is no companies', () {
      expect(SalaryGradesUtilsResponse.fromJson(const {}).companies, isEmpty);
    });
  });

  test('SalaryGradeHistoryByIdData reads the model name and record id', () {
    final data = SalaryGradeHistoryByIdData.fromJson({
      'model_name': 'SalaryGrade',
      'record_id': 12,
    });

    expect(data.modelName, 'SalaryGrade');
    expect(data.recordId, '12');
  });
}
