import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_run_simulation_models.dart';
import '../../../models/payroll/tax_summary_models.dart'
    show parseTaxBracketBreakdown;
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';
import '../utils/payroll_disbursement_utils.dart';
import '../utils/payroll_disbursement_widgets.dart';
import '../utils/payroll_run_widgets.dart';
import 'payroll_run_modals.dart';

void _sheet(BuildContext context, Widget child) {
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => child,
  );
}

/// What a simulation would pay: totals, the problems it hit, and every
/// employee's pay with an expandable breakdown. Used for a fresh simulation
/// and for a saved one alike.
class PayrollSimulationResultView extends StatefulWidget {
  final PayrollSimulationResult result;

  const PayrollSimulationResultView({super.key, required this.result});

  @override
  State<PayrollSimulationResultView> createState() =>
      _PayrollSimulationResultViewState();
}

class _PayrollSimulationResultViewState
    extends State<PayrollSimulationResultView> {
  static const int _pageSize = 40;

  final TextEditingController _search = TextEditingController();
  final Set<String> _locations = {};
  String? _expanded;
  int _limit = _pageSize;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = widget.result;
    final records = result.records;
    final summary = result.summary;
    final visible = [
      for (final r in records)
        if (r.matches(_search.text, _locations)) r,
    ];
    double gross = 0, deductions = 0, net = 0;
    for (final r in visible) {
      gross += r.grossSalary;
      deductions += r.totalDeductions;
      net += r.netSalary;
    }
    final shown = visible.take(_limit).toList(growable: false);
    final locations = result.locations;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KpiGrid(
          baseRatio: 1.35,
          tiles: [
            AnalyticsKpiTile(
              icon: Icons.groups_outlined,
              label: 'Employees',
              value:
                  '${summary.totalEmployees == 0 ? records.length : summary.totalEmployees}',
              color: AppTheme.primaryColor,
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Gross Pay',
              value: payrollMoney(summary.totalGrossPay),
              color: Colors.green,
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.remove_circle_outline_rounded,
              label: 'Deductions',
              value: payrollMoney(summary.totalDeductions),
              color: AppTheme.dangerColor,
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.payments_outlined,
              label: 'Net Pay',
              value: payrollMoney(summary.totalNetPay),
              color: Colors.blueGrey,
              showBorder: true,
            ),
          ],
        ),
        if (result.errors.isNotEmpty) ...[
          const SizedBox(height: 10),
          PayrollRunAlert(
            icon: Icons.error_outline_rounded,
            color: AppTheme.dangerColor,
            title:
                '${result.errors.length} employee(s) could not be calculated '
                'and are not in these totals',
            children: [
              for (final message in result.errors)
                Text('• $message', style: theme.textTheme.labelLarge),
            ],
          ),
        ],
        if (result.warnings.isNotEmpty) ...[
          const SizedBox(height: 10),
          PayrollRunAlert(
            icon: Icons.warning_amber_rounded,
            title: 'Check this before relying on the figures',
            children: [
              for (final message in result.warnings)
                Text('• $message', style: theme.textTheme.labelLarge),
            ],
          ),
        ],
        const SizedBox(height: 12),
        CustomTextFormField(
          controller: _search,
          isDense: true,
          hint: 'Search employees...',
          prefixIcon: const Icon(Icons.search_rounded, size: 18),
          maxLines: 1,
          onChanged: (_) => setState(() => _limit = _pageSize),
        ),
        if (locations.length > 1) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 6,
              children: [
                for (final name in locations)
                  FilterChip(
                    label: Text(name),
                    visualDensity: VisualDensity.compact,
                    selected: _locations.contains(name),
                    onSelected: (_) => setState(() {
                      if (!_locations.remove(name)) _locations.add(name);
                      _limit = _pageSize;
                    }),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            onPressed: visible.isEmpty
                ? null
                : () => _sheet(
                    context,
                    PayrollComponentBreakdownSheet(records: visible),
                  ),
            icon: const Icon(Icons.pie_chart_outline_rounded, size: 18),
            label: const Text('Component Breakdown'),
          ),
        ),
        const SizedBox(height: 4),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                records.isEmpty
                    ? 'No employee was calculated.'
                    : 'No matching employees.',
                style: theme.textTheme.labelLarge,
              ),
            ),
          ),
        for (final record in shown)
          _RecordTile(
            record: record,
            expanded: _expanded == record.employeeId,
            onToggle: () => setState(
              () => _expanded = _expanded == record.employeeId
                  ? null
                  : record.employeeId,
            ),
          ),
        if (visible.length > shown.length)
          Center(
            child: TextButton(
              onPressed: () => setState(() => _limit += _pageSize),
              child: Text('Show more (${visible.length - shown.length} left)'),
            ),
          ),
        if (visible.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(10),
            decoration: ShapeDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withAlpha(110),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  visible.length == records.length
                      ? 'Total (${records.length})'
                      : 'Shown (${visible.length} of ${records.length})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                _AmountRow(label: 'Gross', amount: gross),
                _AmountRow(
                  label: 'Deductions',
                  amount: deductions,
                  color: AppTheme.dangerColor,
                ),
                _AmountRow(label: 'Net', amount: net, bold: true),
              ],
            ),
          ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  final String label;
  final double amount;
  final Color? color;
  final bool bold;

  const _AmountRow({
    required this.label,
    required this.amount,
    this.color,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: color,
      fontWeight: bold ? FontWeight.bold : null,
    );
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(payrollMoney(amount), style: style),
      ],
    );
  }
}

