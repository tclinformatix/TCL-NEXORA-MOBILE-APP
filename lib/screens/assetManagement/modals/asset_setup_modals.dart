import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/assetManagement/asset_setup_models.dart';
import '../../../providers/assetManagementProviders/asset_class_list_provider.dart';
import '../../../providers/assetManagementProviders/asset_signatory_provider.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../models/common/erp_utils_models.dart';
import '../../../models/assetManagement/asset_choices.dart';

bool _refuse(String problem) {
  CustomToast.showToast(problem, type: ToastType.warning);
  return false;
}

/// A dropdown over one of the server's choice maps.
class _ChoiceField extends StatelessWidget {
  final String label;
  final Map<String, String> choices;
  final String? selected;
  final ValueChanged<String> onChanged;

  const _ChoiceField({
    required this.label,
    required this.choices,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) =>
      EntityFilterDropdown<MapEntry<String, String>>(
        label: label,
        isRequired: true,
        defaultValue: 'Select ${label.toLowerCase()}',
        items: choices.entries.toList(growable: false),
        displayText: (e) => e.value,
        idOf: (e) => e.key,
        selectedId: selected,
        filterLocally: true,
        onChanged: (value) {
          if (value != null) onChanged(value as String);
        },
      );
}

// ── Category ────────────────────────────────────────────────────────────────

/// Creates a category, or edits [record].
class AssetCategoryFormModal extends StatefulWidget {
  final ErpStatic choices;
  final AssetClassDetail? record;
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetCategoryFormModal({
    super.key,
    required this.choices,
    this.record,
    required this.onSave,
  });

  @override
  State<AssetCategoryFormModal> createState() => _AssetCategoryFormModalState();
}

class _AssetCategoryFormModalState extends State<AssetCategoryFormModal> {
  static const _rateMethods = {'REDUCING_BALANCE', 'FIXED_PERCENTAGE'};

  late final _name = TextEditingController(text: widget.record?.name);
  late final _description = TextEditingController(
    text: widget.record?.description,
  );
  late final _life = TextEditingController(
    text: '${widget.record?.usefulLifeMonths ?? 60}',
  );
  late final _residual = TextEditingController(
    text: _plain(widget.record?.residualPercent ?? 0),
  );
  late final _rate = TextEditingController(
    text: widget.record?.rate == null ? '' : _plain(widget.record!.rate!),
  );
  late bool _depreciable = widget.record?.isDepreciable ?? true;
  late String _method = widget.record?.method ?? 'STRAIGHT_LINE';
  late String _convention = widget.record?.convention ?? 'FULL_MONTH';

  static String _plain(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';

  bool get _needsRate => _rateMethods.contains(_method);

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _life.dispose();
    _residual.dispose();
    _rate.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final name = _name.text.trim();
    final life = int.tryParse(_life.text);
    final residual = double.tryParse(_residual.text);
    final rate = double.tryParse(_rate.text);
    if (name.isEmpty) return _refuse('Enter a name');
    if (life == null || life < 1) {
      return _refuse('Enter a useful life of at least one month');
    }
    if (residual == null || residual < 0 || residual > 100) {
      return _refuse('Enter a residual percentage from 0 to 100');
    }
    if (_needsRate && (rate == null || rate <= 0)) {
      return _refuse('This method needs a depreciation rate');
    }
    return widget.onSave({
      'name': name,
      'description': _description.text.trim(),
      'default_is_depreciable': _depreciable,
      'default_depreciation_method': _method,
      'default_useful_life_months': life,
      'default_residual_percent': residual,
      'default_depreciation_rate': _needsRate ? rate : null,
      'default_convention': _convention,
    });
  }

  Widget _number(String label, TextEditingController controller) =>
      CustomTextFormField(
        label: label,
        controller: controller,
        isRequired: true,
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        maxLines: 1,
      );

