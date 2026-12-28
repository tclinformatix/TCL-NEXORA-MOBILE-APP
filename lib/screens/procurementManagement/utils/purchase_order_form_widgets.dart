import 'package:material_ui/material_ui.dart';

import '../../../models/common/erp_utils_models.dart';
import '../../../models/procurementManagement/purchase_order_models.dart';
import '../../../providers/procurementManagementProviders/purchase_order_options.dart';
import '../../../repositories/procurementManagementRepositories/purchase_order_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../widgets/dialogs/app_dialog.dart';
import '../../../widgets/erp/erp_date_field.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'purchase_order_widgets.dart';
import 'purchase_order_text.dart';

/// A figure with its sign, as a waterfall row shows it.
String poSigned(String sign, double value) =>
    sign.isEmpty || sign == '=' ? erpMoney(value) : '$sign ${erpMoney(value)}';

/// A percentage to two places without trailing zeros.
String poPercent(double value) =>
    '${value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%';

/// What a tax comes to as a share of the taxable value; 0 when there is none.
double poEffectivePercent(double amount, double taxable) =>
    taxable > 0 ? amount / taxable * 100 : 0;

// ── Section frames ──────────────────────────────────────────────────────────

/// A titled group of fields, as a section of the web's form.
class PoSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? trailing;

  const PoSection({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.children,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.poTitle?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            if (subtitle != null)
              Text(subtitle!, style: theme.textTheme.poSmall),
            ...children,
          ],
        ),
      ),
    );
  }
}

// ── Who pays the shops ──────────────────────────────────────────────────────

/// The choice a direct purchase starts with: a supplier billing the company, or
/// an employee paying cash at local shops and being settled with.
class PoPayerChoice extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const PoPayerChoice({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget option(String mode, IconData icon, String title, String hint) {
      final selected = value == mode;
      final color = selected ? AppTheme.primaryColor : theme.dividerColor;
      return InkWell(
        key: ValueKey('payer-$mode'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => onChanged(mode),
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primaryColor.withValues(alpha: 0.08)
                : null,
            border: Border.all(color: color, width: selected ? 1.5 : 1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: selected ? AppTheme.primaryColor : null),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.poTitle?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(hint, style: theme.textTheme.poSmall),
                  ],
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text('Who pays the shops?', style: theme.textTheme.labelLarge),
        option(
          PurchaseOrderSettlement.supplier,
          Icons.storefront_outlined,
          'Supplier on credit',
          'One listed supplier bills the company and is paid later.',
        ),
        option(
          PurchaseOrderSettlement.employee,
          Icons.payments_outlined,
          'Employee paid cash at local shops',
          'Several shops, each with its own challan. Settled with the buyer.',
        ),
      ],
    );
  }
}

// ── Default rates ───────────────────────────────────────────────────────────

