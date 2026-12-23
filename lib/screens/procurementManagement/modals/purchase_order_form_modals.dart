import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/common/erp_utils_models.dart';
import '../../../models/procurementManagement/purchase_order_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../providers/common_properties_provider.dart';
import '../../../providers/procurementManagementProviders/purchase_order_options.dart';
import '../../../repositories/procurementManagementRepositories/purchase_order_repository.dart';
import '../../../widgets/erp/erp_date_field.dart';
import '../../../widgets/erp/erp_tabbed_form_sheet.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/rich_text/rich_text_controller.dart';
import '../../../widgets/rich_text/rich_text_editor.dart';
import '../utils/purchase_order_form_widgets.dart';
import '../utils/purchase_order_widgets.dart';
import '../utils/purchase_order_text.dart';

/// The signed-in employee as a choice, to start the buyer of an employee-paid
/// purchase on; null when it is not known.
ErpOption? _currentEmployee(BuildContext context) {
  try {
    final user = context.read<CommonPropertiesProvider>().user;
    if (user == null || user.employeeId.isEmpty) return null;
    return ErpOption(
      id: user.employeeId,
      label: '${user.fullName} (${user.employeeId})',
    );
  } catch (_) {
    return null;
  }
}

// ── New order ───────────────────────────────────────────────────────────────

