import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/payroll_breakdown_models.dart';
import '../../theme/app_status_colors.dart';
import '../general/chips.dart';
import '../../utils/date_formats.dart';

final _amountFormat = NumberFormat('#,##0.00');

/// "৳150,000.00"
String formatPayrollAmount(double amount) => '৳${_amountFormat.format(amount)}';

// Readable on the current theme's surfaces (see AppStatusColors).
Color _earningsColor(BuildContext context) =>
    context.statusColors.text(StatusTone.success);
Color _deductionsColor(BuildContext context) =>
    context.statusColors.text(StatusTone.danger);
Color _carryColor(BuildContext context) =>
    context.statusColors.text(StatusTone.warning);

/// Below this width the Earnings and Deductions ledgers stack instead of sitting
/// side by side.
const _sideBySideBreakpoint = 640.0;

const _amountStyleFeatures = [FontFeature.tabularFigures()];

/// The approved payroll snapshot behind a payroll record, as three cards — the
/// web `PayrollBreakdownView`, adapted to a narrow screen:
///
/// 1. the ledger: Earnings & Additions against Deductions & Recoveries (side by
///    side when there is room, stacked otherwise), the payment status, and a
///    settlement strip ending in the net payable salary;
/// 2. "Outstanding Brought Forward" — only when earlier periods left something
///    owed;
/// 3. "Outstanding Deductions (Carried Forward)" — what this period's salary
///    could not cover, or a note that nothing was carried forward.
///
/// [requestedAmount] adds a "Requested Early Payout" figure to the settlement
/// strip when positive.
///
/// [projected] is for a forecast (the projected payslip of an advance form)
/// rather than a calculated record: there is no payment to report, so the header
/// says "Estimate" instead of Paid / Unpaid.
class PayrollBreakdownView extends StatelessWidget {
  final PayrollBreakdownModel? breakdown;
  final String? payrollRunName;
  final String? payPeriodName;
  final double? requestedAmount;
  final String title;
  final bool projected;

  const PayrollBreakdownView({
    super.key,
    required this.breakdown,
    this.payrollRunName,
    this.payPeriodName,
    this.requestedAmount,
    this.title = 'Approved Payroll Snapshot & Breakdown',
    this.projected = false,
  });

  @override
  Widget build(BuildContext context) {
    final breakdown = this.breakdown;
    if (breakdown == null) {
      return Card(
        margin: EdgeInsets.zero,
        shape: _cardShape,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Text(
              'No approved payroll snapshot available for this request.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _LedgerCard(
          breakdown: breakdown,
          title: title,
          payrollRunName: payrollRunName,
          payPeriodName: payPeriodName,
          requestedAmount: requestedAmount,
          projected: projected,
        ),
        if (breakdown.arrearsOwedItems.isNotEmpty)
          _ArrearsOwedCard(breakdown: breakdown),
        _CarriedForwardCard(breakdown: breakdown),
      ],
    );
  }
}

final _cardShape = RoundedSuperellipseBorder(
  borderRadius: BorderRadius.circular(16),
);

TextStyle? _amountStyle(TextStyle? base, {Color? color}) => base?.copyWith(
  fontWeight: FontWeight.bold,
  color: color,
  fontFeatures: _amountStyleFeatures,
);

// ── Card 1: the ledger ──────────────────────────────────────────────────────

class _LedgerRowData {
  final String label;
  final String? tag;
  final String? subtext;
  final double amount;

  /// Listed for information only: shown in brackets and left out of the totals.
  final bool informational;

  const _LedgerRowData({
    required this.label,
    this.tag,
    this.subtext,
    required this.amount,
    this.informational = false,
  });
}

class _LedgerCard extends StatelessWidget {
  final PayrollBreakdownModel breakdown;
  final String title;
  final String? payrollRunName;
  final String? payPeriodName;
  final double? requestedAmount;
  final bool projected;

  const _LedgerCard({
    required this.breakdown,
    required this.title,
    required this.payrollRunName,
    required this.payPeriodName,
    required this.requestedAmount,
    required this.projected,
  });

