import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/common/erp_utils_models.dart';
import '../../../models/procurementManagement/purchase_order_models.dart';
import '../../../providers/procurementManagementProviders/purchase_order_options.dart';
import '../../../repositories/procurementManagementRepositories/purchase_order_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'purchase_order_text.dart';

/// The colour of a purchase order's status key.
Color purchaseOrderStatusColor(String status) => switch (status) {
  PurchaseOrderStatus.draft => Colors.blueGrey,
  PurchaseOrderStatus.pendingApproval => Colors.orange,
  PurchaseOrderStatus.approved ||
  PurchaseOrderStatus.fullyReceived ||
  PurchaseOrderStatus.fullyBilled => Colors.teal,
  PurchaseOrderStatus.sentToVendor => AppTheme.primaryColor,
  PurchaseOrderStatus.partiallyReceived ||
  PurchaseOrderStatus.partiallyBilled => Colors.lightBlue,
  PurchaseOrderStatus.closed => Colors.indigo,
  PurchaseOrderStatus.rejected ||
  PurchaseOrderStatus.cancelled => AppTheme.dangerColor,
  _ => Colors.blueGrey,
};

// ── Numbers in fields ───────────────────────────────────────────────────────

/// A stored figure as a field shows it: no trailing zeros.
String poEditable(double value) =>
    value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

/// What a field holds, an empty one counting as zero; null when it is not a
/// number.
double? poNumber(TextEditingController controller) {
  final text = controller.text.trim();
  return text.isEmpty ? 0 : double.tryParse(text);
}

Widget poNumberField(
  String label,
  TextEditingController controller, {
  bool isRequired = false,
  String? hint,
  bool enabled = true,
  ValueChanged<String?>? onChanged,
}) => CustomTextFormField(
  label: label,
  hint: hint,
  controller: controller,
  isRequired: isRequired,
  enabled: enabled,
  maxLines: 1,
  onChanged: onChanged,
  textInputType: const TextInputType.numberWithOptions(decimal: true),
  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
);

bool poIsPercentage(double? value) =>
    value != null && value >= 0 && value <= 100;

