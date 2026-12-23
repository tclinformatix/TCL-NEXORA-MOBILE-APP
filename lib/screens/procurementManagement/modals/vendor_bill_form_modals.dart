import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/vendor_bill_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../providers/procurementManagementProviders/vendor_bill_options.dart';
import '../../../repositories/procurementManagementRepositories/vendor_bill_repository.dart';
import '../../../widgets/erp/erp_date_field.dart';
import '../../../widgets/erp/erp_record_page.dart';
import '../../../widgets/erp/erp_tabbed_form_sheet.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/purchase_order_widgets.dart';

// ── Shared pieces ───────────────────────────────────────────────────────────

/// The fields of one bill line the user types in, kept for as long as the form
/// is open. The controllers are disposed with the form, never when a line is
/// taken out, as its fields are still on screen for that frame.
class _LineFields {
  final qty = TextEditingController();
  final price = TextEditingController();
  final discount = TextEditingController();
  final vat = TextEditingController();
  final ait = TextEditingController();

  void dispose() {
    qty.dispose();
    price.dispose();
    discount.dispose();
    vat.dispose();
    ait.dispose();
  }
}

/// A figure typed into [controller]: null when it is blank, [double.nan] when
/// it is not a number.
double? _typed(TextEditingController controller) {
  final text = controller.text.trim();
  if (text.isEmpty) return null;
  return double.tryParse(text) ?? double.nan;
}

String _supplierLabel(String name, String poNo, String type) => [
  if (name.isNotEmpty) 'Supplier $name',
  if (poNo.isNotEmpty) 'PO $poNo',
  if (type.isNotEmpty) 'Type $type',
].join(' · ');

/// The page's note over a group of figures.
class _Note extends StatelessWidget {
  final String text;

  const _Note(this.text);

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.bodySmall);
}

/// One row of the form's lines: a title, a caption and the fields it holds.
class _LineCard extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String caption;

  /// The fields, a list to each row.
  final List<List<Widget>> fields;
  final bool highlighted;

  const _LineCard({
    this.leading,
    required this.title,
    required this.caption,
    this.fields = const [],
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted
              ? theme.colorScheme.primary.withValues(alpha: 0.5)
              : theme.dividerColor,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                ?leading,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(caption, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            for (final row in fields)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [for (final field in row) Expanded(child: field)],
              ),
          ],
        ),
      ),
    );
  }
}

/// The running figure under a form: how many lines, and what they come to
/// before the taxes the server adds.
class _Estimate extends StatelessWidget {
  final int lines;
  final double net;

  const _Estimate({required this.lines, required this.net});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            '$lines ${lines == 1 ? 'line' : 'lines'} · est. before tax',
            style: theme.textTheme.bodySmall,
          ),
        ),
        Text(
          erpMoney(net),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

const _estimateNote =
    'Goods less discount, plus or minus the PO charges and the unplanned '
    'charges. VAT and AIT are worked out when the bill is saved.';

// ── Create ──────────────────────────────────────────────────────────────────

/// Raises a draft bill from the received goods of a supplier's purchase order.
class CreateVendorBillModal extends StatefulWidget {
  final VendorBillRepository repository;
  final String companyId;

  /// Sends the draft; whether the server took it.
  final Future<bool> Function(VendorBillDraft draft) onSave;

  const CreateVendorBillModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.onSave,
  });

  @override
  State<CreateVendorBillModal> createState() => _CreateVendorBillModalState();
}

