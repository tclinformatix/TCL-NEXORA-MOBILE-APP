import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_run_records_models.dart';

import '../helpers/payroll_run_fixtures.dart';

PayrollSheetRecord _row({String basis = 'FULL', bool paid = false}) =>
    PayrollSheetRecord(sheetRecordJson(basis: basis, paid: paid));

PayrollSheetColumn _column(List<PayrollSheetColumn> columns, String key) =>
    columns.firstWhere((c) => c.key == key);

List<PayrollSheetColumn> _columns(
  List<PayrollSheetRecord> rows, {
  bool canEditSalary = true,
}) => buildPayrollSheetColumns(
  buildPayrollSheetKeys(rows),
  isApproved: false,
  canEditSalary: canEditSalary,
  showActions: true,
  hasLocations: true,
);

void main() {
  group('payrollSummaryAmount', () {
    test('whole taka, half to even, "-" for nothing', () {
      expect(payrollSummaryAmount('2.50'), '2');
      expect(payrollSummaryAmount('3.50'), '4');
      expect(payrollSummaryAmount('50000.50'), '50,000');
      expect(payrollSummaryAmount('1234567'), '1,234,567');
      expect(payrollSummaryAmount('0'), '-');
      expect(payrollSummaryAmount('0.40'), '-');
      expect(payrollSummaryAmount(null), '-');
      expect(payrollSummaryAmount('-1500'), '-1,500');
    });

    test('a text row repeats its words under every column', () {
      final summary = PayrollRunSummary.fromJson(payrollRunSummaryJson());
      final month = summary.tables.single.rows.first;
      expect(month.isText, isTrue);
      expect(month.cell('Head Office'), "Jan'26");
      expect(month.totalCell, "Jan'26");
      expect(summary.columns.map((c) => c.header), ['HO', 'P2']);
    });
  });

  group('PayrollSheetRecord', () {
    test('reads the row the way the sheet shows it', () {
      final row = _row();
      expect(row.employeeId, 'EMP-001');
      expect(row.number('base_salary'), 30000);
      expect(row.blobValue('allowances', 'House Rent'), 15000);
      expect(row.totalBenefits, 20000);
      expect(row.isPaid, isFalse);
      expect(row.isEarned, isFalse);
      expect(_row(basis: 'EARNED').isEarned, isTrue);
    });

    test('an edit changes the one cell and nothing else', () {
      final row = _row();
      final next = row.withValue('allowances', 'Medical', 6000.0);
      expect(next.blobValue('allowances', 'Medical'), 6000);
      expect(next.blobValue('allowances', 'House Rent'), 15000);
      expect(row.blobValue('allowances', 'Medical'), 5000, reason: 'immutable');
    });

    test(
      'a full-salary row keeps a typed Absent Deduction in its deductions',
      () {
        final full = _row().withValue(
          'unpaid_attendance',
          'Absent Deduction',
          900.0,
        );
        expect(
          full.blobValue('attendance_deductions', 'Absent Deduction'),
          900,
        );

        final earned = _row(
          basis: 'EARNED',
        ).withValue('unpaid_attendance', 'Absent Deduction', 900.0);
        expect(
          earned.blobValue('attendance_deductions', 'Absent Deduction'),
          0,
        );
        expect(earned.blobValue('unpaid_attendance', 'Absent Deduction'), 900);
      },
    );

    test('the save payload sends what the operator owns, never the totals', () {
      final payload = _row()
          .withValue('days_present', null, 20.0)
          .savePayload();
      expect(payload['id'], 11);
      expect(payload['days_present'], 20);
      expect(payload['days_present'], isA<int>());
      expect(payload['loan_deductions'], {'Car Loan': '5000.00'});
      expect(payload.containsKey('gross_salary'), isFalse);
      expect(payload.containsKey('net_salary'), isFalse);
      expect(payload['employee_payroll_location_id'], 1);
    });

    test('against the stored row, only typed cells differ from it', () {
      final stored = PayrollSheetRecord({
        ...sheetRecordJson(basis: 'EARNED'),
        'unpaid_attendance': {'Unrecorded Deduction': '2000.00'},
      });
      // Older figures still on screen while a save was out.
      final held = PayrollSheetRecord({
        ...stored.json,
        'unpaid_attendance': {'Unrecorded Deduction': '1000.00'},
        'loan_deductions': {'Car Loan': '1.00'},
      }).withValue('unpaid_attendance', 'Absent Deduction', 900.0);

      final payload = held.savePayload(
        stored: stored,
        typed: [('unpaid_attendance', 'Absent Deduction')],
      );
      expect(payload['unpaid_attendance'], {
        'Unrecorded Deduction': '2000.00',
        'Absent Deduction': 900.0,
      });
      expect(payload['loan_deductions'], {'Car Loan': '5000.00'});
    });

    test('a later day count drops a typed amount, but not-employed days', () {
      final stored = _row();
      final held = stored
          .withValue('unpaid_attendance', 'Absent Deduction', 900.0)
          .withValue('unpaid_attendance', 'Unpaid Days (Not Employed)', 700.0)
          .withValue('days_present', null, 20.0);

      final payload = held.savePayload(
        stored: stored,
        typed: [
          ('unpaid_attendance', 'Absent Deduction'),
          ('unpaid_attendance', 'Unpaid Days (Not Employed)'),
          ('days_present', null),
        ],
      );
      expect(payload['unpaid_attendance'], {
        'Unpaid Days (Not Employed)': 700.0,
      });
      expect(payload['attendance_deductions'], {
        'Late Deduction': '500.00',
        'Absent Deduction': 0,
        'Unpaid Days (Not Employed)': 700.0,
      });
    });

    test('day counts that overshoot the working days are refused', () {
      expect(_row().dayError, isNull);
      final over = _row().withValue('days_present', null, 30.0);
      expect(over.dayError, contains('more than the 26 working days'));
    });

    test('search reads the name, id, department and location', () {
      final row = _row();
      expect(row.matches('anika'), isTrue);
      expect(row.matches('emp-001'), isTrue);
      expect(row.matches('accounts'), isTrue);
      expect(row.matches('zzz'), isFalse);
      expect(row.matches('  '), isTrue);
    });

    test('carried to next period includes the unpaid brought-forward part', () {
      final row = PayrollSheetRecord({
        ...sheetRecordJson(),
        'outstanding_deductions_for_current_month': {'Outstanding PF': '300'},
        'arrears_owed_at_period_start': {'Outstanding Car Loan': '1000'},
        'outstanding_deductions': {'Paid Outstanding Car Loan': '400'},
      });
      expect(row.carriedToNextPeriod, {
        'Outstanding PF': 300,
        'Outstanding Car Loan': 600,
      });
    });
  });

  group('columns', () {
    test('every dynamic key gets a column, in the sheet\'s order', () {
      final columns = _columns([_row()]);
      final keys = columns.map((c) => c.key).toList();
      expect(
        keys.indexOf('allowance_House Rent'),
        lessThan(keys.indexOf('base_salary')),
      );
      expect(keys, containsAll(['loan_deduction_Car Loan', 'net_salary']));
      expect(
        keys,
        containsAll([
          'att_deduction_Absent Deduction',
          'att_deduction_Late Deduction',
          'att_deduction_Unrecorded Deduction',
        ]),
      );
      expect(keys.last, 'action');
    });

    test('Monthly Salary is typed into only with its permission', () {
      expect(_column(_columns([_row()]), 'base_salary').isInput, isTrue);
      expect(
        _column(
          _columns([_row()], canEditSalary: false),
          'base_salary',
        ).isInput,
        isFalse,
      );
    });

    test('day counts and benefits are inputs; derived days are not', () {
      final columns = _columns([_row()]);
      expect(_column(columns, 'days_present').isInput, isTrue);
      expect(_column(columns, 'days_present').isDay, isTrue);
      expect(_column(columns, 'allowance_Medical').isInput, isTrue);
      expect(_column(columns, 'days_unrecorded').isInput, isFalse);
      expect(_column(columns, 'total_income').isInput, isFalse);
    });

    test('an earned row types the editable unpaid amounts and the penalty', () {
      final earned = PayrollSheetRecord({
        ...sheetRecordJson(basis: 'EARNED'),
        'unpaid_attendance': {
          'Unpaid Days (Not Employed)': '3000.00',
          'Unpaid Leave Deduction': '400.00',
        },
      });
      final columns = _columns([earned]);
      for (final name in [
        'Unpaid Days (Not Employed)',
        'Absent Deduction',
        'Unrecorded Deduction',
      ]) {
        final column = _column(columns, 'att_deduction_$name');
        expect(column.staticFor!(earned), isFalse, reason: name);
        expect(column.field, 'unpaid_attendance', reason: name);
      }
      expect(
        _column(columns, 'att_deduction_Late Deduction').staticFor!(earned),
        isFalse,
      );
      expect(
        _column(
          columns,
          'att_deduction_Unpaid Leave Deduction',
        ).staticFor!(earned),
        isTrue,
      );
      expect(
        _column(
          columns,
          'att_deduction_Unpaid Days (Not Employed)',
        ).readValue(earned),
        3000,
      );

      // A full-salary row keeps what is typed there in its deductions.
      final full = _row().withValue(
        'unpaid_attendance',
        'Unrecorded Deduction',
        800.0,
      );
      expect(
        full.blobValue('attendance_deductions', 'Unrecorded Deduction'),
        800,
      );
    });

    test('an input reads and formats its own cell', () {
      final row = _row();
      final column = _column(_columns([row]), 'allowance_House Rent');
      expect(column.readValue(row), 15000);
      expect(column.textOf(row), '15,000.00');
      expect(column.editTextOf(row), '15000');
      expect(_column(_columns([row]), 'days_present').textOf(row), '24');
    });

    test('Disbursed appears for an approved run only', () {
      final keys = buildPayrollSheetKeys([_row()]);
      List<String> build(bool approved) => buildPayrollSheetColumns(
        keys,
        isApproved: approved,
        canEditSalary: true,
        showActions: false,
        hasLocations: false,
      ).map((c) => c.key).toList();
      expect(build(false), isNot(contains('disbursed')));
      expect(build(true), contains('disbursed'));
      expect(build(true), isNot(contains('action')));
    });
  });

  group('totals and breakdown', () {
    test('the headline figures add the rows', () {
      final totals = PayrollSheetTotals.of([_row(), _row()]);
      expect(totals.baseSalary, 60000);
      expect(totals.grossPay, 100000);
      expect(totals.totalIncome, 99000);
      expect(totals.afterIncome, 5000);
      expect(totals.net, 84000);
    });

    test('the breakdown groups deductions by family and reconciles', () {
      final breakdown = PayrollSheetBreakdown.of([_row()]);
      expect(breakdown.earnings.first.label, 'Base Salary');
      expect(breakdown.earningsTotal, 50000);
      final labels = breakdown.deductionGroups.map((g) => g.label).toList();
      expect(labels, containsAll(['Attendance', 'Tax', 'Loan Recovery']));
      expect(breakdown.familySum, 8000);
      expect(breakdown.reconciles, isTrue);
    });
  });
}