/// A date as the server takes it, today's for comparing.
DateTime get poToday {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

// ── Form helpers ────────────────────────────────────────────────────────────

/// Tells the user what is wrong with a form; always false, so a submit can
/// return it.
bool poRefuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// The part of a date-time the server takes as a date.
String? poDateOnly(String? value) =>
    value == null || value.isEmpty ? null : value.split('T').first;

/// Keeps a phone number to digits, with a leading plus.
String poPhoneOf(String text) => text.startsWith('+')
    ? '+${text.substring(1).replaceAll(RegExp(r'[^0-9]'), '')}'
    : text.replaceAll(RegExp(r'[^0-9]'), '');

String? poRatesProblem(double? vat, double? ait) {
  if (vat == null || vat < 0) {
    return 'Default VAT percentage cannot be negative.';
  }
  if (ait == null || ait < 0) {
    return 'Default AIT percentage cannot be negative.';
  }
  return null;
}

// ── Adjustments ─────────────────────────────────────────────────────────────

/// A charge or deduction being typed.
class PoAdjustmentDraft {
  final TextEditingController name;
  final TextEditingController amount;
  String direction;
  bool inItemCost;

  PoAdjustmentDraft({
    String name = '',
    String amount = '',
    this.direction = PoAdjustment.add,
    this.inItemCost = true,
  }) : name = TextEditingController(text: name),
       amount = TextEditingController(text: amount);

  factory PoAdjustmentDraft.from(PoAdjustment adjustment) => PoAdjustmentDraft(
    name: adjustment.name,
    amount: poEditable(adjustment.amount),
    direction: adjustment.direction,
    inItemCost: adjustment.inItemCost,
  );

  /// A blank amount counts as nothing, which [poAdjustmentProblems] refuses.
  PoAdjustment get adjustment => PoAdjustment(
    name: name.text.trim(),
    direction: direction,
    amount: double.tryParse(amount.text.trim()) ?? 0,
    inItemCost: inItemCost,
  );

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

/// The adjustments of an order, to add, change and remove. [onChanged] is
/// called after each change so the host can redraw its totals.
class PoAdjustmentsField extends StatefulWidget {
  final List<PoAdjustmentDraft> rows;
  final VoidCallback onChanged;

  /// What the lines come to, to show what the grand total will be.
  final double? linesTotal;
  final String currency;

  const PoAdjustmentsField({
    super.key,
    required this.rows,
    required this.onChanged,
    this.linesTotal,
    this.currency = '',
  });

  @override
  State<PoAdjustmentsField> createState() => _PoAdjustmentsFieldState();
}

class _PoAdjustmentsFieldState extends State<PoAdjustmentsField> {
  static const _presets = [
    ('Freight', PoAdjustment.add),
    ('Handling', PoAdjustment.add),
    ('Insurance', PoAdjustment.add),
    ('Additional discount', PoAdjustment.deduct),
    ('Rebate', PoAdjustment.deduct),
  ];

  void _add([String name = '', String direction = PoAdjustment.add]) {
    setState(
      () =>
          widget.rows.add(PoAdjustmentDraft(name: name, direction: direction)),
    );
    widget.onChanged();
  }

  void _remove(PoAdjustmentDraft row) {
    setState(() => widget.rows.remove(row));
    row.dispose();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = widget.linesTotal;
    final adjustments = [for (final row in widget.rows) row.adjustment];
    final totals = PoTotals.of(const [], adjustments);
    final currency = widget.currency.isEmpty ? '' : '${widget.currency} ';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.tune_rounded,
              size: 18,
              color: AppTheme.primaryColor,
            ),
            const SizedBox(width: 8),
            Text(
              'PO-level adjustments',
              style: theme.textTheme.poTitle?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (widget.rows.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${widget.rows.length}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Charges or deductions for the whole order (freight, a rebate, an '
          'extra discount…). Each is applied once to the grand total. In item '
          'cost spreads it over the lines into the received stock cost; '
          'otherwise it is booked to an expense account on the supplier\'s '
          'bill.',
          style: theme.textTheme.poSmall,
        ),
        const SizedBox(height: 8),
        if (widget.rows.isEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            decoration: BoxDecoration(
              border: Border.all(color: theme.dividerColor),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'No adjustments. The grand total equals the lines total.',
              textAlign: TextAlign.center,
              style: theme.textTheme.poSmall,
            ),
          ),
        for (final row in widget.rows) ...[
          _row(context, row),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (name, direction) in _presets)
              ActionChip(
                label: Text(name),
                avatar: Icon(
                  direction == PoAdjustment.add
                      ? Icons.add_rounded
                      : Icons.remove_rounded,
                  size: 16,
                ),
                onPressed: () => _add(name, direction),
              ),
            ActionChip(
              label: const Text('Custom'),
              avatar: const Icon(Icons.edit_outlined, size: 16),
              onPressed: _add,
            ),
          ],
        ),
        if (total != null) ...[
          const SizedBox(height: 8),
          _footer(context, total, totals, currency, adjustments),
        ],
      ],
    );
  }

  /// Lines total, the adjustments and what the order comes to, as the web's
  /// editor ends.
  Widget _footer(
    BuildContext context,
    double total,
    PoTotals totals,
    String currency,
    List<PoAdjustment> adjustments,
  ) {
    final theme = Theme.of(context);
    final grand = poRound(total + totals.added - totals.deducted);
    final inCost = PoTotals.of(
      const [],
      adjustments.where((a) => a.inItemCost),
    );
    final onBill = PoTotals.of(
      const [],
      adjustments.where((a) => !a.inItemCost),
    );
    final costNet = poRound(inCost.added - inCost.deducted);
    final billNet = poRound(onBill.added - onBill.deducted);
    String signed(double v) => '${v < 0 ? '−' : '+'}${erpMoney(v.abs())}';
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.5,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: DefaultTextStyle.merge(
            style: theme.textTheme.poBody?.copyWith(fontSize: 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Lines total'),
                    Text(
                      erpMoney(total),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (totals.added > 0)
                      Text(
                        '+ ${erpMoney(totals.added)}',
                        style: TextStyle(color: Colors.green.shade700),
                      ),
                    if (totals.deducted > 0)
                      Text(
                        '− ${erpMoney(totals.deducted)}',
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                    const Icon(Icons.arrow_forward_rounded, size: 14),
                    const Text('Net payable'),
                    Text(
                      '$currency${erpMoney(grand)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: grand < 0
                            ? Colors.red.shade700
                            : AppTheme.primaryColor,
                      ),
                    ),
                  ],
                ),
                if (grand < 0)
                  Text(
                    'Deductions exceed the lines total.',
                    style: theme.textTheme.poSmall?.copyWith(
                      color: Colors.red.shade700,
                    ),
                  ),
                if (adjustments.isNotEmpty)
                  Text(
                    'Into stock cost ${signed(costNet)}'
                    '${billNet == 0 ? '' : ' · on the bill ${signed(billNet)}'}',
                    style: theme.textTheme.poSmall,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A row with an accent bar down its left edge. The bar is clipped to the
  /// row, not drawn as one side of the border: a border with unequal sides
  /// cannot have rounded corners.
  Widget _row(BuildContext context, PoAdjustmentDraft row) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).dividerColor),
      borderRadius: BorderRadius.circular(12),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 3,
            child: ColoredBox(
              color: row.direction == PoAdjustment.deduct
                  ? Colors.red.shade400
                  : Colors.green.shade500,
            ),
          ),
          _rowBody(context, row),
        ],
      ),
    ),
  );

  Widget _rowBody(BuildContext context, PoAdjustmentDraft row) => Padding(
    padding: const EdgeInsets.all(10),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: CustomTextFormField(
                label: 'Name',
                controller: row.name,
                isRequired: true,
                maxLines: 1,
                onChanged: (_) => widget.onChanged(),
              ),
            ),
            IconButton(
              tooltip: 'Remove Adjustment',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _remove(row),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<String>(
            groupValue: row.direction,
            onValueChanged: (v) {
              if (v == null) return;
              setState(() => row.direction = v);
              widget.onChanged();
            },
            children: const {
              PoAdjustment.add: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('+ Add'),
              ),
              PoAdjustment.deduct: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('− Deduct'),
              ),
            },
          ),
        ),
        const SizedBox(height: 8),
        poNumberField(
          'Amount',
          row.amount,
          isRequired: true,
          onChanged: (_) => widget.onChanged(),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            row.inItemCost ? 'In item cost' : 'Not in item cost',
            style: Theme.of(context).textTheme.poBody,
          ),
          subtitle: Text(
            row.inItemCost
                ? 'Spread over the lines by value, so it ${row.direction == PoAdjustment.deduct ? 'lowers' : 'raises'} the stock cost of what is received.'
                : 'Kept out of the stock cost; booked to its own account when the bill posts.',
            style: Theme.of(context).textTheme.poSmall,
          ),
          value: row.inItemCost,
          onChanged: (v) {
            setState(() => row.inItemCost = v);
            widget.onChanged();
          },
        ),
      ],
    ),
  );
}