  List<_LedgerRowData> get _earningRows {
    final items = breakdown.benefitItems;
    return [
      if (breakdown.isEarnedBasis) ...[
        // Pay is built from the days the attendance earned; the days not paid
        // are listed so the gap to the full salary is explained.
        _LedgerRowData(
          label: 'Earned Salary',
          subtext:
              'Daily rate x paid days, of a '
              '${NumberFormat.decimalPattern().format(breakdown.grossSalary)} '
              'monthly salary',
          amount: breakdown.earnedSalary,
        ),
        for (final item in breakdown.unpaidAttendanceItems)
          _LedgerRowData(
            label: '${item.label} (not paid)',
            subtext: 'For information - not deducted',
            amount: item.amount,
            informational: true,
          ),
      ] else
        _LedgerRowData(
          label: 'Contractual Base Salary',
          subtext: 'Standard monthly base wage',
          amount: breakdown.grossSalary,
        ),
      if (items.isEmpty)
        _LedgerRowData(
          label: 'Allowances & Benefits',
          subtext: 'Housing, transport, overtime, perks',
          amount: breakdown.totalAllowance,
        )
      else
        for (final item in items)
          _LedgerRowData(
            label: item.label,
            subtext: 'Allowance / benefit',
            amount: item.amount,
          ),
    ];
  }

  List<_LedgerRowData> get _deductionRows {
    final attendance = breakdown.attendanceItems;
    final other = breakdown.otherDeductionItems;
    return [
      if (attendance.isEmpty)
        _LedgerRowData(
          label: 'Attendance Deductions',
          subtext: 'Absence, late arrival, half-day cuts',
          amount: breakdown.attendanceDeduction,
        )
      else
        for (final item in attendance)
          _LedgerRowData(
            label: item.label,
            subtext: 'Attendance penalty',
            amount: item.amount,
          ),
      if (other.isEmpty)
        const _LedgerRowData(
          label: 'Other Deductions',
          subtext: 'Tax, loan recovery, advances',
          amount: 0,
        )
      else
        for (final item in other)
          _LedgerRowData(
            label: item.label,
            tag: item.group,
            subtext: item.family == null
                ? 'Statutory & recovery'
                : item.family!.replaceAll('_', ' '),
            amount: item.amount,
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final payment = breakdown.payment;
    final period = payPeriodName == null || payPeriodName!.isEmpty
        ? 'Payroll Period'
        : '$payPeriodName Pay Period';
    final run = payrollRunName == null || payrollRunName!.isEmpty
        ? ''
        : ' • Run: $payrollRunName';

    _LedgerPanel earnings({required bool pinFooter}) => _LedgerPanel(
      pinFooter: pinFooter,
      title: 'Earnings & Additions',
      headTitle: 'Earning Head',
      color: _earningsColor(context),
      headerTotal: breakdown.grossPay,
      rows: _earningRows,
      footerLabel: 'Total Gross Pay',
      footerValue: breakdown.grossPay,
      deduction: false,
    );
    _LedgerPanel deductions({required bool pinFooter}) => _LedgerPanel(
      pinFooter: pinFooter,
      title: 'Deductions & Recoveries',
      headTitle: 'Deduction Head',
      color: _deductionsColor(context),
      headerTotal: breakdown.totalDeductions,
      rows: _deductionRows,
      footerLabel: 'Total Deductions',
      footerValue: breakdown.totalDeductions,
      deduction: true,
    );

    return Card(
      margin: EdgeInsets.zero,
      shape: _cardShape,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text('$period$run', style: textTheme.labelLarge),
                  ],
                ),
                if (projected)
                  GenericChip(
                    label: 'Estimate',
                    color: AppStatusColors.base(StatusTone.info),
                  )
                else
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Text('Payment Status:', style: textTheme.labelLarge),
                      SolidColorChip(
                        label: payment.isPaid ? 'Paid' : 'Unpaid',
                        color: AppStatusColors.base(
                          payment.isPaid ? StatusTone.success : StatusTone.warning,
                        ),
                        fontSize: textTheme.labelLarge?.fontSize,
                      ),
                      if (payment.paymentDate != null)
                        GenericChip(
                          label:
                              'Disbursed: '
                              '${dateFormat('dd MMM yyyy').format(payment.paymentDate!.toLocal())}',
                          color: AppStatusColors.base(StatusTone.neutral),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= _sideBySideBreakpoint) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: earnings(pinFooter: true)),
                      const VerticalDivider(width: 1),
                      Expanded(child: deductions(pinFooter: true)),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  earnings(pinFooter: false),
                  const Divider(height: 1),
                  deductions(pinFooter: false),
                ],
              );
            },
          ),
          _SettlementStrip(
            breakdown: breakdown,
            requestedAmount: requestedAmount,
          ),
        ],
      ),
    );
  }
}

