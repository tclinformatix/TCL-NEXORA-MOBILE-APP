import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll_breakdown_models.dart';
import 'package:nexora/widgets/sections/payroll_breakdown_view.dart';

/// The approved snapshot from the API doc / web screenshot: ৳150,000 earned,
/// ৳150,000 deducted (tax + arrears), nothing carried forward.
PayrollBreakdownModel _breakdown({
  List<Map<String, dynamic>> outstanding = const [],
  List<Map<String, dynamic>> arrearsOwed = const [],
  List<Map<String, dynamic>> benefits = const [],
  bool isPaid = false,
  String? paymentDate,
}) {
  return PayrollBreakdownModel.fromJson({
    'payroll_record_id': 1,
    'sections': [
      {'key': 'gross_salary', 'kind': 'amount', 'amount': 150000.0},
      {
        'key': 'benefits',
        'kind': 'lines',
        'items': benefits,
        'total': benefits.fold<double>(
          0,
          (sum, item) => sum + (item['amount'] as double),
        ),
      },
      {'key': 'gross_pay', 'kind': 'amount', 'amount': 150000.0},
      {
        'key': 'attendance_deduction',
        'kind': 'lines',
        'items': [],
        'total': 0.0,
      },
      {
        'key': 'arrears_owed',
        'kind': 'lines',
        'items': arrearsOwed,
        'total': arrearsOwed.fold<double>(
          0,
          (sum, item) => sum + (item['amount'] as double),
        ),
      },
      {
        'key': 'other_deductions',
        'kind': 'lines',
        'items': [
          {
            'key': 'Monthly Tax',
            'label': 'Monthly Tax',
            'amount': 12500.0,
            'group': 'Tax',
            'family': 'tax_deductions',
          },
          {
            'key': 'Outstanding Absent Deduction',
            'label': 'Outstanding Absent Deduction',
            'amount': 137500.0,
            'group': 'Arrears',
            'family': 'outstanding_deductions',
          },
        ],
        'total': 150000.0,
      },
      {'key': 'net_wage', 'kind': 'amount', 'amount': 0.0},
      {
        'key': 'outstanding_this_month',
        'kind': 'lines',
        'items': outstanding,
        'total': outstanding.fold<double>(
          0,
          (sum, item) => sum + (item['amount'] as double),
        ),
      },
    ],
    'totals': {},
    'payment': {'is_paid': isPaid, 'payment_date': paymentDate},
  });
}

/// A payroll priced from attendance: ৳30,000 of a ৳40,000 salary was earned, the
/// ৳10,000 of unpaid days is listed for information only.
PayrollBreakdownModel _earnedBreakdown() {
  return PayrollBreakdownModel.fromJson({
    'payroll_record_id': 1,
    'sections': [
      {'key': 'gross_salary', 'kind': 'amount', 'amount': 40000.0},
      {'key': 'earned_salary', 'kind': 'amount', 'amount': 30000.0},
      {
        'key': 'unpaid_attendance',
        'kind': 'lines',
        'items': [
          {'key': 'Absent', 'label': 'Absent', 'amount': 10000.0},
        ],
        'total': 10000.0,
      },
      {'key': 'benefits', 'kind': 'lines', 'items': <dynamic>[], 'total': 0.0},
      {'key': 'gross_pay', 'kind': 'amount', 'amount': 30000.0},
      {'key': 'net_wage', 'kind': 'amount', 'amount': 30000.0},
    ],
    'totals': {'salary_basis': 'EARNED', 'earned_salary': 30000.0},
    'payment': null,
  });
}

Future<void> _pump(
  WidgetTester tester,
  PayrollBreakdownModel? breakdown, {
  double width = 360,
  double? requestedAmount,
  bool projected = false,
}) {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: PayrollBreakdownView(
            breakdown: breakdown,
            payrollRunName: 'payout test 4',
            payPeriodName: 'November 2026',
            requestedAmount: requestedAmount,
            projected: projected,
          ),
        ),
      ),
    ),
  );
}

