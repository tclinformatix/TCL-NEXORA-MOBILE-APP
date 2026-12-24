import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/purchase_order_analytics_models.dart';
import '../../../models/procurementManagement/purchase_order_models.dart';
import '../../../providers/procurementManagementProviders/purchase_order_details_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/erp/erp_record_page.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/general/chips.dart';
import 'purchase_order_form_widgets.dart';
import 'purchase_order_text.dart';

// ── Frames ──────────────────────────────────────────────────────────────────

/// A card with a titled header, as each panel of the page is.
class PoPanelCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? trailing;
  final List<Widget> children;

  const PoPanelCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.trailing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: erpCardMargin,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.poTitle?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (trailing != null)
                  Flexible(
                    child: Text(
                      trailing!,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.poSmall,
                    ),
                  ),
              ],
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Loading, failure and empty states around what a panel holds.
class PoPanelBody<T> extends StatelessWidget {
  final PoPanel<T> panel;
  final VoidCallback onRetry;
  final bool Function(T data)? isEmpty;
  final String emptyText;
  final List<Widget> Function(T data) builder;

  const PoPanelBody({
    super.key,
    required this.panel,
    required this.onRetry,
    this.isEmpty,
    this.emptyText = 'Nothing to show yet.',
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = panel.data;
    if (panel.status == DataUiStatus.error && data == null) {
      return Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppTheme.dangerColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              panel.error ?? 'Something went wrong',
              style: theme.textTheme.poSmall,
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      );
    }
    if (data == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (isEmpty?.call(data) ?? false) {
      return Text(emptyText, style: theme.textTheme.poSmall);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: builder(data),
    );
  }
}

/// A heading above a group of panels.
class PoHeading extends StatelessWidget {
  final String text;

  const PoHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        letterSpacing: 0.8,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).hintColor,
      ),
    ),
  );
}

/// One figure with its caption.
class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  final Color? color;

  const _Stat(this.label, this.value, {this.sub, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.poSmall),
          Text(
            value,
            style: theme.textTheme.poTitle?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          if (sub != null) Text(sub!, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

/// Figures side by side, two to a row.
class _StatGrid extends StatelessWidget {
  final List<_Stat> stats;

  const _StatGrid(this.stats);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - 8) / 2;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final stat in stats) SizedBox(width: width, child: stat),
        ],
      );
    },
  );
}

Color _documentColor(String status) => switch (status.toUpperCase()) {
  'DRAFT' => Colors.grey,
  'REJECTED' || 'CANCELLED' || 'VOID' || 'VOIDED' => AppTheme.dangerColor,
  'APPROVED' ||
  'POSTED' ||
  'COMPLETED' ||
  'RECEIVED' ||
  'CLOSED' ||
  'PAID' ||
  'ACCEPTED' => Colors.green,
  final s when s.contains('PENDING') || s.contains('PARTIAL') => Colors.orange,
  _ => AppTheme.primaryColor,
};

String _humanise(String status) => status.isEmpty
    ? '—'
    : status
          .toLowerCase()
          .split('_')
          .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' ');

String _money(String currency, double value) =>
    currency.isEmpty ? erpMoney(value) : '$currency ${erpMoney(value)}';

// ── Financial summary ───────────────────────────────────────────────────────