/// A default VAT or AIT field with what it means for the lines: how many follow
/// it, and a way to put it on all of them.
class PoDefaultRateField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final int lineCount;

  /// Lines whose rate is not the default.
  final int differing;
  final bool enabled;
  final String? hint;
  final ValueChanged<String?> onChanged;
  final VoidCallback? onApply;

  const PoDefaultRateField({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
    this.lineCount = 0,
    this.differing = 0,
    this.enabled = true,
    this.hint,
    this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rate = controller.text.trim().isEmpty ? '0' : controller.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        poNumberField(
          label,
          controller,
          enabled: enabled,
          hint: hint,
          onChanged: onChanged,
        ),
        if (lineCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    differing == 0
                        ? 'All $lineCount line${lineCount == 1 ? '' : 's'} '
                              'use $rate%'
                        : '$differing of $lineCount lines use a different '
                              'rate — totals follow each line',
                    style: theme.textTheme.poSmall?.copyWith(
                      color: differing == 0 ? null : Colors.orange.shade800,
                    ),
                  ),
                ),
                if (onApply != null && differing > 0)
                  TextButton(
                    onPressed: enabled ? onApply : null,
                    child: const Text('Apply to all lines'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// ── The totals ──────────────────────────────────────────────────────────────

class _WaterfallRow {
  final String sign;
  final String label;
  final String? hint;
  final double value;
  final bool subtotal;
  final bool grand;

  const _WaterfallRow(
    this.sign,
    this.label,
    this.value, {
    this.hint,
    this.subtotal = false,
    this.grand = false,
  });
}

/// How an order's money builds up, row by row, from the gross amount to what is
/// payable (or, for an employee-paid purchase, what is settled with the buyer).
class PoTotalsWaterfall extends StatelessWidget {
  final double gross;
  final double discount;
  final double vat;
  final double ait;
  final double linesTotal;
  final double grandTotal;
  final List<PoAdjustment> adjustments;
  final String currency;

  /// The buyer an employee-paid purchase is settled with; null otherwise.
  final String? settleWith;
  final String linesTotalHint;
  final String emptyAdjustmentsHint;

  const PoTotalsWaterfall({
    super.key,
    required this.gross,
    required this.discount,
    required this.vat,
    required this.ait,
    required this.linesTotal,
    required this.grandTotal,
    this.adjustments = const [],
    this.currency = '',
    this.settleWith,
    this.linesTotalHint = 'Sum of the line totals',
    this.emptyAdjustmentsHint = 'None added',
  });

  /// What the form being filled in comes to.
  factory PoTotalsWaterfall.fromTotals(
    PoTotals totals,
    List<PoAdjustment> adjustments, {
    String currency = '',
    String? settleWith,
  }) => PoTotalsWaterfall(
    gross: totals.lines.gross,
    discount: totals.lines.discount,
    vat: totals.lines.vat,
    ait: totals.lines.ait,
    linesTotal: totals.linesTotal,
    grandTotal: totals.grandTotal,
    adjustments: adjustments,
    currency: currency,
    settleWith: settleWith,
  );

  /// What a saved order comes to.
  factory PoTotalsWaterfall.fromRecord(PurchaseOrderRecord record) =>
      PoTotalsWaterfall(
        gross: record.subtotal,
        discount: record.discountAmount,
        vat: record.vatAmount,
        ait: record.aitAmount,
        linesTotal: record.linesTotal,
        grandTotal: record.grandTotal,
        adjustments: record.adjustments,
        currency: record.purchaseCurrencyCode,
        settleWith: record.isEmployeeSettled
            ? (record.settlementEmployeeName.isEmpty
                  ? 'the buyer'
                  : record.settlementEmployeeName)
            : null,
        linesTotalHint: 'Matches the total under the line items',
        emptyAdjustmentsHint: 'None',
      );

  List<_WaterfallRow> get _rows {
    final taxable = poRound(gross - discount);
    final after = poRound(taxable + vat);
    final settle = settleWith != null;
    return [
      _WaterfallRow(
        '',
        'Gross amount',
        gross,
        hint: 'Quantity × unit price, before tax & discount',
      ),
      _WaterfallRow('−', 'Line discounts', discount),
      _WaterfallRow(
        '=',
        'Taxable value',
        taxable,
        hint: 'Gross amount less line discounts — VAT is charged on this',
        subtotal: true,
      ),
      _WaterfallRow(
        '+',
        gross > 0
            ? 'VAT on lines (effective ${poPercent(poEffectivePercent(vat, taxable))})'
            : 'VAT on lines',
        vat,
        hint: 'Each line at its own VAT rate, on its discounted value',
      ),
      _WaterfallRow(
        '=',
        'Subtotal after VAT',
        after,
        hint: 'Taxable value + VAT',
        subtotal: true,
      ),
      _WaterfallRow(
        '−',
        gross > 0
            ? 'AIT withheld (effective ${poPercent(poEffectivePercent(ait, taxable))})'
            : 'AIT withheld',
        ait,
        hint: settle
            ? 'Nothing is withheld from a cash memo'
            : 'Deducted from the supplier and deposited to the tax authority',
      ),
      _WaterfallRow(
        '=',
        'Lines total',
        linesTotal,
        hint: linesTotalHint,
        subtotal: true,
      ),
      if (adjustments.isEmpty)
        _WaterfallRow(
          '±',
          'PO-level adjustments',
          0,
          hint: emptyAdjustmentsHint,
        )
      else
        for (final adjustment in adjustments)
          _WaterfallRow(
            adjustment.isDeduction ? '−' : '+',
            adjustment.name.isEmpty ? 'Unnamed adjustment' : adjustment.name,
            adjustment.amount,
            hint:
                '${adjustment.isDeduction ? 'PO-level deduction' : 'PO-level charge'}'
                ' · ${adjustment.inItemCost ? 'part of item cost' : 'not in item cost (booked on the bill)'}',
          ),
      _WaterfallRow(
        '=',
        settle ? 'Settle with $settleWith' : 'Net payable',
        grandTotal,
        hint: settle
            ? null
            : 'Final amount payable to the supplier (grand total)',
        grand: true,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Color signColor(String sign) => switch (sign) {
      '+' => Colors.green.shade700,
      '−' => Colors.red.shade700,
      _ => theme.hintColor,
    };
    return Column(
      children: [
        for (final row in _rows)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 1),
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: row.grand ? 10 : 6,
            ),
            decoration: BoxDecoration(
              color: row.grand
                  ? AppTheme.primaryColor.withValues(alpha: 0.1)
                  : row.subtotal
                  ? theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    )
                  : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 20,
                  child: Text(
                    row.sign,
                    style: theme.textTheme.poBody?.copyWith(
                      color: signColor(row.sign),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.label,
                        style:
                            (row.grand
                                    ? theme.textTheme.poTitle
                                    : theme.textTheme.poBody)
                                ?.copyWith(
                                  fontWeight: row.subtotal || row.grand
                                      ? FontWeight.w700
                                      : null,
                                ),
                      ),
                      if (row.hint != null)
                        Text(row.hint!, style: theme.textTheme.poSmall),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  row.grand && currency.isNotEmpty
                      ? '$currency ${erpMoney(row.value)}'
                      : erpMoney(row.value),
                  style:
                      (row.grand
                              ? theme.textTheme.poAmount
                              : theme.textTheme.poBody)
                          ?.copyWith(
                            fontWeight: row.subtotal || row.grand
                                ? FontWeight.w700
                                : null,
                            color: row.grand ? AppTheme.primaryColor : null,
                          ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// What an employee-paid purchase comes to, in one line.
class PoSettlementStrip extends StatelessWidget {
  final int shops;
  final int challans;
  final double total;
  final String employee;

  const PoSettlementStrip({
    super.key,
    required this.shops,
    required this.challans,
    required this.total,
    required this.employee,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bold = theme.textTheme.poBody?.copyWith(fontWeight: FontWeight.w700);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(
              Icons.account_balance_wallet_outlined,
              size: 18,
              color: AppTheme.primaryColor,
            ),
            Text('$shops shop${shops == 1 ? '' : 's'}', style: bold),
            const Text('·'),
            Text('$challans challan${challans == 1 ? '' : 's'}', style: bold),
            const Text('·'),
            Text(erpMoney(total), style: bold),
            Text(
              'to settle with ${employee.isEmpty ? 'the buyer' : employee}',
              style: theme.textTheme.poSmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// The web's "How the total is built", as a dialog.
Future<void> showPoTotalExplanation(BuildContext context) {
  final theme = Theme.of(context);
  final green = TextStyle(
    color: Colors.green.shade700,
    fontWeight: FontWeight.w700,
  );
  final red = TextStyle(
    color: Colors.red.shade700,
    fontWeight: FontWeight.w700,
  );
  const bold = TextStyle(fontWeight: FontWeight.w700);
  Widget step(int number, List<InlineSpan> spans) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(width: 22, child: Text('$number.')),
      Expanded(
        child: Text.rich(
          TextSpan(children: spans),
          style: theme.textTheme.poBody,
        ),
      ),
    ],
  );
  return showAppDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('How the total is built'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            step(1, const [
              TextSpan(text: 'Gross', style: bold),
              TextSpan(text: ' = quantity × unit price, per line.'),
            ]),
            step(2, [
              TextSpan(text: '− Line discount', style: red),
              const TextSpan(text: ' → taxable value.'),
            ]),
            step(3, [
              TextSpan(text: '+ VAT', style: green),
              const TextSpan(
                text:
                    " at each line's own rate, on the taxable value → "
                    'subtotal after VAT.',
              ),
            ]),
            step(4, [
              TextSpan(text: '− AIT (withheld)', style: red),
              const TextSpan(
                text:
                    " at each line's own rate, on the taxable value → lines "
                    'total.',
              ),
            ]),
            step(5, [
              TextSpan(text: '+ added', style: green),
              const TextSpan(text: ' / '),
              TextSpan(text: '− deducted', style: red),
              const TextSpan(
                text:
                    ' PO-level adjustments apply once to the whole PO → '
                    'net payable. Those in item cost also raise or lower the '
                    'received stock cost.',
              ),
            ]),
            const Divider(),
            Text(
              'Default VAT/AIT only pre-fill lines. Rates that differ from '
              'the default are marked in amber.',
              style: theme.textTheme.poSmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// A header button that opens [showPoTotalExplanation].
class PoHowTotalButton extends StatelessWidget {
  const PoHowTotalButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'How the total is built',
    icon: const Icon(Icons.calculate_outlined),
    onPressed: () => showPoTotalExplanation(context),
  );
}

// ── Shop bills ──────────────────────────────────────────────────────────────

int _billSeq = 0;

/// One shop's bill on an employee-paid purchase being typed.
class PoShopBillDraft {
  /// What the lines point at until the bill is saved.
  final String ref = 'shop-${++_billSeq}';
  String? shopId;
  ErpOption? shop;
  String? date;
  final TextEditingController challan = TextEditingController();
  final TextEditingController invoice = TextEditingController();

  String get document => challan.text.trim().isNotEmpty
      ? challan.text.trim()
      : invoice.text.trim();

  /// How the lines' bill chooser names it.
  String get label {
    final name = shop?.label ?? 'Shop not chosen';
    return document.isEmpty ? name : '$name — $document';
  }

  PoShopBillInput get input => PoShopBillInput(
    ref: ref,
    shopId: shopId ?? '',
    challanNo: challan.text,
    invoiceNo: invoice.text,
    challanDate: date ?? '',
  );

  void dispose() {
    challan.dispose();
    invoice.dispose();
  }
}

/// What is wrong with [bills], in the web's words; null when nothing is.
String? poShopBillProblem(List<PoShopBillDraft> bills) {
  if (bills.isEmpty) return 'Add at least one shop bill.';
  final seen = <String, int>{};
  for (final (index, bill) in bills.indexed) {
    final position = index + 1;
    if (bill.shopId == null || bill.shopId!.isEmpty) {
      return 'Shop bill $position: choose the shop it came from.';
    }
    final document = bill.document;
    if (document.isEmpty) {
      return 'Shop bill $position: enter its challan or invoice number.';
    }
    final key = '${bill.shopId}::${document.toLowerCase()}';
    if (seen.containsKey(key)) {
      return 'Shop bill $position: ${bill.label} is already shop bill '
          '${seen[key]}.';
    }
    seen[key] = position;
  }
  return null;
}

/// The shop bills of a new employee-paid purchase: a card for each, with the
/// shop, its challan or memo number and date, and how much is on it.
class PoShopBillsField extends StatefulWidget {
  final List<PoShopBillDraft> bills;
  final PurchaseOrderOptions options;
  final PurchaseOrderRepository repository;

  /// Items and their subtotal per bill ref, to show on each card.
  final Map<String, int> itemCounts;
  final Map<String, double> subtotals;
  final String currency;
  final VoidCallback onChanged;

  const PoShopBillsField({
    super.key,
    required this.bills,
    required this.options,
    required this.repository,
    required this.itemCounts,
    required this.subtotals,
    required this.onChanged,
    this.currency = '',
  });

  @override
  State<PoShopBillsField> createState() => _PoShopBillsFieldState();
}

class _PoShopBillsFieldState extends State<PoShopBillsField> {
  void _add() {
    setState(() => widget.bills.add(PoShopBillDraft()));
    widget.onChanged();
  }

  void _remove(PoShopBillDraft bill) {
    if ((widget.itemCounts[bill.ref] ?? 0) > 0) {
      CustomToast.showToast(
        'This shop bill still has items on it. Move them to another bill '
        'first.',
        type: ToastType.warning,
      );
      return;
    }
    setState(() => widget.bills.remove(bill));
    bill.dispose();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      for (final (index, bill) in widget.bills.indexed)
        _ShopBillCard(
          key: ValueKey(bill.ref),
          bill: bill,
          position: index + 1,
          options: widget.options,
          repository: widget.repository,
          itemCount: widget.itemCounts[bill.ref] ?? 0,
          subtotal: widget.subtotals[bill.ref] ?? 0,
          currency: widget.currency,
          canRemove: widget.bills.length > 1,
          onRemove: () => _remove(bill),
          onChanged: () {
            setState(() {});
            widget.onChanged();
          },
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add another shop'),
        ),
      ),
    ],
  );
}

class _ShopBillCard extends StatefulWidget {
  final PoShopBillDraft bill;
  final int position;
  final PurchaseOrderOptions options;
  final PurchaseOrderRepository repository;
  final int itemCount;
  final double subtotal;
  final String currency;
  final bool canRemove;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  const _ShopBillCard({
    super.key,
    required this.bill,
    required this.position,
    required this.options,
    required this.repository,
    required this.itemCount,
    required this.subtotal,
    required this.currency,
    required this.canRemove,
    required this.onRemove,
    required this.onChanged,
  });

  @override
  State<_ShopBillCard> createState() => _ShopBillCardState();
}

class _ShopBillCardState extends State<_ShopBillCard> {
  late final _search = DebouncedSearchController(
    (q) => widget.options.suppliers.search(q),
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _addShop() async {
    final shop = await showAppDialog<PoShopCreated>(
      context: context,
      builder: (_) => _QuickShopDialog(repository: widget.repository),
    );
    if (shop == null || !mounted) return;
    CustomToast.showToast(
      shop.reused
          ? '${shop.name} is already on the list — using it.'
          : '${shop.name} added as a local shop.',
      type: ToastType.success,
    );
    final bill = widget.bill;
    bill.shopId = shop.id;
    bill.shop = ErpOption(id: shop.id, label: shop.name);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bill = widget.bill;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.store_mall_directory_outlined,
                  size: 18,
                  color: AppTheme.primaryColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Shop bill ${widget.position}',
                    style: theme.textTheme.poTitle,
                  ),
                ),
                if (widget.canRemove)
                  IconButton(
                    tooltip: widget.itemCount > 0
                        ? 'Move its items to another shop bill first'
                        : 'Remove this shop bill',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: widget.onRemove,
                  ),
              ],
            ),
            ErpPickerField(
              picker: widget.options.suppliers,
              search: _search,
              label: 'Shop',
              hint: 'Select or add a shop...',
              icon: Icons.storefront_outlined,
              isRequired: true,
              selectedId: bill.shopId,
              known: bill.shop,
              onChanged: (id) {
                bill.shopId = id;
                bill.shop = widget.options.suppliers.byId(id);
                widget.onChanged();
              },
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _addShop,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text('Shop not listed? Add it'),
              ),
            ),
            CustomTextFormField(
              label: 'Challan No',
              hint: 'e.g. 114',
              controller: bill.challan,
              maxLines: 1,
              onChanged: (_) => widget.onChanged(),
            ),
            CustomTextFormField(
              label: 'Invoice / Memo No',
              hint: 'If there is no challan',
              controller: bill.invoice,
              maxLines: 1,
              onChanged: (_) => widget.onChanged(),
            ),
            ErpDateField(
              label: 'Date',
              value: bill.date,
              onChanged: (v) {
                bill.date = v;
                widget.onChanged();
              },
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.itemCount == 0
                        ? 'No items on this bill yet — pick it on the items.'
                        : '${widget.itemCount} item'
                              '${widget.itemCount == 1 ? '' : 's'}',
                    style: theme.textTheme.poSmall,
                  ),
                ),
                Text(
                  '${widget.currency.isEmpty ? '' : '${widget.currency} '}'
                  '${erpMoney(widget.subtotal)}',
                  style: theme.textTheme.poTitle,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Adds a local shop from its name alone: a purchase form is no place to ask
/// for a bank routing number.
class _QuickShopDialog extends StatefulWidget {
  final PurchaseOrderRepository repository;

  const _QuickShopDialog({required this.repository});

  @override
  State<_QuickShopDialog> createState() => _QuickShopDialogState();
}

class _QuickShopDialogState extends State<_QuickShopDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      CustomToast.showToast('Enter the shop name.', type: ToastType.warning);
      return;
    }
    setState(() => _saving = true);
    try {
      final shop = await widget.repository.createLocalShop(
        name: name,
        phone: _phone.text.trim(),
        address: _address.text.trim(),
      );
      if (mounted) Navigator.pop(context, shop);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      CustomToast.showToast(
        erpErrorText(e, 'Could not add the shop.'),
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add a local shop'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          CustomTextFormField(
            label: 'Shop name',
            controller: _name,
            isRequired: true,
            enabled: !_saving,
            maxLines: 1,
          ),
          CustomTextFormField(
            label: 'Phone',
            controller: _phone,
            enabled: !_saving,
            maxLines: 1,
            textInputType: TextInputType.phone,
          ),
          CustomTextFormField(
            label: 'Address',
            controller: _address,
            enabled: !_saving,
            minLines: 1,
            maxLines: 2,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ElevatedButton(
        onPressed: _saving ? null : _save,
        child: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Add Shop'),
      ),
    ],
  );
}
