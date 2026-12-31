import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/common/erp_utils_models.dart';
import '../../../models/inventoryManagement/inventory_item_models.dart';
import '../../../models/inventoryManagement/item_models.dart';
import '../../../providers/common/erp_pickers.dart';
import '../../../providers/inventoryManagementProviders/item_category_options.dart';
import '../../../providers/inventoryManagementProviders/item_form_provider.dart';
import '../../../repositories/inventoryManagementRepositories/item_category_repository.dart';
import '../../../repositories/inventoryManagementRepositories/item_repository.dart';
import '../../../repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import '../../../widgets/erp/erp_tabbed_form_sheet.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'item_category_modals.dart';
import 'item_sub_category_modals.dart';

const _noKind =
    'At least one item type must be selected (stock item, service, '
    'producible, or tool).';

ItemFormProvider _formProvider(BuildContext context, String companyId) =>
    ItemFormProvider(
      repository: context.read<ItemRepository>(),
      categoryRepository: context.read<ItemCategoryRepository>(),
      subCategoryRepository: context.read<ItemSubCategoryRepository>(),
      companyId: companyId,
    );

/// Opens the form for a new item of [companyId], from whichever page offers it,
/// starting from that page's category, sub-category or filters. The new item,
/// or null when none was made.
Future<ItemDetail?> showCreateItem(
  BuildContext context, {
  required String companyId,
  ErpOption? category,
  ErpOption? subCategory,
  ItemKind kind = ItemKind.neither,
  bool isProducible = false,
  bool isTool = false,
}) async {
  final form = _formProvider(context, companyId);
  ItemDetail? created;
  await showErpSheet<void>(
    context,
    ItemFormModal(
      form: form,
      initialCategory: category,
      initialSubCategory: subCategory,
      initialKind: kind,
      initialProducible: isProducible,
      initialTool: isTool,
      onSave: (draft) async {
        created = await form.create(draft);
        return created != null;
      },
    ),
  );
  return created;
}

/// Opens the form on [record]; [onSave] answers whether the server took it.
Future<void> showEditItem(
  BuildContext context, {
  required ItemDetail record,
  required Future<bool> Function(ItemDraft draft) onSave,
}) => showErpSheet<void>(
  context,
  ItemFormModal(
    form: _formProvider(context, record.companyId),
    record: record,
    onSave: onSave,
  ),
);

/// One dropdown of the form: what it lists, and what is chosen.
class _Pick {
  final ErpPicker<ErpOption> picker;
  late final search = DebouncedSearchController(picker.search);

  String? id;

  /// Shown while [id] is on no loaded page.
  ErpOption? known;

  _Pick(this.picker, this.known) : id = known?.id;

  void choose(String? value) {
    id = value;
    known = picker.byId(value) ?? (known?.id == value ? known : null);
  }
}

/// Creates an item, or changes [record], over three tabs.
class ItemFormModal extends StatefulWidget {
  /// The form's choices. The sheet loads and disposes it.
  final ItemFormProvider form;
  final ItemDetail? record;
  final ErpOption? initialCategory;
  final ErpOption? initialSubCategory;
  final ItemKind initialKind;
  final bool initialProducible;
  final bool initialTool;

  /// Whether the server took it.
  final Future<bool> Function(ItemDraft draft) onSave;

  const ItemFormModal({
    super.key,
    required this.form,
    this.record,
    this.initialCategory,
    this.initialSubCategory,
    this.initialKind = ItemKind.neither,
    this.initialProducible = false,
    this.initialTool = false,
    required this.onSave,
  });

  @override
  State<ItemFormModal> createState() => _ItemFormModalState();
}