/// Everything the web's financial summary says, as the cards of one tab: the
/// money in four figures, where it goes, the rates the lines were taxed at and
/// how the total builds up.
List<Widget> poFinancialSummary(
  BuildContext context,
  PurchaseOrderRecord record,
) {
  final theme = Theme.of(context);
  final currency = record.purchaseCurrencyCode;
  final taxable = poRound(record.subtotal - record.discountAmount);
  final deducted = record.adjustmentsDeducted;
  final computed = PoTotals.of([
    for (final line in record.lines) line.figures,
  ], record.adjustments);
  final mismatch =
      record.lines.isNotEmpty &&
      ((computed.linesTotal - record.linesTotal).abs() > 0.0005 ||
          (computed.grandTotal - record.grandTotal).abs() > 0.0005);

  Widget bar() {
    final parts = [
      ('Payable', record.grandTotal, AppTheme.primaryColor),
      ('AIT withheld', record.aitAmount, Colors.orange),
      ('Discounts & deductions', record.discountAmount + deducted, Colors.red),
    ].where((part) => part.$2 > 0).toList();
    final sum = parts.fold<double>(0, (a, p) => a + p.$2);
    if (sum <= 0) {
      return Text('Nothing to show yet.', style: theme.textTheme.poSmall);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Row(
            children: [
              for (final part in parts)
                Expanded(
                  flex: (part.$2 / sum * 1000).round().clamp(1, 1000),
                  child: Container(height: 12, color: part.$3),
                ),
            ],
          ),
        ),
        for (final part in parts)
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: part.$3,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  part.$1 == 'Payable' && record.isEmployeeSettled
                      ? 'To settle with the buyer'
                      : part.$1 == 'Payable'
                      ? 'Payable to supplier'
                      : part.$1,
                  style: theme.textTheme.poSmall,
                ),
              ),
              Text(
                '${_money(currency, part.$2)} '
                '(${poPercent(part.$2 / sum * 100)})',
                style: theme.textTheme.poSmall,
              ),
            ],
          ),
      ],
    );
  }

  /// "Default 15% · 2 of 3 lines match" with the mix of rates in use.
  Widget rates(String label, double standard, Iterable<double> used) {
    final counts = <double, int>{};
    for (final rate in used) {
      counts.update(poRound(rate), (c) => c + 1, ifAbsent: () => 1);
    }
    final total = used.length;
    final matching = counts[poRound(standard)] ?? 0;
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          '$label · default ${poPercent(standard)}',
          style: theme.textTheme.labelLarge,
        ),
        if (total == 0)
          Text('No lines yet.', style: theme.textTheme.poSmall)
        else if (matching == total)
          Text(
            'All $total line${total == 1 ? '' : 's'} match the default.',
            style: theme.textTheme.poSmall,
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final entry in entries)
                OutlinedChip(
                  label: '${poPercent(entry.key)} × ${entry.value}',
                  color: entry.key == poRound(standard)
                      ? Colors.blueGrey
                      : Colors.orange,
                ),
            ],
          ),
      ],
    );
  }

  return [
    if (mismatch)
      Card(
        margin: erpCardMargin,
        color: Colors.orange.withValues(alpha: 0.12),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orange),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'The saved totals do not match the line items: the lines '
                  'come to ${_money(currency, computed.linesTotal)} '
                  '(${_money(currency, computed.grandTotal)} net), but the '
                  'order says ${_money(currency, record.linesTotal)} '
                  '(${_money(currency, record.grandTotal)} net).',
                  style: theme.textTheme.poSmall,
                ),
              ),
            ],
          ),
        ),
      ),
    PoPanelCard(
      icon: Icons.account_balance_wallet_outlined,
      color: AppTheme.primaryColor,
      title: 'Financial Summary',
      trailing: currency.isEmpty ? null : currency,
      children: [
        _StatGrid([
          _Stat(
            record.isEmployeeSettled ? 'To settle' : 'Net payable',
            erpMoney(record.grandTotal),
            color: AppTheme.primaryColor,
          ),
          _Stat(
            'Subtotal after VAT',
            erpMoney(
              record.subtotalAfterVat != 0
                  ? record.subtotalAfterVat
                  : poRound(taxable + record.vatAmount),
            ),
          ),
          _Stat(
            'Input VAT',
            erpMoney(record.vatAmount),
            sub:
                'effective ${poPercent(poEffectivePercent(record.vatAmount, taxable))}',
          ),
          _Stat(
            'AIT withheld',
            erpMoney(record.aitAmount),
            sub:
                'effective ${poPercent(poEffectivePercent(record.aitAmount, taxable))}',
          ),
        ]),
      ],
    ),
    PoPanelCard(
      icon: Icons.donut_small_outlined,
      color: Colors.teal,
      title: 'Where the money goes',
      children: [bar()],
    ),
    PoPanelCard(
      icon: Icons.percent_rounded,
      color: Colors.deepPurple,
      title: 'Rates used on lines',
      children: [
        rates('VAT', record.defaultVatPercentage, [
          for (final line in record.lines) line.vatPercentage,
        ]),
        rates('AIT', record.defaultAitPercentage, [
          for (final line in record.lines) line.aitPercentage,
        ]),
      ],
    ),
    PoPanelCard(
      icon: Icons.calculate_outlined,
      color: AppTheme.secondaryColor,
      title: 'How the total is built',
      children: [
        PoTotalsWaterfall.fromRecord(record),
        if (record.stockCostTotal != null)
          Text(
            'Cost of the goods in stock: '
            '${_money(currency, record.stockCostTotal!)}',
            style: theme.textTheme.poSmall,
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => showPoTotalExplanation(context),
            icon: const Icon(Icons.help_outline_rounded, size: 18),
            label: const Text('How is it built?'),
          ),
        ),
      ],
    ),
  ];
}