/// One side of the ledger: a coloured header carrying the section total, the
/// rows, and a footer repeating it. With [pinFooter] the footer is pushed to the
/// bottom so two panels of different length still line up when shown side by
/// side; that needs a bounded height, so a stacked panel must not set it.
class _LedgerPanel extends StatelessWidget {
  final bool pinFooter;
  final String title;
  final String headTitle;
  final Color color;
  final double headerTotal;
  final List<_LedgerRowData> rows;
  final String footerLabel;
  final double footerValue;
  final bool deduction;

  const _LedgerPanel({
    required this.pinFooter,
    required this.title,
    required this.headTitle,
    required this.color,
    required this.headerTotal,
    required this.rows,
    required this.footerLabel,
    required this.footerValue,
    required this.deduction,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: color.withAlpha(30),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _AmountPill(amount: headerTotal, color: color),
            ],
          ),
        ),
        Container(
          color: context.statusColors.fill(StatusTone.neutral),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Expanded(child: Text(headTitle, style: textTheme.labelMedium)),
              Text('Amount', style: textTheme.labelMedium),
            ],
          ),
        ),
        for (final row in rows) ...[
          _LedgerRow(row: row, deduction: deduction),
          const Divider(height: 1),
        ],
        if (pinFooter) const Spacer(),
        Container(
          color: context.statusColors.fill(StatusTone.neutral),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  footerLabel.toUpperCase(),
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatPayrollAmount(footerValue),
                style: _amountStyle(textTheme.bodyMedium, color: color),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LedgerRow extends StatelessWidget {
  final _LedgerRowData row;
  final bool deduction;

  const _LedgerRow({required this.row, required this.deduction});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    Text(
                      row.label,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (row.tag != null)
                      GenericChip(
                        label: row.tag!,
                        color: AppStatusColors.base(StatusTone.neutral),
                      ),
                  ],
                ),
                if (row.subtext != null)
                  Text(row.subtext!, style: textTheme.labelMedium),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            row.informational
                ? '(${formatPayrollAmount(row.amount)})'
                : formatPayrollAmount(row.amount),
            style: row.informational
                ? textTheme.bodySmall?.copyWith(
                    color: context.statusColors.text(StatusTone.neutral),
                    fontStyle: FontStyle.italic,
                    fontFeatures: _amountStyleFeatures,
                  )
                : _amountStyle(
                    textTheme.bodySmall,
                    color: deduction && row.amount > 0
                        ? _deductionsColor(context)
                        : null,
                  ),
          ),
        ],
      ),
    );
  }
}

class _AmountPill extends StatelessWidget {
  final double amount;
  final Color color;

  const _AmountPill({required this.amount, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: color.withAlpha(120)),
        ),
        color: color.withAlpha(30),
      ),
      child: Text(
        formatPayrollAmount(amount),
        style: _amountStyle(
          Theme.of(context).textTheme.labelLarge,
          color: color,
        ),
      ),
    );
  }
}

/// Gross pay, deductions, the optional requested early payout and — set apart
/// on the right — the net payable salary.
class _SettlementStrip extends StatelessWidget {
  final PayrollBreakdownModel breakdown;
  final double? requestedAmount;