// ── An item being typed ─────────────────────────────────────────────────────

/// One item of an order being filled in: for a new order, a line added to a
/// draft, or a line being changed.
class PoLineDraft {
  /// The requisition line it orders, when it came from one.
  final String? taggedRequisitionLineId;

  String? itemId;
  ErpOption? item;
  String? unitId;
  ErpOption? unit;

  /// For a requisition's line, ticked to take it into the order.
  bool checked;

  /// The shop bill an employee-paid item was bought under: a new order's bill
  /// by its handle, a saved order's by its id.
  String? shopBillRef;
  String? challanId;

  final TextEditingController quantity;
  final TextEditingController unitPrice;
  final TextEditingController vat;
  final TextEditingController ait;
  final TextEditingController discount;
  final TextEditingController description;

  PoLineDraft({
    this.taggedRequisitionLineId,
    this.itemId,
    this.item,
    this.unitId,
    this.unit,
    this.checked = true,
    this.shopBillRef,
    this.challanId,
    String quantity = '1',
    String unitPrice = '',
    String vat = '',
    String ait = '',
    String discount = '0',
    String description = '',
  }) : quantity = TextEditingController(text: quantity),
       unitPrice = TextEditingController(text: unitPrice),
       vat = TextEditingController(text: vat),
       ait = TextEditingController(text: ait),
       discount = TextEditingController(text: discount),
       description = TextEditingController(text: description);

  /// A line of a requisition or raise, with what is left to order.
  factory PoLineDraft.fromSource(
    PoSourceLine line, {
    required double vat,
    required double ait,
  }) => PoLineDraft(
    taggedRequisitionLineId: line.id,
    itemId: line.itemId,
    item: ErpOption(
      id: line.itemId,
      label: line.itemSku.isEmpty
          ? line.itemName
          : '${line.itemName} (${line.itemSku})',
    ),
    unitId: line.unitId,
    unit: ErpOption(id: line.unitId, label: line.unit),
    quantity: poEditable(line.suggestedQuantity),
    unitPrice: poEditable(line.unitPrice),
    vat: poEditable(vat),
    ait: poEditable(ait),
    description: line.specification,
  );

