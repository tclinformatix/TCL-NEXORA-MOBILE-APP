import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/procurementManagement/rfq_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../providers/procurementManagementProviders/rfq_options.dart';
import '../../../repositories/procurementManagementRepositories/rfq_repository.dart';
import '../../../widgets/erp/erp_date_field.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'rfq_supplier_field.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

DateTime get _today {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// What the server would turn down, said before asking it.
String? _headerProblem({
  required List<RfqVendor> suppliers,
  required String? deadline,
  required String location,
}) {
  if (suppliers.isEmpty) return 'Select at least one supplier';
  if (deadline == null) return 'Select the deadline';
  final date = DateTime.tryParse(deadline);
  if (date != null && date.isBefore(_today)) {
    return 'The deadline cannot be in the past';
  }
  if (location.isEmpty) return 'Enter the delivery location';
  return null;
}

/// What an RFQ can be made for, and how the web names each choice.
const _fromRaise = 'requisition';
const _fromOrder = 'po';
const _modes = {
  _fromRaise: 'Request from Raised Requisitions for PO',
  _fromOrder: 'Request from Purchase Orders',
};

/// What the new-RFQ form sends.
class RfqDraft {
  /// The source is one of these two.
  final String? raisedId;
  final String? purchaseOrderId;

  final List<String> supplierIds;
  final String deadline;
  final String deliveryLocation;
  final String notes;

  /// Asked for an RFQ for a purchase order only.
  final String? itemRequiredBy;
  final String? termsId;

  /// Whether the source's items become the RFQ's lines.
  final bool copyLines;

  const RfqDraft({
    this.raisedId,
    this.purchaseOrderId,
    required this.supplierIds,
    required this.deadline,
    required this.deliveryLocation,
    required this.notes,
    this.itemRequiredBy,
    this.termsId,
    this.copyLines = true,
  });
}

/// Shows the form for a new RFQ and raises what it sends. [raisedId] and
/// [raiseNo] fix which raise it is for, [purchaseOrderId] and
/// [purchaseOrderNo] which purchase order. Returns what came of it, or null
/// when nothing was raised.
Future<RfqRaiseResult?> showRaiseRfq(
  BuildContext context, {
  required String companyId,
  String? raisedId,
  String? raiseNo,
  String? purchaseOrderId,
  String? purchaseOrderNo,
}) async {
  final repository = context.read<RfqRepository>();
  RfqRaiseResult? raised;
  await showErpSheet<void>(
    context,
    RaiseRfqModal(
      repository: repository,
      companyId: companyId,
      raisedId: raisedId,
      raiseNo: raiseNo,
      purchaseOrderId: purchaseOrderId,
      purchaseOrderNo: purchaseOrderNo,
      onSave: (draft) async {
        try {
          final orderId = draft.purchaseOrderId;
          raised = orderId == null
              ? await repository.raiseFromRequisition(
                  raisedId: draft.raisedId!,
                  supplierIds: draft.supplierIds,
                  deadline: draft.deadline,
                  deliveryLocation: draft.deliveryLocation,
                  notes: draft.notes,
                  copyLines: draft.copyLines,
                )
              : await repository.raiseFromPurchaseOrder(
                  purchaseOrderId: orderId,
                  supplierIds: draft.supplierIds,
                  deadline: draft.deadline,
                  deliveryLocation: draft.deliveryLocation,
                  notes: draft.notes,
                  itemRequiredBy: draft.itemRequiredBy!,
                  termsId: draft.termsId!,
                  copyLines: draft.copyLines,
                );
          CustomToast.showToast(
            'RFQ ${raised!.rfqNo} raised',
            type: ToastType.success,
          );
          return true;
        } catch (e) {
          CustomToast.showToast(
            erpErrorText(e, 'Failed to raise the RFQ'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return raised;
}

/// What the server asks of an RFQ for a purchase order and no other.
String? _orderProblem({
  required String? termsId,
  required String? itemRequiredBy,
}) {
  if (termsId == null) return 'Select the terms and conditions';
  if (itemRequiredBy == null) return 'Select when the items are required';
  final date = DateTime.tryParse(itemRequiredBy);
  if (date != null && date.isBefore(_today)) {
    return 'The item delivery date cannot be in the past';
  }
  return null;
}

/// Asks suppliers to quote for the items of a raised requisition or of a
/// purchase order.
class RaiseRfqModal extends StatefulWidget {
  final RfqRepository repository;
  final String companyId;

  /// Set when the raise, or the purchase order, is already chosen.
  final String? raisedId;
  final String? raiseNo;
  final String? purchaseOrderId;
  final String? purchaseOrderNo;

  final Future<bool> Function(RfqDraft draft) onSave;

  const RaiseRfqModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.raisedId,
    this.raiseNo,
    this.purchaseOrderId,
    this.purchaseOrderNo,
    required this.onSave,
  });

  @override
  State<RaiseRfqModal> createState() => _RaiseRfqModalState();
}

class _RaiseRfqModalState extends State<RaiseRfqModal> {
  late final RfqOptions _options = RfqOptions(
    widget.repository,
    companyId: widget.companyId,
  );
  late final _raisedSearch = DebouncedSearchController(
    (q) => _options.raisedRequisitions.search(q),
  );
  late final _orderSearch = DebouncedSearchController(
    (q) => _options.purchaseOrders.search(q),
  );
  late final _termsSearch = DebouncedSearchController(
    (q) => _options.terms.search(q),
  );
  late final _fixedRaise = TextEditingController(
    text: widget.raiseNo ?? widget.purchaseOrderNo,
  );
  final _location = TextEditingController();
  final _notes = TextEditingController();

  late String? _mode = widget.purchaseOrderId != null
      ? _fromOrder
      : widget.raisedId != null
      ? _fromRaise
      : null;
  late String? _raisedId = widget.raisedId;
  late String? _orderId = widget.purchaseOrderId;
  String? _termsId;
  List<RfqVendor> _suppliers = const [];
  String? _deadline;
  String? _itemRequiredBy;
  bool _copyLines = true;

  bool get _isFixed =>
      widget.raisedId != null || widget.purchaseOrderId != null;
  bool get _isForOrder => _mode == _fromOrder;

  @override
  void initState() {
    super.initState();
    if (widget.purchaseOrderId != null) _options.terms.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _raisedSearch.dispose();
    _orderSearch.dispose();
    _termsSearch.dispose();
    _fixedRaise.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Changing what it is for starts the form again.
  void _chooseMode(String? mode) {
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _raisedId = null;
      _orderId = null;
      _termsId = null;
      _suppliers = const [];
      _deadline = null;
      _itemRequiredBy = null;
      _copyLines = true;
      _location.clear();
      _notes.clear();
    });
    if (mode == _fromRaise) _options.raisedRequisitions.load();
    if (mode == _fromOrder) {
      _options.purchaseOrders.load();
      _options.terms.load();
    }
  }

  Future<bool> _submit() {
    if (!_isForOrder && _raisedId == null) {
      return Future.value(_refuse('Choose which raise the RFQ is for'));
    }
    if (_isForOrder && _orderId == null) {
      return Future.value(
        _refuse('Choose which purchase order the RFQ is for'),
      );
    }
    final location = _location.text.trim();
    final problem =
        _headerProblem(
          suppliers: _suppliers,
          deadline: _deadline,
          location: location,
        ) ??
        (_isForOrder
            ? _orderProblem(termsId: _termsId, itemRequiredBy: _itemRequiredBy)
            : null);
    if (problem != null) return Future.value(_refuse(problem));
    return widget.onSave(
      RfqDraft(
        raisedId: _isForOrder ? null : _raisedId,
        purchaseOrderId: _isForOrder ? _orderId : null,
        supplierIds: [for (final s in _suppliers) s.id],
        deadline: _deadline!,
        deliveryLocation: location,
        notes: _notes.text.trim(),
        itemRequiredBy: _isForOrder ? _itemRequiredBy : null,
        termsId: _isForOrder ? _termsId : null,
        copyLines: _copyLines,
      ),
    );
  }

  List<Widget> _source(BuildContext context) => [
    if (_isFixed && !_isForOrder)
      CustomTextFormField(
        label: 'Raised Requisition',
        controller: _fixedRaise,
        isReadOnly: true,
        maxLines: 1,
      )
    else if (_isForOrder) ...[
      if (_isFixed)
        CustomTextFormField(
          label: 'Purchase Order',
          controller: _fixedRaise,
          isReadOnly: true,
          maxLines: 1,
        )
      else
        ErpPickerField(
          picker: _options.purchaseOrders,
          search: _orderSearch,
          label: 'Purchase Order',
          hint: 'Select a purchase order',
          icon: Icons.receipt_long_outlined,
          isRequired: true,
          selectedId: _orderId,
          onChanged: (id) => setState(() => _orderId = id),
        ),
      ErpPickerField(
        picker: _options.terms,
        search: _termsSearch,
        label: 'Terms & Conditions Template',
        hint: 'Select a template',
        icon: Icons.gavel_rounded,
        isRequired: true,
        selectedId: _termsId,
        onChanged: (id) => setState(() => _termsId = id),
      ),
    ] else ...[
      ErpPickerField(
        picker: _options.raisedRequisitions,
        search: _raisedSearch,
        label: 'Raised Requisition',
        hint: 'Select a raised requisition',
        icon: Icons.shopping_cart_checkout_rounded,
        isRequired: true,
        selectedId: _raisedId,
        onChanged: (id) => setState(() => _raisedId = id),
      ),
      // Temporary: the server's list leaves pending raises out (see the guide).
      Text(
        'Pending raises are not listed. Start a pending raise\'s first RFQ '
        'from its own page.',
        style: Theme.of(context).textTheme.labelLarge,
      ),
    ],
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) => ErpFormSheet(
      icon: Icons.request_quote_outlined,
      title: 'Create RFQ',
      submitLabel: 'Raise RFQ',
      showSubmit: _mode != null,
      onSubmit: _submit,
      children: [
        if (!_isFixed)
          ErpChoiceField(
            label: 'RFQ Creation Mode',
            hint: 'Select RFQ creation mode',
            icon: Icons.alt_route_rounded,
            isRequired: true,
            choices: _modes,
            value: _mode,
            onChanged: _chooseMode,
          ),
        if (_mode == null)
          const ErpMessage(
            icon: Icons.note_add_outlined,
            text: 'Choose a creation mode above to create your RFQ',
          )
        else ...[
          ..._source(context),
          RfqSupplierField(
            key: ValueKey(_mode),
            repository: widget.repository,
            companyId: widget.companyId,
            raisedId: _isForOrder ? null : _raisedId,
            purchaseOrderId: _isForOrder ? _orderId : null,
            selected: _suppliers,
            onChanged: (next) => setState(() => _suppliers = next),
          ),
          ErpDateField(
            label: 'Deadline',
            isRequired: true,
            firstDate: _today,
            value: _deadline,
            onChanged: (v) => setState(() => _deadline = v),
          ),
          if (_isForOrder)
            ErpDateField(
              label: 'Item Required Delivery Date',
              isRequired: true,
              firstDate: _today,
              value: _itemRequiredBy,
              onChanged: (v) => setState(() => _itemRequiredBy = v),
            ),
          CustomTextFormField(
            label: 'Delivery Location',
            hint: 'Where the items are to be delivered',
            controller: _location,
            isRequired: true,
            maxLines: 1,
          ),
          CustomTextFormField(
            label: 'Notes',
            hint: 'Optional note for the suppliers',
            controller: _notes,
            minLines: 2,
            maxLines: 4,
          ),
          CheckboxListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              'Auto-populate line items from source',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            value: _copyLines,
            onChanged: (v) => setState(() => _copyLines = v ?? true),
          ),
        ],
      ],
    ),
  );
}

/// Changes a draft RFQ's header and who is asked.
class EditRfqModal extends StatefulWidget {
  final RfqRepository repository;
  final String companyId;
  final RfqRecord record;
  final Future<bool> Function({
    required List<String> supplierIds,
    required String deadline,
    required String deliveryLocation,
    required String notes,
    String? itemRequiredBy,
    String? termsId,
  })
  onSave;

  const EditRfqModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.record,
    required this.onSave,
  });

  @override
  State<EditRfqModal> createState() => _EditRfqModalState();
}

