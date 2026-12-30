import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/inventoryManagement/uom_models.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';

/// What the server's columns hold.
const uomTextLimit = 100;

/// Makes a new unit of measurement, or renames [record]. [onSave] answers
/// whether the server took it.
class UomFormModal extends StatefulWidget {
  final UomRecord? record;
  final Future<bool> Function(UomDraft draft) onSave;

  const UomFormModal({super.key, this.record, required this.onSave});

  @override
  State<UomFormModal> createState() => _UomFormModalState();
}

class _UomFormModalState extends State<UomFormModal> {
  late final _name = TextEditingController(text: widget.record?.name);
  late final _symbol = TextEditingController(text: widget.record?.symbol);

  bool get _isEditing => widget.record != null;

  @override
  void dispose() {
    _name.dispose();
    _symbol.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    if (_name.text.trim().isEmpty || _symbol.text.trim().isEmpty) {
      CustomToast.showToast(
        'Name and Symbol are required.',
        type: ToastType.warning,
      );
      return Future.value(false);
    }
    return widget.onSave(UomDraft(name: _name.text, symbol: _symbol.text));
  }

  @override
  Widget build(BuildContext context) => ErpFormSheet(
    icon: Icons.straighten_rounded,
    title: _isEditing ? 'Edit UOM' : 'Create UOM',
    submitLabel: _isEditing ? 'Save Changes' : 'Create UOM',
    confirmSaveOf: _isEditing ? 'unit of measurement' : null,
    onSubmit: _submit,
    children: [
      CustomTextFormField(
        label: 'UOM Name',
        hint: 'e.g. Kilogram',
        controller: _name,
        isRequired: true,
        inputFormatters: [LengthLimitingTextInputFormatter(uomTextLimit)],
      ),
      CustomTextFormField(
        label: 'Symbol',
        hint: 'e.g. KG',
        controller: _symbol,
        isRequired: true,
        inputFormatters: [LengthLimitingTextInputFormatter(uomTextLimit)],
      ),
    ],
  );
}