/// Shows the form for a new purchase order and creates what it sends. Returns
/// what the server made, or null when nothing was.
Future<PurchaseOrderCreated?> showCreatePurchaseOrder(
  BuildContext context, {
  required String companyId,
}) async {
  final repository = context.read<PurchaseOrderRepository>();
  final employee = _currentEmployee(context);
  PurchaseOrderCreated? created;
  await showErpSheet<void>(
    context,
    CreatePurchaseOrderModal(
      repository: repository,
      companyId: companyId,
      currentEmployee: employee,
      onSave: (draft) async {
        try {
          created = await repository.create(draft);
          CustomToast.showToast(
            created!.poNo.isEmpty
                ? 'Purchase order created'
                : 'Purchase Order ${created!.poNo} created successfully',
            type: ToastType.success,
          );
          return true;
        } catch (e) {
          CustomToast.showToast(
            erpErrorText(e, 'Failed to create the purchase order'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return created;
}

enum _Tab { details, terms, bills, lines, adjustments, summary }

/// The terms template and its text, as the web's form has them.
class _TermsSection extends StatelessWidget {
  final PurchaseOrderOptions options;
  final TextEditingController search;
  final String? templateId;
  final ErpOption? known;
  final ValueChanged<String?> onTemplate;
  final RichTextController terms;

  const _TermsSection({
    required this.options,
    required this.search,
    required this.templateId,
    required this.known,
    required this.onTemplate,
    required this.terms,
  });

  @override
  Widget build(BuildContext context) => PoSection(
    icon: Icons.gavel_rounded,
    title: 'Terms & Conditions',
    subtitle:
        'Pick a template, then edit the text for this order if needed. '
        'Formatting is kept.',
    children: [
      ErpPickerField(
        picker: options.terms,
        search: search,
        label: 'Terms & Conditions Template',
        hint: 'Select a template',
        icon: Icons.gavel_rounded,
        isRequired: true,
        selectedId: templateId,
        known: known,
        onChanged: onTemplate,
      ),
      RichTextEditor(
        controller: terms,
        label: 'Terms & Conditions',
        hint: 'Edit the terms if needed',
        isRequired: true,
        minLines: 10,
      ),
    ],
  );
}

/// A purchase order made directly, or from a requisition or a raise.
class CreatePurchaseOrderModal extends StatefulWidget {
  final PurchaseOrderRepository repository;
  final String companyId;
  final Future<bool> Function(PurchaseOrderDraft draft) onSave;

  /// Who the buyer of an employee-paid purchase starts as.
  final ErpOption? currentEmployee;

  const CreatePurchaseOrderModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.onSave,
    this.currentEmployee,
  });

  @override
  State<CreatePurchaseOrderModal> createState() =>
      _CreatePurchaseOrderModalState();
}

class _CreatePurchaseOrderModalState extends State<CreatePurchaseOrderModal>
    with TickerProviderStateMixin {
  late final PurchaseOrderOptions _options = PurchaseOrderOptions(
    widget.repository,
    companyId: widget.companyId,
  );
  late final _searches = PoLineSearches(_options);
  late final _sourceSearch = DebouncedSearchController(
    (q) =>
        (_mode == PurchaseOrderMode.fromRaisedOrder
                ? _options.raisedSources
                : _options.requisitionSources)
            .search(q),
  );
  late final _supplierSearch = DebouncedSearchController(
    (q) => _options.suppliers.search(q),
  );
  late final _buyerSearch = DebouncedSearchController(
    (q) => _options.employees.search(q),
  );
  late final _contactSearch = DebouncedSearchController(
    (q) => _options.employees.search(q),
  );
  late final _purchaseCurrencySearch = DebouncedSearchController(
    (q) => _options.currencies.search(q),
  );
  late final _exchangeCurrencySearch = DebouncedSearchController(
    (q) => _options.currencies.search(q),
  );
  late final _termsSearch = DebouncedSearchController(
    (q) => _options.terms.search(q),
  );

  final _rate = TextEditingController(text: '1');
  final _vat = TextEditingController(text: '15');
  final _ait = TextEditingController(text: '5');
  final _recovery = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _remarks = TextEditingController();
  final _terms = RichTextController();
  final _adjustments = <PoAdjustmentDraft>[];
  final _lines = <PoLineDraft>[];
  final _shopBills = <PoShopBillDraft>[];

  /// What the default rates were before the last change, to tell which lines
  /// still follow them.
  String _previousVat = '15';
  String _previousAit = '5';

  late TabController _tabs = TabController(length: _shown.length, vsync: this);

  String? _mode;
  String _payer = PurchaseOrderSettlement.supplier;
  String? _sourceId;
  String? _supplierId;
  String? _buyerId;
  ErpOption? _buyer;
  String? _contactId;
  String? _purchaseCurrencyId;
  String? _exchangeCurrencyId;
  String? _termsId;
  String? _deliveryDate;
  bool _loadingLines = false;

  bool get _isDirect => _mode == PurchaseOrderMode.direct;
  bool get _isEmployee =>
      _isDirect && _payer == PurchaseOrderSettlement.employee;
  bool get _fromSource =>
      _mode != null && PurchaseOrderMode.isFromSource(_mode!);

  List<_Tab> get _shown => [
    _Tab.details,
    _Tab.terms,
    if (_isEmployee) _Tab.bills,
    _Tab.lines,
    _Tab.adjustments,
    _Tab.summary,
  ];

  @override
  void dispose() {
    _tabs.dispose();
    _options.dispose();
    _searches.dispose();
    for (final search in [
      _sourceSearch,
      _supplierSearch,
      _buyerSearch,
      _contactSearch,
      _purchaseCurrencySearch,
      _exchangeCurrencySearch,
      _termsSearch,
    ]) {
      search.dispose();
    }
    for (final controller in [
      _rate,
      _vat,
      _ait,
      _recovery,
      _phone,
      _address,
      _remarks,
      _terms,
    ]) {
      controller.dispose();
    }
    for (final adjustment in _adjustments) {
      adjustment.dispose();
    }
    for (final bill in _shopBills) {
      bill.dispose();
    }
    _clearLines();
    super.dispose();
  }

  void _clearLines() {
    for (final line in _lines) {
      line.dispose();
    }
    _lines.clear();
  }

  void _redraw() => setState(() {});

  /// Moves to the tab that holds [tab].
  void _go(_Tab tab) {
    final index = _shown.indexOf(tab);
    if (index >= 0 && index != _tabs.index) _tabs.animateTo(index);
  }

  /// A purchase paid by an employee has a tab of shop bills the other has not.
  void _syncTabs() {
    if (_tabs.length == _shown.length) return;
    final old = _tabs;
    _tabs = TabController(length: _shown.length, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  PoLineDraft _blankLine() => PoLineDraft(
    vat: poEditable(poNumber(_vat) ?? 0),
    ait: _isEmployee ? '0' : poEditable(poNumber(_ait) ?? 0),
    // Items off one shop's bill are typed together, so a new row starts on the
    // bill the one before it is on.
    shopBillRef: _isEmployee
        ? (_lines.lastOrNull?.shopBillRef ?? _shopBills.firstOrNull?.ref)
        : null,
  );

  /// Changing how it is made starts the items again.
  void _chooseMode(String? mode) {
    if (mode == _mode) return;
    _clearLines();
    _sourceSearch.clear();
    setState(() {
      _mode = mode;
      _sourceId = null;
      if (mode != PurchaseOrderMode.direct) {
        _setPayer(PurchaseOrderSettlement.supplier);
      }
      if (mode == PurchaseOrderMode.direct) _lines.add(_blankLine());
    });
    if (mode == null) return;
    _options.suppliers.load();
    _options.employees.load();
    _options.terms.load();
    unawaited(_loadCurrencies());
    if (mode == PurchaseOrderMode.direct) {
      _options.items.load();
      _options.units.load();
    } else if (mode == PurchaseOrderMode.fromRaisedOrder) {
      _options.raisedSources.load();
    } else {
      _options.requisitionSources.load();
    }
  }

  /// Who pays the shops: a supplier on credit, or the buyer in cash.
  void _setPayer(String payer) {
    if (payer == _payer) return;
    _payer = payer;
    for (final bill in _shopBills) {
      bill.dispose();
    }
    _shopBills.clear();
    if (_isEmployee) {
      // A cash purchase has no supplier, no advance to recover and no tax
      // withheld; it starts with one shop bill, which every item is on.
      _supplierId = null;
      _recovery.clear();
      _ait.text = '0';
      _previousAit = '0';
      final first = PoShopBillDraft();
      _shopBills.add(first);
      for (final line in _lines) {
        line.ait.text = '0';
        line.shopBillRef = first.ref;
      }
      if (_buyerId == null && widget.currentEmployee != null) {
        _buyerId = widget.currentEmployee!.id;
        _buyer = widget.currentEmployee;
      }
    } else {
      _buyerId = null;
      _buyer = null;
      for (final line in _lines) {
        line.shopBillRef = null;
      }
    }
    _syncTabs();
  }

  void _choosePayer(String payer) {
    setState(() => _setPayer(payer));
    if (payer == PurchaseOrderSettlement.employee) _options.employees.load();
  }

  /// Both currencies start as BDT, else the first of the list.
  Future<void> _loadCurrencies() async {
    await _options.currencies.load();
    if (!mounted) return;
    final currencies = _options.currencies.items;
    if (currencies.isEmpty) return;
    final start =
        currencies.where((c) => c.code == 'BDT').firstOrNull ??
        currencies.first;
    setState(() {
      _purchaseCurrencyId ??= start.id;
      _exchangeCurrencyId ??= start.id;
    });
  }

  Future<void> _chooseSource(String? id) async {
    _clearLines();
    setState(() {
      _sourceId = id;
      _loadingLines = id != null;
    });
    if (id == null) return;
    try {
      final lines = await widget.repository.fetchSourceLines(
        companyId: widget.companyId,
        mode: _mode!,
        sourceId: id,
      );
      if (!mounted || _sourceId != id) return;
      setState(() {
        for (final line in lines) {
          _lines.add(
            PoLineDraft.fromSource(
              line,
              vat: poNumber(_vat) ?? 0,
              ait: poNumber(_ait) ?? 0,
            ),
          );
        }
      });
    } catch (e) {
      CustomToast.showToast(
        erpErrorText(e, 'Failed to load lines from selected source.'),
        type: ToastType.error,
      );
    } finally {
      if (mounted && _sourceId == id) setState(() => _loadingLines = false);
    }
  }

  void _chooseTerms(String? id) {
    final template = _options.terms.byId(id);
    setState(() {
      _termsId = id;
      if (template != null) _terms.load(template.text);
    });
  }

  /// The default rate changed: the lines still on the old one follow it, the
  /// ones that were changed by hand keep theirs.
  void _followRate(bool vat) {
    final rate = vat ? _vat : _ait;
    final previous = vat ? _previousVat : _previousAit;
    for (final line in _lines) {
      final field = vat ? line.vat : line.ait;
      if (field.text == previous && !(!vat && _isEmployee)) {
        field.text = rate.text;
      }
    }
    if (vat) {
      _previousVat = rate.text;
    } else {
      _previousAit = rate.text;
    }
    setState(() {});
  }

  /// "Apply to all lines" for the default VAT or AIT.
  void _applyRate(bool vat) {
    final rate = vat ? _vat : _ait;
    for (final line in _lines) {
      (vat ? line.vat : line.ait).text = rate.text;
    }
    setState(() {});
    CustomToast.showToast(
      'Applied ${vat ? 'VAT' : 'AIT'} % to all items.',
      type: ToastType.success,
    );
  }

  int _differing(bool vat) {
    final rate = poRound(poNumber(vat ? _vat : _ait) ?? 0);
    return _active
        .where(
          (line) => poRound(poNumber(vat ? line.vat : line.ait) ?? 0) != rate,
        )
        .length;
  }

  Iterable<PoLineDraft> get _active =>
      _isDirect ? _lines : _lines.where((line) => line.checked);

  List<PoAdjustment> get _adjustmentList => [
    for (final row in _adjustments) row.adjustment,
  ];

  PoTotals get _totals =>
      PoTotals.of([for (final line in _active) line.figures], _adjustmentList);

  String get _currency =>
      _options.currencies.byId(_purchaseCurrencyId)?.code ?? '';

  String get _buyerName => _buyer?.label ?? 'the buyer';

  Future<bool> _submit() {
    final problem = _problem();
    if (problem != null) {
      _go(problem.$1);
      return Future.value(poRefuse(problem.$2));
    }
    final recovery = _recovery.text.trim();
    return widget.onSave(
      PurchaseOrderDraft(
        companyId: widget.companyId,
        mode: _mode!,
        sourceId: _isDirect ? null : _sourceId,
        supplierId: _supplierId ?? '',
        purchaseCurrencyId: _purchaseCurrencyId!,
        exchangeCurrencyId: _exchangeCurrencyId!,
        exchangeRate: double.parse(_rate.text.trim()),
        defaultVatPercentage: poNumber(_vat)!,
        defaultAitPercentage: poNumber(_ait)!,
        adjustments: _adjustmentList,
        expectedDeliveryDate: _deliveryDate!,
        deliveryAddress: _address.text.trim(),
        deliveryContactPersonId: _contactId,
        deliveryContactNo: _phone.text.trim(),
        termsId: _termsId!,
        termsText: _terms.htmlForSaving,
        remarks: _remarks.text.trim(),
        advanceRecoveryPercent: _isEmployee || recovery.isEmpty
            ? null
            : double.parse(recovery),
        lines: [for (final line in _active) line.input],
        settlementMode: _isEmployee
            ? PurchaseOrderSettlement.employee
            : PurchaseOrderSettlement.supplier,
        settlementEmployeeId: _isEmployee ? _buyerId : null,
        shopBills: [for (final bill in _shopBills) bill.input],
      ),
    );
  }

  /// What is wrong with the form, in the web's words and order, and the tab
  /// that holds it.
  (_Tab, String)? _problem() {
    if (_mode == null) return (_Tab.details, 'PO Creation Mode is required.');
    if (_fromSource && _sourceId == null) {
      return (
        _Tab.details,
        '${_mode == PurchaseOrderMode.fromRaisedOrder ? 'Purchase Order' : 'Requisition'} No is required.',
      );
    }
    if (_isEmployee) {
      if (_buyerId == null) {
        return (_Tab.details, 'Choose who paid for this purchase.');
      }
      final bills = poShopBillProblem(_shopBills);
      if (bills != null) return (_Tab.bills, bills);
      final unassigned = _lines.indexWhere((line) => line.shopBillRef == null);
      if (unassigned != -1) {
        return (
          _Tab.lines,
          'Row ${unassigned + 1}: choose the shop bill this item was bought '
              'on.',
        );
      }
    } else if (_supplierId == null) {
      return (_Tab.details, 'Supplier is required.');
    }
    if (_purchaseCurrencyId == null || _exchangeCurrencyId == null) {
      return (_Tab.details, 'Currencies are required.');
    }
    final rate = double.tryParse(_rate.text.trim());
    if (rate == null || rate <= 0) {
      return (_Tab.details, 'Exchange rate must be greater than 0.');
    }
    final date = _deliveryDate;
    if (date == null) {
      return (_Tab.details, 'Expected Delivery Date is required.');
    }
    final due = DateTime.tryParse(date);
    if (due != null && due.isBefore(poToday)) {
      return (_Tab.details, 'Expected Delivery Date cannot be in the past.');
    }
    if (_address.text.trim().isEmpty) {
      return (_Tab.details, 'Delivery Address is required.');
    }
    if (_termsId == null) {
      return (_Tab.terms, 'Terms & Conditions Template is required.');
    }
    if (_terms.isBlank) {
      return (_Tab.terms, 'Terms & Conditions Text is required.');
    }
    final rates = poRatesProblem(poNumber(_vat), poNumber(_ait));
    if (rates != null) return (_Tab.details, rates);
    final recovery = _recovery.text.trim();
    if (!_isEmployee &&
        recovery.isNotEmpty &&
        !poIsPercentage(double.tryParse(recovery))) {
      return (
        _Tab.details,
        'Advance recovery percentage must be between 0 and 100.',
      );
    }
    final totals = _totals;
    final adjustments = poAdjustmentProblems(
      _adjustmentList,
      linesTotal: totals.linesTotal,
      taxableTotal: totals.lines.taxable,
    );
    if (adjustments.isNotEmpty) return (_Tab.adjustments, adjustments.first);
    final lines = _active.toList();
    if (lines.isEmpty) {
      return (_Tab.lines, 'Please add or select at least one line item.');
    }
    for (final (index, line) in lines.indexed) {
      final problem = line.problem(row: '${index + 1}');
      if (problem != null) return (_Tab.lines, problem);
    }
    if (totals.grandTotal < 0) {
      return (
        _Tab.summary,
        'Grand total cannot be negative — reduce the deductions.',
      );
    }
    return null;
  }

  // ── Tabs ──────────────────────────────────────────────────────────────────

  Widget _modeField() => ErpChoiceField(
    label: 'PO Creation Mode',
    hint: 'Select PO creation mode',
    icon: Icons.alt_route_rounded,
    isRequired: true,
    choices: PurchaseOrderMode.labels,
    value: _mode,
    onChanged: _chooseMode,
  );

  List<Widget> _detailsTab() {
    if (_mode == null) {
      return [
        PoSection(
          icon: Icons.alt_route_rounded,
          title: 'Creation',
          children: [_modeField()],
        ),
        const ErpMessage(
          icon: Icons.note_add_outlined,
          text: 'Choose a creation mode above to create your order',
        ),
      ];
    }
    final lineCount = _active.length;
    return [
      PoSection(
        icon: Icons.alt_route_rounded,
        title: 'Creation',
        children: [
          _modeField(),
          if (_fromSource)
            ErpPickerField(
              key: ValueKey(_mode),
              picker: _mode == PurchaseOrderMode.fromRaisedOrder
                  ? _options.raisedSources
                  : _options.requisitionSources,
              search: _sourceSearch,
              label: _mode == PurchaseOrderMode.fromRaisedOrder
                  ? 'Raised Requisition No'
                  : 'Requisition No',
              hint: _mode == PurchaseOrderMode.fromRaisedOrder
                  ? 'Search raised requisitions...'
                  : 'Search requisitions...',
              icon: Icons.shopping_cart_checkout_rounded,
              isRequired: true,
              enabled: !_loadingLines,
              selectedId: _sourceId,
              onChanged: _chooseSource,
            ),
          if (_isDirect) PoPayerChoice(value: _payer, onChanged: _choosePayer),
        ],
      ),
      PoSection(
        icon: Icons.info_outline_rounded,
        title: _isEmployee
            ? 'Purchase & Buyer Information'
            : 'Purchase & Supplier Information',
        children: [
          if (_isEmployee) ...[
            ErpPickerField(
              picker: _options.employees,
              search: _buyerSearch,
              label: 'Purchased by',
              hint: 'Select the buyer...',
              icon: Icons.person_outline_rounded,
              isRequired: true,
              selectedId: _buyerId,
              known: _buyer,
              onChanged: (id) => setState(() {
                _buyerId = id;
                _buyer = _options.employees.byId(id) ?? _buyer;
              }),
            ),
            Text(
              'The company settles with this person, not with the shops.',
              style: Theme.of(context).textTheme.poSmall,
            ),
          ] else
            ErpPickerField(
              picker: _options.suppliers,
              search: _supplierSearch,
              label: 'Supplier',
              hint: 'Select a supplier',
              icon: Icons.storefront_outlined,
              isRequired: true,
              selectedId: _supplierId,
              onChanged: (id) => setState(() => _supplierId = id),
            ),
          ErpDateField(
            label: 'Expected Delivery Date',
            isRequired: true,
            firstDate: poToday,
            value: _deliveryDate,
            onChanged: (v) => setState(() => _deliveryDate = v),
          ),
          ErpPickerField(
            picker: _options.employees,
            search: _contactSearch,
            label: 'Delivery Contact Person',
            hint: 'Select a person',
            icon: Icons.person_outline_rounded,
            selectedId: _contactId,
            onChanged: (id) => setState(() => _contactId = id),
          ),
          CustomTextFormField(
            label: 'Contact Person Phone',
            hint: 'Enter phone number...',
            controller: _phone,
            maxLines: 1,
            textInputType: TextInputType.phone,
            onChanged: (v) {
              final cleaned = poPhoneOf(v ?? '');
              if (cleaned != v) {
                _phone.value = TextEditingValue(
                  text: cleaned,
                  selection: TextSelection.collapsed(offset: cleaned.length),
                );
              }
            },
          ),
          CustomTextFormField(
            label: 'Delivery Address',
            hint: 'Enter delivery address...',
            controller: _address,
            isRequired: true,
            minLines: 1,
            maxLines: 3,
          ),
          ErpPickerField(
            picker: _options.currencies,
            search: _purchaseCurrencySearch,
            label: 'Purchase Currency',
            hint: 'Select a currency',
            icon: Icons.payments_outlined,
            isRequired: true,
            selectedId: _purchaseCurrencyId,
            onChanged: (id) => setState(() => _purchaseCurrencyId = id),
          ),
          ErpPickerField(
            picker: _options.currencies,
            search: _exchangeCurrencySearch,
            label: 'Exchange Currency',
            hint: 'Select a currency',
            icon: Icons.currency_exchange_rounded,
            isRequired: true,
            selectedId: _exchangeCurrencyId,
            onChanged: (id) => setState(() => _exchangeCurrencyId = id),
          ),
          poNumberField('Exchange Rate', _rate, isRequired: true),
        ],
      ),
      PoSection(
        icon: Icons.percent_rounded,
        title: 'Taxes & Recovery',
        subtitle:
            'The default rates pre-fill the lines; each line is taxed at its '
            'own.',
        children: [
          PoDefaultRateField(
            label: 'Default VAT %',
            controller: _vat,
            lineCount: lineCount,
            differing: _differing(true),
            onChanged: (_) => _followRate(true),
            onApply: () => _applyRate(true),
          ),
          PoDefaultRateField(
            label: 'Default AIT %',
            controller: _ait,
            enabled: !_isEmployee,
            hint: _isEmployee ? 'Nothing is withheld from a cash memo' : null,
            lineCount: _isEmployee ? 0 : lineCount,
            differing: _differing(false),
            onChanged: (_) => _followRate(false),
            onApply: () => _applyRate(false),
          ),
          if (!_isEmployee) ...[
            poNumberField(
              'Advance Recovery %',
              _recovery,
              hint: 'As much as available (optional)',
            ),
            Text(
              "Share of each bill on this PO suggested for recovery from the "
              "vendor's open advances.",
              style: Theme.of(context).textTheme.poSmall,
            ),
          ],
        ],
      ),
      PoSection(
        icon: Icons.notes_rounded,
        title: 'Remarks',
        children: [
          CustomTextFormField(
            label: 'Remarks',
            hint: 'Enter general remarks...',
            controller: _remarks,
            minLines: 2,
            maxLines: 4,
          ),
        ],
      ),
    ];
  }

  Widget _lineBox(BuildContext context, int index, PoLineDraft line) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isDirect)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Item ${index + 1}',
                      style: theme.textTheme.poTitle,
                    ),
                  ),
                  if (_lines.length > 1)
                    IconButton(
                      tooltip: 'Remove Item',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () {
                        setState(() => _lines.remove(line));
                        line.dispose();
                      },
                    ),
                ],
              )
            else
              CheckboxListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  line.item?.label ?? '',
                  style: theme.textTheme.poTitle,
                ),
                value: line.checked,
                onChanged: (v) => setState(() => line.checked = v ?? false),
              ),
            if (_isDirect || line.checked) ...[
              const SizedBox(height: 8),
              PoLineFields(
                draft: line,
                options: _options,
                searches: _searches,
                canChangeItem: _isDirect,
                onChanged: _redraw,
                aitLocked: _isEmployee,
                shopBills: _isEmployee
                    ? {for (final bill in _shopBills) bill.ref: bill.label}
                    : null,
                defaultVat: poNumber(_vat),
                defaultAit: _isEmployee ? null : poNumber(_ait),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _linesTab(BuildContext context) {
    final theme = Theme.of(context);
    final totals = _totals;
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              'PO Line Items (${_active.length})',
              style: theme.textTheme.poAmount,
            ),
          ),
          Text(
            '$_currency ${erpMoney(totals.linesTotal)}',
            style: theme.textTheme.poTitle,
          ),
        ],
      ),
      if (_loadingLines)
        const Center(child: CircularProgressIndicator())
      else if (_lines.isEmpty && _fromSource)
        Text(
          _sourceId == null
              ? 'Choose the source to load its items.'
              : 'Nothing is left to order from it.',
          style: theme.textTheme.poSmall,
        ),
      for (final (index, line) in _lines.indexed)
        _lineBox(context, index, line),
      if (_isDirect)
        OutlinedButton.icon(
          onPressed: () => setState(() => _lines.add(_blankLine())),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add Item'),
        ),
    ];
  }

  List<Widget> _billsTab() {
    final counts = <String, int>{};
    final subtotals = <String, double>{};
    for (final line in _active) {
      final ref = line.shopBillRef;
      if (ref == null) continue;
      counts[ref] = (counts[ref] ?? 0) + 1;
      subtotals[ref] = poRound((subtotals[ref] ?? 0) + line.figures.total);
    }
    return [
      PoSection(
        icon: Icons.receipt_long_outlined,
        title: 'Shop bills',
        subtitle:
            'One card for each challan or cash memo the buyer came back with. '
            'Every item is bought on one of them.',
        children: [
          PoShopBillsField(
            bills: _shopBills,
            options: _options,
            repository: widget.repository,
            itemCounts: counts,
            subtotals: subtotals,
            currency: _currency,
            onChanged: _redraw,
          ),
        ],
      ),
    ];
  }

  List<Widget> _summaryTab(BuildContext context) {
    final theme = Theme.of(context);
    final totals = _totals;
    final active = _active.toList();
    final shops = {
      for (final bill in _shopBills)
        if (bill.shopId != null) bill.shopId,
    };
    return [
      if (_isEmployee && active.isNotEmpty)
        PoSettlementStrip(
          shops: shops.length,
          challans: _shopBills.length,
          total: totals.grandTotal,
          employee: _buyerName == 'the buyer' ? '' : _buyerName,
        ),
      PoSection(
        icon: Icons.calculate_outlined,
        title: 'Totals',
        trailing: TextButton.icon(
          onPressed: () => showPoTotalExplanation(context),
          icon: const Icon(Icons.help_outline_rounded, size: 18),
          label: const Text('How is it built?'),
        ),
        children: [
          PoTotalsWaterfall.fromTotals(
            totals,
            _adjustmentList,
            currency: _currency,
            settleWith: _isEmployee ? _buyerName : null,
          ),
        ],
      ),
      PoSection(
        icon: Icons.list_alt_rounded,
        title: 'Line totals',
        children: [
          if (active.isEmpty)
            Text('No line items yet.', style: theme.textTheme.poSmall)
          else
            for (final (index, line) in active.indexed)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${index + 1}. ${line.item?.label ?? 'Item not chosen'}',
                          style: theme.textTheme.poBody,
                        ),
                        Text(
                          '${line.quantity.text} × ${line.unitPrice.text}'
                          ' · VAT ${erpMoney(line.figures.vat)}'
                          ' · AIT ${erpMoney(line.figures.ait)}',
                          style: theme.textTheme.poSmall,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    erpMoney(line.figures.total),
                    style: theme.textTheme.poTitle,
                  ),
                ],
              ),
        ],
      ),
    ];
  }

  ErpFormTab _tabFor(BuildContext context, _Tab tab) {
    const waiting = [
      ErpMessage(
        icon: Icons.note_add_outlined,
        text: 'Choose a creation mode on the Details tab first',
      ),
    ];
    return switch (tab) {
      _Tab.details => ErpFormTab(
        label: 'Details',
        icon: Icons.info_outline_rounded,
        children: _detailsTab(),
      ),
      _Tab.terms => ErpFormTab(
        label: 'Terms & Conditions',
        icon: Icons.gavel_rounded,
        children: _mode == null
            ? waiting
            : [
                _TermsSection(
                  options: _options,
                  search: _termsSearch,
                  templateId: _termsId,
                  known: null,
                  onTemplate: _chooseTerms,
                  terms: _terms,
                ),
              ],
      ),
      _Tab.bills => ErpFormTab(
        label: 'Shop Bills',
        icon: Icons.receipt_long_outlined,
        badge: '${_shopBills.length}',
        children: _billsTab(),
      ),
      _Tab.lines => ErpFormTab(
        label: 'Line Items',
        icon: Icons.list_alt_rounded,
        badge: _mode == null ? null : '${_active.length}',
        children: _mode == null ? waiting : _linesTab(context),
      ),
      _Tab.adjustments => ErpFormTab(
        label: 'Adjustments',
        icon: Icons.tune_rounded,
        badge: _adjustments.isEmpty ? null : '${_adjustments.length}',
        children: _mode == null
            ? waiting
            : [
                PoAdjustmentsField(
                  rows: _adjustments,
                  onChanged: _redraw,
                  linesTotal: _totals.linesTotal,
                  currency: _currency,
                ),
              ],
      ),
      _Tab.summary => ErpFormTab(
        label: 'Summary',
        icon: Icons.calculate_outlined,
        children: _mode == null ? waiting : _summaryTab(context),
      ),
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final totals = _totals;
      final theme = Theme.of(context);
      return ErpTabbedFormSheet(
        icon: Icons.note_add_outlined,
        title: 'Create Purchase Order',
        submitLabel: 'Create Purchase Order',
        controller: _tabs,
        showSubmit: _mode != null,
        onSubmit: _submit,
        headerActions: _mode == null ? const [] : const [PoHowTotalButton()],
        summary: _mode == null
            ? null
            : Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEmployee ? 'Settle with $_buyerName' : 'Net payable',
                      style: theme.textTheme.poBody,
                    ),
                  ),
                  Text(
                    '$_currency ${erpMoney(totals.grandTotal)}',
                    style: theme.textTheme.poAmount?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
        tabs: [for (final tab in _shown) _tabFor(context, tab)],
      );
    },
  );
}