// ── Fulfilment ──────────────────────────────────────────────────────────────

/// How much of what was ordered has been received and billed.
class PoFulfilmentCard extends StatelessWidget {
  final PurchaseOrderRecord record;

  const PoFulfilmentCard({super.key, required this.record});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ordered = record.lines.fold<double>(0, (a, l) => a + l.quantity);
    final received = record.lines.fold<double>(
      0,
      (a, l) => a + l.receivedQuantity,
    );
    final billed = record.lines.fold<double>(0, (a, l) => a + l.billedQuantity);
    Widget progress(String label, double done, Color color) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: theme.textTheme.poBody)),
            Text(
              '${erpAmount(done)} of ${erpAmount(ordered)}',
              style: theme.textTheme.poSmall,
            ),
          ],
        ),
        LinearProgressIndicator(
          value: ordered > 0 ? (done / ordered).clamp(0, 1).toDouble() : 0,
          minHeight: 6,
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ],
    );
    return PoPanelCard(
      icon: Icons.inventory_rounded,
      color: Colors.teal,
      title: 'Fulfilment',
      trailing: '${erpAmount(ordered)} ordered',
      children: [
        progress('Received', received, Colors.teal),
        progress('Billed', billed, AppTheme.primaryColor),
        for (final line in record.lines)
          Text(
            '${line.lineNo}. ${line.itemName}: received '
            '${erpAmount(line.receivedQuantity)}, billed '
            '${erpAmount(line.billedQuantity)} of ${erpAmount(line.quantity)}'
            '${line.unit.isEmpty ? '' : ' ${line.unit}'}',
            style: theme.textTheme.poSmall,
          ),
      ],
    );
  }
}

// ── Insights ────────────────────────────────────────────────────────────────

/// The planned budget rate against the rate this order pays.
class PoBudgetPanel extends StatelessWidget {
  final PoPanel<PoBudgetComparison> panel;
  final VoidCallback onRetry;