class _RecordTile extends StatelessWidget {
  final PayrollSimulationRecord record;
  final bool expanded;
  final VoidCallback onToggle;

  const _RecordTile({
    required this.record,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_right_rounded,
                    size: 20,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          record.employeeName,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          [
                            record.employeeId,
                            if (record.designation.isNotEmpty)
                              record.designation,
                            if (record.location.isNotEmpty) record.location,
                          ].join(' · '),
                          style: theme.textTheme.labelLarge,
                        ),
                        Text(
                          'Gross ${payrollMoney(record.grossSalary)}  ·  '
                          'Ded. ${payrollMoney(record.totalDeductions)}',
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 2,
                    children: [
                      Text('Net', style: theme.textTheme.labelLarge),
                      Text(
                        payrollMoney(record.netSalary),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: theme.dividerColor),
            Padding(
              padding: const EdgeInsets.all(10),
              child: _RecordBreakdown(record: record),
            ),
          ],
        ],
      ),
    );
  }
}

/// One employee's pay, laid out the way the record sheet groups it.
class _RecordBreakdown extends StatelessWidget {
  final PayrollSimulationRecord record;

  const _RecordBreakdown({required this.record});

  Widget _list(
    BuildContext context,
    String title,
    Color color,
    List<MapEntry<String, double>> rows, {
    String? totalLabel,
    double total = 0,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(
          title.toUpperCase(),
          style: theme.textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (rows.isEmpty) Text('None', style: theme.textTheme.labelLarge),
        for (final row in rows) _AmountRow(label: row.key, amount: row.value),
        if (totalLabel != null)
          _AmountRow(label: totalLabel, amount: total, bold: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unpaid = record.unpaidRows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        _list(
          context,
          'Earnings',
          Colors.green,
          record.earningRows,
          totalLabel: 'Gross Salary',
          total: record.grossSalary,
        ),
        _list(
          context,
          'Deductions',
          AppTheme.dangerColor,
          record.deductionRows,
          totalLabel: 'Total Deductions',
          total: record.totalDeductions,
        ),
        _AmountRow(label: 'Net Salary', amount: record.netSalary, bold: true),
        _list(
          context,
          'Carried to Next Period',
          Colors.orange.shade800,
          record.carriedRows,
        ),
        if (unpaid.isNotEmpty)
          _list(context, 'Unpaid Days (not deducted)', Colors.blueGrey, unpaid),
        if (record.attendance.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final entry in record.attendance)
                GenericChip(
                  label: '${entry.label}: ${entry.value}',
                  color: Colors.blueGrey,
                  fontSize: theme.textTheme.labelLarge?.fontSize,
                ),
            ],
          ),
        Wrap(
          spacing: 8,
          children: [
            // Shown only when there is something to open.
            if (record.outstandingItems.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => _sheet(
                  context,
                  PayrollOutstandingItemsSheet(
                    employeeName: record.employeeName,
                    items: record.outstandingItems,
                  ),
                ),
                icon: const Icon(Icons.assignment_late_outlined, size: 18),
                label: const Text('Carried'),
              ),
            if (record.lineItems.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => _sheet(
                  context,
                  PayrollLineItemsSheet(
                    employeeName: record.employeeName,
                    items: record.lineItems,
                  ),
                ),
                icon: const Icon(Icons.list_alt_rounded, size: 18),
                label: Text('Line items (${record.lineItems.length})'),
              ),
          ],
        ),
      ],
    );
  }
}

