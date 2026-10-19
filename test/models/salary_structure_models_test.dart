import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salary/salary_structure_models.dart';

import '../helpers/salary_structure_fixtures.dart';

void main() {
  group('list row', () {
    test('reads a base-salary structure', () {
      final s = structure(id: 3);

      expect(s.structureName, 'Site Supervisor');
      expect(s.salaryGradeId, 21);
      expect(s.salaryGradeName, 'Senior');
      expect(s.baseSalary, 40000);
      expect(s.hourlyRate, isNull);
      expect(s.isHourly, isFalse);
      expect(s.amount, 40000);
      expect(s.allowancesCount, 2);
      expect(s.deductionsCount, 1);
      expect(s.employeesCount, 3);
    });

    test('an hourly structure pays its rate', () {
      final s = structure(id: 2, baseSalary: null, hourlyRate: '150.00');

      expect(s.salaryType, 'HOURLY_RATE');
      expect(s.isHourly, isTrue);
      expect(s.amount, 150);
    });

    test('the web\'s HOURLY spelling reads as hourly too', () {
      expect(isHourlySalaryType('HOURLY'), isTrue);
      expect(isHourlySalaryType('HOURLY_RATE'), isTrue);
      expect(isHourlySalaryType('BASE_SALARY'), isFalse);
    });

    test('a structure without a grade keeps the grade null', () {
      final s = structure(id: 1, gradeId: null, gradeName: null);

      expect(s.salaryGradeId, isNull);
      expect(s.salaryGradeName, isNull);
    });
  });

  group('detail', () {
    test('reads the company, the grade and the full component types', () {
      final d = SalaryStructureDetailModel.fromJson(structureDetailJson(id: 3));

      expect(d.company?.label, 'Tanvir Constructions (TCL)');
      expect(d.salaryGrade?.label, 'Senior (G-03)');
      expect(d.salaryGrade?.minSalary, 30000);
      expect(d.salaryGrade?.maxSalary, 80000);
      expect(d.allowances.map((a) => a.allowanceName), [
        'House Rent',
        'Medical',
      ]);
      expect(d.allowances.first.isPercentage, isTrue);
      expect(d.deductions.single.deductionCode, 'DED-TAX');
      expect(d.employeesCount, 3);
      expect(d.description, 'For site supervisors.');
      expect(d.createdAt, isNotNull);
    });

    test('an empty company or grade object is no company or grade', () {
      final json = structureDetailJson(id: 3)
        ..['company_details'] = <String, dynamic>{}
        ..['salary_grade_details'] = null;

      final d = SalaryStructureDetailModel.fromJson(json);

      expect(d.company, isNull);
      expect(d.salaryGrade, isNull);
    });

    test('an hourly detail pays its rate', () {
      final d = SalaryStructureDetailModel.fromJson(
        structureDetailJson(id: 4, baseSalary: null, hourlyRate: '180.00'),
      );

      expect(d.isHourly, isTrue);
      expect(d.amount, 180);
    });
  });

  group('utils', () {
    test('reads the choice map and the paged lists', () {
      final utils = SalaryStructureUtilsResponse.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
        ],
        'salary_type': {
          'BASE_SALARY': 'Base Salary',
          'HOURLY_RATE': 'Hourly Rate',
        },
        'salary_grade': {
          'count': 2,
          'next': 'https://x/?salary_grade_page=2',
          'results': gradeRows,
        },
        'allowance_type': {'count': 1, 'next': null, 'results': allowanceRows},
        'deduction_type': {'count': 1, 'next': null, 'results': deductionRows},
        'employees': {'count': 1, 'next': null, 'results': employeeRows},
      });

      expect(utils.companies.single.id, 7);
      expect(utils.salaryTypes.map((c) => c.value), [
        'BASE_SALARY',
        'HOURLY_RATE',
      ]);
      expect(utils.grades?.results.first.label, 'Senior (G-03)');
      expect(utils.grades?.hasMore, isTrue);
      expect(utils.allowanceTypes?.results.first.label, 'House Rent (ALW-HR)');
      expect(utils.deductionTypes?.results.first.name, 'Income Tax');
      expect(utils.employees?.results.first.employeeId, 'EMP-001');
    });

    test('a list that was not asked for stays null', () {
      final utils = SalaryStructureUtilsResponse.fromJson({
        'companies': <dynamic>[],
      });

      expect(utils.grades, isNull);
      expect(utils.allowanceTypes, isNull);
      expect(utils.deductionTypes, isNull);
      expect(utils.employees, isNull);
    });
  });

  group('assigned employees', () {
    test('reads the effective pay and the dates', () {
      final e = SalaryStructureEmployeeModel.fromJson(
        assignedEmployeeJson(id: 2, to: '2026-06-30', isActive: false),
      );

      expect(e.employeeCode, 'EMP-001');
      expect(e.displayName, 'Jane Doe');
      expect(e.amount, 40000);
      expect(e.effectiveFrom, DateTime(2026, 1, 1));
      expect(e.effectiveTo, DateTime(2026, 6, 30));
      expect(e.isActive, isFalse);
    });

    test('falls back to the code when there is no name', () {
      final e = SalaryStructureEmployeeModel.fromJson(
        assignedEmployeeJson(id: 2, name: ''),
      );

      expect(e.displayName, 'EMP-001');
    });

    test('an hourly assignment pays its rate', () {
      final e = SalaryStructureEmployeeModel.fromJson(
        assignedEmployeeJson(
          id: 3,
          salaryType: 'HOURLY_RATE',
          baseSalary: null,
          hourlyRate: '200.00',
        ),
      );

      expect(e.isHourly, isTrue);
      expect(e.amount, 200);
    });

    test('reads the assign and remove results', () {
      final assign = SalaryStructureAssignResult.fromJson({
        'message': 'Assigned 3',
        'created_count': 2,
        'updated_count': 1,
      });
      final remove = SalaryStructureRemoveResult.fromJson({
        'message': 'Removed 2',
        'removed': [
          {'employee': 'EMP-001', 'action': 'deleted'},
          {'employee': 'EMP-002', 'action': 'deleted'},
        ],
      });

      expect(assign.total, 3);
      expect(assign.updatedCount, 1);
      expect(remove.removedCount, 2);
    });
  });

  group('breakdown', () {
    test('reads the lines and the totals', () {
      final response = breakdownResponse();
      final b = response.breakdown;

      expect(response.isCustom, isFalse);
      expect(b.monthlySalary, 40000);
      expect(b.allowances.first.isPercentage, isTrue);
      expect(b.allowances.first.rate, 40);
      expect(b.allowances.first.amount, 16000);
      expect(b.deductions.single.category, 'TAX');
      expect(b.totals.totalAllowances, 17500);
      expect(b.totals.grossSalary, 57500);
      expect(b.totals.netSalary, 54625);
    });

    test('a simulated breakdown says so', () {
      expect(breakdownResponse(custom: true).isCustom, isTrue);
    });

    test('an hourly breakdown is hourly', () {
      expect(breakdownResponse(hourly: true).breakdown.isHourly, isTrue);
    });
  });

  group('validation', () {
    test('reads the verdict, errors and warnings', () {
      final v = validationResult(
        valid: false,
        errors: ['Net salary is zero.'],
        warnings: ['No deductions.'],
      );

      expect(v.isValid, isFalse);
      expect(v.errors, ['Net salary is zero.']);
      expect(v.warnings, ['No deductions.']);
    });
  });

  group('comparison', () {
    test('reads the summary and finds the structures', () {
      final c = comparisonResult();

      expect(c.usesStructureSalary, isTrue);
      expect(c.structures.map((s) => s.structureName), [
        'Site Supervisor',
        'Casual Labour',
      ]);
      expect(c.highestStructureId, 3);
      expect(c.highestNetSalary, 54625);
      expect(c.lowestStructureId, 2);
      expect(c.difference, 26125);
      expect(c.averageNetSalary, 41562.5);
    });

    test('lines a type up across structures once, by its code', () {
      final c = comparisonResult();

      // House Rent is on both, Medical on one, Mobile on the other.
      expect(c.allowanceRows.map((l) => l.code), [
        'ALW-HR',
        'ALW-MED',
        'ALW-MOB',
      ]);
      expect(c.deductionRows.map((l) => l.code), ['DED-TAX']);
    });

    test('one salary pricing them all is reported as that salary', () {
      final c = SalaryStructureComparison.fromJson({
        'base_salary_used': '50000.00',
        'comparison': <dynamic>[],
        'summary': <String, dynamic>{},
      });

      expect(c.usesStructureSalary, isFalse);
      expect(c.baseSalaryUsed, '50000.00');
    });
  });

  group('summary', () {
    test('reads the statistics and totals the employees', () {
      final s = summaryResult();

      expect(s.totalStructures, 3);
      expect(s.activeStructures, 2);
      expect(s.inactiveStructures, 1);
      expect(s.averageGrossSalary, 43000);
      expect(s.averageNetSalary, 41562.5);
      expect(s.totalEmployees, 4);
      expect(s.structures.first.netSalary, 54625);
      expect(s.structures.last.salaryGradeName, isNull);
    });
  });
}