  const PoBudgetPanel({super.key, required this.panel, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PoPanelCard(
      icon: Icons.stacked_bar_chart_rounded,
      color: Colors.indigo,
      title: 'Budget Variance',
      trailing: panel.data?.currencyCode,
      children: [
        PoPanelBody<PoBudgetComparison>(
          panel: panel,
          onRetry: onRetry,
          isEmpty: (data) => !data.hasAnyBudget,
          emptyText:
              'No budget baseline for this order: direct purchases and general '
              'items have nothing to compare against.',
          builder: (data) {
            final summary = data.summary;
            final over = summary.isOver;
            final color = over ? AppTheme.dangerColor : Colors.green;
            final currency = data.currencyCode;
            return [
              _StatGrid([
                _Stat('Planned', _money(currency, summary.plannedValue)),
                _Stat('This order', _money(currency, summary.actualValue)),
                _Stat(
                  over ? 'Over budget' : 'Under budget',
                  _money(currency, summary.variance.abs()),
                  color: color,
                  sub: summary.variancePct == null
                      ? null
                      : '${summary.variancePct!.abs().toStringAsFixed(1)}%',
                ),
                _Stat(
                  'Lines',
                  '${summary.budgetedLineCount} budgeted',
                  sub:
                      '${summary.overBudgetLineCount} over · '
                      '${summary.unbudgetedLineCount} without budget',
                ),
              ]),
              if (data.budgeted.isNotEmpty)
                AppBarChart(
                  data: [
                    for (final line in data.budgeted)
                      ChartDataPoint(
                        name: line.itemName,
                        value: line.variancePct ?? 0,
                        color: line.variance > 0
                            ? AppTheme.dangerColor
                            : Colors.green,
                      ),
                  ],
                  fallbackColor: Colors.indigo,
                  swapAxes: true,
                  valueFormatter: (value) => '${value.toStringAsFixed(1)}%',
                  emptyLabel: 'No budgeted lines',
                ),
              if (data.budgeted.isNotEmpty)
                Text(
                  'Variance of the rate this order pays against the planned '
                  'rate, per line.',
                  style: theme.textTheme.poSmall,
                ),
              for (final line in data.lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              line.itemName,
                              style: theme.textTheme.poBody,
                            ),
                          ),
                          if (!line.hasBudget)
                            const OutlinedChip(
                              label: 'No budget',
                              color: Colors.blueGrey,
                            )
                          else
                            GenericChip(
                              label: line.variance > 0
                                  ? 'Over budget'
                                  : 'Within budget',
                              color: line.variance > 0
                                  ? AppTheme.dangerColor
                                  : Colors.green,
                            ),
                        ],
                      ),
                      if (line.hasBudget)
                        Text(
                          'Planned ${erpMoney(line.plannedRate)} · pays '
                          '${erpMoney(line.purchaseRate)} · '
                          '${line.variance > 0 ? '+' : '−'}'
                          '${erpMoney(line.variance.abs())}'
                          '${line.variancePct == null ? '' : ' (${line.variancePct!.toStringAsFixed(1)}%)'}',
                          style: theme.textTheme.poSmall,
                        ),
                      if (line.uomMismatch)
                        Text(
                          'The order uses ${line.orderUom}; the budget is in '
                          '${line.budgetUom}, so the rates are not directly '
                          'comparable.',
                          style: theme.textTheme.poSmall?.copyWith(
                            color: Colors.orange.shade800,
                          ),
                        ),
                    ],
                  ),
                ),
            ];
          },
        ),
      ],
    );
  }
}

/// Every item of the order, with a way to see what it cost before.
class PoPriceIntelligencePanel extends StatelessWidget {
  final PurchaseOrderRecord record;
  final void Function(PoLine line) onCompare;

  const PoPriceIntelligencePanel({
    super.key,
    required this.record,
    required this.onCompare,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = record.lines.where((l) => l.itemId.isNotEmpty).toList();
    return PoPanelCard(
      icon: Icons.insights_rounded,
      color: Colors.teal,
      title: 'Price Intelligence',
      children: [
        Text(
          'What each item cost on earlier committed purchases, by supplier and '
          'over time.',
          style: theme.textTheme.poSmall,
        ),
        if (lines.isEmpty)
          Text('No items yet.', style: theme.textTheme.poSmall),
        for (final line in lines)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(line.itemName, style: theme.textTheme.poBody),
                    Text(
                      'This order: ${erpMoney(line.unitPrice)}'
                      '${line.unit.isEmpty ? '' : ' / ${line.unit}'}',
                      style: theme.textTheme.poSmall,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => onCompare(line),
                child: const Text('Compare'),
              ),
            ],
          ),
      ],
    );
  }
}

// ── Accounting ──────────────────────────────────────────────────────────────

class _VoucherChip extends StatelessWidget {
  final PoVoucherRef voucher;

  /// Opens the voucher; the chip is not tappable without it.
  final ValueChanged<String>? onOpen;

  const _VoucherChip(this.voucher, {this.onOpen});

  @override
  Widget build(BuildContext context) {
    if (!voucher.exists) {
      return const OutlinedChip(label: 'No voucher', color: Colors.blueGrey);
    }
    final chip = GenericChip(
      label: voucher.status.isEmpty
          ? voucher.label
          : '${voucher.label} · ${_humanise(voucher.status)}',
      color: _documentColor(voucher.status),
    );
    return onOpen == null
        ? chip
        : InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onOpen!(voucher.id),
            child: chip,
          );
  }
}