  /// A line of the order, to change.
  factory PoLineDraft.fromLine(PoLine line) => PoLineDraft(
    taggedRequisitionLineId: line.taggedRequisitionLineId.isEmpty
        ? null
        : line.taggedRequisitionLineId,
    itemId: line.itemId,
    item: ErpOption(
      id: line.itemId,
      label: line.itemSku.isEmpty
          ? line.itemName
          : '${line.itemName} (${line.itemSku})',
    ),
    unitId: line.unitId,
    unit: ErpOption(id: line.unitId, label: line.unit),
    quantity: poEditable(line.quantity),
    unitPrice: poEditable(line.unitPrice),
    vat: poEditable(line.vatPercentage),
    ait: poEditable(line.aitPercentage),
    discount: poEditable(line.discount),
    description: line.description,
    challanId: line.challanId.isEmpty ? null : line.challanId,
  );

  double? get _quantity => double.tryParse(quantity.text.trim());
  double? get _price => double.tryParse(unitPrice.text.trim());

  /// What the line comes to as typed.
  PoLineFigures get figures => PoLineFigures.of(
    quantity: _quantity ?? 0,
    unitPrice: _price ?? 0,
    vatPercentage: poNumber(vat) ?? 0,
    aitPercentage: poNumber(ait) ?? 0,
    discount: poNumber(discount) ?? 0,
  );

  /// What is wrong with it, in the web's words, naming [row] when there are
  /// several; null when nothing is.
  String? problem({String? row}) {
    String at(String text) => row == null ? text : '$text at row $row.';
    if (itemId == null || itemId!.isEmpty) {
      return row == null ? 'Select an item.' : 'Item is missing at row $row.';
    }
    if (unitId == null || unitId!.isEmpty) {
      return row == null
          ? 'Select a unit of measure.'
          : 'UOM is missing at row $row.';
    }
    final quantity = _quantity;
    if (quantity == null || quantity <= 0) {
      return row == null
          ? 'Ordered quantity must be greater than zero.'
          : at('Ordered quantity must be greater than 0');
    }
    final price = _price;
    if (price == null || price < 0) {
      return row == null
          ? 'Enter a unit price of zero or more.'
          : at('Unit price cannot be negative');
    }
    final vat = poNumber(this.vat);
    final ait = poNumber(this.ait);
    if (vat == null || vat < 0 || ait == null || ait < 0) {
      return row == null
          ? 'VAT and AIT percentages cannot be negative.'
          : at('VAT and AIT percentages cannot be negative');
    }
    final discount = poNumber(this.discount);
    if (discount == null || discount < 0) {
      return row == null
          ? 'Discount cannot be negative.'
          : at('Discount cannot be negative');
    }
    final gross = figures.gross;
    if (discount > gross) {
      return row == null
          ? 'Discount (${erpMoney(discount)}) cannot exceed the line\'s gross '
                'amount (${erpMoney(gross)}).'
          : 'Discount at row $row (${erpMoney(discount)}) is larger than its '
                'gross amount (${erpMoney(gross)}).';
    }
    return null;
  }

  PoLineInput get input => PoLineInput(
    itemId: itemId!,
    unitId: unitId!,
    quantity: _quantity ?? 0,
    unitPrice: _price ?? 0,
    description: description.text.trim(),
    vatPercentage: poNumber(vat) ?? 0,
    aitPercentage: poNumber(ait) ?? 0,
    discount: poNumber(discount) ?? 0,
    taggedRequisitionLineId: taggedRequisitionLineId,
    shopBillRef: shopBillRef,
    challanId: challanId,
  );

  void dispose() {
    quantity.dispose();
    unitPrice.dispose();
    vat.dispose();
    ait.dispose();
    discount.dispose();
    description.dispose();
  }
}

/// The searches of the item and unit dropdowns, one each for every row of a
/// form to share.
class PoLineSearches {
  final DebouncedSearchController items;
  final DebouncedSearchController units;

  PoLineSearches(PurchaseOrderOptions options)
    : items = DebouncedSearchController((q) => options.items.search(q)),
      units = DebouncedSearchController((q) => options.units.search(q));

  void dispose() {
    items.dispose();
    units.dispose();
  }
}

/// The fields of one [PoLineDraft]. [canChangeItem] is off for a line whose
/// item came from a requisition or a statement.
class PoLineFields extends StatelessWidget {
  final PoLineDraft draft;

  /// What the item and unit dropdowns choose from; not needed when
  /// [canChangeItem] is off.
  final PurchaseOrderOptions? options;
  final PoLineSearches? searches;
  final bool canChangeItem;
  final VoidCallback onChanged;

  /// The shop bills an employee-paid item can be bought under, by the id the
  /// line keeps (a handle while the order is new); null for a supplier order.
  final Map<String, String>? shopBills;

