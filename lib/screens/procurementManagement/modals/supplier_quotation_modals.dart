import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/rfq_models.dart';
import '../../../models/procurementManagement/supplier_quotation_models.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// A stored figure as a field shows it: no trailing zeros.
String _editable(double value) =>
    value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

/// What a field holds, an empty one counting as zero.
double? _number(TextEditingController controller) {
  final text = controller.text.trim();
  return text.isEmpty ? 0 : double.tryParse(text);
}

bool _isPercentage(double? value) =>
    value != null && value >= 0 && value <= 100;

/// What is wrong with the rates and discount, in the web's words.
String? _ratesProblem(double? vat, double? ait, double? discount) {
  if (!_isPercentage(vat)) return 'VAT percentage must be between 0 and 100';
  if (!_isPercentage(ait)) return 'AIT percentage must be between 0 and 100';
  if (discount == null || discount < 0) {
    return 'Discount amount must be zero or positive';
  }
  return null;
}

Widget _amountField(
  String label,
  TextEditingController controller, {
  bool isRequired = false,
  ValueChanged<String?>? onChanged,
}) => CustomTextFormField(
  label: label,
  controller: controller,
  isRequired: isRequired,
  maxLines: 1,
  onChanged: onChanged,
  textInputType: const TextInputType.numberWithOptions(decimal: true),
  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
);

/// Sets the VAT, AIT and discount on the whole quotation.
class QuotationTaxesModal extends StatefulWidget {
  final SupplierQuotationRecord record;
  final Future<bool> Function({
    required double vatPercentage,
    required double aitPercentage,
    required double discount,
  })
  onSave;

  const QuotationTaxesModal({
    super.key,
    required this.record,
    required this.onSave,
  });

  @override
  State<QuotationTaxesModal> createState() => _QuotationTaxesModalState();
}

class _QuotationTaxesModalState extends State<QuotationTaxesModal> {
  late final _vat = TextEditingController(
    text: _editable(widget.record.vatPercentage),
  );
  late final _ait = TextEditingController(
    text: _editable(widget.record.aitPercentage),
  );
  late final _discount = TextEditingController(
    text: _editable(widget.record.discount),
  );

  @override
  void dispose() {
    _vat.dispose();
    _ait.dispose();
    _discount.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    final vat = _number(_vat);
    final ait = _number(_ait);
    final discount = _number(_discount);
    final problem = _ratesProblem(vat, ait, discount);
    if (problem != null) return Future.value(_refuse(problem));
    return widget.onSave(
      vatPercentage: vat!,
      aitPercentage: ait!,
      discount: discount!,
    );
  }

  @override
  Widget build(BuildContext context) => ErpFormSheet(
    icon: Icons.edit_note_rounded,
    title: 'Edit Quotation',
    submitLabel: 'Save Changes',
    confirmSaveOf: 'supplier quotation',
    onSubmit: _submit,
    children: [
      _amountField('VAT %', _vat),
      _amountField('AIT %', _ait),
      _amountField('Discount Amount', _discount),
    ],
  );
}

/// Prices one item: a new line for one of [rfqLines], or changes to [line].
class QuotationLineModal extends StatefulWidget {
  /// Set when changing a line.
  final SupplierQuotationLine? line;

  /// The items not yet priced, to choose a new line from.
  final List<RfqLine> rfqLines;

  final Future<bool> Function(String rfqLineId, QuotationPrices prices) onSave;

  const QuotationLineModal({
    super.key,
    this.line,
    this.rfqLines = const [],
    required this.onSave,
  });

  @override
  State<QuotationLineModal> createState() => _QuotationLineModalState();
}

class _QuotationLineModalState extends State<QuotationLineModal> {
  late final QuotationPrices _old =
      widget.line?.prices ?? const QuotationPrices();
  late final _price = TextEditingController(
    text: widget.line == null ? '' : _editable(_old.unitPrice),
  );
  late final _discount = TextEditingController(text: _editable(_old.discount));
  late final _vat = TextEditingController(text: _editable(_old.vatPercentage));
  late final _ait = TextEditingController(text: _editable(_old.aitPercentage));
  late final _notes = TextEditingController(text: _old.notes);
  String? _rfqLineId;

  bool get _isNew => widget.line == null;

  @override
  void dispose() {
    _price.dispose();
    _discount.dispose();
    _vat.dispose();
    _ait.dispose();
    _notes.dispose();
    super.dispose();
  }

  double get _quantity =>
      widget.line?.quantity ??
      widget.rfqLines
          .where((item) => item.id == _rfqLineId)
          .firstOrNull
          ?.quantity ??
      0;

  QuotationPrices get _prices => QuotationPrices(
    unitPrice: _number(_price) ?? 0,
    vatPercentage: _number(_vat) ?? 0,
    aitPercentage: _number(_ait) ?? 0,
    discount: _number(_discount) ?? 0,
    notes: _notes.text.trim(),
  );

  Future<bool> _submit() {
    if (_isNew && _rfqLineId == null) {
      return Future.value(_refuse('Please select an RFQ line item'));
    }
    final price = double.tryParse(_price.text.trim());
    final problem = price == null || price < 0
        ? 'Unit price must be zero or positive'
        : _ratesProblem(_number(_vat), _number(_ait), _number(_discount));
    if (problem != null) return Future.value(_refuse(problem));
    return widget.onSave(_rfqLineId ?? '', _prices);
  }

  void _recalculate(String? _) => setState(() {});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = widget.line;
    return ErpFormSheet(
      icon: _isNew ? Icons.add_rounded : Icons.edit_rounded,
      title: line == null
          ? 'Add Quotation Line Item'
          : 'Edit Line ${line.lineNo}',
      submitLabel: _isNew ? 'Add Item' : 'Save Changes',
      onSubmit: _submit,
      children: [
        if (line == null)
          ErpChoiceField(
            label: 'RFQ Line Item',
            hint: 'Select an item',
            icon: Icons.inventory_2_outlined,
            isRequired: true,
            choices: {
              for (final item in widget.rfqLines)
                item.id:
                    '${item.itemName}'
                    '${item.itemSku.isEmpty ? '' : ' (${item.itemSku})'}'
                    ' - Required Qty: ${erpQuantity(item.quantity)}',
            },
            value: _rfqLineId,
            onChanged: (id) => setState(() => _rfqLineId = id),
          )
        else
          Text(
            '${line.itemName} · Qty ${erpQuantity(line.quantity)}',
            style: theme.textTheme.bodyMedium,
          ),
        _amountField(
          'Unit Price',
          _price,
          isRequired: true,
          onChanged: _recalculate,
        ),
        _amountField('Discount Amount', _discount, onChanged: _recalculate),
        _amountField('VAT %', _vat, onChanged: _recalculate),
        _amountField('AIT %', _ait, onChanged: _recalculate),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Total Price', style: theme.textTheme.labelLarge),
            Text(
              erpMoney(_prices.total(_quantity)),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        CustomTextFormField(
          label: 'Notes',
          controller: _notes,
          minLines: 2,
          maxLines: 4,
        ),
      ],
    );
  }
}