/// Receipts and bills made against the order, and how much is paid.
class PoAccountingPanel extends StatelessWidget {
  final PoPanel<PoAccountingSummary> panel;
  final String currency;
  final VoidCallback onRetry;

  /// Open a vendor bill / a voucher by id. Null when the viewer may not, or
  /// the page is not there: the number is then plain text.
  final ValueChanged<String>? onOpenBill;
  final ValueChanged<String>? onOpenVoucher;

  const PoAccountingPanel({
    super.key,
    required this.panel,
    required this.currency,
    required this.onRetry,
    this.onOpenBill,
    this.onOpenVoucher,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PoPanelCard(
      icon: Icons.account_balance_outlined,
      color: Colors.brown,
      title: 'Accounting',
      children: [
        PoPanelBody<PoAccountingSummary>(
          panel: panel,
          onRetry: onRetry,
          isEmpty: (data) =>
              data.progress == null &&
              data.receipts.isEmpty &&
              data.bills.isEmpty,
          emptyText: 'No goods receipt or vendor bill yet.',
          builder: (data) {
            final progress = data.progress;
            return [
              if (progress != null) ...[
                _StatGrid([
                  _Stat(
                    'Total payable',
                    _money(currency, progress.totalPayable),
                  ),
                  _Stat('Billed', _money(currency, progress.billed)),
                  _Stat('Settled', _money(currency, progress.settled)),
                  _Stat(
                    'Outstanding',
                    _money(currency, progress.outstanding),
                    color: progress.outstanding > 0 ? Colors.orange : null,
                  ),
                ]),
                LinearProgressIndicator(
                  value: progress.totalPayable > 0
                      ? (progress.settled / progress.totalPayable)
                            .clamp(0, 1)
                            .toDouble()
                      : 0,
                  minHeight: 6,
                  color: Colors.green,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
              if (data.receipts.isNotEmpty) ...[
                Text(
                  'Goods receipts (${data.receipts.length})',
                  style: theme.textTheme.labelLarge,
                ),
                for (final receipt in data.receipts)
                  _documentRow(
                    context,
                    title: receipt.grnNo,
                    status: receipt.status,
                    amount: _money(currency, receipt.value),
                    voucher: receipt.voucher,
                    onOpenVoucher: onOpenVoucher,
                  ),
              ],
              if (data.bills.isNotEmpty) ...[
                Text(
                  'Vendor bills (${data.bills.length})',
                  style: theme.textTheme.labelLarge,
                ),
                for (final bill in data.bills)
                  _documentRow(
                    context,
                    title: bill.invoiceNo.isEmpty
                        ? bill.billNo
                        : '${bill.billNo} · ${bill.invoiceNo}',
                    status: bill.paymentStatus,
                    amount:
                        '${_money(currency, bill.settled)} of '
                        '${_money(currency, bill.payable)}',
                    voucher: bill.voucher,
                    onOpen: onOpenBill == null || bill.id.isEmpty
                        ? null
                        : () => onOpenBill!(bill.id),
                    onOpenVoucher: onOpenVoucher,
                  ),
              ],
            ];
          },
        ),
      ],
    );
  }
}

Widget _documentRow(
  BuildContext context, {
  required String title,
  required String status,
  required String amount,
  PoVoucherRef? voucher,
  VoidCallback? onOpen,
  ValueChanged<String>? onOpenVoucher,
}) {
  final theme = Theme.of(context);
  final row = Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      border: Border.all(color: theme.dividerColor),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.poBody?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(amount, style: theme.textTheme.poSmall),
          ],
        ),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            if (status.isNotEmpty)
              GenericChip(
                label: _humanise(status),
                color: _documentColor(status),
              ),
            if (voucher != null) _VoucherChip(voucher, onOpen: onOpenVoucher),
          ],
        ),
      ],
    ),
  );
  return onOpen == null
      ? row
      : InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onOpen,
          child: row,
        );
}

// ── Employee settlement ─────────────────────────────────────────────────────

/// How an employee-paid purchase stands with the buyer.
class PoSettlementPanel extends StatelessWidget {
  final PoPanel<PoEmployeeSettlement> panel;
  final String currency;
  final VoidCallback onRetry;

