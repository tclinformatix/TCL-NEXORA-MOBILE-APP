import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/inventoryManagement/uom_conversion_models.dart';
import '../../../providers/inventoryManagementProviders/uom_conversion_options.dart';
import '../../../utils/formula_evaluator.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/uom_formula_editor.dart';

/// Makes a new conversion rule, or changes how [record] converts. The units of
/// a rule cannot be changed once it is made.
class UomConversionFormModal extends StatefulWidget {
  final UomConversion? record;
  final UomConversionChoices choices;

  /// The unit pickers of a new rule. The sheet loads and disposes them.
  final UomConversionOptions? options;

  /// The list's filters, which a new rule starts from.
  final UomOption? initialFrom;
  final UomOption? initialTo;

  /// Whether the server took it. [from] and [to] are null when editing.
  final Future<bool> Function(
    UomConversionDraft draft,
    UomOption? from,
    UomOption? to,
  )
  onSave;

  const UomConversionFormModal({
    super.key,
    this.record,
    required this.choices,
    this.options,
    this.initialFrom,
    this.initialTo,
    required this.onSave,
  }) : assert(record != null || options != null);

  @override
  State<UomConversionFormModal> createState() => _UomConversionFormModalState();
}

class _UomConversionFormModalState extends State<UomConversionFormModal> {
  late final UomConversion? _record = widget.record;
  late UomOption? _from = widget.initialFrom;
  late UomOption? _to = widget.initialTo;
  late String _type = _record?.type ?? UomConversionType.factor;
  late bool _active = _record?.isActive ?? true;

  late final _factor = TextEditingController(
    text: _record == null ? '' : uomFactorText(_record.factor),
  )..addListener(() => setState(() {}));
  late final _formula = FormulaTextController(
    widget.choices,
    text: _record?.formula,
  );
  late final _inverse = FormulaTextController(
    widget.choices,
    text: _record?.inverseFormula,
  );
  late final _fromShown = TextEditingController(text: _record?.fromLabel);
  late final _toShown = TextEditingController(text: _record?.toLabel);
  late final _fromSearch = DebouncedSearchController(
    (q) => widget.options!.from.search(q),
  );
  late final _toSearch = DebouncedSearchController(
    (q) => widget.options!.to.search(q),
  );

  bool get _isEditing => _record != null;

  @override
  void initState() {
    super.initState();
    widget.options?.load();
  }

  @override
  void dispose() {
    for (final controller in [
      _factor,
      _formula,
      _inverse,
      _fromShown,
      _toShown,
    ]) {
      controller.dispose();
    }
    _fromSearch.dispose();
    _toSearch.dispose();
    widget.options?.dispose();
    super.dispose();
  }

  String get _fromName => _record?.fromName ?? _from?.name ?? '';
  String get _toName => _record?.toName ?? _to?.name ?? '';
  String get _fromShort =>
      _record?.fromShort ?? _short(_from?.symbol, _from?.name);
  String get _toShort => _record?.toShort ?? _short(_to?.symbol, _to?.name);

  static String _short(String? symbol, String? name) =>
      (symbol == null || symbol.isEmpty) ? name ?? '' : symbol;

  /// What is wrong with the form, or null.
  String? get _problem {
    if (!_isEditing) {
      if (_from == null || _to == null) {
        return 'Please select both From and To UOMs.';
      }
      if (_from!.id == _to!.id) {
        return 'From UOM and To UOM cannot be the same.';
      }
    }
    if (_type == UomConversionType.factor) {
      final factor = double.tryParse(_factor.text);
      return factor == null || factor <= 0
          ? 'Factor must be a valid number greater than 0.'
          : null;
    }
    if (_formula.text.trim().isEmpty || _inverse.text.trim().isEmpty) {
      return 'Formula and Inverse Formula are required.';
    }
    // Only what cannot be read at all: a result that depends on the values
    // is the server's to judge.
    final variables = widget.choices.variables.keys.toSet();
    for (final (text, which) in [
      (_formula.text, 'formula'),
      (_inverse.text, 'inverse formula'),
    ]) {
      try {
        Formula.parse(text, variables: variables);
      } on FormulaException {
        return 'The $which expression has errors.';
      }
    }
    return null;
  }