  /// Whether the line keeps the bill's handle or the saved bill's id.
  final bool shopBillByRef;

  /// Nothing is withheld from a cash memo.
  final bool aitLocked;

  /// The order's default rates, to point out the line's own when they differ.
  final double? defaultVat;
  final double? defaultAit;

  const PoLineFields({
    super.key,
    required this.draft,
    this.options,
    this.searches,
    this.canChangeItem = true,
    required this.onChanged,
    this.shopBills,
    this.shopBillByRef = true,
    this.aitLocked = false,
    this.defaultVat,
    this.defaultAit,
  }) : assert(
         !canChangeItem || (options != null && searches != null),
         'The dropdowns need their options',
       );

  String? _billValue() {
    final value = shopBillByRef ? draft.shopBillRef : draft.challanId;
    return value != null && (shopBills?.containsKey(value) ?? false)
        ? value
        : null;
  }

  /// A note under a rate field that is not the order's default.
  Widget _differs(
    BuildContext context,
    TextEditingController rate,
    double? standard,
    String name,
  ) {
    final own = poNumber(rate);
    if (standard == null || own == null || poRound(own) == poRound(standard)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '$name differs from the default (${poEditable(standard)}%)',
        style: Theme.of(
          context,
        ).textTheme.poSmall?.copyWith(color: Colors.orange.shade800),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final figures = draft.figures;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canChangeItem) ...[
          ErpPickerField(
            picker: options!.items,
            search: searches!.items,
            label: 'Item',
            hint: 'Select an item',
            icon: Icons.inventory_2_outlined,
            isRequired: true,
            selectedId: draft.itemId,
            known: draft.item,
            onChanged: (id) {
              draft.itemId = id;
              draft.item = options!.items.byId(id) ?? draft.item;
              onChanged();
            },
          ),
          const SizedBox(height: 12),
          ErpPickerField(
            picker: options!.units,
            search: searches!.units,
            label: 'Unit of Measure',
            hint: 'Select a unit',
            icon: Icons.straighten_rounded,
            isRequired: true,
            selectedId: draft.unitId,
            known: draft.unit,
            onChanged: (id) {
              draft.unitId = id;
              draft.unit = options!.units.byId(id) ?? draft.unit;
              onChanged();
            },
          ),
        ] else
          Text(
            '${draft.item?.label ?? ''}'
            '${draft.unit == null ? '' : ' · ${draft.unit!.label}'}',
            style: theme.textTheme.poTitle,
          ),
        const SizedBox(height: 12),
        poNumberField(
          'Ordered Quantity',
          draft.quantity,
          isRequired: true,
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: 12),
        poNumberField(
          'Unit Price',
          draft.unitPrice,
          isRequired: true,
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: 12),
        poNumberField('VAT %', draft.vat, onChanged: (_) => onChanged()),
        _differs(context, draft.vat, defaultVat, 'VAT'),
        const SizedBox(height: 12),
        poNumberField(
          'AIT %',
          draft.ait,
          enabled: !aitLocked,
          hint: aitLocked ? 'Nothing is withheld from a cash memo' : null,
          onChanged: (_) => onChanged(),
        ),
        if (!aitLocked) _differs(context, draft.ait, defaultAit, 'AIT'),
        const SizedBox(height: 12),
        poNumberField(
          'Discount Amount',
          draft.discount,
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: 12),
        if (shopBills != null) ...[
          ErpChoiceField(
            label: 'Shop Bill',
            hint: shopBills!.isEmpty
                ? 'Add a shop bill first'
                : 'Choose the bill it was bought on',
            icon: Icons.receipt_long_outlined,
            isRequired: true,
            choices: shopBills!,
            value: _billValue(),
            onChanged: (id) {
              if (shopBillByRef) {
                draft.shopBillRef = id;
              } else {
                draft.challanId = id;
              }
              onChanged();
            },
          ),
          const SizedBox(height: 12),
        ],
        CustomTextFormField(
          label: 'Description',
          controller: draft.description,
          minLines: 1,
          maxLines: 3,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Line Total', style: theme.textTheme.labelLarge),
            Text(
              erpMoney(figures.total),
              style: theme.textTheme.poAmount?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Text(
          'Gross ${erpMoney(figures.gross)} − discount '
          '${erpMoney(figures.discount)} + VAT ${erpMoney(figures.vat)} '
          '− AIT ${erpMoney(figures.ait)}',
          style: theme.textTheme.poSmall,
        ),
      ],
    );
  }
}