  const PoSettlementPanel({
    super.key,
    required this.panel,
    required this.currency,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PoPanelCard(
      icon: Icons.account_balance_wallet_outlined,
      color: Colors.deepOrange,
      title: 'Employee Settlement',
      trailing: panel.data?.employeeName,
      children: [
        PoPanelBody<PoEmployeeSettlement>(
          panel: panel,
          onRetry: onRetry,
          builder: (data) {
            final balance = data.balance;
            final name = data.employeeName.isEmpty
                ? 'the buyer'
                : data.employeeName;
            final (IconData, Color, String) banner = balance == null
                ? (
                    Icons.info_outline_rounded,
                    Colors.blueGrey,
                    'No employee account is set up for this company, so what '
                        'is owed cannot be worked out yet.',
                  )
                : balance.companyOwesEmployee
                ? (
                    Icons.arrow_circle_up_rounded,
                    Colors.orange,
                    'The company owes $name '
                        '${_money(currency, balance.amountToSettle)}.',
                  )
                : balance.employeeHoldsAdvance
                ? (
                    Icons.arrow_circle_down_rounded,
                    Colors.blue,
                    '$name holds an advance of '
                        '${_money(currency, balance.amountToSettle)}.',
                  )
                : (
                    Icons.check_circle_outline_rounded,
                    Colors.green,
                    'Settled: nothing is owed either way.',
                  );
            return [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: banner.$2.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(banner.$1, color: banner.$2),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(banner.$3, style: theme.textTheme.poBody),
                    ),
                  ],
                ),
              ),
              _StatGrid([
                _Stat('Order total', _money(currency, data.grandTotal)),
                if (balance != null) ...[
                  _Stat('Debited', _money(currency, balance.totalDebit)),
                  _Stat('Credited', _money(currency, balance.totalCredit)),
                ],
              ]),
              if (data.shops.isNotEmpty) ...[
                Text(
                  'Shop bills (${data.shops.length})',
                  style: theme.textTheme.labelLarge,
                ),
                for (final shop in data.shops)
                  _documentRow(
                    context,
                    title: shop.document.isEmpty
                        ? shop.shop
                        : '${shop.shop} — ${shop.document}',
                    status: shop.fullyReceived ? 'RECEIVED' : 'PENDING',
                    amount:
                        '${shop.lineCount} item'
                        '${shop.lineCount == 1 ? '' : 's'} · '
                        '${_money(currency, shop.orderedTotal)}',
                  ),
              ],
              if (data.receipts.isNotEmpty) ...[
                Text(
                  'Receipts and vouchers (${data.receipts.length})',
                  style: theme.textTheme.labelLarge,
                ),
                for (final receipt in data.receipts)
                  _documentRow(
                    context,
                    title: receipt.grnNo,
                    status: receipt.status,
                    amount: erpDate(receipt.date),
                    voucher: receipt.voucher,
                  ),
              ],
              if (data.payments.isNotEmpty) ...[
                Text(
                  'Payments (${data.payments.length})',
                  style: theme.textTheme.labelLarge,
                ),
                for (final payment in data.payments)
                  _documentRow(
                    context,
                    title: payment.paymentNo,
                    status: payment.status,
                    amount:
                        '${_money(currency, payment.amount)} · '
                        '${_humanise(payment.method)}',
                  ),
              ],
            ];
          },
        ),
      ],
    );
  }
}

// ── Stock consumed and moved ────────────────────────────────────────────────

/// What was issued from the stock the order brought in.
class PoConsumptionPanel extends StatelessWidget {
  final PoPanel<PoConsumption> panel;
  final VoidCallback onRetry;