  Future<bool> _submit() {
    final problem = _problem;
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return Future.value(false);
    }
    return widget.onSave(
      UomConversionDraft(
        type: _type,
        factor: double.tryParse(_factor.text),
        formula: _formula.text,
        inverseFormula: _inverse.text,
        isActive: _active,
      ),
      _isEditing ? null : _from,
      _isEditing ? null : _to,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.options ?? const AlwaysStoppedAnimation<void>(null),
    builder: (context, _) => ErpFormSheet(
      icon: Icons.swap_horiz_rounded,
      title: _isEditing ? 'Edit UOM Conversion' : 'Create UOM Conversion',
      submitLabel: _isEditing ? 'Save Changes' : 'Create Conversion',
      confirmSaveOf: _isEditing ? 'UOM conversion' : null,
      onSubmit: _submit,
      children: [
        ..._units(),
        _typeControl(),
        if (_type == UomConversionType.factor)
          ..._factorFields()
        else
          UomFormulaEditor(
            formula: _formula,
            inverse: _inverse,
            choices: widget.choices,
            fromName: _fromName,
            fromShort: _fromShort,
            toName: _toName,
            toShort: _toShort,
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

  /// One of two ways, so a control that always has one of them picked.
  Widget _typeControl() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text('Conversion Type', style: theme.textTheme.labelLarge),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<String>(
            groupValue: _type,
            children: {
              for (final MapEntry(key: type, value: name)
                  in widget.choices.types.entries)
                type: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    name,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      // The control's own text colour vanishes into the thumb.
                      color: theme.brightness == Brightness.dark
                          ? Colors.white
                          : null,
                    ),
                  ),
                ),
            },
            onValueChanged: (type) {
              if (type != null) setState(() => _type = type);
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _units() {
    if (_isEditing) {
      return [
        CustomTextFormField(
          label: 'From UOM',
          controller: _fromShown,
          enabled: false,
          maxLines: 1,
        ),
        CustomTextFormField(
          label: 'To UOM',
          controller: _toShown,
          enabled: false,
          maxLines: 1,
        ),
      ];
    }
    final options = widget.options!;
    return [
      ErpPickerField(
        picker: options.from,
        search: _fromSearch,
        label: 'From UOM',
        hint: 'Select From UOM',
        icon: Icons.straighten_rounded,
        isRequired: true,
        selectedId: _from?.id,
        known: _from,
        onChanged: (id) => setState(
          () => _from = id == null ? null : options.from.byId(id) ?? _from,
        ),
      ),
      ErpPickerField(
        picker: options.to,
        search: _toSearch,
        label: 'To UOM',
        hint: 'Select To UOM',
        icon: Icons.straighten_rounded,
        isRequired: true,
        selectedId: _to?.id,
        known: _to,
        onChanged: (id) => setState(
          () => _to = id == null ? null : options.to.byId(id) ?? _to,
        ),
      ),
    ];
  }

  List<Widget> _factorFields() {
    final factor = double.tryParse(_factor.text);
    return [
      CustomTextFormField(
        label: 'Factor',
        hint: 'e.g. 1000',
        controller: _factor,
        isRequired: true,
        maxLines: 1,
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          // The server keeps three decimal places.
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
        ],
      ),
      Text(
        factor == null || factor <= 0
            ? 'Multiply a quantity in the source unit by this to get the '
                  'target unit.'
            : '1 ${_fromShort.isEmpty ? 'From UOM' : _fromShort} = '
                  '${uomFactorText(factor)} '
                  '${_toShort.isEmpty ? 'To UOM' : _toShort}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }
}
