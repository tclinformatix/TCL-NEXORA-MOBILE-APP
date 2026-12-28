import 'package:material_ui/material_ui.dart';

import '../../../models/common/erp_utils_models.dart';
import '../../../models/procurementManagement/vendor_adjustment_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../providers/procurementManagementProviders/vendor_adjustment_options.dart';
import '../../../repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import '../../../widgets/erp/erp_date_field.dart';
import '../../../widgets/erp/erp_tabbed_form_sheet.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/procurement_form_widgets.dart';
import '../utils/purchase_order_widgets.dart';

/// The fields of one adjustment line the user fills in, kept for as long as the
/// form is open. A removed line's controller is disposed with the form, as its
/// field is still on screen for that frame.
class _LineFields {
  String? advanceId;
  String? billId;
  final amount = TextEditingController();

  _LineFields({this.advanceId, this.billId, String? amount}) {
    if (amount != null) this.amount.text = amount;
  }

  double get value => poNumber(amount) ?? 0;
}

const _note =
    'Uses advances already paid (or credits the supplier owes back) to settle '
    'their posted bills. Posting books Dr Accounts Payable / Cr Advance to '
    'Suppliers; when the advance had AIT withheld, the bill\'s AIT on the '
    'covered part is released so tax is withheld once.';

/// The text a figure takes in a field.
String _typed(double value) =>
    adjustmentRound(value).toString().replaceFirst(RegExp(r'\.0$'), '');

/// Raises a draft adjustment, or changes one: the supplier, the date and the
/// lines that use their credits against their bills.
class VendorAdjustmentFormModal extends StatefulWidget {
  final VendorAdjustmentRepository repository;

  /// The company whose suppliers can be chosen.
  final String companyId;

  /// The draft being changed; null for a new one.
  final VendorAdjustmentRecord? record;

  /// Sends the draft; whether the server took it.
  final Future<bool> Function(VendorAdjustmentDraft draft) onSave;

  const VendorAdjustmentFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.record,
    required this.onSave,
  });

  @override
  State<VendorAdjustmentFormModal> createState() =>
      _VendorAdjustmentFormModalState();
}