  const PoConsumptionPanel({
    super.key,
    required this.panel,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) => PoPanelCard(
    icon: Icons.output_rounded,
    color: Colors.blueGrey,
    title: 'Material Issues (Consumption)',
    trailing: panel.data == null || panel.data!.rows.isEmpty
        ? null
        : 'Qty ${erpAmount(panel.data!.totalQuantity)} · '
              '${erpMoney(panel.data!.totalValue)}',
    children: [
      PoPanelBody<PoConsumption>(
        panel: panel,
        onRetry: onRetry,
        isEmpty: (data) => data.rows.isEmpty,
        emptyText: 'No material has been issued against this order yet.',
        builder: (data) => [
          for (final row in data.rows)
            ErpCard(
              tag: row.issueNo,
              tagColor: Colors.blueGrey,
              title: row.itemSku.isEmpty
                  ? row.itemName
                  : '${row.itemName} (${row.itemSku})',
              status: (
                label: _humanise(row.status),
                color: _documentColor(row.status),
              ),
              details: [
                CardDetail('Date', erpDate(row.issueDate)),
                CardDetail('Warehouse', erpOrDash(row.warehouse)),
                CardDetail('Cost Center', erpOrDash(row.costCenter)),
                CardDetail('Receipt', erpOrDash(row.grnNo)),
                CardDetail('Quantity', erpAmount(row.quantity)),
                CardDetail('Value', erpMoney(row.totalCost)),
                CardDetail(
                  'Voucher',
                  row.voucher.exists ? row.voucher.label : '—',
                ),
              ],
            ),
        ],
      ),
    ],
  );
}

/// What was moved to another warehouse from the stock the order brought in.
class PoMovementPanel extends StatelessWidget {
  final PoPanel<PoMovement> panel;
  final VoidCallback onRetry;

  const PoMovementPanel({
    super.key,
    required this.panel,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) => PoPanelCard(
    icon: Icons.swap_horiz_rounded,
    color: Colors.cyan,
    title: 'Stock Transfers (Movement)',
    trailing: panel.data == null || panel.data!.rows.isEmpty
        ? null
        : 'Qty ${erpAmount(panel.data!.totalQuantity)} · '
              '${erpMoney(panel.data!.totalValue)}',
    children: [
      PoPanelBody<PoMovement>(
        panel: panel,
        onRetry: onRetry,
        isEmpty: (data) => data.rows.isEmpty,
        emptyText: 'No stock from this order has been transferred yet.',
        builder: (data) => [
          for (final row in data.rows)
            ErpCard(
              tag: row.transferNo,
              tagColor: Colors.cyan,
              title: row.itemSku.isEmpty
                  ? row.itemName
                  : '${row.itemName} (${row.itemSku})',
              status: (
                label: row.isReversed
                    ? 'Reversed'
                    : (row.statusLabel.isEmpty
                          ? _humanise(row.status)
                          : row.statusLabel),
                color: row.isReversed
                    ? AppTheme.dangerColor
                    : _documentColor(row.status),
              ),
              details: [
                CardDetail('Date', erpDate(row.transferDate)),
                CardDetail('From', erpOrDash(row.source)),
                CardDetail('To', erpOrDash(row.destination)),
                CardDetail('Receipt', erpOrDash(row.grnNo)),
                CardDetail('Quantity', erpAmount(row.quantity)),
                CardDetail('Value', erpMoney(row.totalCost)),
                CardDetail(
                  'Voucher',
                  row.voucher.exists ? row.voucher.label : '—',
                ),
              ],
            ),
        ],
      ),
    ],
  );
}

// ── Shop bills ──────────────────────────────────────────────────────────────

/// The shops' bills of an employee-paid purchase.
class PoShopBillsCard extends StatelessWidget {
  final PurchaseOrderRecord record;

  const PoShopBillsCard({super.key, required this.record});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PoPanelCard(
      icon: Icons.receipt_long_outlined,
      color: Colors.deepOrange,
      title: 'Shop Bills (${record.shopBills.length})',
      children: [
        if (record.shopBills.isEmpty)
          Text('No shop bill yet.', style: theme.textTheme.poSmall),
        for (final bill in record.shopBills)
          _documentRow(
            context,
            title:
                '${bill.shopName.isEmpty ? 'Shop' : bill.shopName}'
                '${bill.documentNo.isEmpty ? '' : ' — ${bill.documentNo}'}',
            status: bill.isLocalShop ? 'LOCAL SHOP' : '',
            amount:
                '${bill.lineCount} item${bill.lineCount == 1 ? '' : 's'}'
                '${bill.challanDate == null ? '' : ' · ${erpDate(bill.challanDate)}'}',
          ),
      ],
    );
  }
}
