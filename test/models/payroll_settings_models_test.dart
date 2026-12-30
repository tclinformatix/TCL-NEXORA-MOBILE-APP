import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/attendance_pay_rule_models.dart';
import 'package:nexora/models/payroll/payroll_disbursement_settings_models.dart';
import 'package:nexora/models/payroll/payroll_settings_models.dart';
import 'package:nexora/screens/payroll/utils/payroll_settings_utils.dart';

import '../helpers/payroll_settings_fixtures.dart';

void main() {
  group('PayrollSettingsModel', () {
    test('reads the serializer\'s strings and dates', () {
      final s = PayrollSettingsModel.fromJson(payrollSettingsJson());

      expect(s.id, 5);
      expect(s.company, 7);
      expect(s.companyName, 'Tanvir Constructions');
      expect(s.payrollFrequency, 'MONTHLY');
      expect(s.currency, 'BDT');
      expect(s.payPeriodStartDay, 1);
      expect(s.payPeriodEndDay, 31);
      expect(s.defaultPaymentDate, 5);
      expect(s.standardWorkingHoursPerDay, 8);
      expect(s.overtimeMultiplier, 1.5);
      expect(s.exemptionAmount, 450000);
      expect(s.companyTaxPercentage, 100);
      expect(s.rebatePercentage, 3);
      expect(s.lateDaysAmount, 1);
      expect(s.lateDaysThreshold, 3);
      expect(s.latePenaltyPercentage, 80);
      expect(s.fiscalStart, DateTime(2026, 7, 1));
      expect(s.fiscalEnd, DateTime(2027, 6, 30));
      expect(s.useFixed30Days, isTrue);
    });

    test('tax details only count while tax is calculated automatically', () {
      expect(payrollSettings().hasAutoTax, isTrue);
      expect(payrollSettings(autoTax: false).hasAutoTax, isFalse);
      expect(payrollSettings(taxEnabled: false).hasAutoTax, isFalse);
    });

    test('knows a percentage exemption', () {
      expect(payrollSettings().exemptionIsPercentage, isFalse);
      expect(
        payrollSettings(exemptionType: 'PERCENTAGE').exemptionIsPercentage,
        isTrue,
      );
    });

    test('a number sent as a string or as a number reads the same', () {
      final s = PayrollSettingsModel.fromJson({
        ...payrollSettingsJson(),
        'pay_period_start_day': '2',
        'overtime_multiplier': 2,
        'exemption_amount': '1000',
      });

      expect(s.payPeriodStartDay, 2);
      expect(s.overtimeMultiplier, 2);
      expect(s.exemptionAmount, 1000);
    });
  });

  group('PayrollSettingsUtils', () {
    test('keeps the choice maps in the server\'s order', () {
      final utils = PayrollSettingsUtils.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
        ],
        'frequency_choices': {'WEEKLY': 'Weekly', 'MONTHLY': 'Monthly'},
        'currency_choices': {'USD': 'US Dollar'},
        'exemption_choices': {'FIXED': 'fixed'},
      });

      expect(utils.companies.single.shortName, 'TCL');
      expect(utils.frequencyChoices.keys, ['WEEKLY', 'MONTHLY']);
      expect(utils.currencyChoices['USD'], 'US Dollar');
    });

    test('absent maps are empty, not an error', () {
      final utils = PayrollSettingsUtils.fromJson({});

      expect(utils.companies, isEmpty);
      expect(utils.frequencyChoices, isEmpty);
    });
  });

  group('payrollSettingsDateParam', () {
    test('is zero padded YYYY-MM-DD', () {
      expect(payrollSettingsDateParam(DateTime(2026, 7, 1)), '2026-07-01');
      expect(payrollSettingsDateParam(DateTime(2027, 12, 31)), '2027-12-31');
    });
  });

  group('PayrollDisbursementSettingsModel', () {
    test('a configured row has an id and says so', () {
      final s = PayrollDisbursementSettingsModel.fromJson(
        disbursementSettingsJson(template: 1),
      );

      expect(s.id, 3);
      expect(s.configured, isTrue);
      expect(s.defaultPaymentMethod, 'BANK');
      expect(s.defaultErpBankAccountId, 'bank-1');
      expect(s.bankAdviceSerial, 12);
      expect(s.defaultAdviceTemplate, 1);
      expect(s.defaultAdviceTemplateName, 'Standard Letter');
    });

    test('reads whether bank advices follow the approval', () {
      final s = PayrollDisbursementSettingsModel.fromJson(
        disbursementSettingsJson(followsApproval: true),
      );

      expect(s.bankAdviceFollowsApproval, isTrue);
    });

    test('the defaults of an unconfigured company have no id', () {
      final s = PayrollDisbursementSettingsModel.fromJson(
        disbursementSettingsJson(
          id: null,
          method: payrollDisbursementPerEmployee,
          bankAccountId: '',
        ),
      );

      expect(s.id, isNull);
      expect(s.configured, isFalse);
      expect(s.defaultPaymentMethod, payrollDisbursementPerEmployee);
      expect(s.defaultAdviceTemplate, isNull);
      expect(s.allowMethodOverride, isTrue);
      expect(s.bankAdviceFollowsApproval, isFalse);
    });

    test('a blank method falls back to "each employee\'s"', () {
      final s = PayrollDisbursementSettingsModel.fromJson({
        ...disbursementSettingsJson(),
        'default_payment_method': '',
      });

      expect(s.defaultPaymentMethod, payrollDisbursementPerEmployee);
    });

    test('labels a method', () {
      expect(payrollDisbursementMethodLabel('CHEQUE'), 'Cheque');
      expect(
        payrollDisbursementMethodLabel(payrollDisbursementPerEmployee),
        "Each employee's recorded method",
      );
    });
  });

  group('AttendancePayRuleModel', () {
    test('reads a per-occurrence rule', () {
      final rule = AttendancePayRuleModel.fromJson(
        attendancePayRuleJson(id: 1),
      );

      expect(rule.status, 'half_day');
      expect(rule.statusLabel, 'Half Day');
      expect(rule.isThreshold, isFalse);
      expect(rule.payPercentage, 50);
      expect(rule.isCompanyWide, isTrue);
      expect(rule.effectiveFrom, DateTime(2026, 7, 1));
      expect(rule.effectiveTo, isNull);
    });

    test('reads a scoped threshold rule', () {
      final rule = AttendancePayRuleModel.fromJson(
        attendancePayRuleJson(
          id: 2,
          status: 'late',
          mode: 'THRESHOLD',
          threshold: 3,
          penaltyDays: '1.50',
          penaltyPercentage: '80.00',
          location: 4,
          locationName: 'Ashulia Plant',
          department: 11,
          departmentName: 'Civil Engineering',
          effectiveTo: '2026-12-31',
        ),
      );

      expect(rule.isThreshold, isTrue);
      expect(rule.occurrenceThreshold, 3);
      expect(rule.penaltyDays, 1.5);
      expect(rule.penaltyPercentage, 80);
      expect(rule.location, 4);
      expect(rule.department, 11);
      expect(rule.isCompanyWide, isFalse);
      expect(rule.effectiveTo, DateTime(2026, 12, 31));
    });

    test('only the company-wide late rule is mirrored onto the settings', () {
      AttendancePayRuleModel late({int? location}) =>
          AttendancePayRuleModel.fromJson(
            attendancePayRuleJson(id: 1, status: 'late', location: location),
          );

      expect(late().mirrorsPayrollSettings, isTrue);
      expect(late(location: 4).mirrorsPayrollSettings, isFalse);
      expect(
        AttendancePayRuleModel.fromJson(
          attendancePayRuleJson(id: 1),
        ).mirrorsPayrollSettings,
        isFalse,
      );
    });

    test('a status the API did not label shows its key', () {
      final rule = AttendancePayRuleModel.fromJson({
        ...attendancePayRuleJson(id: 1),
        'status_display': null,
      });

      expect(rule.statusLabel, 'half_day');
    });
  });

  group('scope options', () {
    test('a department carries its location in its label', () {
      final option = AttendancePayRuleScopeOption.department({
        'id': 11,
        'name': 'Civil Engineering',
        'location__name': 'Ashulia Plant',
      });

      expect(option.id, 11);
      expect(option.label, 'Civil Engineering — Ashulia Plant');
    });

    test('a department without a location is just its name', () {
      final option = AttendancePayRuleScopeOption.department({
        'id': 12,
        'name': 'Store',
        'location__name': null,
      });

      expect(option.label, 'Store');
    });

    test('a page of locations keeps its cursor', () {
      final utils = AttendancePayRuleScopeUtils.fromJson({
        'locations': {
          'count': 25,
          'next': 'https://x/utils/?company_id=7&locations_page=2',
          'results': [
            {'id': 4, 'name': 'Ashulia Plant', 'location_code': 'ASH'},
          ],
        },
      });

      expect(utils.locations!.results.single.label, 'Ashulia Plant');
      expect(utils.locations!.hasMore, isTrue);
      expect(utils.locations!.nextPageQueryParams?['locations_page'], '2');
      expect(utils.departments, isNull);
    });
  });

  group('preview', () {
    test('reads the dry run', () {
      final result = AttendancePayPreviewResult.fromJson({
        'employee_id': 'TCL10125',
        'pay_period': 'October 2026',
        'daily_wage': '1666.67',
        'scope': {'location': 'Ashulia Plant', 'department': null},
        'day_counts': {'present': 20, 'half_day': 2},
        'line_items': [
          {
            'description': 'Half Day Deduction',
            'amount': '1666.67',
            'explanation': 'why',
            'formula': 'f',
          },
        ],
        'total': '1666.67',
      });

      expect(result.dailyWage, 1666.67);
      expect(result.scopeLocation, 'Ashulia Plant');
      expect(result.scopeDepartment, isNull);
      expect(result.dayCounts, {'present': 20, 'half_day': 2});
      expect(result.lineItems.single.amount, 1666.67);
      expect(result.total, 1666.67);
    });

    test('an employee option reads "Name (id)"', () {
      final option = AttendancePayPreviewEmployeeOption.fromJson({
        'employee_id': 'TCL10125',
        'employee_first_name': 'Ahsanul',
        'employee_middle_name': null,
        'employee_last_name': 'Shanto',
      });

      expect(option.employeeId, 'TCL10125');
      expect(option.label, 'Ahsanul Shanto (TCL10125)');
    });

    test('pay periods are read from the `payperiods` key', () {
      final utils = AttendancePayPreviewUtils.fromJson({
        'payperiods': {
          'count': 1,
          'next': null,
          'results': [
            {'id': 21, 'period_name': 'October 2026'},
          ],
        },
      });

      expect(utils.payPeriods!.results.single.name, 'October 2026');
      expect(utils.employees, isNull);
    });
  });

  group('formatting', () {
    test('percent and number drop trailing zeros', () {
      expect(formatPayrollPercent(80), '80%');
      expect(formatPayrollPercent(51.5), '51.5%');
      expect(formatPayrollPercent(3.25), '3.25%');
      expect(formatPayrollPercent(100), '100%');
      expect(formatPayrollPercent(0), '0%');
      expect(formatPayrollNumber(10), '10');
    });

    test('days are singular for one', () {
      expect(formatPayrollDays(1), '1 day');
      expect(formatPayrollDays(3), '3 days');
      expect(formatPayrollDays(1.5), '1.5 days');
    });

    test('amounts are grouped', () {
      expect(formatPayrollAmount(450000), '450,000.00');
      expect(formatPayrollWholeAmount(450000), '450,000');
    });

    test('the default fiscal year runs July to June', () {
      final fromNovember = defaultFiscalYear(DateTime(2026, 11, 5));
      expect(fromNovember.start, DateTime(2026, 7, 1));
      expect(fromNovember.end, DateTime(2027, 6, 30));

      final fromMarch = defaultFiscalYear(DateTime(2027, 3, 10));
      expect(fromMarch.start, DateTime(2026, 7, 1));
      expect(fromMarch.end, DateTime(2027, 6, 30));
    });

    test('reads a per-occurrence rule in plain English', () {
      String? reading(double paid) => attendancePayRuleReading(
        statusLabel: 'Half Day',
        isThreshold: false,
        payPercentage: paid,
        threshold: 1,
        penaltyDays: 1,
        penaltyPercentage: 100,
      );

      expect(
        reading(50),
        'Each day of half day is paid at 50% of the daily wage (50% deducted).',
      );
      expect(reading(100), contains('costs the employee nothing'));
    });

    test('reads a threshold rule, and nothing for a zero field', () {
      String? reading({int threshold = 2, double days = 1}) =>
          attendancePayRuleReading(
            statusLabel: 'Late',
            isThreshold: true,
            payPercentage: 100,
            threshold: threshold,
            penaltyDays: days,
            penaltyPercentage: 50,
          );

      expect(
        reading(),
        'Every 2 day(s) of late deducts 50% of 1 day(s) of wage.',
      );
      expect(reading(days: 0), isNull);
      expect(
        attendancePayRuleReading(
          statusLabel: null,
          isThreshold: false,
          payPercentage: 50,
          threshold: 1,
          penaltyDays: 1,
          penaltyPercentage: 100,
        ),
        isNull,
      );
    });
  });
}