  @override
  Widget build(BuildContext context) {
    final editing = widget.record != null;
    return ErpFormSheet(
      icon: editing ? Icons.edit_rounded : Icons.add_box_outlined,
      title: editing ? 'Edit Asset Category' : 'New Asset Category',
      submitLabel: editing ? 'Save Changes' : 'Create Category',
      onSubmit: _submit,
      children: [
        CustomTextFormField(
          label: 'Name',
          controller: _name,
          isRequired: true,
          maxLines: 1,
        ),
        CustomTextFormField(
          label: 'Description',
          controller: _description,
          minLines: 2,
          maxLines: 4,
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Assets are depreciable'),
          value: _depreciable,
          onChanged: (v) => setState(() => _depreciable = v),
        ),
        _ChoiceField(
          label: 'Depreciation Method',
          choices: widget.choices.depreciationMethods,
          selected: _method,
          onChanged: (v) => setState(() => _method = v),
        ),
        _number('Useful Life (months)', _life),
        _number('Residual Value (%)', _residual),
        if (_needsRate) _number('Annual Depreciation Rate (%)', _rate),
        _ChoiceField(
          label: 'Depreciation Convention',
          choices: widget.choices.conventions,
          selected: _convention,
          onChanged: (v) => setState(() => _convention = v),
        ),
      ],
    );
  }
}

// ── Sub category ────────────────────────────────────────────────────────────

/// Creates a sub category, or renames [record]. A sub category cannot move to
/// another category, so only a new one has a category: picked from
/// [categories], or [categoryId] when it is made from that category's page.
class AssetSubCategoryFormModal extends StatefulWidget {
  final AssetClassDetail? record;

  final AssetClassListProvider? categories;
  final String? categoryId;

  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const AssetSubCategoryFormModal({
    super.key,
    this.record,
    this.categories,
    this.categoryId,
    required this.onSave,
  }) : assert(record != null || categories != null || categoryId != null);

