import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/common/erp_utils_models.dart';
import '../../../models/inventoryManagement/item_category_models.dart';
import '../../../providers/common/erp_pickers.dart';
import '../../../providers/inventoryManagementProviders/item_category_options.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';

/// Creates a category, or changes [record].
class ItemCategoryFormModal extends StatefulWidget {
  final ItemCategory? record;

  /// Keys to names, as the server sends them.
  final Map<String, String> valuationMethods;

  /// The sheet's own dropdowns. It disposes them.
  final ItemCategoryOptions options;

  /// The list's filters, which a new category starts from.
  final ErpOption? initialParent;
  final String? initialValuationMethod;
  final bool initialActive;

  /// Whether the server took it.
  final Future<bool> Function(ItemCategoryDraft draft) onSave;

  const ItemCategoryFormModal({
    super.key,
    this.record,
    required this.valuationMethods,
    required this.options,
    this.initialParent,
    this.initialValuationMethod,
    this.initialActive = true,
    required this.onSave,
  });

  @override
  State<ItemCategoryFormModal> createState() => _ItemCategoryFormModalState();
}

/// One dropdown of the form: what it lists, and what is chosen.
class _Pick {
  final ErpPicker<ErpOption> picker;
  late final search = DebouncedSearchController(picker.search);

  String? id;

  /// Shown while [id] is on no loaded page.
  final ErpOption? known;

  _Pick(this.picker, this.known) : id = known?.id;
}

class _ItemCategoryFormModalState extends State<ItemCategoryFormModal> {
  late final ItemCategory? _record = widget.record;

  late final _name = TextEditingController(text: _record?.name);
  late final _priority = TextEditingController(
    // The web starts a new category at 10.
    text: '${_record?.priority ?? 10}',
  );
  late String _valuation =
      _record?.valuationMethod ??
      widget.initialValuationMethod ??
      ValuationMethod.weightedAverage;

  /// The server's methods, with the saved one should they ever lack it.
  late final _methods = {
    ...widget.valuationMethods,
    if (!widget.valuationMethods.containsKey(_valuation))
      _valuation: _record?.valuationLabel ?? _valuation,
  };
  late bool _active = _record?.isActive ?? widget.initialActive;

  late final _parent = _Pick(
    widget.options.newParentPicker(excluding: _record?.id),
    _savedParent ?? widget.initialParent,
  );
  late final _accounts = {
    for (final account in CategoryAccount.values)
      account: _Pick(widget.options.newAccountPicker(), _savedAccount(account)),
  };

  bool get _isEditing => _record != null;

  ErpOption? get _savedParent {
    final record = _record;
    final id = record?.parentId;
    if (record == null || id == null) return null;
    return ErpOption(
      id: id,
      label: record.parentCode.isEmpty
          ? record.parentName
          : '${record.parentName} (${record.parentCode})',
    );
  }

  ErpOption? _savedAccount(CategoryAccount account) {
    final saved = _record?.accounts[account];
    return saved == null ? null : ErpOption(id: saved.id, label: saved.name);
  }

  @override
  void dispose() {
    _name.dispose();
    _priority.dispose();
    for (final pick in [_parent, ..._accounts.values]) {
      pick.search.dispose();
    }
    widget.options.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    if (_name.text.trim().isEmpty) {
      CustomToast.showToast('Name is required.', type: ToastType.warning);
      return Future.value(false);
    }
    return widget.onSave(
      ItemCategoryDraft(
        name: _name.text,
        parentId: _parent.id,
        valuationMethod: _valuation,
        accounts: {
          for (final entry in _accounts.entries) entry.key: entry.value.id,
        },
        isActive: _active,
        priority: int.tryParse(_priority.text) ?? 0,
      ),
    );
  }

  Widget _picker(
    _Pick pick, {
    required String label,
    required String hint,
    required IconData icon,
  }) => ErpPickerField(
    picker: pick.picker,
    search: pick.search,
    label: label,
    hint: hint,
    icon: icon,
    selectedId: pick.id,
    known: pick.known,
    // Six lists on one form: each is read when it is first opened.
    onOpen: () {
      if (pick.picker.items.isEmpty) pick.picker.load();
    },
    onChanged: (id) => setState(() => pick.id = id),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.options,
    builder: (context, _) => ErpFormSheet(
      icon: Icons.category_outlined,
      title: _isEditing ? 'Edit Item Category' : 'Create Item Category',
      submitLabel: _isEditing ? 'Save Changes' : 'Create Category',
      onSubmit: _submit,
      children: [
        CustomTextFormField(
          label: 'Name',
          hint: 'e.g. Electronics',
          controller: _name,
          isRequired: true,
          maxLines: 1,
        ),
        _picker(
          _parent,
          label: 'Parent Category',
          hint: 'No parent category',
          icon: Icons.account_tree_outlined,
        ),
        ErpSegmentedField(
          label: 'Valuation Method',
          choices: _methods,
          value: _valuation,
          onChanged: (value) => setState(() => _valuation = value),
        ),
        for (final entry in _accounts.entries)
          _picker(
            entry.value,
            label: entry.key.label,
            hint: 'Not set',
            icon: Icons.account_balance_outlined,
          ),
        CustomTextFormField(
          label: 'Category Priority',
          hint: 'e.g. 10',
          controller: _priority,
          textInputType: const TextInputType.numberWithOptions(signed: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^-?\d{0,9}')),
          ],
          maxLines: 1,
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Active Status'),
          value: _active,
          onChanged: (value) => setState(() => _active = value),
        ),
      ],
    ),
  );
}