class _CreateVendorBillModalState extends State<CreateVendorBillModal>
    with SingleTickerProviderStateMixin {
  late final VendorBillOptions _options = VendorBillOptions(widget.repository)
    ..companyId = widget.companyId;
  late final _supplierSearch = DebouncedSearchController(
    (q) => _options.suppliers.search(q),
  );
  late final TabController _tabs = TabController(length: 3, vsync: this);

  final _invoiceNo = TextEditingController();
  final _exchangeRate = TextEditingController();
  final _otherCharges = TextEditingController();
  final _remarks = TextEditingController();

  String? _supplierId;
  String? _poId;
  String _billType = VendorBillType.goods;
  String _invoiceDate = erpApiDate(DateTime.now());
  String? _receivedDate;

  List<BillableGrnLine> _rows = const [];
  bool _loadingRows = false;

  /// The lines the user billed, by GRN line id.
  final Map<String, _LineFields> _lines = {};

  /// What the user typed for each PO adjustment, by its id.
  final Map<String, TextEditingController> _overrides = {};

  /// Fields taken out of the form, disposed with it.
  final List<ChangeNotifier> _retired = [];

  @override
  void initState() {
    super.initState();
    _options.suppliers.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _supplierSearch.dispose();
    _tabs.dispose();
    for (final controller in [
      _invoiceNo,
      _exchangeRate,
      _otherCharges,
      _remarks,
    ]) {
      controller.dispose();
    }
    for (final line in _lines.values) {
      line.dispose();
    }
    for (final controller in _overrides.values) {
      controller.dispose();
    }
    for (final retired in _retired) {
      retired.dispose();
    }
    super.dispose();
  }

  void _redraw() => setState(() {});

  // ── Source ────────────────────────────────────────────────────────────────

  void _forgetLines() {
    for (final line in _lines.values) {
      _retired.addAll([
        line.qty,
        line.price,
        line.discount,
        line.vat,
        line.ait,
      ]);
    }
    _lines.clear();
    _retired.addAll(_overrides.values);
    _overrides.clear();
  }

  Future<void> _chooseSupplier(String? id) async {
    if (id == _supplierId) return;
    _forgetLines();
    setState(() {
      _supplierId = id;
      _poId = null;
      _rows = const [];
      _loadingRows = id != null;
    });
    if (id == null) return;
    try {
      final rows = await widget.repository.fetchBillableLines(supplierId: id);
      if (!mounted || _supplierId != id) return;
      setState(() {
        _rows = rows;
        _loadingRows = false;
      });
    } catch (e) {
      if (!mounted || _supplierId != id) return;
      setState(() => _loadingRows = false);
      CustomToast.showToast(
        erpErrorText(e, 'Failed to load billable GRNs.'),
        type: ToastType.error,
      );
    }
  }

  void _choosePo(String? id) {
    if (id == _poId) return;
    _forgetLines();
    setState(() => _poId = id);
  }

  /// The purchase orders that have something left to bill, by id.
  Map<String, String> get _orders => {
    for (final row in _rows)
      row.purchaseOrderId: row.poNo.isEmpty ? row.purchaseOrderId : row.poNo,
  };

  List<BillableGrnLine> get _poRows => _poId == null
      ? const []
      : [
          for (final row in _rows)
            if (row.purchaseOrderId == _poId) row,
        ];

  List<BillableGrnLine> get _chosen => [
    for (final row in _poRows)
      if (_lines.containsKey(row.grnLineId)) row,
  ];

  // ── Lines ─────────────────────────────────────────────────────────────────

  void _include(BillableGrnLine row) {
    final fields = _LineFields();
    fields.qty.text = billEditable(row.availableToBill);
    fields.price.text = billEditable(row.poUnitPrice, digits: 6);
    _lines[row.grnLineId] = fields;
  }

  void _toggle(BillableGrnLine row) {
    final existing = _lines.remove(row.grnLineId);
    if (existing != null) {
      _retired.addAll([
        existing.qty,
        existing.price,
        existing.discount,
        existing.vat,
        existing.ait,
      ]);
    } else {
      _include(row);
    }
    _redraw();
  }

  void _selectAll() {
    for (final row in _poRows) {
      if (!_lines.containsKey(row.grnLineId)) _include(row);
    }
    _redraw();
  }

  void _unselectAll() {
    for (final row in _poRows) {
      final existing = _lines.remove(row.grnLineId);
      if (existing != null) {
        _retired.addAll([
          existing.qty,
          existing.price,
          existing.discount,
          existing.vat,
          existing.ait,
        ]);
      }
    }
    _redraw();
  }

  /// The PO's charges and deductions for the quantity being billed, one per
  /// adjustment.
  List<ExpectedAdjustment> get _expectedAdjustments {
    final byId = <String, ExpectedAdjustment>{};
    for (final row in _chosen) {
      final quantity = _typed(_lines[row.grnLineId]!.qty);
      final qty = quantity == null || quantity.isNaN ? 0.0 : quantity;
      for (final a in row.expectedAdjustments) {
        final share = row.shareOf(a.amount, qty);
        final previous = byId[a.poAdjustmentId];
        byId[a.poAdjustmentId] = ExpectedAdjustment(
          poAdjustmentId: a.poAdjustmentId,
          name: a.name,
          direction: a.direction,
          inItemCost: a.inItemCost,
          amount: (previous?.amount ?? 0) + share,
        );
      }
    }
    return byId.values.toList(growable: false);
  }

  TextEditingController _override(String id) =>
      _overrides.putIfAbsent(id, TextEditingController.new);

  /// Goods less discount, plus or minus the adjustments, plus the unplanned
  /// charges, as the server will have them before tax.
  double get _net {
    var goods = 0.0;
    var discount = 0.0;
    for (final row in _chosen) {
      final line = _lines[row.grnLineId]!;
      final qty = poNumber(line.qty) ?? 0;
      final price = poNumber(line.price) ?? 0;
      goods = billRound(goods + billRound(qty * price));
      final typed = _typed(line.discount);
      discount = billRound(
        discount +
            (typed == null
                ? row.shareOf(row.expectedDiscount, qty)
                : (typed.isNaN ? 0 : typed)),
      );
    }
    var adjusted = 0.0;
    for (final a in _expectedAdjustments) {
      final typed = _typed(_override(a.poAdjustmentId));
      final amount = typed == null || typed.isNaN ? a.amount : typed;
      adjusted = billRound(adjusted + (a.isDeduction ? -amount : amount));
    }
    final other = poNumber(_otherCharges) ?? 0;
    return billRound(goods - discount + adjusted + other);
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  bool _refuse(String problem, {int tab = 0}) {
    _tabs.animateTo(tab);
    return poRefuse(problem);
  }

  Future<bool> _submit() async {
    if (_supplierId == null) return _refuse('Select a supplier.');
    if (_poId == null) return _refuse('Select a purchase order.');
    if (_invoiceNo.text.trim().isEmpty) {
      return _refuse('Supplier invoice no is required.');
    }
    if (_invoiceDate.isEmpty) {
      return _refuse('Supplier invoice date is required.');
    }
    final rate = _typed(_exchangeRate);
    if (rate != null && (rate.isNaN || rate <= 0)) {
      return _refuse('Exchange rate must be greater than 0.');
    }
    final other = _typed(_otherCharges);
    if (other != null && other.isNaN) {
      return _refuse('Unplanned charges cannot be negative.');
    }
    final chosen = _chosen;
    if (chosen.isEmpty) {
      return _refuse('Select at least one GRN line to bill.', tab: 1);
    }

    final entries = <BillLineEntry>[];
    for (final row in chosen) {
      final line = _lines[row.grnLineId]!;
      final qty = _typed(line.qty);
      if (qty == null || qty.isNaN || qty <= 0) {
        return _refuse(
          'Billed quantity must be greater than zero on every selected line.',
          tab: 1,
        );
      }
      double? optional(TextEditingController c) {
        final value = _typed(c);
        return value == null || value.isNaN ? null : value;
      }

      entries.add(
        BillLineEntry(
          grnLineId: row.grnLineId,
          billedQuantity: qty,
          invoiceUnitPrice: poNumber(line.price) ?? 0,
          vatPercentage: optional(line.vat),
          aitPercentage: optional(line.ait),
          discount: optional(line.discount),
        ),
      );
    }

    final amounts = <String, double>{};
    for (final a in _expectedAdjustments) {
      final typed = _typed(_override(a.poAdjustmentId));
      if (typed == null) continue;
      if (typed.isNaN || typed < 0) {
        return _refuse('Adjustment amounts must be zero or more.', tab: 2);
      }
      amounts[a.poAdjustmentId] = typed;
    }

    return widget.onSave(
      VendorBillDraft(
        supplierId: _supplierId!,
        purchaseOrderId: _poId!,
        billType: _billType,
        invoiceNo: _invoiceNo.text,
        invoiceDate: _invoiceDate,
        invoiceReceivedDate: _receivedDate,
        exchangeRate: rate,
        otherCharges: other ?? 0,
        remarks: _remarks.text.trim(),
        lines: entries,
        adjustmentAmounts: amounts,
      ),
    );
  }

  // ── Tabs ──────────────────────────────────────────────────────────────────

  List<Widget> _detailsTab() => [
    ErpPickerField(
      picker: _options.suppliers,
      search: _supplierSearch,
      label: 'Supplier',
      hint: 'Select a supplier…',
      icon: Icons.storefront_outlined,
      isRequired: true,
      selectedId: _supplierId,
      onOpen: () {
        if (_options.suppliers.items.isEmpty) _options.suppliers.load();
      },
      onChanged: _chooseSupplier,
    ),
    ErpChoiceField(
      label: 'Purchase Order',
      hint: _supplierId == null
          ? 'Select a supplier first'
          : _loadingRows
          ? 'Loading billable GRNs…'
          : _orders.isEmpty
          ? 'Nothing left to bill'
          : 'Select a PO…',
      icon: Icons.receipt_long_outlined,
      isRequired: true,
      choices: _orders,
      value: _poId,
      onChanged: _choosePo,
    ),
    ErpChoiceField(
      label: 'Bill Type',
      hint: 'Select a type',
      icon: Icons.category_outlined,
      choices: vendorBillTypes,
      value: _billType,
      onChanged: (v) => setState(() => _billType = v ?? VendorBillType.goods),
    ),
    CustomTextFormField(
      label: 'Supplier Invoice No',
      hint: 'e.g. INV-2026-001',
      controller: _invoiceNo,
      isRequired: true,
      maxLines: 1,
    ),
    ErpDateField(
      label: 'Invoice Date',
      isRequired: true,
      value: _invoiceDate.isEmpty ? null : _invoiceDate,
      onChanged: (v) => setState(() => _invoiceDate = v ?? ''),
    ),
    ErpDateField(
      label: 'Invoice Received Date',
      value: _receivedDate,
      onChanged: (v) => setState(() => _receivedDate = v),
    ),
    poNumberField('Exchange Rate (optional)', _exchangeRate, hint: 'from PO'),
    poNumberField(
      'Unplanned Charges (price variance)',
      _otherCharges,
      hint: '0.000',
      onChanged: (_) => _redraw(),
    ),
    CustomTextFormField(
      label: 'Remarks',
      controller: _remarks,
      minLines: 2,
      maxLines: 4,
    ),
  ];

  List<Widget> _linesTab() {
    if (_poId == null) {
      return [
        _Note(
          _loadingRows
              ? 'Loading the received goods…'
              : 'Select a purchase order to list its received goods.',
        ),
      ];
    }
    final rows = _poRows;
    if (rows.isEmpty) {
      return const [_Note('No billable GRN lines for this PO.')];
    }
    return [
      Row(
        children: [
          const Expanded(child: _Note('Billable GRN lines')),
          TextButton(
            onPressed: _chosen.isEmpty ? null : _unselectAll,
            child: const Text('Unselect All'),
          ),
          TextButton(
            onPressed: _chosen.length == rows.length ? null : _selectAll,
            child: const Text('Select All'),
          ),
        ],
      ),
      for (final row in rows) _row(row),
    ];
  }

  Widget _row(BillableGrnLine row) {
    final line = _lines[row.grnLineId];
    final qty = line == null ? 0.0 : poNumber(line.qty) ?? 0;
    return _LineCard(
      highlighted: line != null,
      leading: Checkbox.adaptive(
        value: line != null,
        onChanged: (_) => _toggle(row),
      ),
      title: row.itemName.isEmpty ? '—' : row.itemName,
      caption:
          'GRN ${erpOrDash(row.grnNo)} · available '
          '${erpAmount(row.availableToBill)}',
      fields: line == null
          ? const []
          : [
              [
                poNumberField(
                  'Bill Qty',
                  line.qty,
                  isRequired: true,
                  onChanged: (_) => _redraw(),
                ),
                poNumberField(
                  'Inv. Price',
                  line.price,
                  isRequired: true,
                  onChanged: (_) => _redraw(),
                ),
              ],
              [
                poNumberField(
                  'Discount',
                  line.discount,
                  hint: erpAmount(row.shareOf(row.expectedDiscount, qty)),
                  onChanged: (_) => _redraw(),
                ),
              ],
              [
                poNumberField(
                  'VAT %',
                  line.vat,
                  hint: row.vatPercentage == null
                      ? 'PO'
                      : billEditable(row.vatPercentage!, digits: 2),
                ),
                poNumberField(
                  'AIT %',
                  line.ait,
                  hint: row.aitPercentage == null
                      ? 'PO'
                      : billEditable(row.aitPercentage!, digits: 2),
                ),
              ],
            ],
    );
  }

  List<Widget> _adjustmentsTab() {
    final adjustments = _expectedAdjustments;
    if (adjustments.isEmpty) {
      return const [
        _Note(
          'The PO has no charges or deductions for the lines being billed.',
        ),
      ];
    }
    return [
      const _Note(
        'PO charges and deductions for the billed quantity. Leave blank to '
        'follow the PO; type the invoiced amount if the supplier billed a '
        'different figure (the difference shows as a variance).',
      ),
      for (final a in adjustments)
        _LineCard(
          title: '${a.isDeduction ? '−' : '+'} ${a.name}',
          caption:
              '${a.inItemCost ? 'In item cost (clears GR-IR)' : 'Not in item cost (expense account)'}'
              ' · per PO ${erpAmount(a.amount)}',
          fields: [
            [
              poNumberField(
                'Invoiced',
                _override(a.poAdjustmentId),
                hint: erpAmount(a.amount),
                onChanged: (_) => _redraw(),
              ),
            ],
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) => ErpTabbedFormSheet(
      icon: Icons.receipt_long_outlined,
      title: 'New Vendor Bill',
      submitLabel: 'Create Draft',
      controller: _tabs,
      onSubmit: _submit,
      summary: _Estimate(lines: _chosen.length, net: _net),
      tabs: [
        ErpFormTab(
          label: 'Details',
          icon: Icons.info_outline_rounded,
          children: _detailsTab(),
        ),
        ErpFormTab(
          label: 'GRN Lines',
          icon: Icons.list_alt_rounded,
          badge: _chosen.isEmpty ? null : '${_chosen.length}',
          children: _linesTab(),
        ),
        ErpFormTab(
          label: 'Adjustments',
          icon: Icons.tune_rounded,
          children: [..._adjustmentsTab(), const _Note(_estimateNote)],
        ),
      ],
    ),
  );
}

// ── Edit ────────────────────────────────────────────────────────────────────

/// Changes a draft bill: its invoice details, the figures on each line and the
/// invoiced amount of each PO charge. The lines themselves are fixed; to bill
/// another receipt, reject the draft and raise a new bill.
class EditVendorBillModal extends StatefulWidget {
  final VendorBillRepository repository;
  final String billId;

  /// The bill, when the caller has it already; else it is fetched.
  final VendorBillRecord? record;

  /// Sends what changed; whether it worked.
  final Future<bool> Function(Map<String, dynamic> body) onSave;

  const EditVendorBillModal({
    super.key,
    required this.repository,
    required this.billId,
    this.record,
    required this.onSave,
  });

  @override
  State<EditVendorBillModal> createState() => _EditVendorBillModalState();
}

class _EditVendorBillModalState extends State<EditVendorBillModal> {
  VendorBillRecord? _record;
  String? _error;

  @override
  void initState() {
    super.initState();
    _record = widget.record;
    if (_record == null) _fetch();
  }

  Future<void> _fetch() async {
    setState(() => _error = null);
    try {
      final record = await widget.repository.fetchRecord(widget.billId);
      if (mounted) setState(() => _record = record);
    } catch (e) {
      if (mounted) {
        setState(() => _error = erpErrorText(e, 'Failed to load vendor bill.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = _record;
    if (record != null) {
      return _EditForm(record: record, onSave: widget.onSave);
    }
    return ErpFormSheet(
      icon: Icons.edit_note_rounded,
      title: 'Edit Vendor Bill',
      submitLabel: 'Save Changes',
      showSubmit: false,
      onSubmit: () async => false,
      children: [
        if (_error == null)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else ...[
          ErpMessage(icon: Icons.error_outline_rounded, text: _error!),
          ElevatedButton(onPressed: _fetch, child: const Text('Retry')),
        ],
      ],
    );
  }
}

class _EditForm extends StatefulWidget {
  final VendorBillRecord record;
  final Future<bool> Function(Map<String, dynamic> body) onSave;

  const _EditForm({required this.record, required this.onSave});

  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm>
    with SingleTickerProviderStateMixin {
  late final VendorBillRecord _record = widget.record;
  late final TabController _tabs = TabController(
    length: _record.adjustments.isEmpty ? 2 : 3,
    vsync: this,
  );

  late final _invoiceNo = TextEditingController(text: _record.invoiceNo);
  late final _exchangeRate = TextEditingController(
    text: billEditable(_record.exchangeRate, digits: 6),
  );
  late final _otherCharges = TextEditingController(
    text: billEditable(_record.otherCharges),
  );
  late final _remarks = TextEditingController(text: _record.remarks);
  late String _invoiceDate = poDateOnly(_record.invoiceDate) ?? '';
  late String _receivedDate = poDateOnly(_record.invoiceReceivedDate) ?? '';

  late final Map<String, _LineFields> _lines = {
    for (final line in _record.lines)
      line.id: _LineFields()
        ..qty.text = billEditable(line.billedQuantity)
        ..price.text = billEditable(line.invoiceUnitPrice, digits: 6)
        ..discount.text = billEditable(line.discount)
        ..vat.text = billEditable(line.vatPercentage, digits: 2)
        ..ait.text = billEditable(line.aitPercentage, digits: 2),
  };

  late final Map<String, TextEditingController> _amounts = {
    for (final a in _record.adjustments)
      a.id: TextEditingController(text: billEditable(a.amount)),
  };

  @override
  void dispose() {
    _tabs.dispose();
    for (final controller in [
      _invoiceNo,
      _exchangeRate,
      _otherCharges,
      _remarks,
      ..._amounts.values,
    ]) {
      controller.dispose();
    }
    for (final line in _lines.values) {
      line.dispose();
    }
    super.dispose();
  }

  void _redraw() => setState(() {});

  double _number(TextEditingController controller) {
    final value = _typed(controller);
    return value == null || value.isNaN ? 0 : value;
  }

  /// Goods less discount, plus or minus the adjustments and the unplanned
  /// charges, with what is typed.
  double get _net {
    var goods = 0.0;
    var discount = 0.0;
    for (final line in _record.lines) {
      final fields = _lines[line.id]!;
      goods += _number(fields.qty) * _number(fields.price);
      discount += _typed(fields.discount) == null
          ? line.discount
          : _number(fields.discount);
    }
    var adjusted = 0.0;
    for (final a in _record.adjustments) {
      final typed = _typed(_amounts[a.id]!);
      final amount = typed == null || typed.isNaN ? a.amount : typed;
      adjusted += a.isDeduction ? -amount : amount;
    }
    return billRound(goods - discount + adjusted + _number(_otherCharges));
  }

  bool _refuse(String problem, {int tab = 0}) {
    _tabs.animateTo(tab);
    return poRefuse(problem);
  }

  Future<bool> _submit() {
    if (_invoiceNo.text.trim().isEmpty) {
      return Future.value(_refuse('Supplier invoice no is required.'));
    }
    if (_invoiceDate.isEmpty) {
      return Future.value(_refuse('Supplier invoice date is required.'));
    }
    for (final line in _record.lines) {
      final qty = _typed(_lines[line.id]!.qty);
      if (qty != null && (qty.isNaN || qty <= 0)) {
        return Future.value(
          _refuse(
            'Line ${line.lineNo}: billed quantity must be greater than zero.',
            tab: 1,
          ),
        );
      }
    }
    for (final a in _record.adjustments) {
      final typed = _typed(_amounts[a.id]!);
      if (typed != null && (typed.isNaN || typed < 0)) {
        return Future.value(
          _refuse('${a.name}: amount must be zero or more.', tab: 2),
        );
      }
    }

    final body = vendorBillEditBody(
      record: _record,
      invoiceNo: _invoiceNo.text,
      invoiceDate: _invoiceDate,
      receivedDate: _receivedDate,
      exchangeRate: _exchangeRate.text,
      otherCharges: _otherCharges.text,
      remarks: _remarks.text,
      lines: {
        for (final entry in _lines.entries)
          entry.key: BillLineEdit(
            billedQuantity: entry.value.qty.text,
            invoiceUnitPrice: entry.value.price.text,
            discount: entry.value.discount.text,
            vatPercentage: entry.value.vat.text,
            aitPercentage: entry.value.ait.text,
          ),
      },
      adjustments: {
        for (final entry in _amounts.entries) entry.key: entry.value.text,
      },
    );
    if (body.isEmpty) {
      return Future.value(poRefuse('Nothing has changed.'));
    }
    return widget.onSave(body);
  }

  List<Widget> _detailsTab() => [
    _Note(
      '${_supplierLabel(_record.supplierName, _record.poNo, vendorBillLabelOf(_record))}'
      ' — fixed when the bill was created.',
    ),
    CustomTextFormField(
      label: 'Supplier Invoice No',
      hint: 'e.g. INV-2026-001',
      controller: _invoiceNo,
      isRequired: true,
      maxLines: 1,
    ),
    ErpDateField(
      label: 'Invoice Date',
      isRequired: true,
      value: _invoiceDate.isEmpty ? null : _invoiceDate,
      onChanged: (v) => setState(() => _invoiceDate = v ?? ''),
    ),
    ErpDateField(
      label: 'Invoice Received Date',
      value: _receivedDate.isEmpty ? null : _receivedDate,
      onChanged: (v) => setState(() => _receivedDate = v ?? ''),
    ),
    poNumberField('Exchange Rate', _exchangeRate, hint: 'from PO'),
    poNumberField(
      'Unplanned Charges (price variance)',
      _otherCharges,
      hint: '0.000',
      onChanged: (_) => _redraw(),
    ),
    CustomTextFormField(
      label: 'Remarks',
      controller: _remarks,
      minLines: 2,
      maxLines: 4,
    ),
  ];

  List<Widget> _linesTab() => [
    const _Note(
      'Billed lines: the GRN receipts this bill was raised against. To bill a '
      'different receipt, reject this draft and raise a new bill.',
    ),
    if (_record.lines.isEmpty) const _Note('This bill has no line items.'),
    for (final line in _record.lines)
      _LineCard(
        title: '#${line.lineNo} ${line.itemName.isEmpty ? '—' : line.itemName}',
        caption:
            'GRN ${erpOrDash(line.grnNo)} · received '
            '${erpAmount(line.receivedQuantity)}',
        fields: [
          [
            poNumberField(
              'Bill Qty',
              _lines[line.id]!.qty,
              onChanged: (_) => _redraw(),
            ),
            poNumberField(
              'Inv. Price',
              _lines[line.id]!.price,
              hint: erpAmount(line.poUnitPrice),
              onChanged: (_) => _redraw(),
            ),
          ],
          [
            poNumberField(
              'Discount',
              _lines[line.id]!.discount,
              hint: line.expectedDiscount == null
                  ? 'PO'
                  : erpAmount(line.expectedDiscount!),
              onChanged: (_) => _redraw(),
            ),
          ],
          [
            poNumberField('VAT %', _lines[line.id]!.vat),
            poNumberField('AIT %', _lines[line.id]!.ait),
          ],
        ],
      ),
  ];

  List<Widget> _adjustmentsTab() => [
    const _Note(
      'Leave blank to follow the PO; type the invoiced amount if the supplier '
      'billed a different figure.',
    ),
    for (final a in _record.adjustments)
      _LineCard(
        title: '${a.isDeduction ? '−' : '+'} ${a.name}',
        caption:
            '${a.inItemCost ? 'In item cost' : 'Not in item cost'} · per PO '
            '${erpAmount(a.expectedAmount)}',
        fields: [
          [
            poNumberField(
              'Invoiced',
              _amounts[a.id]!,
              hint: erpAmount(a.expectedAmount),
              onChanged: (_) => _redraw(),
            ),
          ],
        ],
      ),
  ];

  @override
  Widget build(BuildContext context) => ErpTabbedFormSheet(
    icon: Icons.edit_note_rounded,
    title: 'Edit Vendor Bill ${_record.billNo}',
    submitLabel: 'Save Changes',
    confirmSaveOf: 'vendor bill',
    controller: _tabs,
    onSubmit: _submit,
    summary: _Estimate(lines: _record.lines.length, net: _net),
    tabs: [
      ErpFormTab(
        label: 'Details',
        icon: Icons.info_outline_rounded,
        children: _detailsTab(),
      ),
      ErpFormTab(
        label: 'Lines',
        icon: Icons.list_alt_rounded,
        badge: '${_record.lines.length}',
        children: [..._linesTab(), const _Note(_estimateNote)],
      ),
      if (_record.adjustments.isNotEmpty)
        ErpFormTab(
          label: 'Adjustments',
          icon: Icons.tune_rounded,
          children: _adjustmentsTab(),
        ),
    ],
  );
}

/// The bill's type as the page words it.
String vendorBillLabelOf(VendorBillRecord record) =>
    record.billTypeLabel.isEmpty ? record.billType : record.billTypeLabel;
