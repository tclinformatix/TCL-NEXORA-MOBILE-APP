import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/employee/employee_salary_structure_models.dart';

import '../helpers/employee_salary_structure_fixtures.dart';

void main() {
  group('EmployeeSalaryStructureModel', () {
    test('reads a base salary assignment', () {
      final item = assignment(id: 4);

      expect(item.id, 4);
      expect(item.employeeId, 'EMP-001');
      expect(item.displayName, 'Jane Doe');
      expect(item.structureId, 3);
      expect(item.structureName, 'Standard Staff');
      expect(item.companyName, 'Tanvir Constructions');
      expect(item.isHourly, isFalse);
      expect(item.amount, 30000);
      expect(item.effectiveFrom, DateTime(2026, 1, 1));
      expect(item.effectiveTo, isNull);
      expect(item.isActive, isTrue);
    });

    test('an hourly assignment is paid by its rate', () {
      final item = assignment(
        id: 5,
        salaryType: 'HOURLY_RATE',
        baseSalary: null,
        hourlyRate: '250.00',
      );

      expect(item.isHourly, isTrue);
      expect(item.amount, 250);
    });

    test('falls back to the code when the name is missing', () {
      final item = EmployeeSalaryStructureModel.fromJson(
        assignmentJson(id: 6, employeeName: ''),
      );

      expect(item.displayName, 'EMP-001');
    });

    test('reads the employee from `employee` when there is no code', () {
      final json = assignmentJson(id: 7)..remove('employee_code');

      expect(EmployeeSalaryStructureModel.fromJson(json).employeeId, 'EMP-001');
    });

    test('tolerates numbers and flags that arrive as text', () {
      final item = EmployeeSalaryStructureModel.fromJson({
        ...assignmentJson(id: 8),
        'id': '8',
        'salary_structure': '3',
        'is_active': 'true',
      });

      expect(item.id, 8);
      expect(item.structureId, 3);
      expect(item.isActive, isTrue);
    });
  });

  group('EmployeeSalaryStructureDetailModel', () {
    test('reads the employee, the structure and the dates', () {
      final details = EmployeeSalaryStructureDetailModel.fromJson(
        assignmentDetailJson(id: 9, remarks: 'Promoted'),
      );

      expect(details.id, 9);
      expect(details.employeeName, 'Jane Doe');
      expect(details.employee?.department, 'Finance');
      expect(details.employee?.designation, 'Accountant');
      expect(details.structureName, 'Standard Staff');
      expect(details.structure?.salaryGradeName, 'Grade B');
      expect(details.structure?.amount, 30000);
      expect(details.title, 'Jane Doe - Standard Staff');
      expect(details.remarks, 'Promoted');
      expect(details.effectiveFrom, DateTime(2026, 1, 1));
      expect(details.createdAt, isNotNull);
    });

    test('a custom base salary is the pay and is flagged', () {
      final details = EmployeeSalaryStructureDetailModel.fromJson(
        assignmentDetailJson(id: 9, customBaseSalary: '35000.00'),
      );

      expect(details.hasCustomBaseSalary, isTrue);
      expect(details.hasCustomHourlyRate, isFalse);
      expect(details.hasCustomPay, isTrue);
      expect(details.amount, 35000);
    });

    test('a zero override is not an override', () {
      final details = EmployeeSalaryStructureDetailModel.fromJson(
        assignmentDetailJson(
          id: 9,
          customBaseSalary: '0.00',
          customHourlyRate: '0.00',
        ),
      );

      expect(details.hasCustomPay, isFalse);
    });

    test('empty embedded objects leave the id and a numbered name', () {
      final details = EmployeeSalaryStructureDetailModel.fromJson({
        ...assignmentDetailJson(id: 9),
        'employee_details': <String, dynamic>{},
        'salary_structure_details': <String, dynamic>{},
      });

      expect(details.employee, isNull);
      expect(details.structure, isNull);
      expect(details.employeeName, 'EMP-001');
      expect(details.structureName, 'Structure #3');
    });

    test('reads the breakdown lines and totals', () {
      final breakdown = EmployeeSalaryStructureDetailModel.fromJson(
        assignmentDetailJson(id: 9),
      ).breakdown!;

      expect(breakdown.calculationDate, DateTime(2026, 10, 28));
      expect(breakdown.monthlySalary, 30000);
      expect(breakdown.allowances.map((l) => l.label), [
        'House Rent (HR)',
        'Medical (MED)',
      ]);
      expect(breakdown.allowances.first.isPercentage, isTrue);
      expect(breakdown.allowances.first.isEmployeeSpecific, isFalse);
      expect(breakdown.allowances.last.isEmployeeSpecific, isTrue);
      expect(breakdown.allowances.last.isOverridden, isTrue);
      expect(breakdown.deductions.single.amount, 3000);
      expect(breakdown.totals.grossSalary, 43500);
      expect(breakdown.totals.netSalary, 40500);
      expect(breakdown.isEmpty, isFalse);
    });

    test('a response without a breakdown has none', () {
      final details = EmployeeSalaryStructureDetailModel.fromJson(
        assignmentDetailJson(id: 9, withBreakdown: false),
      );

      expect(details.breakdown, isNull);
    });
  });

  group('EmployeeSalaryStructureUtilsResponse', () {
    test('reads the companies of the static call', () {
      final utils = employeeSalaryStructureStaticUtils();

      expect(utils.companies.map((c) => c.id), [7, 8]);
      expect(utils.employees, isNull);
      expect(utils.structures, isNull);
    });

    test('reads the paged employee and structure lists', () {
      final utils = EmployeeSalaryStructureUtilsResponse.fromJson({
        'employees': {
          'count': 25,
          'next':
              'https://x/utils/?company_id=7&employee=true&employees_page=2',
          'results': [
            {
              'employee_id': 'EMP-001',
              'employee_first_name': 'Jane',
              'employee_middle_name': '',
              'employee_last_name': 'Doe',
              'employee_department__name': 'Finance',
              'employee_designation__title': 'Accountant',
            },
          ],
        },
        'salary_structure': {
          'count': 1,
          'next': null,
          'results': [
            {
              'id': 3,
              'structure_name': 'Standard Staff',
              'base_salary': '30000.00',
              'hourly_rate': null,
            },
          ],
        },
      });

      expect(utils.employees!.results.single.label, 'EMP-001 - Jane Doe');
      expect(utils.employees!.hasMore, isTrue);
      expect(utils.employees!.nextPageQueryParams?['employees_page'], '2');
      expect(utils.structures!.results.single.id, 3);
      expect(utils.structures!.hasMore, isFalse);
    });
  });
}
