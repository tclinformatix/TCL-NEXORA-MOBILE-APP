import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salary/salary_allowance_type_models.dart';
import 'package:nexora/models/salary/salary_deduction_type_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';

import '../helpers/salary_type_fixtures.dart';

void main() {
  group('SalaryTypeUtilsResponse', () {
    test('reads the {VALUE: label} maps Django sends for choices', () {
      final utils = deductionUtils();

      expect(utils.companies.map((c) => c.id), [7, 8]);
      expect(utils.calculationTypes.map((c) => c.value), [
        'FIXED',
        'PERCENTAGE',
      ]);
      expect(utils.calculationTypes.last.label, 'Percentage of Gross Salary');
      expect(utils.categories.first.value, 'TAX');
      expect(utils.categories.map((c) => c.value), hasLength(7));
    });

    test('also accepts a list of {value, label} maps', () {
      final choices = parseSalaryTypeChoices([
        {'value': 'FIXED', 'label': 'Fixed Amount'},
        {'id': 'PERCENTAGE', 'name': 'Percentage'},
      ]);

      expect(choices.map((c) => c.value), ['FIXED', 'PERCENTAGE']);
      expect(choices.map((c) => c.label), ['Fixed Amount', 'Percentage']);
    });

    test('a response without choices parses to empty lists', () {
      final utils = SalaryTypeUtilsResponse.fromJson(const {});

      expect(utils.companies, isEmpty);
      expect(utils.calculationTypes, isEmpty);
      expect(utils.categories, isEmpty);
    });

    test('a choice label falls back to its value', () {
      final choices = [const SalaryTypeChoice('FIXED', 'Fixed Amount')];

      expect(salaryTypeChoiceLabel(choices, 'FIXED'), 'Fixed Amount');
      expect(salaryTypeChoiceLabel(choices, 'OTHER'), 'OTHER');
    });
  });

  group('SalaryTypeCompanyModel', () {
    test('labels with the short name when there is one', () {
      expect(
        const SalaryTypeCompanyModel(
          id: 1,
          name: 'Tanvir',
          shortName: 'TCL',
        ).label,
        'Tanvir (TCL)',
      );
      expect(
        const SalaryTypeCompanyModel(id: 1, name: 'Tanvir').label,
        'Tanvir',
      );
    });
  });

  group('SalaryAllowanceTypeModel', () {
    test('reads a list row, money as a string', () {
      final type = SalaryAllowanceTypeModel.fromJson(
        allowanceTypeJson(id: 4, amount: '1500.50', calculationType: 'FIXED'),
      );

      expect(type.id, 4);
      expect(type.allowanceName, 'House Rent');
      expect(type.allowanceCode, 'ALLOWANCE-HR');
      expect(type.defaultAmount, 1500.5);
      expect(type.isPercentage, isFalse);
      expect(type.calculationTypeDisplay, 'Fixed Amount');
      expect(type.isTaxable, isTrue);
      expect(type.isMandatory, isFalse);
      expect(type.isActive, isTrue);
    });

    test('a sparse row still parses, with nothing invented', () {
      final type = SalaryAllowanceTypeModel.fromJson(const {'id': '9'});

      expect(type.id, 9);
      expect(type.allowanceName, '');
      expect(type.defaultAmount, 0);
      expect(type.isActive, isFalse);
    });

    test('the detail adds the company, description and dates', () {
      final detail = SalaryAllowanceTypeDetailModel.fromJson(
        allowanceTypeDetailJson(id: 4),
      );

      expect(detail.company?.name, 'Tanvir Constructions');
      expect(detail.company?.shortName, 'TCL');
      expect(detail.description, 'Housing support.');
      expect(detail.isPercentage, isTrue);
      expect(detail.createdAt, isNotNull);
      expect(detail.updatedAt, isNotNull);
    });

    test('an empty company_details map is no company', () {
      final detail = SalaryAllowanceTypeDetailModel.fromJson(
        allowanceTypeDetailJson(id: 4, company: const {}),
      );

      expect(detail.company, isNull);
    });

    test('a list response carries its paging', () {
      final response = SalaryAllowanceTypesListResponseModel.fromJson({
        'count': 41,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [allowanceTypeJson(id: 1), allowanceTypeJson(id: 2)],
      });

      expect(response.count, 41);
      expect(response.totalPages, 3);
      expect(response.currentPage, 2);
      expect(response.results.map((t) => t.id), [1, 2]);
    });
  });

  group('SalaryDeductionTypeModel', () {
    test('reads a list row with its cap', () {
      final type = SalaryDeductionTypeModel.fromJson(
        deductionTypeJson(id: 4, maxAmount: '8000.00'),
      );

      expect(type.deductionName, 'Provident Fund');
      expect(type.category, 'STATUTORY');
      expect(type.categoryDisplay, 'Statutory Deduction');
      expect(type.defaultAmount, 10);
      expect(type.maxDeductionAmount, 8000);
      expect(type.isPercentage, isTrue);
      expect(type.isMandatory, isTrue);
    });

    test('no cap stays null rather than becoming zero', () {
      final type = SalaryDeductionTypeModel.fromJson(deductionTypeJson(id: 4));

      expect(type.maxDeductionAmount, isNull);
    });

    test('a sparse row defaults the category to Other', () {
      final type = SalaryDeductionTypeModel.fromJson(const {});

      expect(type.category, 'OTHER');
      expect(type.calculationType, 'FIXED');
      expect(type.maxDeductionAmount, isNull);
    });

    test('the detail adds the company, description and dates', () {
      final detail = SalaryDeductionTypeDetailModel.fromJson(
        deductionTypeDetailJson(id: 4),
      );

      expect(detail.company?.id, 7);
      expect(detail.maxDeductionAmount, 8000);
      expect(detail.description, 'Retirement savings.');
      expect(detail.createdAt, isNotNull);
    });
  });
}
