import 'dart:io' show InternetAddress;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/assetManagement/asset_record_models.dart';
import '../../../models/assetManagement/asset_setup_models.dart';
import '../../../providers/assetManagementProviders/asset_pickers.dart';
import '../../../providers/assetManagementProviders/asset_setup_provider.dart';
import '../../../repositories/assetManagementRepositories/asset_repository.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../requisitionManagement/utils/requisition_widgets.dart'
    show RequisitionDateField;
import '../utils/asset_setup_widgets.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// Shows the new asset form for [companyId] and creates what it sends. Returns
/// the new asset's id, or null when nothing was made.
///
/// [category] and [subCategory] are given when the form is opened from their
/// own pages, and are then fixed.
Future<String?> showAssetCreate(
  BuildContext context, {
  required String companyId,
  AssetOption? category,
  AssetSubCategoryOption? subCategory,
}) async {
  final repository = context.read<AssetRepository>();
  String? created;
  await showAssetSheet<void>(
    context,
    AssetFormModal(
      repository: repository,
      companyId: companyId,
      category: category,
      subCategory: subCategory,
      onSave: (data) async {
        try {
          created = await repository.createAsset(data);
          CustomToast.showToast('Asset created', type: ToastType.success);
          return true;
        } catch (e) {
          CustomToast.showToast(
            assetErrorText(e, 'Failed to create the asset'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return created;
}

/// Creates an asset, or edits [record]. Which fields it asks for comes from the
/// rules of the asset's sub category.
class AssetFormModal extends StatefulWidget {
  final AssetRepository repository;
  final String companyId;
  final AssetRecord? record;
  final AssetOption? category;
  final AssetSubCategoryOption? subCategory;

  /// Gets a whole new asset, or only what changed on [record].
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetFormModal({
    super.key,
    required this.repository,
    required this.companyId,
    this.record,
    this.category,
    this.subCategory,
    required this.onSave,
  });

  @override
  State<AssetFormModal> createState() => _AssetFormModalState();
}

class _AssetFormModalState extends State<AssetFormModal> {
  late final AssetOptions _options = AssetOptions(
    widget.repository,
    companyId: widget.companyId,
  )..categoryId = widget.category?.id;

  late final _categorySearch = DebouncedSearchController(
    (q) => _options.categories.search(q),
  );
  late final _subCategorySearch = DebouncedSearchController(
    (q) => _options.subCategories.search(q),
  );
  late final _locationSearch = DebouncedSearchController(
    (q) => _options.locations.search(q),
  );
  late final _projectSearch = DebouncedSearchController(
    (q) => _options.projects.search(q),
  );
  late final _employeeSearch = DebouncedSearchController(
    (q) => _options.employees.search(q),
  );

  late final _name = TextEditingController(text: widget.record?.name);
  late String? _categoryId = widget.category?.id;
  late AssetSubCategoryOption? _subCategory = widget.subCategory;
  late String? _locationId = widget.record?.locationId;
  late String? _projectId = widget.record?.projectId;
  late String? _custodianId = widget.record?.custodianId;

  /// The typed fields, made as they are first shown.
  final Map<String, TextEditingController> _typed = {};

  /// The picked ones: dates and the land unit.
  late final Map<String, String?> _picked = {
    for (final key in assetFieldLabels.keys)
      if (const {
        AssetFieldInput.date,
        AssetFieldInput.landUnit,
      }.contains(assetFieldInput(key)))
        key: _saved(key),
  };

  late final Map<String, bool> _toggles = {
    for (final key in assetFieldLabels.keys)
      if (assetFieldInput(key) == AssetFieldInput.toggle)
        key: widget.record?.flag(key) ?? false,
  };

  bool get _editing => widget.record != null;

  Map<String, String> get _schema =>
      widget.record?.schema ?? _subCategory?.rules ?? const {};

  /// A field's value on the record being edited. A number loses the zeroes the
  /// server pads it with.
  String? _saved(String key) {
    final text = widget.record?.text(key) ?? '';
    if (text.isEmpty) return null;
    if (assetFieldInput(key) != AssetFieldInput.decimal) return text;
    return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
  }

  TextEditingController _controller(String key) =>
      _typed.putIfAbsent(key, () => TextEditingController(text: _saved(key)));

  String _value(String key) => switch (assetFieldInput(key)) {
    AssetFieldInput.date || AssetFieldInput.landUnit => _picked[key] ?? '',
    _ => _controller(key).text.trim(),
  };

  @override
  void initState() {
    super.initState();
    _options.load();
    _options.loadLandUnits();
  }

  @override
  void dispose() {
    _options.dispose();
    _categorySearch.dispose();
    _subCategorySearch.dispose();
    _locationSearch.dispose();
    _projectSearch.dispose();
    _employeeSearch.dispose();
    _name.dispose();
    for (final controller in _typed.values) {
      controller.dispose();
    }
    super.dispose();
  }

  // ── Saving ────────────────────────────────────────────────────────────────

  Future<bool> _submit() async {
    if (!_editing && _categoryId == null) return _refuse('Select a category');
    if (!_editing && _subCategory == null) {
      return _refuse('Select a sub category');
    }
    final name = _name.text.trim();
    if (name.isEmpty) return _refuse('Enter a name');
    if (_locationId == null) return _refuse('Select the current location');
    if (_custodianId == null) return _refuse('Select a custodian');

    final asked = assetFieldsAsked(_schema);
    for (final key in asked) {
      final input = assetFieldInput(key);
      if (input == AssetFieldInput.toggle) continue;
      if (_schema[key] == 'REQUIRED' && _value(key).isEmpty) {
        return _refuse('${assetFieldLabels[key]} is required');
      }
    }
    if (asked.contains('ip_address')) {
      final address = _value('ip_address');
      if (address.isNotEmpty && InternetAddress.tryParse(address) == null) {
        return _refuse('Enter a valid IP address');
      }
    }
    bool on(String key) => asked.contains(key) && _toggles[key]!;
    if (on('requires_work_log') &&
        !(on('requires_fuel_log') && on('requires_meter_log'))) {
      return _refuse('A work log needs the fuel log and the meter log too');
    }

    final record = widget.record;
    if (record == null) {
      return widget.onSave({
        'company': widget.companyId,
        'category': _categoryId,
        'sub_category': _subCategory!.id,
        'name': name,
        'current_location': _locationId,
        'project': ?_projectId,
        'custodian': _custodianId,
        for (final key in asked)
          if (assetFieldInput(key) == AssetFieldInput.toggle)
            key: _toggles[key]
          else if (_value(key).isNotEmpty)
            key: _value(key),
      });
    }

    final changes = <String, dynamic>{
      if (name != record.name) 'name': name,
      if (_locationId != record.locationId) 'current_location': _locationId,
      if (_projectId != record.projectId) 'project': _projectId,
      if (_custodianId != record.custodianId) 'custodian': _custodianId,
    };
    for (final key in asked) {
      final input = assetFieldInput(key);
      if (input == AssetFieldInput.toggle) {
        if (_toggles[key] != record.flag(key)) changes[key] = _toggles[key];
        continue;
      }
      final value = _value(key);
      if (value == (_saved(key) ?? '')) continue;
      // Emptied text is stored as "", everything else that is emptied as null.
      final isText =
          (input == AssetFieldInput.text ||
              input == AssetFieldInput.longText) &&
          key != 'ip_address';
      changes[key] = value.isEmpty && !isText ? null : value;
    }
    if (changes.isEmpty) return _refuse('Nothing has changed');
    return widget.onSave(changes);
  }

  // ── Fields ────────────────────────────────────────────────────────────────

  Widget _field(String key) {
    final label = assetFieldLabels[key]!;
    final required = _schema[key] == 'REQUIRED';
    switch (assetFieldInput(key)) {
      case AssetFieldInput.toggle:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label, style: Theme.of(context).textTheme.bodySmall),
          value: _toggles[key]!,
          onChanged: (v) => setState(() => _toggles[key] = v),
        );
      case AssetFieldInput.date:
        return RequisitionDateField(
          label: label,
          isRequired: required,
          value: _picked[key],
          firstDate: DateTime(1950),
          onChanged: (v) => setState(() => _picked[key] = v),
        );
      case AssetFieldInput.landUnit:
        return EntityFilterDropdown<MapEntry<String, String>>(
          label: label,
          isRequired: required,
          defaultValue: 'Select a unit',
          items: _options.landUnits.entries.toList(growable: false),
          displayText: (e) => e.value,
          idOf: (e) => e.key,
          selectedId: _picked[key],
          filterLocally: true,
          onChanged: (v) => setState(() => _picked[key] = v as String?),
        );
      case AssetFieldInput.integer || AssetFieldInput.decimal:
        final whole = assetFieldInput(key) == AssetFieldInput.integer;
        return CustomTextFormField(
          label: label,
          isRequired: required,
          controller: _controller(key),
          textInputType: TextInputType.numberWithOptions(decimal: !whole),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              RegExp(whole ? r'[0-9]' : r'[0-9.]'),
            ),
          ],
          maxLines: 1,
        );
      case AssetFieldInput.text || AssetFieldInput.longText:
        final long = assetFieldInput(key) == AssetFieldInput.longText;
        return CustomTextFormField(
          label: label,
          isRequired: required,
          controller: _controller(key),
          minLines: long ? 2 : 1,
          maxLines: long ? 4 : 1,
        );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) {
      final record = widget.record;
      final fixedCategory = widget.category;
      final fixedSubCategory = widget.subCategory;
      AssetOption? saved(String? id, String? label) =>
          id == null ? null : AssetOption(id: id, label: label ?? id);

      return AssetFormSheet(
        icon: _editing ? Icons.edit_rounded : Icons.add_box_outlined,
        title: _editing ? 'Edit Asset' : 'New Asset',
        submitLabel: _editing ? 'Save Changes' : 'Create Asset',
        onSubmit: _submit,
        children: [
          if (!_editing) ...[
            AssetPickerField(
              picker: _options.categories,
              search: _categorySearch,
              label: 'Category',
              hint: 'Select a category',
              isRequired: true,
              enabled: fixedCategory == null,
              selectedId: _categoryId,
              known: fixedCategory,
              onChanged: (id) {
                _subCategorySearch.clear();
                _options.useCategory(id);
                setState(() {
                  _categoryId = id;
                  _subCategory = null;
                });
              },
            ),
            AssetPickerField(
              picker: _options.subCategories,
              search: _subCategorySearch,
              label: 'Sub Category',
              hint: 'Select a sub category',
              isRequired: true,
              enabled: fixedSubCategory == null && _categoryId != null,
              disabledHint: _categoryId == null
                  ? 'Select a category first'
                  : null,
              selectedId: _subCategory?.id,
              known: _subCategory,
              onChanged: (id) => setState(
                () => _subCategory = _options.subCategories.byId(id),
              ),
            ),
          ],
          CustomTextFormField(
            label: 'Name',
            controller: _name,
            isRequired: true,
            maxLines: 1,
          ),
          AssetPickerField(
            picker: _options.locations,
            search: _locationSearch,
            label: 'Current Location',
            hint: 'Select a location',
            isRequired: true,
            selectedId: _locationId,
            known: saved(record?.locationId, record?.location),
            onChanged: (id) => setState(() => _locationId = id),
          ),
          AssetPickerField(
            picker: _options.employees,
            search: _employeeSearch,
            label: 'Custodian',
            hint: 'Select an employee',
            isRequired: true,
            selectedId: _custodianId,
            known: saved(record?.custodianId, record?.custodian),
            onChanged: (id) => setState(() => _custodianId = id),
          ),
          AssetPickerField(
            picker: _options.projects,
            search: _projectSearch,
            label: 'Project',
            hint: 'No project',
            selectedId: _projectId,
            known: saved(record?.projectId, record?.project),
            onChanged: (id) => setState(() => _projectId = id),
          ),
          for (final key in assetFieldsAsked(_schema))
            KeyedSubtree(key: ValueKey(key), child: _field(key)),
        ],
      );
    },
  );
}

/// Moves an asset to one of the statuses it may go to.
class AssetStatusModal extends StatefulWidget {
  /// Status keys to their names.
  final Map<String, String> choices;
  final Future<bool> Function(String status) onSave;

  const AssetStatusModal({
    super.key,
    required this.choices,
    required this.onSave,
  });

  @override
  State<AssetStatusModal> createState() => _AssetStatusModalState();
}

class _AssetStatusModalState extends State<AssetStatusModal> {
  String? _status;

  @override
  Widget build(BuildContext context) => AssetFormSheet(
    icon: Icons.published_with_changes_rounded,
    title: 'Change Status',
    submitLabel: 'Change Status',
    onSubmit: () async {
      final status = _status;
      if (status == null) return _refuse('Select the new status');
      return widget.onSave(status);
    },
    children: [
      EntityFilterDropdown<MapEntry<String, String>>(
        label: 'New Status',
        isRequired: true,
        defaultValue: 'Select a status',
        items: widget.choices.entries.toList(growable: false),
        displayText: (e) => e.value,
        idOf: (e) => e.key,
        selectedId: _status,
        filterLocally: true,
        onChanged: (v) => setState(() => _status = v as String?),
      ),
    ],
  );
}
