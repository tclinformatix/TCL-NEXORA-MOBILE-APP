import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/employee/employee_bulk_models.dart';
import 'package:nexora/models/employee/employee_pay_item_models.dart';

import '../helpers/employee_pay_item_fixtures.dart';

void main() {
  const benefit = EmployeePayItemKind.benefit;
  const deduction = EmployeePayItemKind.deduction;

  group('EmployeePayItem', () {
    test('a benefit row carries its tax status and no category', () {
      final item = EmployeePayItem.fromJson(
        payItemJson(
          benefit,
          id: 4,
          isTaxable: false,
          calculationType: 'PERCENTAGE',
        ),
        benefit,
      );

      expect(item.id, 4);
      expect(item.employeeId, 'EMP-001');
      expect(item.displayName, 'Jane Doe');
      expect(item.typeId, 3);
      expect(item.typeLabel, 'House Rent (HR)');
      expect(item.calculationType, 'PERCENTAGE');
      expect(item.amount, 5000);
      expect(item.isTaxable, isFalse);
      expect(item.category, isNull);
      expect(item.maxAmount, isNull);
      expect(item.effectiveFrom, DateTime(2026, 1, 1));
      expect(item.effectiveTo, isNull);
    });

    test('a deduction row carries its category and cap, and no tax status', () {
      final item = EmployeePayItem.fromJson(
        payItemJson(deduction, id: 4, maxAmount: '9000.00'),
        deduction,
      );

      expect(item.category, 'STATUTORY');
      expect(item.maxAmount, 9000);
      expect(item.isTaxable, isNull);
      // The keys are the deduction's own.
      expect(item.typeName, 'House Rent');
    });

    test('reads the keys of the kind it is told', () {
      // A benefit response does not carry deduction keys, so asking for the
      // other kind finds no type.
      final json = payItemJson(benefit, id: 4);
      final item = EmployeePayItem.fromJson(json, deduction);

      expect(item.typeId, 0);
      expect(item.typeName, '');
    });

    test('is tolerant of ids that arrive as text and of missing names', () {
      final json = payItemJson(benefit, id: 1)
        ..['id'] = '12'
        ..['employee_full_name'] = ''
        ..['amount'] = null;
      final item = EmployeePayItem.fromJson(json, benefit);

      expect(item.id, 12);
      expect(item.displayName, 'EMP-001');
      expect(item.amount, isNull);
    });
  });

  group('EmployeePayItemDetail', () {
    test('parses a benefit with its employee and type cards', () {
      final detail = EmployeePayItemDetail.fromJson(
        payItemDetailJson(benefit, id: 8, remarks: 'Housing'),
        benefit,
      );

      expect(detail.id, 8);
      expect(detail.employeeName, 'Jane Doe');
      expect(detail.employee?.department, 'Finance');
      expect(detail.type?.name, 'House Rent');
      expect(detail.type?.code, 'HR');
      expect(detail.type?.defaultAmount, 4000);
      expect(detail.type?.isTaxable, isTrue);
      expect(detail.type?.isMandatory, isTrue);
      expect(detail.type?.category, isNull);
      expect(detail.title, 'Jane Doe - House Rent');
      expect(detail.remarks, 'Housing');
      expect(detail.createdAt, isNotNull);
    });

    test('parses a deduction with its category and both caps', () {
      final detail = EmployeePayItemDetail.fromJson(
        payItemDetailJson(
          deduction,
          id: 8,
          maxAmount: '7000.00',
          overrideMaxAmount: '7000.00',
        ),
        deduction,
      );

      expect(detail.type?.category, 'STATUTORY');
      expect(detail.type?.maxAmount, 9000);
      expect(detail.maxAmount, 7000);
      expect(detail.hasOverrideMax, isTrue);
    });

    test('an amount of zero is no override', () {
      final detail = EmployeePayItemDetail.fromJson(
        payItemDetailJson(benefit, id: 8, overrideAmount: '0.00'),
        benefit,
      );
      final own = EmployeePayItemDetail.fromJson(
        payItemDetailJson(benefit, id: 8, overrideAmount: '5000.00'),
        benefit,
      );

      expect(detail.hasOverrideAmount, isFalse);
      expect(own.hasOverrideAmount, isTrue);
      expect(detail.hasOverrideMax, isFalse);
    });

    test('a response without its cards still has a title', () {
      final detail = EmployeePayItemDetail.fromJson({
        'id': 1,
        'employee': 'EMP-009',
        'effective_from': '2026-01-01',
        'is_active': true,
      }, benefit);

      expect(detail.employee, isNull);
      expect(detail.type, isNull);
      expect(detail.title, 'EMP-009');
    });
  });

  group('EmployeePayItemUtilsResponse', () {
    test('reads the companies and each paged list only when it is there', () {
      final response = EmployeePayItemUtilsResponse.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions'},
        ],
        'allowance_type': {
          'count': 2,
          'next': 'https://x/?allowance_type_page=2&company_id=7',
          'results': typeRows(benefit),
        },
      }, benefit);

      expect(response.companies.single.id, 7);
      expect(response.employees, isNull);
      expect(response.types!.results.map((t) => t.label), [
        'House Rent (HR)',
        'Medical (MED)',
      ]);
      expect(response.types!.hasMore, isTrue);
      expect(response.types!.nextPageQueryParams?['allowance_type_page'], '2');
    });

    test('a deduction list is under its own key', () {
      final response = EmployeePayItemUtilsResponse.fromJson({
        'deduction_type': {
          'count': 1,
          'next': null,
          'results': typeRows(deduction),
        },
      }, deduction);

      expect(response.types!.results.first.name, 'House Rent');
      expect(response.types!.hasMore, isFalse);
    });
  });

  group('EmployeeBulkFormat', () {
    test('each format has its own route segment and permission', () {
      expect(EmployeeBulkFormat.xlsx.segment, 'excel');
      expect(EmployeeBulkFormat.csv.segment, 'csv');
      expect(EmployeeBulkFormat.json.segment, 'json');
      expect(EmployeeBulkFormat.values.map((f) => f.permissionAction), [
        'bulk-upload-excel',
        'bulk-upload-csv',
        'bulk-upload-json',
      ]);
    });

    test('the CSV template is a zip but a plain csv uploads too', () {
      expect(EmployeeBulkFormat.csv.templateExtension, 'zip');
      expect(EmployeeBulkFormat.csv.uploadExtensions, ['csv', 'zip']);
      expect(EmployeeBulkFormat.xlsx.uploadExtensions, contains('xlsm'));
    });
  });
}
