import 'package:material_ui/material_ui.dart';

import '../../../models/common/erp_utils_models.dart';
import '../../../models/inventoryManagement/item_sub_category_models.dart';
import '../../../providers/inventoryManagementProviders/item_sub_category_options.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';

/// Creates a sub-category, or renames [record]: its category and code are fixed
/// once it exists.
class ItemSubCategoryFormModal extends StatefulWidget {
  final ItemSubCategory? record;

  /// The category dropdown of a new one. The sheet disposes it.
  final ItemSubCategoryOptions? options;

  /// The category a new one starts in. Without [options] it is the only one.
  final ErpOption? initialCategory;

  /// Whether the server took it. [categoryId] is null when renaming.
  final Future<bool> Function(String name, String? categoryId) onSave;

  const ItemSubCategoryFormModal({
    super.key,
    this.record,
    this.options,
    this.initialCategory,
    required this.onSave,
  }) : assert(record != null || options != null || initialCategory != null);

  @override
  State<ItemSubCategoryFormModal> createState() =>
      _ItemSubCategoryFormModalState();
}

class _ItemSubCategoryFormModalState extends State<ItemSubCategoryFormModal> {
  late final _name = TextEditingController(text: widget.record?.name);
  late final _categorySearch = DebouncedSearchController(
    (q) => widget.options!.categories.search(q),
  );
  late String? _category = widget.initialCategory?.id;

  bool get _isEditing => widget.record != null;

  @override
  void dispose() {
    _name.dispose();
    _categorySearch.dispose();
    widget.options?.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    final missing = _name.text.trim().isEmpty
        ? 'Subcategory name is required.'
        : !_isEditing && _category == null
        ? 'Category is required.'
        : null;
    if (missing != null) {
      CustomToast.showToast(missing, type: ToastType.warning);
      return Future.value(false);
    }
    return widget.onSave(_name.text, _isEditing ? null : _category);
  }

  Widget _form() => ErpFormSheet(
    icon: Icons.account_tree_outlined,
    title: _isEditing ? 'Edit Item Subcategory' : 'Create Item Subcategory',
    submitLabel: _isEditing ? 'Save Changes' : 'Create Subcategory',
    onSubmit: _submit,
    children: [
      CustomTextFormField(
        label: 'Subcategory Name',
        hint: 'e.g. Raw Materials',
        controller: _name,
        isRequired: true,
        maxLines: 1,
      ),
      if (widget.options case final options? when !_isEditing)
        ErpPickerField(
          picker: options.categories,
          search: _categorySearch,
          label: 'Category',
          hint: 'Select category',
          icon: Icons.category_outlined,
          selectedId: _category,
          known: widget.initialCategory,
          onOpen: () {
            if (options.categories.items.isEmpty) options.categories.load();
          },
          onChanged: (id) => setState(() => _category = id),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    if (options == null) return _form();
    return ListenableBuilder(
      listenable: options,
      builder: (context, _) => _form(),
    );
  }
}
