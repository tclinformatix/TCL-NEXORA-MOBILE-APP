import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/manual_tax_models.dart';
import 'package:nexora/models/payroll/tax_bracket_models.dart';
import 'package:nexora/models/payroll/tax_common_models.dart';
import 'package:nexora/models/payroll/tax_summary_models.dart';

import '../helpers/tax_management_fixtures.dart';

void main() {
  group('common parsing', () {
    test('ids and money accept numbers or numeric strings', () {
      expect(taxAsInt('12'), 12);
      expect(taxAsInt(12), 12);
      expect(taxAsInt('x', 5), 5);
      expect(taxAsDouble('40000.50'), 40000.5);
      expect(taxAsDouble(3), 3.0);
      expect(taxAsDouble(null, 1.5), 1.5);
      expect(taxAsDoubleOrNull(null), isNull);
      expect(taxAsDoubleOrNull('7.25'), 7.25);
    });

    test('scope options read the label each picker shows', () {
      expect(
        TaxScopeOption.location({
          'id': 1,
          'name': 'Dhaka',
          'location_code': 'L1',
        }).label,
        'L1 - Dhaka',
      );
      expect(
        TaxScopeOption.location({'id': 1, 'name': 'Dhaka'}).label,
        'Dhaka',
      );
      expect(
        TaxScopeOption.department({
          'id': 2,
          'name': 'Store',
          'location__name': 'Dhaka',
        }).label,
        'Store — Dhaka',
      );
      expect(
        TaxScopeOption.designation({
          'id': 3,
          'title': 'Engineer',
          'designation_code': 'D1',
        }).label,
        'D1 - Engineer',
      );
    });

    test('companies come from the utils body', () {
      final utils = TaxCompaniesUtils.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir', 'short_name': 'TCL'},
        ],
      });
      expect(utils.companies.single.name, 'Tanvir');
      expect(TaxCompaniesUtils.fromJson({}).companies, isEmpty);
    });
  });

  group('TaxBracketModel', () {
    test('reads the serializer, money as strings', () {
      final bracket = TaxBracketModel.fromJson(
        taxBracketJson(id: 4, rate: '12.50'),
      );

      expect(bracket.id, 4);
      expect(bracket.companyId, 7);
      expect(bracket.maxAmount, 350000);
      expect(bracket.taxRate, 12.5);
      expect(bracket.effectiveFrom, DateTime(2026, 7, 1));
      expect(bracket.effectiveTo, isNull);
      expect(bracket.isTopBracket, isFalse);
    });

    test('the top bracket has no maximum', () {
      final bracket = TaxBracketModel.fromJson(
        taxBracketJson(id: 4, max: null),
      );
      expect(bracket.maxAmount, isNull);
      expect(bracket.isTopBracket, isTrue);
    });

    test('names a gender the web never offers', () {
      expect(taxBracket(id: 1, gender: 'female').genderLabel, 'Female');
      expect(
        taxBracket(id: 1, gender: 'prefer_not_to_say').genderLabel,
        'Prefer Not To Say',
      );
      expect(taxBracket(id: 1, gender: '').genderLabel, '—');
    });

    test('a list answer carries its paging', () {
      final list = TaxBracketListResponse.fromJson({
        'count': 41,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [taxBracketJson(id: 1), 'junk'],
      });
      expect(list.count, 41);
      expect(list.totalPages, 3);
      expect(list.currentPage, 2);
      expect(list.results, hasLength(1));
    });
  });

  group('ManualTaxModel', () {
    test('the employee is the code the API uses as the id', () {
      final record = ManualTaxModel.fromJson(manualTaxJson(id: 9));
      expect(record.employeeId, 'EMP-001');
      expect(record.employeeName, 'Aminul Islam');
      expect(record.amount, 12000);
    });

    test('an employee option joins the name parts', () {
      final option = ManualTaxEmployeeOption.fromJson({
        'employee_id': 'EMP-9',
        'employee_first_name': 'Rina',
        'employee_middle_name': null,
        'employee_last_name': 'Akter',
      });
      expect(option.label, 'EMP-9 - Rina Akter');
      expect(
        const ManualTaxEmployeeOption(employeeId: 'E', name: '').label,
        'E',
      );
    });

    test('an options answer holds only the lists that were asked for', () {
      final response = ManualTaxOptionsResponse.fromJson({
        'locations': {
          'count': 1,
          'next': null,
          'results': [
            {'id': 1, 'name': 'Dhaka'},
          ],
        },
      });
      expect(response.locations!.results.single.label, 'Dhaka');
      expect(response.departments, isNull);
      expect(response.employees, isNull);
    });
  });

  group('Tax summary', () {
    test('a payroll run row', () {
      final run = TaxPayrollRunModel.fromJson(taxRunJson(id: 2));
      expect(run.runName, 'October 2026 Payroll');
      expect(run.totalEmployees, 12);
      expect(run.totalNetPay, 540000);
      expect(run.fiscalStartYear, DateTime(2026, 7, 1));
      expect(run.statusDisplay, 'Approved');
    });

    test('a run summary', () {
      final summary = TaxPayrollRunSummary.fromJson(runSummaryJson());
      expect(summary.run.runName, 'October 2026 Payroll');
      expect(summary.run.company, 'Tanvir Constructions');
      expect(summary.totalTaxDeducted, 23500.5);
      expect(summary.employeesCount, 12);
    });

    test('employees with tax keep each tax type', () {
      final data = TaxEmployeesWithTax.fromJson(employeesWithTaxJson());
      expect(data.totalEmployees, 2);
      expect(data.totalTaxDeducted, 3500);
      expect(data.employees.last.breakdown, {
        'Progressive Tax': 1000.0,
        'Manual Tax': 500.0,
      });
    });

    test('the fiscal summary reads the (single-run) list as sent', () {
      final summary = TaxFiscalYearSummary.fromJson(fiscalSummaryJson(runs: 3));
      expect(summary.startDate, DateTime(2026, 7, 1));
      expect(summary.runsCount, 3);
      expect(summary.runs, hasLength(1));
      expect(summary.totalTaxDeducted, 70500);
    });

    test('an empty fiscal summary is all zero', () {
      final summary = TaxFiscalYearSummary.empty();
      expect(summary.runsCount, 0);
      expect(summary.totalTaxDeducted, 0);
      expect(summary.runs, isEmpty);
    });

    test('an employee\'s calculation', () {
      final details = TaxEmployeeDetails.fromJson(employeeDetailsJson());
      expect(details.employeeId, 'EMP-001');
      expect(details.netSalary, 60000);
      expect(details.totalTaxDeducted, 2000);
      expect(details.lines, hasLength(2));
      expect(details.lines.first.formula, isNull);
      expect(details.lines.last.isProgressiveTax, isTrue);
      expect(details.lines.last.formula, contains('5%'));
    });

    test('a body with nothing in it still parses', () {
      final details = TaxEmployeeDetails.fromJson({});
      expect(details.lines, isEmpty);
      expect(details.employeeName, '');
    });
  });

  group('parseTaxBracketBreakdown', () {
    test('reads the Python repr the backend stores', () {
      final rows = parseTaxBracketBreakdown(progressiveDescription)!;

      expect(rows, hasLength(2));
      expect(rows.first.bracketName, 'First 350k');
      expect(rows.first.maxAmount, 350000);
      expect(rows.first.taxRate, 0);
      expect(rows.last.maxAmount, isNull);
      expect(rows.last.taxRate, 5);
      expect(rows.last.taxableAmount, 40000);
      expect(rows.last.taxAmount, 2000);
    });

    test('answers null when there is no table to read', () {
      expect(parseTaxBracketBreakdown('Calculated Total Tax'), isNull);
      expect(parseTaxBracketBreakdown('Total breakdown :'), isNull);
      expect(parseTaxBracketBreakdown('Total breakdown : []'), isNull);
    });

    test('and null, not a crash, for a name that breaks the quoting', () {
      expect(
        parseTaxBracketBreakdown(
          "Total breakdown : [{'bracket_name': 'Men's slab'}]",
        ),
        isNull,
      );
    });
  });
}