class _ItemFormModalState extends State<ItemFormModal>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);
  late final ItemFormProvider _form = widget.form;
  late final ItemDetail? _record = widget.record;

  late final _name = TextEditingController(text: _record?.name);
  late final _min = TextEditingController(
    text: _number(_record?.minStockLevel),
  );
  late final _reorder = TextEditingController(
    text: _number(_record?.reorderQty),
  );
  late final _brand = TextEditingController(text: _record?.brand);
  late final _manufacturer = TextEditingController(text: _record?.manufacturer);
  late final _barcode = TextEditingController(text: _record?.barcode);
  late final _weight = TextEditingController(text: _record?.weight);
  late final _length = TextEditingController(text: _record?.length);
  late final _width = TextEditingController(text: _record?.width);
  late final _height = TextEditingController(text: _record?.height);
  late final _hsCode = TextEditingController(text: _record?.hsCode);
  late final _imageUrl = TextEditingController(text: _record?.imageUrl);
  late final _description = TextEditingController(text: _record?.description);
  late final _specification = TextEditingController(
    text: _record?.specification,
  );

  late ItemKind _kind = _record?.kind ?? widget.initialKind;
  late bool _producible = _record?.isProducible ?? widget.initialProducible;
  late bool _tool = _record?.isTool ?? widget.initialTool;
  late bool _batch = _record?.isBatchTracked ?? false;
  late bool _serial = _record?.isSerialTracked ?? false;
  late bool _active = _record?.isActive ?? true;
  late String? _valuation = _record?.valuationMethod;

  late final _category = _Pick(
    _form.options.categories,
    _record == null
        ? widget.initialCategory
        : ErpOption(id: _record.categoryId, label: _record.categoryLabel),
  );
  late final _subCategory = _Pick(
    _form.options.subCategories,
    _record == null
        ? widget.initialSubCategory
        : ErpOption(id: _record.subCategoryId, label: _record.subCategoryName),
  );
  late final _baseUnit = _Pick(_form.options.newUnitPicker(), _record?.baseUom);
  late final _purchaseUnit = _Pick(
    _form.options.newUnitPicker(),
    _record?.purchaseUom,
  );
  late final _saleUnit = _Pick(_form.options.newUnitPicker(), _record?.saleUom);

  // The record names none of these three: until their list is read, the field
  // only says that one is set.
  late final _weightUnit = _Pick(
    _form.options.newUnitPicker(),
    _unnamed(_record?.weightUomId, 'Current weight unit'),
  );
  late final _warehouse = _Pick(
    _form.options.warehouses,
    _unnamed(_record?.warehouseId, 'Current warehouse'),
  );
  late final _taxCode = _Pick(
    _form.options.taxCodes,
    _unnamed(_record?.taxCodeId, 'Current tax code'),
  );

  List<_Pick> get _picks => [
    _category,
    _subCategory,
    _baseUnit,
    _purchaseUnit,
    _saleUnit,
    _weightUnit,
    _warehouse,
    _taxCode,
  ];

  bool get _isEditing => _record != null;

  static ErpOption? _unnamed(String? id, String label) =>
      id == null ? null : ErpOption(id: id, label: label);

  /// `5.0` as "5", `2.5` as "2.5".
  static String _number(double? value) => value == null || value == 0
      ? ''
      : value == value.roundToDouble()
      ? '${value.toInt()}'
      : '$value';

  @override
  void initState() {
    super.initState();
    _form.options.categoryId = _category.id;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      for (final pick in [_weightUnit, _warehouse, _taxCode]) {
        if (pick.id != null) unawaited(pick.picker.load());
      }
      await _form.checkPermissions(context);
      if (mounted) await _form.loadChoices();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    for (final controller in [
      _name,
      _min,
      _reorder,
      _brand,
      _manufacturer,
      _barcode,
      _weight,
      _length,
      _width,
      _height,
      _hsCode,
      _imageUrl,
      _description,
      _specification,
    ]) {
      controller.dispose();
    }
    for (final pick in _picks) {
      pick.search.dispose();
    }
    _form.dispose();
    super.dispose();
  }

  Future<bool> _refuse(String message, int tab) {
    CustomToast.showToast(message, type: ToastType.warning);
    _tabs.animateTo(tab);
    return Future.value(false);
  }

  Future<bool> _submit() {
    final missing = _category.id == null
        ? 'Category is required.'
        : _subCategory.id == null
        ? 'Sub category is required.'
        : _name.text.trim().isEmpty
        ? 'Item name is required.'
        : _baseUnit.id == null
        ? 'Base UoM is required.'
        : _purchaseUnit.id == null
        ? 'Purchase UoM is required.'
        : _saleUnit.id == null
        ? 'Sale UoM is required.'
        : null;
    if (missing != null) return _refuse(missing, 0);
    if (_kind == ItemKind.neither && !_producible && !_tool) {
      return _refuse(_noKind, 1);
    }
    return widget.onSave(
      ItemDraft(
        name: _name.text,
        subCategoryId: _subCategory.id!,
        baseUomId: _baseUnit.id!,
        purchaseUomId: _purchaseUnit.id!,
        saleUomId: _saleUnit.id!,
        kind: _kind,
        isProducible: _producible,
        isTool: _tool,
        isBatchTracked: _batch,
        isSerialTracked: _serial,
        minStockLevel: _min.text,
        reorderQty: _reorder.text,
        barcode: _barcode.text,
        description: _description.text,
        specification: _specification.text,
        brand: _brand.text,
        manufacturer: _manufacturer.text,
        weight: _weight.text,
        weightUomId: _weightUnit.id,
        length: _length.text,
        width: _width.text,
        height: _height.text,
        hsCode: _hsCode.text,
        taxCodeId: _taxCode.id,
        imageUrl: _imageUrl.text,
        warehouseId: _warehouse.id,
        valuationMethod: _valuation,
        isActive: _active,
      ),
    );
  }

  // ── Categories ────────────────────────────────────────────────────────────

  /// The sub-categories offered are those of the category.
  void _chooseCategory(String? id) {
    if (id == _category.id) return;
    setState(() {
      _category.choose(id);
      _subCategory
        ..id = null
        ..known = null
        ..search.clear();
      _form.options.categoryId = id;
      _form.options.subCategories.reset();
    });
  }

  Future<void> _newCategory() async {
    ErpOption? created;
    await showErpSheet<void>(
      context,
      ItemCategoryFormModal(
        valuationMethods: _form.valuationMethods,
        options: ItemCategoryOptions(
          _form.categoryRepository,
          companyId: _form.companyId,
        ),
        onSave: (draft) async {
          created = await _form.createCategory(draft);
          return created != null;
        },
      ),
    );
    final category = created;
    if (category == null || !mounted) return;
    _category.known = category;
    _chooseCategory(category.id);
    unawaited(_form.options.categories.load());
  }

  Future<void> _newSubCategory() async {
    final category = _category.picker.byId(_category.id) ?? _category.known;
    if (category == null) return;
    ErpOption? created;
    await showErpSheet<void>(
      context,
      ItemSubCategoryFormModal(
        initialCategory: category,
        onSave: (name, _) async {
          created = await _form.createSubCategory(category.id, name);
          return created != null;
        },
      ),
    );
    final subCategory = created;
    if (subCategory == null || !mounted) return;
    setState(() {
      _subCategory
        ..id = subCategory.id
        ..known = subCategory;
    });
    unawaited(_form.options.subCategories.load());
  }

  // ── Fields ────────────────────────────────────────────────────────────────

  Widget _picker(
    _Pick pick, {
    required String label,
    required String hint,
    required IconData icon,
    bool isRequired = false,
    bool enabled = true,
    String? disabledHint,
    ValueChanged<String?>? onChanged,
  }) => ErpPickerField(
    picker: pick.picker,
    search: pick.search,
    label: label,
    hint: hint,
    icon: icon,
    isRequired: isRequired,
    enabled: enabled,
    disabledHint: disabledHint,
    selectedId: pick.id,
    known: pick.known,
    // Many lists on one form: each is read when it is first opened.
    onOpen: () {
      if (pick.picker.items.isEmpty) pick.picker.load();
    },
    onChanged: onChanged ?? (id) => setState(() => pick.choose(id)),
  );

  /// A button under a dropdown, for making what it does not offer.
  Widget _newButton(String label, VoidCallback onPressed) => Align(
    alignment: Alignment.centerRight,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.add_rounded),
      label: Text(label),
    ),
  );

  Widget _text(
    TextEditingController controller, {
    required String label,
    String? hint,
    bool isRequired = false,
    int? length,
    int lines = 1,
  }) => CustomTextFormField(
    label: label,
    hint: hint,
    controller: controller,
    isRequired: isRequired,
    minLines: lines,
    maxLines: lines == 1 ? 1 : lines + 2,
    inputFormatters: [
      if (length != null) LengthLimitingTextInputFormatter(length),
    ],
  );

  Widget _decimal(
    TextEditingController controller, {
    required String label,
    String? hint,
  }) => CustomTextFormField(
    label: label,
    hint: hint,
    controller: controller,
    maxLines: 1,
    textInputType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
    ],
  );

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: value,
        onChanged: (next) => setState(() => onChanged(next)),
      );

  List<Widget> _basics() => [
    _picker(
      _category,
      label: 'Category',
      hint: 'Select category',
      icon: Icons.category_outlined,
      isRequired: true,
      onChanged: _chooseCategory,
    ),
    if (!_isEditing &&
        _form.canCreateCategory &&
        // Its valuation method is chosen from these.
        _form.valuationMethods.length > 1)
      _newButton('New category', _newCategory),
    _picker(
      _subCategory,
      label: 'Sub Category',
      hint: 'Select sub category',
      icon: Icons.account_tree_outlined,
      isRequired: true,
      enabled: _category.id != null,
      disabledHint: 'Choose a category first',
    ),
    if (!_isEditing && _form.canCreateSubCategory && _category.id != null)
      _newButton('New subcategory', _newSubCategory),
    _text(
      _name,
      label: 'Item Name',
      hint: 'e.g. 10mm Steel Rod',
      isRequired: true,
      length: 200,
    ),
    _picker(
      _baseUnit,
      label: 'Base UoM',
      hint: 'Select base UoM',
      icon: Icons.straighten_rounded,
      isRequired: true,
      onChanged: (id) => setState(() {
        _baseUnit.choose(id);
        // The other two start as the base unit, as on the web.
        final base = _baseUnit.known;
        for (final other in [_purchaseUnit, _saleUnit]) {
          if (other.id == null) {
            other
              ..id = id
              ..known = base;
          }
        }
      }),
    ),
    _picker(
      _purchaseUnit,
      label: 'Purchase UoM',
      hint: 'Select purchase UoM',
      icon: Icons.shopping_cart_outlined,
      isRequired: true,
    ),
    _picker(
      _saleUnit,
      label: 'Sale UoM',
      hint: 'Select sale UoM',
      icon: Icons.sell_outlined,
      isRequired: true,
    ),
    ErpChoiceField(
      label: 'Valuation Method Override',
      hint: 'System Default',
      icon: Icons.calculate_outlined,
      choices: _form.valuationMethods,
      value: _valuation,
      onChanged: (value) => setState(() => _valuation = value),
    ),
    _picker(
      _warehouse,
      label: 'Default Warehouse',
      hint: 'No default warehouse',
      icon: Icons.warehouse_outlined,
    ),
  ];

  List<Widget> _typeAndStock() => [
    ErpSegmentedField(
      label: 'Item Type',
      choices: {for (final kind in ItemKind.values) kind.name: kind.label},
      value: _kind.name,
      onChanged: (value) =>
          setState(() => _kind = ItemKind.values.byName(value)),
    ),
    _switch('Producible', _producible, (v) => _producible = v),
    _switch('Tool', _tool, (v) => _tool = v),
    if (_kind == ItemKind.neither && !_producible && !_tool)
      Text(
        'Choose a type, or mark the item producible or a tool.',
        style: Theme.of(context).textTheme.labelLarge,
      ),
    const Divider(),
    _switch('Batch Tracked', _batch, (v) => _batch = v),
    _switch('Serial Tracked', _serial, (v) => _serial = v),
    _decimal(_min, label: 'Min Stock Level', hint: '0.000'),
    _decimal(_reorder, label: 'Reorder Quantity', hint: '0.000'),
    _picker(
      _taxCode,
      label: 'Default Tax Code',
      hint: 'No default tax code',
      icon: Icons.percent_rounded,
    ),
    if (_isEditing) _switch('Active Status', _active, (v) => _active = v),
  ];

  List<Widget> _details() => [
    _text(_brand, label: 'Brand', hint: 'e.g. Samsung', length: 150),
    _text(
      _manufacturer,
      label: 'Manufacturer',
      hint: 'e.g. Samsung Electronics',
      length: 200,
    ),
    _text(_barcode, label: 'Barcode', hint: 'e.g. 880608...', length: 100),
    _decimal(_weight, label: 'Weight', hint: 'e.g. 1.500'),
    _picker(
      _weightUnit,
      label: 'Weight UoM',
      hint: 'No weight unit',
      icon: Icons.scale_outlined,
    ),
    _decimal(_length, label: 'Length', hint: 'e.g. 10.000'),
    _decimal(_width, label: 'Width', hint: 'e.g. 5.000'),
    _decimal(_height, label: 'Height', hint: 'e.g. 3.000'),
    _text(_hsCode, label: 'HS Code', hint: 'e.g. 84714900', length: 30),
    _text(
      _imageUrl,
      label: 'Image URL',
      hint: 'e.g. https://example.com/image.jpg',
      length: 500,
    ),
    _text(
      _description,
      label: 'Description',
      hint: 'Enter item description...',
      lines: 2,
    ),
    _text(
      _specification,
      label: 'Specification',
      hint: 'Enter item specifications...',
      lines: 2,
    ),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_form, _form.options]),
    builder: (context, _) => ErpTabbedFormSheet(
      icon: Icons.inventory_2_outlined,
      title: _isEditing ? 'Edit Item' : 'Create Item',
      submitLabel: _isEditing ? 'Save Changes' : 'Create Item',
      confirmSaveOf: _isEditing ? 'item' : null,
      controller: _tabs,
      onSubmit: _submit,
      tabs: [
        ErpFormTab(label: 'Basics', children: _basics()),
        ErpFormTab(label: 'Type & Stock', children: _typeAndStock()),
        ErpFormTab(label: 'Details', children: _details()),
      ],
    ),
  );
}