// ── Line items ──────────────────────────────────────────────────────────────

/// Every amount added to or taken from one employee's pay, with the formula
/// behind it and, for progressive tax, the bracket table.
class PayrollLineItemsSheet extends StatelessWidget {
  final String employeeName;
  final List<PayrollLineItem> items;

  const PayrollLineItemsSheet({
    super.key,
    required this.employeeName,
    required this.items,
  });

  static Color _toneColor(String tone) => switch (tone) {
    'deduction' => AppTheme.dangerColor,
    'bonus' => Colors.green,
    'exemption' => Colors.blue,
    'tax' => Colors.orange.shade800,
    _ => Colors.blueGrey,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PayrollRunSheet(
      icon: Icons.list_alt_rounded,
      title: 'Payroll Line Items',
      children: [
        Text(
          '$employeeName · ${items.length} item(s)',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: PayrollNote(
              icon: Icons.description_outlined,
              text:
                  'This employee has no detailed line items for this payroll '
                  'period.',
            ),
          ),
        for (final item in items)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.all(10),
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: theme.dividerColor),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Row(
                  children: [
                    GenericChip(
                      label: item.typeLabel,
                      color: _toneColor(item.tone),
                      fontSize: theme.textTheme.labelLarge?.fontSize,
                    ),
                    const Spacer(),
                    Text(
                      '${item.isDeduction ? '-' : '+'} '
                      '${payrollMoney(item.amount)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: item.isDeduction
                            ? AppTheme.dangerColor
                            : Colors.green,
                      ),
                    ),
                  ],
                ),
                if (item.title.isNotEmpty && !item.isProgressiveTax)
                  Text(
                    item.title,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                if (item.isProgressiveTax)
                  Text(
                    item.title,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                if (item.explanation.isNotEmpty)
                  Text(item.explanation, style: theme.textTheme.labelLarge),
                if (item.isProgressiveTax &&
                    item.description.contains('Total breakdown'))
                  _TaxBrackets(description: item.description),
                if (item.formula.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: ShapeDecoration(
                      color: Colors.amber.withAlpha(36),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      item.formula,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TaxBrackets extends StatelessWidget {
  final String description;

  const _TaxBrackets({required this.description});

  @override
  Widget build(BuildContext context) {
    final rows = parseTaxBracketBreakdown(description);
    if (rows == null || rows.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final total = rows.fold<double>(0, (sum, r) => sum + r.taxAmount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        for (final row in rows)
          Row(
            children: [
              Expanded(
                child: Text(
                  '${row.bracketName} · ${row.taxRate.toStringAsFixed(1)}% of '
                  '${payrollMoney(row.taxableAmount)}',
                  style: theme.textTheme.labelLarge,
                ),
              ),
              Text(
                payrollMoney(row.taxAmount),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: row.taxAmount > 0 ? AppTheme.dangerColor : null,
                ),
              ),
            ],
          ),
        _AmountRow(
          label: 'Total Tax',
          amount: total,
          color: AppTheme.dangerColor,
          bold: true,
        ),
      ],
    );
  }
}

// ── Outstanding ─────────────────────────────────────────────────────────────

/// Deductions an earlier salary could not cover, owed going forward.
class PayrollOutstandingItemsSheet extends StatelessWidget {
  final String employeeName;
  final List<PayrollOutstandingItem> items;

  const PayrollOutstandingItemsSheet({
    super.key,
    required this.employeeName,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PayrollRunSheet(
      icon: Icons.assignment_late_outlined,
      title: 'Outstanding Items',
      shrinkWrap: true,
      children: [
        Text(employeeName, style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        if (items.isEmpty)
          const PayrollNote(
            icon: Icons.assignment_turned_in_outlined,
            text: 'This employee has no outstanding deductions.',
          ),
        for (final item in items)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.all(10),
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: theme.dividerColor),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.payPeriodName.isEmpty ? '—' : item.payPeriodName,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      payrollMoney(item.totalOutstanding),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ],
                ),
                if (item.location.isNotEmpty)
                  Text(item.location, style: theme.textTheme.labelLarge),
                if (item.outstanding.isEmpty)
                  Text(
                    'No details available',
                    style: theme.textTheme.labelLarge,
                  ),
                for (final entry in item.outstanding.entries)
                  _AmountRow(label: entry.key, amount: entry.value),
              ],
            ),
          ),
      ],
    );
  }
}

// ── Component breakdown ─────────────────────────────────────────────────────

/// Totals per pay component across the simulated employees, each expandable
/// to its figures (average, range, participation) and who carries it.
class PayrollComponentBreakdownSheet extends StatefulWidget {
  final List<PayrollSimulationRecord> records;