class _EditRfqModalState extends State<EditRfqModal> {
  late final RfqOptions _options = RfqOptions(
    widget.repository,
    companyId: widget.companyId,
  );
  late final _termsSearch = DebouncedSearchController(
    (q) => _options.terms.search(q),
  );
  late final _location = TextEditingController(
    text: widget.record.deliveryLocation,
  );
  late final _notes = TextEditingController(text: widget.record.notes);
  late String? _deadline = widget.record.deadline;
  late String? _itemRequiredBy = widget.record.itemRequiredBy;
  late String? _termsId = widget.record.termsId.isEmpty
      ? null
      : widget.record.termsId;
  late List<RfqVendor> _suppliers = [
    for (final s in widget.record.suppliers) RfqVendor(id: s.id, label: s.name),
  ];

  bool get _isForOrder => widget.record.isFromOrder;

  @override
  void initState() {
    super.initState();
    if (_isForOrder) _options.terms.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _termsSearch.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    final location = _location.text.trim();
    final problem =
        _headerProblem(
          suppliers: _suppliers,
          deadline: _deadline,
          location: location,
        ) ??
        (_isForOrder
            ? _orderProblem(termsId: _termsId, itemRequiredBy: _itemRequiredBy)
            : null);
    if (problem != null) return Future.value(_refuse(problem));
    return widget.onSave(
      supplierIds: [for (final s in _suppliers) s.id],
      deadline: _deadline!,
      deliveryLocation: location,
      notes: _notes.text.trim(),
      itemRequiredBy: _isForOrder ? _itemRequiredBy : null,
      termsId: _isForOrder ? _termsId : null,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) => ErpFormSheet(
      icon: Icons.edit_note_rounded,
      title: 'Edit RFQ',
      submitLabel: 'Save Changes',
      confirmSaveOf: 'RFQ',
      onSubmit: _submit,
      children: [
        if (_isForOrder)
          ErpPickerField(
            picker: _options.terms,
            search: _termsSearch,
            label: 'Terms & Conditions Template',
            hint: 'Select a template',
            icon: Icons.gavel_rounded,
            isRequired: true,
            selectedId: _termsId,
            onChanged: (id) => setState(() => _termsId = id),
          ),
        RfqSupplierField(
          repository: widget.repository,
          companyId: widget.companyId,
          rfqId: widget.record.id,
          selected: _suppliers,
          onChanged: (next) => setState(() => _suppliers = next),
        ),
        ErpDateField(
          label: 'Deadline',
          isRequired: true,
          firstDate: _today,
          value: _deadline,
          onChanged: (v) => setState(() => _deadline = v),
        ),
        if (_isForOrder)
          ErpDateField(
            label: 'Item Required Delivery Date',
            isRequired: true,
            firstDate: _today,
            value: _itemRequiredBy,
            onChanged: (v) => setState(() => _itemRequiredBy = v),
          ),
        CustomTextFormField(
          label: 'Delivery Location',
          controller: _location,
          isRequired: true,
          maxLines: 1,
        ),
        CustomTextFormField(
          label: 'Notes',
          controller: _notes,
          minLines: 2,
          maxLines: 4,
        ),
      ],
    ),
  );
}