/// Copies an item under a new name.
class ItemCloneModal extends StatefulWidget {
  final InventoryItem item;

  /// Whether the server took it.
  final Future<bool> Function(String name) onSave;

  const ItemCloneModal({super.key, required this.item, required this.onSave});

  @override
  State<ItemCloneModal> createState() => _ItemCloneModalState();
}

class _ItemCloneModalState extends State<ItemCloneModal> {
  late final _name = TextEditingController(text: '${widget.item.name} (Copy)');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ErpFormSheet(
    icon: Icons.copy_rounded,
    title: 'Clone Item',
    submitLabel: 'Clone Item',
    onSubmit: () => widget.onSave(_name.text),
    children: [
      Text(
        'You are cloning item: ${widget.item.name} (${widget.item.sku})',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      CustomTextFormField(
        label: 'New Name (Optional)',
        hint: 'Left blank, "(Copy)" is added to the name',
        controller: _name,
        maxLines: 1,
      ),
    ],
  );
}

/// Links a supplier to an item, or changes the terms of [link].
class ItemSupplierFormModal extends StatefulWidget {
  final ItemSupplier? link;

  /// The supplier dropdown of a new link. The sheet disposes it.
  final ErpOptionSource? options;
  final ErpPicker<ErpOption>? suppliers;