  const PayrollComponentBreakdownSheet({super.key, required this.records});

  @override
  State<PayrollComponentBreakdownSheet> createState() =>
      _PayrollComponentBreakdownSheetState();
}

class _PayrollComponentBreakdownSheetState
    extends State<PayrollComponentBreakdownSheet> {
  late final List<PayrollComponentTotal> _components =
      buildPayrollComponentBreakdown(widget.records);
  String? _expanded;

  @override
  Widget build(BuildContext context) {
    double credits = 0, deductions = 0;
    var creditCount = 0, deductionCount = 0;
    for (final c in _components) {
      if (c.isDeduction) {
        deductions += c.total;
        deductionCount++;
      } else {
        credits += c.total;
        creditCount++;
      }
    }
    final everyone = widget.records.length;

    return PayrollRunSheet(
      icon: Icons.pie_chart_outline_rounded,
      title: 'Payroll Component Breakdown',
      children: [
        if (_components.isEmpty)
          const PayrollNote(
            icon: Icons.info_outline_rounded,
            text: 'No component breakdown available.',
          )
        else
          KpiGrid(
            baseRatio: 1.35,
            tiles: [
              AnalyticsKpiTile(
                icon: Icons.add_circle_outline_rounded,
                label: 'Total Allowances',
                value: payrollMoney(credits),
                detail: '$creditCount active components',
                color: Colors.green,
                showBorder: true,
              ),
              AnalyticsKpiTile(
                icon: Icons.remove_circle_outline_rounded,
                label: 'Total Deductions',
                value: payrollMoney(deductions),
                detail: '$deductionCount active components',
                color: AppTheme.dangerColor,
                showBorder: true,
              ),
            ],
          ),
        const SizedBox(height: 8),
        for (final component in _components)
          _ComponentTile(
            component: component,
            share: component.isDeduction
                ? (deductions > 0 ? component.total / deductions : 0)
                : (credits > 0 ? component.total / credits : 0),
            everyone: everyone,
            expanded: _expanded == component.key,
            onToggle: () => setState(
              () =>
                  _expanded = _expanded == component.key ? null : component.key,
            ),
          ),
      ],
    );
  }
}

class _ComponentTile extends StatelessWidget {
  final PayrollComponentTotal component;
  final double share;
  final int everyone;
  final bool expanded;
  final VoidCallback onToggle;

  const _ComponentTile({
    required this.component,
    required this.share,
    required this.everyone,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = component.isDeduction ? AppTheme.dangerColor : Colors.green;
    final count = component.employees.length;
    final participation = everyone > 0 ? count / everyone * 100 : 0;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      GenericChip(
                        label: component.category,
                        color: component.isDeduction
                            ? Colors.blueGrey
                            : AppTheme.primaryColor,
                        fontSize: theme.textTheme.labelLarge?.fontSize,
                      ),
                      const Spacer(),
                      Text(
                        payrollMoney(component.total),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Icon(
                        expanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 20,
                      ),
                    ],
                  ),
                  Text(
                    '${component.name}  ($count '
                    '${count == 1 ? 'employee' : 'employees'})',
                    style: theme.textTheme.bodySmall,
                  ),
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: share.clamp(0, 1).toDouble(),
                            minHeight: 6,
                            color: color,
                            backgroundColor: theme.dividerColor,
                          ),
                        ),
                      ),
                      Text(
                        '${(share * 100).toStringAsFixed(0)}%',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: theme.dividerColor),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  _AmountRow(
                    label: 'Total Sum',
                    amount: component.total,
                    color: color,
                    bold: true,
                  ),
                  _AmountRow(label: 'Average', amount: component.average),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Min / Max Range',
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      Text(
                        '${payrollMoney(component.lowest)} - '
                        '${payrollMoney(component.highest)}',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Participation',
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      Text(
                        '$count / $everyone '
                        '(${participation.toStringAsFixed(1)}%)',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'CONTRIBUTING EMPLOYEES',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (final (index, e) in component.employees.indexed)
                    _AmountRow(
                      label:
                          '${index + 1}. ${e.employeeName} (${e.employeeId})',
                      amount: e.amount,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
