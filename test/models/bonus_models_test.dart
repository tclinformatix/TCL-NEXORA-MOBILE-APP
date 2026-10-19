import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salary/bonus_record_models.dart';
import 'package:nexora/models/salary/bonus_type_models.dart';
import 'package:nexora/screens/salary/utils/bonus_utils.dart';

import '../helpers/bonus_fixtures.dart';

void main() {
  group('BonusTypeModel', () {
    test('a fixed type has an amount and no percentage', () {
      final type = BonusTypeModel.fromJson(bonusTypeJson(id: 4));

      expect(type.bonusName, 'Eid Bonus');
      expect(type.bonusCode, 'BONUS-EID');
      expect(type.defaultAmount, 5000);
      expect(type.percentage, isNull);
      expect(type.isPercentage, isFalse);
      expect(type.calculationTypeDisplay, 'Fixed Amount');
    });

    test('a percentage type has a share and no amount', () {
      final type = BonusTypeModel.fromJson(
        bonusTypeJson(
          id: 4,
          calculationType: 'PERCENTAGE',
          amount: null,
          percentage: '12.50',
        ),
      );

      expect(type.defaultAmount, isNull);
      expect(type.percentage, 12.5);
      expect(type.isPercentage, isTrue);
    });

    test('a sparse row parses with nothing invented', () {
      final type = BonusTypeModel.fromJson(const {'id': '9'});

      expect(type.id, 9);
      expect(type.defaultAmount, isNull);
      expect(type.percentage, isNull);
      expect(type.isActive, isFalse);
    });

    test('the detail adds the company and an empty one is no company', () {
      final detail = BonusTypeDetailModel.fromJson(bonusTypeDetailJson(id: 4));
      expect(detail.company?.name, 'Tanvir Constructions');
      expect(detail.description, 'Festival bonus.');
      expect(detail.createdAt, isNotNull);

      final none = BonusTypeDetailModel.fromJson({
        ...bonusTypeDetailJson(id: 4),
        'company_details': <String, dynamic>{},
      });
      expect(none.company, isNull);
    });
  });

  group('BonusRecordModel', () {
    test('reads a list row', () {
      final record = BonusRecordModel.fromJson(bonusRecordJson(id: 5));

      expect(record.employeeId, 'EMP-001');
      expect(record.employeeFullName, 'Jane Doe');
      expect(record.bonusTypeId, 3);
      expect(record.payPeriodName, 'October 2026');
      expect(record.bonusAmount, 5000);
      expect(record.calculatedAmount, 5000);
      expect(record.bonusDate, DateTime(2026, 10, 10));
      expect(record.isPending, isTrue);
      expect(record.statusDisplay, 'Pending Approval');
    });

    test(
      'a record with no pay period or calculable amount keeps them null',
      () {
        final record = BonusRecordModel.fromJson(
          bonusRecordJson(
            id: 5,
            payPeriodId: null,
            payPeriodName: null,
            calculated: null,
          ),
        );

        expect(record.payPeriodId, isNull);
        expect(record.payPeriodName, isNull);
        expect(record.calculatedAmount, isNull);
      },
    );

    test('only a pending record is pending', () {
      expect(
        BonusRecordModel.fromJson(
          bonusRecordJson(id: 1, status: 'APPROVED'),
        ).isPending,
        isFalse,
      );
    });
  });

  group('BonusRecordDetailModel', () {
    test('reads the nested cards and the server flags', () {
      final detail = BonusRecordDetailModel.fromJson(
        bonusRecordDetailJson(id: 5),
      );

      expect(detail.employee?.fullName, 'Jane Doe');
      expect(detail.employee?.companyName, 'Tanvir Constructions');
      expect(detail.employee?.department, 'Finance');
      expect(detail.bonusType?.bonusName, 'Eid Bonus');
      expect(detail.bonusType?.isTaxable, isTrue);
      expect(detail.payPeriod?.periodName, 'October 2026');
      expect(detail.payPeriod?.endDate, DateTime(2026, 10, 31));
      expect(detail.title, 'Jane Doe - Eid Bonus');
      expect(detail.canEdit, isTrue);
      expect(detail.canDelete, isTrue);
      expect(detail.canApprove, isTrue);
      expect(detail.canReject, isTrue);
      expect(detail.canMarkAsPaid, isFalse);
      expect(detail.approvedBy, isNull);
      expect(detail.approvedAt, isNull);
    });

    test('an approved record offers mark-as-paid and names its approver', () {
      final detail = BonusRecordDetailModel.fromJson(
        bonusRecordDetailJson(id: 5, status: 'APPROVED'),
      );

      expect(detail.canApprove, isFalse);
      expect(detail.canEdit, isFalse);
      expect(detail.canMarkAsPaid, isTrue);
      // The approver uses `employee_designation`, not `designation`.
      expect(detail.approvedBy?.fullName, 'Hana HR');
      expect(detail.approvedBy?.designation, 'HR Manager');
      expect(detail.approvedBy?.department, 'HR');
      expect(detail.approvedAt, isNotNull);
    });

    test('a missing pay period is `{}` and parses to null', () {
      final detail = BonusRecordDetailModel.fromJson({
        ...bonusRecordDetailJson(id: 5),
        'pay_period_details': <String, dynamic>{},
      });

      expect(detail.payPeriod, isNull);
    });
  });

  group('BonusRecordUtilsResponse', () {
    test('static utils carry companies and statuses', () {
      final utils = bonusRecordStaticUtils();

      expect(utils.companies.map((c) => c.id), [7, 8]);
      expect(utils.statuses.map((s) => s.value), [
        'PENDING',
        'APPROVED',
        'REJECTED',
        'PAID',
      ]);
      expect(utils.employees, isNull);
    });

    test('scoped utils carry only the lists asked for', () {
      final response = BonusRecordUtilsResponse.fromJson({
        'employees': {
          'count': 1,
          'next': null,
          'results': [
            {
              'employee_id': 'EMP-001',
              'employee_first_name': 'Jane',
              'employee_middle_name': 'M',
              'employee_last_name': 'Doe',
            },
          ],
        },
        'bonus_type': {
          'count': 1,
          'next': 'https://x/?bonus_type_page=2',
          'results': [bonusTypeJson(id: 3)],
        },
      });

      expect(response.employees?.results.single.label, 'EMP-001 - Jane M Doe');
      expect(
        response.bonusTypes?.results.single.label,
        'Eid Bonus (BONUS-EID)',
      );
      expect(response.bonusTypes?.hasMore, isTrue);
      expect(response.payPeriods, isNull);
    });
  });

  group('BonusAmountPreview', () {
    test('reads the salary and rule behind the amount', () {
      final preview = BonusAmountPreview.fromJson({
        'employee_id': 'EMP-001',
        'bonus_type_id': 2,
        'bonus_type_name': 'Annual Bonus',
        'calculation_type': 'PERCENTAGE',
        'calculated_amount': '15000',
        'message': 'Calculated.',
        'breakdown': {
          'salary': {
            'salary_structure_name': 'Hourly',
            'salary_basis': 'HOURLY_RATE',
            'rate': '150.00',
            'is_custom': true,
            'working_hours_per_month': '200',
            'monthly_salary': '30000.00',
          },
          'bonus_type': {
            'bonus_name': 'Annual Bonus',
            'bonus_code': 'BONUS-ANN',
            'calculation_type': 'PERCENTAGE',
            'calculation_type_display': 'Percentage of Salary',
            'percentage': '50.00',
            'default_amount': null,
            'is_taxable': false,
          },
        },
      });

      expect(preview.calculatedAmount, 15000);
      expect(preview.salary?.isHourly, isTrue);
      expect(preview.salary?.isCustom, isTrue);
      expect(preview.salary?.workingHoursPerMonth, 200);
      expect(preview.salary?.monthlySalary, 30000);
      expect(preview.rule?.percentage, 50);
      expect(preview.rule?.defaultAmount, isNull);
    });

    test('no salary leaves the figures null and keeps the message', () {
      final preview = BonusAmountPreview.fromJson({
        'employee_id': 'EMP-001',
        'bonus_type_id': 2,
        'bonus_type_name': 'Annual Bonus',
        'calculation_type': 'PERCENTAGE',
        'calculated_amount': null,
        'message': 'Employee salary required. Enter the bonus amount to pay.',
        'breakdown': {
          'salary': null,
          'bonus_type': {'bonus_name': 'Annual'},
        },
      });

      expect(preview.calculatedAmount, isNull);
      expect(preview.salary, isNull);
      expect(preview.message, contains('Enter the bonus amount'));
    });
  });

  group('BonusBulkDecisionResult', () {
    test('counts what was decided and what was skipped', () {
      final result = bulkResult(
        action: 'approve',
        succeeded: [1, 2],
        failed: {3: 'Only a pending bonus record can be approved.'},
      );

      expect(result.total, 3);
      expect(result.succeeded, 2);
      expect(result.failed, 1);
      expect(result.hasFailures, isTrue);
      expect(result.results.first.employeeName, 'Employee 1');
      expect(result.results.last.success, isFalse);
      expect(result.results.last.message, contains('pending'));
    });

    test('a clean run has no failures', () {
      expect(bulkResult(action: 'reject', succeeded: [1]).hasFailures, isFalse);
    });
  });

  group('bonus helpers', () {
    test('a bonus type reads as its calculation says', () {
      expect(
        bonusTypeValueLabel(calculationType: 'FIXED', defaultAmount: 5000),
        '৳5,000.00',
      );
      expect(
        bonusTypeValueLabel(calculationType: 'PERCENTAGE', percentage: 12.5),
        '12.5% of salary',
      );
      expect(
        bonusTypeValueLabel(calculationType: 'PERFORMANCE'),
        'Performance based',
      );
      expect(
        bonusTypeValueLabel(
          calculationType: 'PERFORMANCE',
          defaultAmount: 1000,
        ),
        '৳1,000.00 baseline',
      );
    });

    test('amounts are validated by calculation type', () {
      String? check(String type, {String amount = '', String pct = ''}) =>
          validateBonusTypeAmounts(
            calculationType: type,
            amountText: amount,
            percentageText: pct,
          );

      expect(check('FIXED', amount: '0'), isNotNull);
      expect(check('FIXED', amount: '10'), isNull);
      expect(check('PERCENTAGE', pct: '0'), isNotNull);
      expect(check('PERCENTAGE', pct: '100.5'), isNotNull);
      // Unlike an allowance, 100% is allowed for a bonus.
      expect(check('PERCENTAGE', pct: '100'), isNull);
      expect(check('PERFORMANCE'), isNull);
      expect(check('PERFORMANCE', amount: '250'), isNull);
    });
  });
}