  /// Whether the server took it. [supplierId] is null when changing a link.
  final Future<bool> Function(String? supplierId, ItemSupplierDraft draft)
  onSave;

  const ItemSupplierFormModal({
    super.key,
    this.link,
    this.options,
    this.suppliers,
    required this.onSave,
  }) : assert(link != null || (options != null && suppliers != null));

  @override
  State<ItemSupplierFormModal> createState() => _ItemSupplierFormModalState();
}

class _ItemSupplierFormModalState extends State<ItemSupplierFormModal> {
  late final ItemSupplier? _link = widget.link;
  late final _search = DebouncedSearchController(
    (q) => widget.suppliers!.search(q),
  );
  String? _supplier;

  late final _sku = TextEditingController(text: _link?.supplierSku);
  late final _price = TextEditingController(
    text: _link?.lastPurchasePrice?.toString() ?? '',
  );
  late final _lead = TextEditingController(
    text: _link?.leadTimeDays?.toString() ?? '',
  );
  late bool _preferred = _link?.isPreferred ?? false;

  @override
  void dispose() {
    _search.dispose();
    _sku.dispose();
    _price.dispose();
    _lead.dispose();
    widget.options?.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    if (_link == null && _supplier == null) {
      CustomToast.showToast('Supplier is required.', type: ToastType.warning);
      return Future.value(false);
    }
    return widget.onSave(
      _supplier,
      ItemSupplierDraft(
        supplierSku: _sku.text,
        lastPurchasePrice: _price.text,
        leadTimeDays: _lead.text,
        isPreferred: _preferred,
      ),
    );
  }