  @override
  State<AssetSubCategoryFormModal> createState() =>
      _AssetSubCategoryFormModalState();
}

class _AssetSubCategoryFormModalState extends State<AssetSubCategoryFormModal> {
  late final _name = TextEditingController(text: widget.record?.name);
  late final _description = TextEditingController(
    text: widget.record?.description,
  );
  late final _categorySearch = DebouncedSearchController(
    (query) => widget.categories?.searchCategories(query),
  );
  late String? _categoryId = widget.categoryId ?? widget.categories?.categoryId;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _categorySearch.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final name = _name.text.trim();
    if (widget.record == null && _categoryId == null) {
      return _refuse('Select a category');
    }
    if (name.isEmpty) return _refuse('Enter a name');
    return widget.onSave({
      if (widget.record == null) 'category': _categoryId,
      'name': name,
      'description': _description.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.record != null;
    final categories = widget.categories;
    return ErpFormSheet(
      icon: editing ? Icons.edit_rounded : Icons.add_box_outlined,
      title: editing ? 'Edit Asset Sub Category' : 'New Asset Sub Category',
      submitLabel: editing ? 'Save Changes' : 'Create Sub Category',
      onSubmit: _submit,
      children: [
        if (!editing && categories != null)
          ListenableBuilder(
            listenable: categories,
            builder: (context, _) => EntityFilterDropdown<ErpOption>(
              label: 'Category',
              isRequired: true,
              defaultValue: 'Select a category',
              items: categories.categoryOptions.items,
              displayText: (o) => o.label,
              idOf: (o) => o.id,
              selectedId: _categoryId,
              searchController: _categorySearch,
              searchHint: 'Search categories',
              hasMore: categories.categoryOptions.hasMore,
              isLoadingMore: categories.categoryOptions.isLoadingMore,
              onLoadMore: categories.loadMoreCategories,
              onChanged: (id) => setState(() => _categoryId = id as String?),
            ),
          ),
        CustomTextFormField(
          label: 'Name',
          controller: _name,
          isRequired: true,
          maxLines: 1,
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
}

// ── Field rule ──────────────────────────────────────────────────────────────

/// Adds a rule for one of [fields], or changes how strict [rule] is.
class AssetFieldRuleModal extends StatefulWidget {
  final AssetFieldRule? rule;

  /// The fields without a rule, by key.
  final Map<String, String> fields;
  final Map<String, String> levels;
  final Future<bool> Function(String? field, String level) onSave;

  const AssetFieldRuleModal({
    super.key,
    this.rule,
    this.fields = const {},
    required this.levels,
    required this.onSave,
  });

  @override
  State<AssetFieldRuleModal> createState() => _AssetFieldRuleModalState();
}

class _AssetFieldRuleModalState extends State<AssetFieldRuleModal> {
  String? _field;
  late String _level = widget.rule?.level ?? 'REQUIRED';

  @override
  Widget build(BuildContext context) {
    final rule = widget.rule;
    return ErpFormSheet(
      icon: Icons.rule_rounded,
      title: rule == null ? 'Add Field Rule' : 'Edit Field Rule',
      submitLabel: rule == null ? 'Add Rule' : 'Save Changes',
      onSubmit: () async {
        if (rule == null && _field == null) return _refuse('Select a field');
        return widget.onSave(_field, _level);
      },
      children: [
        if (rule == null)
          _ChoiceField(
            label: 'Field',
            choices: widget.fields,
            selected: _field,
            onChanged: (v) => setState(() => _field = v),
          )
        else
          Text(rule.field, style: Theme.of(context).textTheme.titleSmall),
        _ChoiceField(
          label: 'Requirement',
          choices: widget.levels,
          selected: _level,
          onChanged: (v) => setState(() => _level = v),
        ),
      ],
    );
  }
}

// ── Approval level ──────────────────────────────────────────────────────────

/// Adds the next level of the chain, or edits [level].
class AssetApprovalLevelModal extends StatefulWidget {
  final AssetSignatoryProvider provider;
  final AssetApprovalLevel? level;

  const AssetApprovalLevelModal({
    super.key,
    required this.provider,
    this.level,
  });

  @override
  State<AssetApprovalLevelModal> createState() =>
      _AssetApprovalLevelModalState();
}

class _AssetApprovalLevelModalState extends State<AssetApprovalLevelModal> {
  late final _name = TextEditingController(text: widget.level?.name);
  late final _search = DebouncedSearchController(
    widget.provider.searchEmployees,
  );
  late List<ErpEmployee> _selected = [...?widget.level?.signatories];

  @override
  void initState() {
    super.initState();
    // A search left over from the last time would narrow the list unasked.
    if (widget.provider.employeeOptions.searchText.isNotEmpty) {
      widget.provider.searchEmployees('');
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty) return _refuse('Enter a name for this level');
    if (_selected.isEmpty) return _refuse('Select at least one signatory');
    final ids = [for (final e in _selected) e.id];
    final level = widget.level;
    return level == null
        ? widget.provider.createLevel(name, ids)
        : widget.provider.updateLevel(level.id, name, ids);
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.level;
    final number = level?.number ?? widget.provider.nextLevelNumber;
    return ErpFormSheet(
      icon: Icons.how_to_reg_outlined,
      title: level == null ? 'Add Level $number' : 'Edit Level $number',
      submitLabel: level == null ? 'Add Level' : 'Save Changes',
      onSubmit: _submit,
      children: [
        CustomTextFormField(
          label: 'Level Name',
          hint: 'For example, Department Head',
          controller: _name,
          isRequired: true,
          maxLines: 1,
        ),
        ListenableBuilder(
          listenable: widget.provider,
          builder: (context, _) {
            final options = widget.provider.employeeOptions;
            return MultiSelectSearchableDropdown<ErpEmployee>(
              label: 'Signatories',
              isRequired: true,
              hint: 'Select employees',
              searchHint: 'Search by name or ID',
              options: options.items,
              selectedItems: _selected,
              idOf: (e) => e.id,
              chipLabel: (e) => e.label,
              searchController: _search,
              hasMore: options.hasMore,
              isLoadingMore: options.isLoadingMore,
              onLoadMore: widget.provider.loadMoreEmployees,
              onChanged: (next) => setState(() => _selected = next),
              optionBuilder: (context, employee, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    employee.label,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (employee.designation != null)
                    Text(
                      employee.designation!,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