class _VendorAdjustmentFormModalState extends State<VendorAdjustmentFormModal>
    with SingleTickerProviderStateMixin {
  late final VendorAdjustmentOptions _options = VendorAdjustmentOptions(
    widget.repository,
  )..companyId = widget.companyId;
  late final _supplierSearch = DebouncedSearchController(
    (q) => _options.suppliers.search(q),
  );
  late final TabController _tabs = TabController(length: 3, vsync: this);
  final _narration = TextEditingController();

  String? _supplierId;
  String _date = erpApiDate(DateTime.now());

  List<OpenCredit> _credits = const [];
  List<OpenBill> _bills = const [];
  bool _loading = false;
  String? _suggestingFor;

  final List<_LineFields> _lines = [];

  VendorAdjustmentRecord? get _record => widget.record;
  bool get _editing => _record != null;

  @override
  void initState() {
    super.initState();
    final record = _record;
    if (record == null) {
      _options.suppliers.load();
    } else {
      _supplierId = record.supplierId;
      _date = record.date ?? _date;
      _narration.text = record.narration;
      for (final line in record.lines) {
        _lines.add(
          _LineFields(
            advanceId: line.advanceId,
            billId: line.billId,
            amount: _typed(line.amount),
          ),
        );
      }
      _loadSource(record.supplierId);
    }
  }

  @override
  void dispose() {
    _options.dispose();
    _supplierSearch.dispose();
    _tabs.dispose();
    _narration.dispose();
    for (final line in _lines) {
      line.amount.dispose();
    }
    super.dispose();
  }

  void _redraw() => setState(() {});

  // ── Source ────────────────────────────────────────────────────────────────

  /// Loads what the supplier holds and owes. When editing, what this
  /// adjustment itself holds does not count against it.
  Future<void> _loadSource(String supplierId) async {
    setState(() {
      _loading = true;
      _credits = const [];
      _bills = const [];
    });
    try {
      final exclude = _record?.id;
      final results = await Future.wait([
        widget.repository.fetchOpenCredits(
          supplierId: supplierId,
          excludeAdjustment: exclude,
        ),
        widget.repository.fetchOpenBills(
          supplierId: supplierId,
          excludeAdjustment: exclude,
        ),
      ]);
      if (!mounted || _supplierId != supplierId) return;
      setState(() {
        _credits = results[0] as List<OpenCredit>;
        _bills = results[1] as List<OpenBill>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || _supplierId != supplierId) return;
      setState(() => _loading = false);
      CustomToast.showToast(
        erpErrorText(e, 'Failed to load the supplier\'s credits and bills.'),
        type: ToastType.error,
      );
    }
  }

  void _chooseSupplier(String? id) {
    if (id == _supplierId) return;
    setState(() {
      _supplierId = id;
      _lines.clear();
    });
    if (id != null) _loadSource(id);
  }

  OpenBill? _bill(String? id) {
    for (final bill in _bills) {
      if (bill.id == id) return bill;
    }
    return null;
  }

  OpenCredit? _credit(String? id) {
    for (final credit in _credits) {
      if (credit.id == id) return credit;
    }
    return null;
  }

  // ── Lines ─────────────────────────────────────────────────────────────────

  void _addLine() => setState(() => _lines.add(_LineFields()));

  void _removeLine(_LineFields line) => setState(() => _lines.remove(line));

  /// Replaces the lines on [bill] with what the server proposes for it.
  Future<void> _suggest(OpenBill bill) async {
    setState(() => _suggestingFor = bill.id);
    try {
      final found = await widget.repository.suggest(bill.id);
      if (!mounted) return;
      if (found.isEmpty) {
        CustomToast.showToast(
          'No advance or credit can be used on that bill.',
          type: ToastType.warning,
        );
      } else {
        setState(() {
          _lines.removeWhere((l) => l.billId == bill.id);
          for (final s in found) {
            _lines.add(
              _LineFields(
                advanceId: s.advanceId,
                billId: s.billId,
                amount: _typed(s.amount),
              ),
            );
          }
        });
        _tabs.animateTo(2);
      }
    } catch (e) {
      if (mounted) {
        CustomToast.showToast(
          erpErrorText(e, 'Could not get a suggestion for that bill.'),
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _suggestingFor = null);
    }
  }

  /// The lines that are complete: a credit, a bill and an amount.
  List<_LineFields> get _complete => [
    for (final line in _lines)
      if (line.advanceId != null && line.billId != null && line.value > 0) line,
  ];

  double get _total =>
      adjustmentRound(_complete.fold(0.0, (sum, l) => sum + l.value));

  /// The first credit the lines draw more from than it has, if any.
  String? get _creditProblem {
    final used = <String, double>{};
    for (final line in _complete) {
      used[line.advanceId!] = adjustmentRound(
        (used[line.advanceId!] ?? 0) + line.value,
      );
    }
    for (final entry in used.entries) {
      final credit = _credit(entry.key);
      if (credit != null && credit.available - entry.value < 0) {
        return '${credit.advanceNo} only has '
            '${erpAmountText(credit.available)} available.';
      }
    }
    return null;
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  bool _refuse(String problem, {int tab = 0}) {
    _tabs.animateTo(tab);
    return poRefuse(problem);
  }

  Future<bool> _submit() async {
    if (_supplierId == null) return _refuse('Select a supplier.');
    if (_date.isEmpty) return _refuse('Adjustment date is required.');
    for (final line in _lines) {
      if (poNumber(line.amount) == null) {
        return _refuse('Amounts must be numbers.', tab: 2);
      }
    }
    final lines = _complete;
    if (lines.isEmpty) {
      return _refuse(
        'Add at least one line: a credit, a bill and an amount.',
        tab: 2,
      );
    }
    final problem = _creditProblem;
    if (problem != null) return _refuse(problem, tab: 2);
    return widget.onSave(
      VendorAdjustmentDraft(
        supplierId: _supplierId!,
        date: _date,
        narration: _narration.text.trim(),
        lines: [
          for (final line in lines)
            AdjustmentLineEntry(
              advanceId: line.advanceId!,
              billId: line.billId!,
              amount: line.value,
            ),
        ],
      ),
    );
  }

  // ── Tabs ──────────────────────────────────────────────────────────────────

  List<Widget> _detailsTab() => [
    const FormNote(_note),
    ErpPickerField(
      picker: _options.suppliers,
      search: _supplierSearch,
      label: 'Supplier',
      hint: 'Suppliers holding an advance or credit',
      icon: Icons.storefront_outlined,
      isRequired: true,
      enabled: !_editing,
      known: _editing
          ? ErpOption(id: _record!.supplierId, label: _record!.supplierName)
          : null,
      selectedId: _supplierId,
      onOpen: () {
        if (_options.suppliers.items.isEmpty) _options.suppliers.load();
      },
      onChanged: _chooseSupplier,
    ),
    ErpDateField(
      label: 'Adjustment Date',
      isRequired: true,
      value: _date.isEmpty ? null : _date,
      onChanged: (v) => setState(() => _date = v ?? ''),
    ),
    CustomTextFormField(
      label: 'Narration',
      controller: _narration,
      minLines: 2,
      maxLines: 4,
    ),
  ];

  List<Widget> _billsTab() {
    if (_supplierId == null) {
      return const [FormNote('Select a supplier to list their open bills.')];
    }
    if (_loading) return const [FormNote('Loading the open bills…')];
    if (_bills.isEmpty) {
      return const [
        FormNote(
          'No posted bill of this supplier has anything left to settle.',
        ),
      ];
    }
    return [
      const FormNote(
        'Posted bills with something left to settle. Suggest fills the lines '
        'for a bill from the credits that fit it.',
      ),
      for (final bill in _bills)
        FormLineCard(
          title: bill.billNo.isEmpty ? bill.id : bill.billNo,
          caption: [
            if (bill.invoiceDate != null) 'Invoice ${bill.invoiceDate}',
            if (bill.poNo.isNotEmpty) 'PO ${bill.poNo}',
            'open ${erpAmount(bill.remaining)}',
            'available ${erpAmount(bill.available)}',
            if (bill.onHold) 'on payment hold',
          ].join(' · '),
          leading: IconButton.outlined(
            tooltip: 'Suggest for ${bill.billNo}',
            visualDensity: VisualDensity.compact,
            onPressed: bill.available <= 0 || _suggestingFor != null
                ? null
                : () => _suggest(bill),
            icon: _suggestingFor == bill.id
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_fix_high_rounded, size: 18),
          ),
        ),
    ];
  }

  Widget _lineCard(int index, _LineFields line) {
    final bill = _bill(line.billId);
    return FormLineCard(
      title: 'Line ${index + 1}',
      caption: bill == null
          ? 'Pick a credit, a bill and an amount.'
          : 'Bill available ${erpAmount(bill.available)}',
      leading: IconButton(
        tooltip: 'Remove line ${index + 1}',
        visualDensity: VisualDensity.compact,
        onPressed: () => _removeLine(line),
        icon: const Icon(Icons.delete_outline_rounded, size: 20),
      ),
      fields: [
        [
          ErpChoiceField(
            label: 'Advance / Credit',
            hint: 'Select a credit',
            isRequired: true,
            choices: {for (final c in _credits) c.id: c.label},
            value: _credit(line.advanceId)?.id,
            onChanged: (v) => setState(() => line.advanceId = v),
          ),
        ],
        [
          ErpChoiceField(
            label: 'Bill',
            hint: 'Select a bill',
            isRequired: true,
            choices: {for (final b in _bills) b.id: b.label},
            value: bill?.id,
            onChanged: (v) => setState(() => line.billId = v),
          ),
        ],
        [
          poNumberField(
            'Amount',
            line.amount,
            isRequired: true,
            onChanged: (_) => _redraw(),
          ),
        ],
      ],
    );
  }

  List<Widget> _linesTab() {
    if (_supplierId == null) {
      return const [FormNote('Select a supplier to add lines.')];
    }
    return [
      if (_lines.isEmpty) const FormNote('No lines yet.'),
      for (var i = 0; i < _lines.length; i++) _lineCard(i, _lines[i]),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _loading ? null : _addLine,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add Line'),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) => ErpTabbedFormSheet(
      icon: Icons.balance_outlined,
      title: _editing
          ? 'Edit ${_record!.adjustmentNo}'
          : 'New Vendor Adjustment',
      submitLabel: _editing ? 'Save Changes' : 'Create Draft',
      controller: _tabs,
      onSubmit: _submit,
      summary: Row(
        children: [
          Expanded(
            child: Text(
              'Total used',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Text(
            erpMoney(_total),
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
      tabs: [
        ErpFormTab(
          label: 'Details',
          icon: Icons.info_outline_rounded,
          children: _detailsTab(),
        ),
        ErpFormTab(
          label: 'Open Bills',
          icon: Icons.receipt_long_outlined,
          badge: _bills.isEmpty ? null : '${_bills.length}',
          children: _billsTab(),
        ),
        ErpFormTab(
          label: 'Lines',
          icon: Icons.list_alt_rounded,
          badge: _complete.isEmpty ? null : '${_complete.length}',
          children: _linesTab(),
        ),
      ],
    ),
  );
}