  const _SettlementStrip({
    required this.breakdown,
    required this.requestedAmount,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final requested = requestedAmount;

    Widget metric(String label, double value, {Color? color}) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label.toUpperCase(), style: textTheme.labelMedium),
          Text(
            formatPayrollAmount(value),
            style: _amountStyle(textTheme.bodyMedium, color: color),
          ),
        ],
      );
    }

    return Container(
      color: context.statusColors.fill(StatusTone.neutral),
      padding: const EdgeInsets.all(16),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        runSpacing: 12,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 12,
            children: [
              metric('Total Gross Pay', breakdown.grossPay),
              metric(
                'Total Deductions',
                breakdown.totalDeductions,
                color: _deductionsColor(context),
              ),
              if (requested != null && requested > 0)
                metric('Requested Early Payout', requested),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('NET PAYABLE SALARY', style: textTheme.labelMedium),
              Text(
                formatPayrollAmount(breakdown.netWage),
                style: _amountStyle(
                  textTheme.titleLarge,
                  color: _earningsColor(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Cards 2 and 3: arrears and carried forward ──────────────────────────────

/// Header of the two list cards: title and description on the left, a total
/// chip on the right.
class _ListCardHeader extends StatelessWidget {
  final String title;
  final String description;
  final Widget trailing;

  const _ListCardHeader({
    required this.title,
    required this.description,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 8,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                Text(
                  title.toUpperCase(),
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(description, style: textTheme.labelMedium),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

/// A numbered row of one of the two list cards.
class _NumberedItemRow extends StatelessWidget {
  final int number;
  final String label;
  final String? tag;
  final double amount;
  final Color amountColor;

  const _NumberedItemRow({
    required this.number,
    required this.label,
    this.tag,
    required this.amount,
    required this.amountColor,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Text('$number', style: textTheme.labelLarge),
          ),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 2,
              children: [
                Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (tag != null)
                  GenericChip(
                    label: tag!,
                    color: AppStatusColors.base(StatusTone.neutral),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            formatPayrollAmount(amount),
            style: _amountStyle(textTheme.bodySmall, color: amountColor),
          ),
        ],
      ),
    );
  }
}

class _ArrearsOwedCard extends StatelessWidget {
  final PayrollBreakdownModel breakdown;

  const _ArrearsOwedCard({required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final items = breakdown.arrearsOwedItems;
    return Card(
      margin: EdgeInsets.zero,
      shape: _cardShape,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ListCardHeader(
            title: 'Outstanding Brought Forward',
            description:
                breakdown.section('arrears_owed')?.description ??
                'Shortfalls from earlier periods that were still owed when '
                    'this one began.',
            trailing: GenericChip(
              label:
                  'Total Owed: ${formatPayrollAmount(breakdown.totalArrearsOwed)}',
              color: _deductionsColor(context),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _NumberedItemRow(
                    number: i + 1,
                    label: items[i].label,
                    amount: items[i].amount,
                    amountColor: _deductionsColor(context),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CarriedForwardCard extends StatelessWidget {
  final PayrollBreakdownModel breakdown;

  const _CarriedForwardCard({required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final items = breakdown.outstandingItems;
    final total = breakdown.totalOutstanding;
    return Card(
      margin: EdgeInsets.zero,
      shape: _cardShape,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ListCardHeader(
            title: 'Outstanding Deductions (Carried Forward)',
            description:
                breakdown.section('outstanding_this_month')?.description ??
                "Deductions that could not be fully recovered from this "
                    "month's salary.",
            trailing: GenericChip(
              label: 'Total Shortfall: ${formatPayrollAmount(total)}',
              color: total > 0
                  ? _carryColor(context)
                  : AppStatusColors.base(StatusTone.neutral),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: items.isEmpty
                ? Container(
                    padding: const EdgeInsets.all(12),
                    decoration: ShapeDecoration(
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      color: context.statusColors.fill(StatusTone.neutral),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Text(
                          "All deductions were fully recovered from this "
                          "period's earnings.",
                          style: textTheme.labelLarge,
                        ),
                        GenericChip(
                          label: '✓ No Balance Carried Forward',
                          color: AppStatusColors.base(StatusTone.success),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _NumberedItemRow(
                          number: i + 1,
                          label: items[i].label,
                          tag: items[i].group ?? 'Shortfall',
                          amount: items[i].amount != 0
                              ? items[i].amount
                              : items[i].carriedForward,
                          amountColor: _carryColor(context),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