/// Changes how much of one item is asked for, and how it is described.
class RfqLineModal extends StatefulWidget {
  final RfqLine line;
  final Future<bool> Function({
    required double quantity,
    required String description,
  })
  onSave;

  const RfqLineModal({super.key, required this.line, required this.onSave});

  @override
  State<RfqLineModal> createState() => _RfqLineModalState();
}

class _RfqLineModalState extends State<RfqLineModal> {
  late final _quantity = TextEditingController(
    text: widget.line.quantity
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'\.?0+$'), ''),
  );
  late final _description = TextEditingController(
    text: widget.line.description,
  );

  @override
  void dispose() {
    _quantity.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    final quantity = double.tryParse(_quantity.text.trim());
    if (quantity == null || quantity <= 0) {
      return Future.value(_refuse('The quantity must be more than zero'));
    }
    return widget.onSave(
      quantity: quantity,
      description: _description.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) => ErpFormSheet(
    icon: Icons.edit_rounded,
    title: 'Edit Line ${widget.line.lineNo}',
    submitLabel: 'Save Changes',
    onSubmit: _submit,
    children: [
      Text(widget.line.itemName, style: Theme.of(context).textTheme.bodyMedium),
      CustomTextFormField(
        label: 'Quantity',
        controller: _quantity,
        isRequired: true,
        maxLines: 1,
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      ),
      CustomTextFormField(
        label: 'Description',
        controller: _description,
        minLines: 2,
        maxLines: 4,
      ),
    ],
  );
}