// ── Header edit ─────────────────────────────────────────────────────────────

enum _EditTab { details, terms, adjustments, summary }

/// Changes a draft's or a rejected order's own fields, its charges and its
/// terms.
class EditPurchaseOrderModal extends StatefulWidget {
  final PurchaseOrderRepository repository;
  final String companyId;
  final PurchaseOrderRecord record;

  /// [applyVat] and [applyAit] also set the new default rate on the lines of a
  /// draft.
  final Future<bool> Function(
    PurchaseOrderHeaderInput input, {
    required bool applyVat,
    required bool applyAit,
  })
  onSave;

  const EditPurchaseOrderModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.record,
    required this.onSave,
  });

  @override
  State<EditPurchaseOrderModal> createState() => _EditPurchaseOrderModalState();
}

class _EditPurchaseOrderModalState extends State<EditPurchaseOrderModal>
    with SingleTickerProviderStateMixin {
  late final PurchaseOrderOptions _options = PurchaseOrderOptions(
    widget.repository,
    companyId: widget.companyId,
  );
  late final _supplierSearch = DebouncedSearchController(
    (q) => _options.suppliers.search(q),
  );
  late final _buyerSearch = DebouncedSearchController(
    (q) => _options.employees.search(q),
  );
  late final _contactSearch = DebouncedSearchController(
    (q) => _options.employees.search(q),
  );
  late final _purchaseCurrencySearch = DebouncedSearchController(
    (q) => _options.currencies.search(q),
  );
  late final _exchangeCurrencySearch = DebouncedSearchController(
    (q) => _options.currencies.search(q),
  );
  late final _termsSearch = DebouncedSearchController(
    (q) => _options.terms.search(q),
  );
  late final TabController _tabs = TabController(
    length: _EditTab.values.length,
    vsync: this,
  );

  PurchaseOrderRecord get _record => widget.record;
  bool get _isEmployee => _record.isEmployeeSettled;

  late final _rate = TextEditingController(
    text: poEditable(_record.exchangeRate),
  );
  late final _vat = TextEditingController(
    text: poEditable(_record.defaultVatPercentage),
  );
  late final _ait = TextEditingController(
    text: poEditable(_record.defaultAitPercentage),
  );
  late final _recovery = TextEditingController(
    text: _record.advanceRecoveryPercent == null
        ? ''
        : poEditable(_record.advanceRecoveryPercent!),
  );
  late final _phone = TextEditingController(text: _record.deliveryContactNo);
  late final _address = TextEditingController(text: _record.deliveryAddress);
  late final _remarks = TextEditingController(text: _record.remarks);
  late final _terms = RichTextController(html: _record.termsText);
  late final _adjustments = [
    for (final adjustment in _record.adjustments)
      PoAdjustmentDraft.from(adjustment),
  ];

  late String? _supplierId = _record.supplierId.isEmpty
      ? null
      : _record.supplierId;
  late String? _buyerId = _record.settlementEmployeeId.isEmpty
      ? null
      : _record.settlementEmployeeId;
  late String? _contactId = _record.deliveryContactPersonId.isEmpty
      ? null
      : _record.deliveryContactPersonId;
  late String? _purchaseCurrencyId = _record.purchaseCurrencyId.isEmpty
      ? null
      : _record.purchaseCurrencyId;
  late String? _exchangeCurrencyId = _record.exchangeCurrencyId.isEmpty
      ? null
      : _record.exchangeCurrencyId;
  late String? _termsId = _record.termsId.isEmpty ? null : _record.termsId;
  late String? _deliveryDate = poDateOnly(_record.expectedDeliveryDate);
  bool _applyVat = false;
  bool _applyAit = false;

  @override
  void initState() {
    super.initState();
    _options.suppliers.load();
    _options.employees.load();
    _options.currencies.load();
    _options.terms.load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _options.dispose();
    for (final search in [
      _supplierSearch,
      _buyerSearch,
      _contactSearch,
      _purchaseCurrencySearch,
      _exchangeCurrencySearch,
      _termsSearch,
    ]) {
      search.dispose();
    }
    for (final controller in [
      _rate,
      _vat,
      _ait,
      _recovery,
      _phone,
      _address,
      _remarks,
      _terms,
    ]) {
      controller.dispose();
    }
    for (final adjustment in _adjustments) {
      adjustment.dispose();
    }
    super.dispose();
  }

  void _redraw() => setState(() {});

  void _go(_EditTab tab) {
    if (tab.index != _tabs.index) _tabs.animateTo(tab.index);
  }

  void _chooseTerms(String? id) {
    final template = _options.terms.byId(id);
    setState(() {
      _termsId = id;
      if (template != null) _terms.load(template.text);
    });
  }

  List<PoAdjustment> get _adjustmentList => [
    for (final row in _adjustments) row.adjustment,
  ];

  /// Lines with no tax code whose rate is not [rate]: those a switch would
  /// change.
  int _differing(double rate, bool vat) => _record.lines
      .where(
        (line) =>
            (vat ? line.vatCode : line.aitCode).isEmpty &&
            poRound(vat ? line.vatPercentage : line.aitPercentage) !=
                poRound(rate),
      )
      .length;

  Future<bool> _submit() {
    Future<bool> refuse(_EditTab tab, String problem) {
      _go(tab);
      return Future.value(poRefuse(problem));
    }

    final date = _deliveryDate;
    if (date == null) {
      return refuse(_EditTab.details, 'Expected Delivery Date is required.');
    }
    if (_terms.isBlank) {
      return refuse(_EditTab.terms, 'Terms & Conditions Text is required.');
    }
    if (_purchaseCurrencyId == null || _exchangeCurrencyId == null) {
      return refuse(_EditTab.details, 'Currencies are required.');
    }
    final rate = double.tryParse(_rate.text.trim());
    if (rate == null || rate <= 0) {
      return refuse(_EditTab.details, 'Exchange rate must be greater than 0.');
    }
    final vat = poNumber(_vat);
    final ait = poNumber(_ait);
    final rates = poRatesProblem(vat, ait);
    if (rates != null) return refuse(_EditTab.details, rates);
    final recovery = _recovery.text.trim();
    if (!_isEmployee &&
        recovery.isNotEmpty &&
        !poIsPercentage(double.tryParse(recovery))) {
      return refuse(
        _EditTab.details,
        'Advance recovery percentage must be between 0 and 100.',
      );
    }
    final adjustments = _adjustmentList;
    final problems = poAdjustmentProblems(
      adjustments,
      linesTotal: _record.linesTotal,
      taxableTotal: _record.taxableAmount,
    );
    if (problems.isNotEmpty) {
      return refuse(_EditTab.adjustments, problems.first);
    }
    return widget.onSave(
      PurchaseOrderHeaderInput(
        supplierId: _isEmployee ? null : _supplierId,
        settlementEmployeeId: _isEmployee ? _buyerId : null,
        termsId: _termsId ?? '',
        termsText: _terms.htmlForSaving,
        expectedDeliveryDate: date,
        deliveryAddress: _address.text.trim(),
        deliveryContactPersonId: _contactId,
        deliveryContactNo: _phone.text.trim(),
        remarks: _remarks.text.trim(),
        advanceRecoveryPercent: _isEmployee || recovery.isEmpty
            ? null
            : double.parse(recovery),
        exchangeRate: rate,
        purchaseCurrencyId: _purchaseCurrencyId!,
        exchangeCurrencyId: _exchangeCurrencyId!,
        defaultVatPercentage: vat!,
        defaultAitPercentage: ait!,
        adjustments: adjustments,
      ),
      applyVat: _applyVat,
      applyAit: _applyAit,
    );
  }

  Widget _applySwitch({
    required bool value,
    required ValueChanged<bool> onChanged,
    required TextEditingController rate,
    required bool vat,
  }) {
    final next = poNumber(rate) ?? 0;
    final count = _record.linesEditable ? _differing(next, vat) : 0;
    if (count == 0) return const SizedBox.shrink();
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        'Also set $count existing line${count == 1 ? '' : 's'} to '
        '${poEditable(next)}%',
        style: Theme.of(context).textTheme.poBody,
      ),
      value: value,
      onChanged: onChanged,
    );
  }

  List<Widget> _detailsTab() {
    final record = _record;
    return [
      PoSection(
        icon: Icons.info_outline_rounded,
        title: _isEmployee
            ? 'Purchase & Buyer Information'
            : 'Purchase & Supplier Information',
        children: [
          if (_isEmployee)
            ErpPickerField(
              picker: _options.employees,
              search: _buyerSearch,
              label: 'Purchased by',
              hint: 'Select the buyer...',
              icon: Icons.person_outline_rounded,
              isRequired: true,
              selectedId: _buyerId,
              known: record.settlementEmployeeId.isEmpty
                  ? null
                  : ErpOption(
                      id: record.settlementEmployeeId,
                      label: record.settlementEmployeeName,
                    ),
              onChanged: (id) => setState(() => _buyerId = id),
            )
          else
            ErpPickerField(
              picker: _options.suppliers,
              search: _supplierSearch,
              label: 'Supplier',
              hint: 'Select a supplier',
              icon: Icons.storefront_outlined,
              selectedId: _supplierId,
              known: record.supplierId.isEmpty
                  ? null
                  : ErpOption(
                      id: record.supplierId,
                      label: record.supplierName,
                    ),
              onChanged: (id) => setState(() => _supplierId = id),
            ),
          ErpDateField(
            label: 'Expected Delivery Date',
            isRequired: true,
            firstDate: poToday,
            value: _deliveryDate,
            onChanged: (v) => setState(() => _deliveryDate = v),
          ),
          ErpPickerField(
            picker: _options.employees,
            search: _contactSearch,
            label: 'Delivery Contact Person',
            hint: 'Select a person',
            icon: Icons.person_outline_rounded,
            selectedId: _contactId,
            known: record.deliveryContactPersonId.isEmpty
                ? null
                : ErpOption(
                    id: record.deliveryContactPersonId,
                    label: record.deliveryContactPersonName,
                  ),
            onChanged: (id) => setState(() => _contactId = id),
          ),
          CustomTextFormField(
            label: 'Delivery Contact No',
            hint: 'e.g. 01711-234567',
            controller: _phone,
            maxLines: 1,
          ),
          CustomTextFormField(
            label: 'Delivery Address',
            hint: 'Enter delivery address...',
            controller: _address,
            minLines: 1,
            maxLines: 3,
          ),
          ErpPickerField(
            picker: _options.currencies,
            search: _purchaseCurrencySearch,
            label: 'Purchase Currency',
            hint: 'Select a currency',
            icon: Icons.payments_outlined,
            isRequired: true,
            selectedId: _purchaseCurrencyId,
            known: record.purchaseCurrencyId.isEmpty
                ? null
                : ErpOption(
                    id: record.purchaseCurrencyId,
                    label: record.purchaseCurrencyCode,
                  ),
            onChanged: (id) => setState(() => _purchaseCurrencyId = id),
          ),
          ErpPickerField(
            picker: _options.currencies,
            search: _exchangeCurrencySearch,
            label: 'Exchange Currency',
            hint: 'Select a currency',
            icon: Icons.currency_exchange_rounded,
            isRequired: true,
            selectedId: _exchangeCurrencyId,
            known: record.exchangeCurrencyId.isEmpty
                ? null
                : ErpOption(
                    id: record.exchangeCurrencyId,
                    label: record.exchangeCurrencyCode,
                  ),
            onChanged: (id) => setState(() => _exchangeCurrencyId = id),
          ),
          poNumberField('Exchange Rate', _rate, isRequired: true),
        ],
      ),
      PoSection(
        icon: Icons.percent_rounded,
        title: 'Taxes & Recovery',
        subtitle:
            'The default rates pre-fill new line items; each line is taxed at '
            'its own.',
        children: [
          poNumberField(
            'Default VAT %',
            _vat,
            hint: 'Pre-fills new line items',
            onChanged: (_) => _redraw(),
          ),
          _applySwitch(
            value: _applyVat,
            onChanged: (v) => setState(() => _applyVat = v),
            rate: _vat,
            vat: true,
          ),
          poNumberField(
            'Default AIT %',
            _ait,
            enabled: !_isEmployee,
            hint: _isEmployee
                ? 'Nothing is withheld from a cash memo'
                : 'Pre-fills new line items',
            onChanged: (_) => _redraw(),
          ),
          if (!_isEmployee)
            _applySwitch(
              value: _applyAit,
              onChanged: (v) => setState(() => _applyAit = v),
              rate: _ait,
              vat: false,
            ),
          if (!_isEmployee)
            poNumberField(
              'Advance Recovery %',
              _recovery,
              hint: 'As much as available',
            ),
        ],
      ),
      PoSection(
        icon: Icons.notes_rounded,
        title: 'Remarks',
        children: [
          CustomTextFormField(
            label: 'Remarks',
            hint: 'Enter remarks...',
            controller: _remarks,
            minLines: 2,
            maxLines: 4,
          ),
        ],
      ),
    ];
  }

  List<Widget> _summaryTab(BuildContext context) {
    final record = _record;
    final adjustments = _adjustmentList;
    final totals = PoTotals.of(const [], adjustments);
    return [
      PoSection(
        icon: Icons.calculate_outlined,
        title: 'Totals',
        subtitle:
            'The lines are changed on the order itself; this shows what the '
            'adjustments make of them.',
        trailing: TextButton.icon(
          onPressed: () => showPoTotalExplanation(context),
          icon: const Icon(Icons.help_outline_rounded, size: 18),
          label: const Text('How is it built?'),
        ),
        children: [
          PoTotalsWaterfall(
            gross: record.subtotal,
            discount: record.discountAmount,
            vat: record.vatAmount,
            ait: record.aitAmount,
            linesTotal: record.linesTotal,
            grandTotal: poRound(
              record.linesTotal + totals.added - totals.deducted,
            ),
            adjustments: adjustments,
            currency: record.purchaseCurrencyCode,
            settleWith: _isEmployee
                ? (record.settlementEmployeeName.isEmpty
                      ? 'the buyer'
                      : record.settlementEmployeeName)
                : null,
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final record = _record;
      return ErpTabbedFormSheet(
        icon: Icons.edit_note_rounded,
        title: 'Edit Purchase Order',
        submitLabel: 'Save Changes',
        confirmSaveOf: 'purchase order',
        controller: _tabs,
        onSubmit: _submit,
        headerActions: const [PoHowTotalButton()],
        tabs: [
          ErpFormTab(
            label: 'Details',
            icon: Icons.info_outline_rounded,
            children: _detailsTab(),
          ),
          ErpFormTab(
            label: 'Terms & Conditions',
            icon: Icons.gavel_rounded,
            children: [
              _TermsSection(
                options: _options,
                search: _termsSearch,
                templateId: _termsId,
                known: record.termsId.isEmpty
                    ? null
                    : ErpOption(id: record.termsId, label: record.termsTitle),
                onTemplate: _chooseTerms,
                terms: _terms,
              ),
            ],
          ),
          ErpFormTab(
            label: 'Adjustments',
            icon: Icons.tune_rounded,
            badge: _adjustments.isEmpty ? null : '${_adjustments.length}',
            children: [
              PoAdjustmentsField(
                rows: _adjustments,
                onChanged: _redraw,
                linesTotal: record.linesTotal,
                currency: record.purchaseCurrencyCode,
              ),
            ],
          ),
          ErpFormTab(
            label: 'Summary',
            icon: Icons.calculate_outlined,
            children: _summaryTab(context),
          ),
        ],
      );
    },
  );
}