  Widget _form(BuildContext context) => ErpFormSheet(
    icon: Icons.local_shipping_outlined,
    title: _link == null ? 'Add Linked Supplier' : 'Edit Linked Supplier',
    submitLabel: _link == null ? 'Link Supplier' : 'Save Changes',
    onSubmit: _submit,
    children: [
      if (_link case final link?)
        Text(
          'Supplier: ${link.supplierName}',
          style: Theme.of(context).textTheme.bodySmall,
        )
      else
        ErpPickerField(
          picker: widget.suppliers!,
          search: _search,
          label: 'Supplier',
          hint: 'Select a supplier',
          icon: Icons.local_shipping_outlined,
          isRequired: true,
          selectedId: _supplier,
          onOpen: () {
            if (widget.suppliers!.items.isEmpty) widget.suppliers!.load();
          },
          onChanged: (id) => setState(() => _supplier = id),
        ),
      CustomTextFormField(
        label: 'Supplier SKU',
        hint: 'e.g. SUP-SKU-001',
        controller: _sku,
        maxLines: 1,
        inputFormatters: [LengthLimitingTextInputFormatter(100)],
      ),
      CustomTextFormField(
        label: 'Last Purchase Price',
        hint: 'e.g. 150.00',
        controller: _price,
        maxLines: 1,
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,4}')),
        ],
      ),
      CustomTextFormField(
        label: 'Lead Time (Days)',
        hint: 'e.g. 7',
        controller: _lead,
        maxLines: 1,
        textInputType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(5),
        ],
      ),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const Text('Is Preferred Supplier'),
        value: _preferred,
        onChanged: (value) => setState(() => _preferred = value),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    if (options == null) return _form(context);
    return ListenableBuilder(
      listenable: options,
      builder: (context, _) => _form(context),
    );
  }
}