void main() {
  test('amounts are grouped and carry the taka sign', () {
    expect(formatPayrollAmount(150000), '৳150,000.00');
    expect(formatPayrollAmount(0), '৳0.00');
    expect(formatPayrollAmount(1234.5), '৳1,234.50');
  });

  testWidgets('shows the ledger, payment status and net payable on a phone', (
    tester,
  ) async {
    await _pump(tester, _breakdown());

    expect(tester.takeException(), isNull);
    expect(find.text('Approved Payroll Snapshot & Breakdown'), findsOneWidget);
    expect(
      find.text('November 2026 Pay Period • Run: payout test 4'),
      findsOneWidget,
    );
    expect(find.text('Unpaid'), findsOneWidget);

    expect(find.text('EARNINGS & ADDITIONS'), findsOneWidget);
    expect(find.text('DEDUCTIONS & RECOVERIES'), findsOneWidget);
    expect(find.text('Contractual Base Salary'), findsOneWidget);
    expect(find.text('Allowances & Benefits'), findsOneWidget);
    expect(find.text('Attendance Deductions'), findsOneWidget);

    // Deduction lines carry their group tag and a de-snaked family sub-text.
    expect(find.text('Monthly Tax'), findsOneWidget);
    expect(find.text('Tax'), findsOneWidget);
    expect(find.text('tax deductions'), findsOneWidget);
    expect(find.text('Arrears'), findsOneWidget);
    expect(find.text('outstanding deductions'), findsOneWidget);

    expect(find.text('৳12,500.00'), findsOneWidget);
    expect(find.text('৳137,500.00'), findsOneWidget);
    // Gross pay: header pill, footer and settlement strip (+ base salary row).
    expect(find.text('৳150,000.00'), findsNWidgets(7));
    expect(find.text('NET PAYABLE SALARY'), findsOneWidget);
    expect(find.text('৳0.00'), findsWidgets);
  });

  testWidgets('lays the two ledgers side by side when there is room', (
    tester,
  ) async {
    await _pump(tester, _breakdown(), width: 1000);

    expect(tester.takeException(), isNull);
    final earnings = tester.getTopLeft(find.text('EARNINGS & ADDITIONS'));
    final deductions = tester.getTopLeft(find.text('DEDUCTIONS & RECOVERIES'));
    expect(deductions.dx, greaterThan(earnings.dx + 200));
    expect(deductions.dy, earnings.dy);

    // Footers share a baseline even though the sides have different row counts.
    final grossFooter = tester.getTopLeft(find.text('TOTAL GROSS PAY').first);
    final deductionFooter = tester.getTopLeft(
      find.text('TOTAL DEDUCTIONS').first,
    );
    expect(deductionFooter.dy, grossFooter.dy);
  });

  testWidgets('stacks the ledgers on a narrow screen', (tester) async {
    await _pump(tester, _breakdown(), width: 360);

    final earnings = tester.getTopLeft(find.text('EARNINGS & ADDITIONS'));
    final deductions = tester.getTopLeft(find.text('DEDUCTIONS & RECOVERIES'));
    expect(deductions.dy, greaterThan(earnings.dy));
  });

  testWidgets('says nothing was carried forward when the shortfall is empty', (
    tester,
  ) async {
    await _pump(tester, _breakdown());

    expect(
      find.text('OUTSTANDING DEDUCTIONS (CARRIED FORWARD)'),
      findsOneWidget,
    );
    expect(find.text('Total Shortfall: ৳0.00'), findsOneWidget);
    expect(
      find.text(
        "All deductions were fully recovered from this period's earnings.",
      ),
      findsOneWidget,
    );
    expect(find.text('✓ No Balance Carried Forward'), findsOneWidget);
    // No arrears were brought in, so that card is absent.
    expect(find.text('OUTSTANDING BROUGHT FORWARD'), findsNothing);
  });

  testWidgets('lists what was carried forward and what was owed on entry', (
    tester,
  ) async {
    await _pump(
      tester,
      _breakdown(
        outstanding: [
          {
            'key': 'Loan',
            'label': 'Loan Instalment',
            'amount': 4000.0,
            'group': 'Loan',
          },
          {'key': 'Absent', 'label': 'Absent Deduction', 'amount': 0.0},
        ],
        arrearsOwed: [
          {'key': 'Old', 'label': 'Old Absent Deduction', 'amount': 2500.0},
        ],
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Total Shortfall: ৳4,000.00'), findsOneWidget);
    expect(find.text('Loan Instalment'), findsOneWidget);
    expect(find.text('Absent Deduction'), findsOneWidget);
    // An item without a group is tagged "Shortfall".
    expect(find.text('Shortfall'), findsOneWidget);
    expect(find.text('✓ No Balance Carried Forward'), findsNothing);

    expect(find.text('OUTSTANDING BROUGHT FORWARD'), findsOneWidget);
    expect(find.text('Total Owed: ৳2,500.00'), findsOneWidget);
    expect(find.text('Old Absent Deduction'), findsOneWidget);
  });

  testWidgets('itemises benefits instead of the lump-sum allowance row', (
    tester,
  ) async {
    await _pump(
      tester,
      _breakdown(
        benefits: [
          {'key': 'House Rent', 'label': 'House Rent', 'amount': 5000.0},
        ],
      ),
    );

    expect(find.text('House Rent'), findsOneWidget);
    expect(find.text('Allowance / benefit'), findsOneWidget);
    expect(find.text('Allowances & Benefits'), findsNothing);
  });

  testWidgets('shows the disbursement date once the record is paid', (
    tester,
  ) async {
    await _pump(
      tester,
      _breakdown(isPaid: true, paymentDate: '2026-11-30T10:00:00Z'),
    );

    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Unpaid'), findsNothing);
    expect(find.textContaining('Disbursed: '), findsOneWidget);
  });

  testWidgets('shows the requested early payout only when it is positive', (
    tester,
  ) async {
    await _pump(tester, _breakdown(), requestedAmount: 5000);
    expect(find.text('REQUESTED EARLY PAYOUT'), findsOneWidget);
    expect(find.text('৳5,000.00'), findsOneWidget);

    await _pump(tester, _breakdown(), requestedAmount: 0);
    expect(find.text('REQUESTED EARLY PAYOUT'), findsNothing);
  });

  testWidgets('a projected payslip says Estimate instead of a payment status', (
    tester,
  ) async {
    await _pump(tester, _breakdown(), projected: true);

    expect(tester.takeException(), isNull);
    expect(find.text('Estimate'), findsOneWidget);
    expect(find.text('Payment Status:'), findsNothing);
    expect(find.text('Unpaid'), findsNothing);
    expect(find.text('NET PAYABLE SALARY'), findsOneWidget);
  });

  testWidgets('a projected payslip never shows a disbursement date', (
    tester,
  ) async {
    await _pump(
      tester,
      _breakdown(isPaid: true, paymentDate: '2026-11-30T10:00:00Z'),
      projected: true,
    );

    expect(find.textContaining('Disbursed: '), findsNothing);
  });

  testWidgets('earned pay starts from the earned salary and lists unpaid days', (
    tester,
  ) async {
    await _pump(tester, _earnedBreakdown());

    expect(tester.takeException(), isNull);
    expect(find.text('Earned Salary'), findsOneWidget);
    expect(
      find.text('Daily rate x paid days, of a 40,000 monthly salary'),
      findsOneWidget,
    );
    expect(find.text('Contractual Base Salary'), findsNothing);
    // The unpaid days are information, in brackets, and not part of the totals.
    expect(find.text('Absent (not paid)'), findsOneWidget);
    expect(find.text('For information - not deducted'), findsOneWidget);
    expect(find.text('(৳10,000.00)'), findsOneWidget);
    expect(find.text('৳30,000.00'), findsWidgets);
  });

  testWidgets('explains when there is no snapshot', (tester) async {
    await _pump(tester, null);

    expect(
      find.text('No approved payroll snapshot available for this request.'),
      findsOneWidget,
    );
    expect(find.text('NET PAYABLE SALARY'), findsNothing);
  });
}
