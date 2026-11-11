import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/pay_period_models.dart';

import '../helpers/pay_period_fixtures.dart';

void main() {
  group('PayPeriodUtils', () {
    test('reads the companies and the status choices in order', () {
      final utils = PayPeriodUtils.fromJson({
        'companies': [
          {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
          {'id': '8', 'name': 'Tanvir Textiles'},
        ],
        'status': payPeriodStatusChoices,
      });

      expect(utils.companies.map((c) => c.id), [7, 8]);
      expect(utils.companies.first.shortName, 'TCL');
      expect(utils.companies.last.shortName, isNull);
      expect(utils.statuses.map((s) => s.value), [
        'OPEN',
        'PROCESSING',
        'CLOSED',
        'FINALIZED',
      ]);
      expect(utils.statuses.last.label, 'Finalized');
    });

    test('falls back to the four known statuses when none are sent', () {
      final utils = PayPeriodUtils.fromJson({'companies': <dynamic>[]});

      expect(utils.statuses.map((s) => s.value), [
        'OPEN',
        'PROCESSING',
        'CLOSED',
        'FINALIZED',
      ]);
    });
  });

  group('PayPeriodStatus.labelOf', () {
    test('names the known statuses and title-cases a new one', () {
      expect(PayPeriodStatus.labelOf('OPEN'), 'Open');
      expect(PayPeriodStatus.labelOf('FINALIZED'), 'Finalized');
      expect(PayPeriodStatus.labelOf('ON_HOLD'), 'On Hold');
      expect(PayPeriodStatus.labelOf(''), '—');
    });
  });

  group('PayPeriodModel', () {
    test('reads a list row', () {
      final period = PayPeriodModel.fromJson(
        payPeriodJson(id: 5, name: 'May 2026', canDelete: false, days: 31),
      );

      expect(period.id, 5);
      expect(period.companyId, 7);
      expect(period.companyName, 'Tanvir Constructions');
      expect(period.periodName, 'May 2026');
      expect(period.startDate, DateTime(2026, 1, 1));
      expect(period.endDate, DateTime(2026, 1, 31));
      expect(period.paymentDate, DateTime(2026, 2, 5));
      expect(period.status, 'OPEN');
      expect(period.statusLabel, 'Open');
      expect(period.daysCount, 31);
      expect(period.canDelete, isFalse);
    });

    test('parses defensively', () {
      final period = PayPeriodModel.fromJson({
        'id': '9',
        'company': '7',
        'days_count': '28',
      });

      expect(period.id, 9);
      expect(period.companyId, 7);
      expect(period.periodName, '');
      expect(period.startDate, isNull);
      expect(period.daysCount, 28);
      // A row that does not say is deletable: the server refuses otherwise.
      expect(period.canDelete, isTrue);
    });

    test('a list response carries its page', () {
      final response = PayPeriodListResponse.fromJson({
        'count': 45,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [payPeriodJson(id: 1), payPeriodJson(id: 2)],
      });

      expect(response.count, 45);
      expect(response.totalPages, 3);
      expect(response.currentPage, 2);
      expect(response.results.map((p) => p.id), [1, 2]);
    });
  });

  group('PayPeriodDetail', () {
    test('adds the payroll dates and works out the days itself', () {
      final detail = PayPeriodDetail.fromJson(payPeriodDetailJson(id: 1));

      expect(detail.payrollProcessedDate, isNotNull);
      expect(detail.payrollFinalizedDate, isNotNull);
      // The detail serializer has no days_count; January has 31 days.
      expect(detail.daysCount, 31);
    });

    test('a single-day period is one day, and no dates is no count', () {
      final oneDay = PayPeriodDetail.fromJson({
        'id': 1,
        'start_date': '2026-03-05',
        'end_date': '2026-03-05',
      });
      expect(oneDay.daysCount, 1);

      expect(PayPeriodDetail.fromJson({'id': 2}).daysCount, isNull);
    });

    test('leap-year February counts 29 days', () {
      final detail = PayPeriodDetail.fromJson({
        'id': 1,
        'start_date': '2028-02-01',
        'end_date': '2028-02-29',
      });
      expect(detail.daysCount, 29);
    });
  });

  group('write results', () {
    test('generate counts the periods the server created', () {
      final result = PayPeriodGenerateResult.fromJson({
        'message': 'Generated 2 pay periods',
        'periods': [payPeriodJson(id: 1), payPeriodJson(id: 2)],
      });
      expect(result.createdCount, 2);

      // Everything overlapped: the server answers 201 with nothing created.
      expect(
        PayPeriodGenerateResult.fromJson({'periods': <dynamic>[]}).createdCount,
        0,
      );
    });

    test('bulk update counts the periods it changed', () {
      final result = PayPeriodBulkStatusResult.fromJson({
        'message': 'Updated 3 pay periods',
        'updated_periods': [
          <String, dynamic>{},
          <String, dynamic>{},
          <String, dynamic>{},
        ],
      });
      expect(result.updatedCount, 3);
    });
  });

  group('PayPeriodDashboard', () {
    final dashboard = PayPeriodDashboard.fromJson(payPeriodDashboardJson());

    test('reads the period, with its company', () {
      expect(dashboard.period.id, 3);
      expect(dashboard.period.name, 'March 2026');
      expect(dashboard.period.statusLabel, 'Processing');
      expect(dashboard.period.companyName, 'Tanvir Constructions');
      expect(dashboard.period.payrollProcessedDate, isNotNull);
      expect(dashboard.period.payrollFinalizedDate, isNull);
      expect(dashboard.asOf, DateTime(2026, 4, 10));
    });

    test('reads the six KPI figures and the ones behind the alert chips', () {
      final kpis = dashboard.kpis;
      expect(kpis.employeeCount, 60);
      expect(kpis.runCount, 3);
      expect(kpis.grossPay, 750000);
      expect(kpis.totalDeductions, 90000);
      expect(kpis.netPay, 660000);
      expect(kpis.paidCount, 25);
      expect(kpis.unpaidCount, 35);
      expect(kpis.disbursementRate, 37.9);
      expect(kpis.outstandingRaised, 12000);
      expect(kpis.outstandingRecovered, 3500);
    });

    test('a period with nothing calculated has no disbursement rate', () {
      final empty = PayPeriodKpis.fromJson({
        'employee_count': 0,
        'gross_pay': 0,
        'disbursement_rate': null,
      });
      expect(empty.disbursementRate, isNull);
      expect(empty.grossPay, 0);
      expect(empty.netPay, 0);
    });

    test('a run names its locations by short name when it has one', () {
      final runs = dashboard.runs;
      expect(runs.map((r) => r.runName), [
        'March HO Run',
        'March Plant Run',
        'March Draft',
      ]);
      expect(runs[0].locationsLabel, 'HO');
      expect(runs[1].locationsLabel, 'Plant Two');
      expect(runs[2].locationsLabel, '—');
      expect(runs[0].totalNetPay, 440000);
      expect(runs[0].statusVariant, 'primary');
    });

    test('net pay by run status sums the runs of a status', () {
      final doubled = PayPeriodDashboard.fromJson(
        payPeriodDashboardJson(
          runs: [
            payPeriodRunJson(id: 1, net: '100.00'),
            payPeriodRunJson(id: 2, net: '50.50'),
            payPeriodRunJson(
              id: 3,
              status: 'DRAFT',
              variant: 'secondary',
              net: '10.00',
            ),
          ],
        ),
      );

      final byStatus = doubled.netPayByRunStatus;
      expect(byStatus.keys, ['APPROVED', 'DRAFT']);
      expect(byStatus['APPROVED']!.value, 150.5);
      expect(byStatus['APPROVED']!.variant, 'primary');
      expect(byStatus['DRAFT']!.value, 10);
    });

    test('no runs is an empty chart, not a failure', () {
      final none = PayPeriodDashboard.fromJson(
        payPeriodDashboardJson(runs: const [], alerts: const []),
      );
      expect(none.runs, isEmpty);
      expect(none.netPayByRunStatus, isEmpty);
      expect(none.alerts, isEmpty);
    });

    test(
      'reads the deduction families in the order sent, with their lines',
      () {
        expect(dashboard.deductions.map((d) => d.label), [
          'Tax',
          'Loan Recovery',
        ]);
        expect(dashboard.deductions.first.total, 40000);
        expect(dashboard.deductions.first.items.single.label, 'Income Tax');
        expect(dashboard.deductions.last.items, isEmpty);
      },
    );

    test('reads earnings, breakdowns, disbursement and recovery', () {
      expect(dashboard.earnings.map((e) => e.label), [
        'Base Salary',
        'Allowances',
        'Overtime',
        'Bonuses',
      ]);
      expect(dashboard.byLocation.first.label, 'HO');
      expect(dashboard.byLocation.first.value, 440000);
      expect(dashboard.byLocation.first.count, 40);
      expect(dashboard.byDepartment.single.label, 'Accounts');
      expect(dashboard.disbursement.first.unpaid, 15);
      expect(dashboard.disbursement.first.unpaidAmount, 190000);
      expect(dashboard.recovery.loanDue, 18000);
      expect(dashboard.recovery.loanCount, 4);
      expect(dashboard.recovery.advanceDue, 7500);
      expect(dashboard.recovery.advanceCount, 2);
    });

    test('alerts know which one is urgent', () {
      expect(dashboard.alerts.map((a) => a.isUrgent), [false, true]);
      expect(dashboard.alerts.last.action, 'generate_periods');
    });

    test('an empty body is an empty dashboard', () {
      final empty = PayPeriodDashboard.fromJson(const {});
      expect(empty.period.id, 0);
      expect(empty.runs, isEmpty);
      expect(empty.kpis.netPay, 0);
      expect(empty.recovery.loanDue, 0);
    });
  });
}
