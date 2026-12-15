import 'dart:developer';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/providers/accounting/accounting_voucher_type_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/input_formatting.dart';
import 'package:nexora/utils/string_transformations.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/accounting/accounting_voucher_type_models.dart';
import '../../models/accounting/configuration/accounting_config_company_model.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';

enum VoucherTypeFormMode { create, edit, view }

class VoucherTypeFormModal extends StatefulWidget {
  final VoucherTypeFormMode mode;
  final VoucherTypeModel? initialVoucher;

  const VoucherTypeFormModal({
    super.key,
    required this.mode,
    this.initialVoucher,
  });

  @override
  State<VoucherTypeFormModal> createState() => _VoucherTypeFormModalState();
}

class _VoucherTypeFormModalState extends State<VoucherTypeFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  AccountingVoucherUtilsModel? _utils;
  final TextEditingController _voucherNameController = TextEditingController();
  final TextEditingController _voucherCodeController = TextEditingController();
  final TextEditingController _sequencePrefixController = TextEditingController();

  AccountingConfigCompanyModel? _selectedCompany;
  String? _selectedVoucherType = 'General';
  CurrencyModel? _selectedCurrency;

  final List<_AdditionalFieldRow> _additionalFields = [];

  bool get _isView => widget.mode == VoucherTypeFormMode.view;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();

    final initial = widget.initialVoucher;
    _voucherNameController.text = initial?.name ?? '';
    _voucherCodeController.text = initial?.code ?? '';
    _sequencePrefixController.text = initial?.sequencePrefix ?? '';

    if (widget.mode != VoucherTypeFormMode.create) {
      _selectedVoucherType = (initial?.category ?? '').isNotEmpty ? initial?.category : null;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      setState(() {
        _isLoading = true;
      });

      final provider = context.read<AccountingVoucherTypeProvider>();

      if (widget.mode == VoucherTypeFormMode.edit) {
        final companyUuid = widget.initialVoucher?.companyUuid;
        if (companyUuid != null && companyUuid.isNotEmpty) {
          try {
            _utils = await provider.fetchUtilsForActionModal(companyUuid: companyUuid);
          } catch (_) {}
        }
      }
      else if (widget.mode == VoucherTypeFormMode.create) {
        try {
          _utils = await provider.fetchUtilsForActionModal();
          _selectedCompany = _utils?.companies.firstOrNull;

          if (_selectedCompany != null) {
            _utils = await provider.fetchUtilsForActionModal(companyUuid: _selectedCompany!.id);
          }
        } catch (_) {}
      }
      if (!mounted) return;

      _hydrateInitialSelections(provider);

      setState(() {
        _isLoading = false;
      });
    });
  }

  void _hydrateInitialSelections(AccountingVoucherTypeProvider provider) {

    if (widget.mode != VoucherTypeFormMode.create) {
      final initial = widget.initialVoucher;
      if (initial != null) {
        try {
          _selectedCompany = _utils?.companies.firstWhere((c) => c.id == initial.companyUuid);
        } catch (_) {
          _selectedCompany = null;
        }

        try {
          _selectedCurrency = _utils?.companyCurrencies.firstWhere((c) => c.id == initial.defaultCurrencyId);
        } catch (_) {
          _selectedCurrency = null;
        }

        final fields = initial.requiredFields;
        final values = initial.requiredFieldsValues;
        if (fields != null && fields.isNotEmpty) {
          for (final entry in fields.entries) {
            final name = entry.key.toString();
            final type = entry.value.toString();
            final value = values != null ? values[name] : null;
            _additionalFields.add(
              _AdditionalFieldRow(
                fieldName: TextEditingController(text: name),
                fieldType: type,
                fieldValue: TextEditingController(text: value?.toString() ?? ''),
              ),
            );
          }
        }

        if (!mounted) return;
        setState(() {});
      }
    }
  }

  @override
  void dispose() {
    _voucherNameController.dispose();
    _voucherCodeController.dispose();
    _sequencePrefixController.dispose();
    for (final row in _additionalFields) {
      row.dispose();
    }
    super.dispose();
  }

  String _title() {
    return switch (widget.mode) {
      VoucherTypeFormMode.create => 'Create Voucher Type',
      VoucherTypeFormMode.edit => 'Edit Voucher Type',
      VoucherTypeFormMode.view => 'View Voucher Type Details',
    };
  }

  String _submitLabel() {
    return widget.mode == VoucherTypeFormMode.create ? 'Save Voucher Type' : 'Save Voucher Type';
  }

  List<String> _voucherTypeLabels() {
    return const [
      'General',
      'Sales',
      'Purchases',
      'Cash',
      'Bank',
      'Payroll'
    ];
  }

  List<String> _currencyLabels(List<CurrencyModel> currencies) {
    return currencies.map((e) => '${e.code} - ${e.name}').toList(growable: false);
  }

  CurrencyModel? _currencyFromLabel(List<CurrencyModel> currencies, String label) {
    for (final c in currencies) {
      if ('${c.code} - ${c.name}' == label) return c;
    }
    return null;
  }

  Future<void> _onCompanyChanged(AccountingConfigCompanyModel? company) async {
    if (_isView) return;

    setState(() {
      _selectedCompany = company;
      _selectedCurrency = null;
      _isLoading = true;
    });

    if (widget.mode == VoucherTypeFormMode.create) {
      if (company?.id != null) {
        try {
          _utils = await context.read<AccountingVoucherTypeProvider>()
              .fetchUtilsForActionModal(companyUuid: company!.id);
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  bool _validateCompany() {
    if (_selectedCompany == null) {
      return false;
    }
    return true;
  }

  bool _validateVoucherType() {
    if ((_selectedVoucherType ?? '').isEmpty) {
      return false;
    }
    return true;
  }

  bool _validateCurrency() {
    if (_selectedCurrency == null) {
      return false;
    }
    return true;
  }

  Map<String, dynamic> _buildRequiredFields() {
    final map = <String, dynamic>{};
    for (final row in _additionalFields) {
      final name = row.fieldName.text.trim();
      if (name.isEmpty) continue;
      map[name] = row.fieldType;
    }
    return map;
  }

  Map<String, dynamic> _buildRequiredFieldValues() {
    final map = <String, dynamic>{};
    for (final row in _additionalFields) {
      final name = row.fieldName.text.trim();
      if (name.isEmpty) continue;

      final raw = row.fieldValue.text.trim();
      if (raw.isEmpty) continue;

      switch (row.fieldType) {
        case 'int':
          map[name] = int.tryParse(raw);
          break;
        case 'float':
          map[name] = double.tryParse(raw);
          break;
        case 'string':
          map[name] = raw;
          break;
        default:
          map[name] = raw;
      }
    }
    return map;
  }

  void _addAdditionalField() {
    if (_isView) return;
    setState(() {
      _additionalFields.add(
        _AdditionalFieldRow(
          fieldName: TextEditingController(),
          fieldType: 'string', // Default to backend type 'string'
          fieldValue: TextEditingController(),
        ),
      );
    });
  }

  void _removeAdditionalField(int index) {
    if (_isView) return;
    if (index < 0 || index >= _additionalFields.length) return;
    setState(() {
      final row = _additionalFields.removeAt(index);
      row.dispose();
    });
  }

  Widget _additionalFieldsEmptyCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Text(
        'No fields added. Click "Add Field" to define custom data fields.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
        textAlign: TextAlign.center,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AccountingVoucherTypeProvider>();

    final companies = provider.companies;
    final companyLabels = companies.map((e) => e.name).where((e) => e.isNotEmpty).toList()..sort();

    // The currencies of the company chosen here, not of the list screen's.
    final currencies = _utils?.companyCurrencies ?? provider.companyCurrenciesFromUtils;
    final currencyLabels = _currencyLabels(currencies);

    final initialCompanyLabel = widget.mode == VoucherTypeFormMode.create
        ? 'Select Company'
        : (_selectedCompany?.name ?? widget.initialVoucher?.companyName ?? '');

    final selectedCompanyLabel = widget.mode == VoucherTypeFormMode.create ? _selectedCompany?.name : null;

    final initialTypeLabel = widget.mode == VoucherTypeFormMode.create
        ? 'General'
        : ((_selectedVoucherType ?? '').isNotEmpty ? _selectedVoucherType!.capitalize() : '');

    final selectedTypeLabel = widget.mode == VoucherTypeFormMode.create ? _selectedVoucherType : null;

    final currencyDefaultValue = _selectedCompany == null ? 'Select company first' : 'Select currency';
    final currencySelectedLabel = _selectedCurrency != null ? '${_selectedCurrency!.code} - ${_selectedCurrency!.name}' : null;

    final companyError = !_isView && !_validateCompany();
    final typeError = !_isView && !_validateVoucherType();
    final currencyError = !_isView && !_validateCurrency();

    return SafeArea(
      child: Padding(
        padding: EdgeInsetsGeometry.only(
          left: 16, right: 16, top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: widget.mode == VoucherTypeFormMode.edit
                    ? Icons.edit_outlined
                    : widget.mode == VoucherTypeFormMode.view
                        ? Icons.remove_red_eye_outlined
                        : Icons.add_circle_outline,
                title: _title(),
                onClose: () {
                  Navigator.pop(context);
                },
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    SearchableDropdown(
                      isDense: false,
                      enabled: widget.mode == VoucherTypeFormMode.create && !_isView,
                      label: 'Company',
                      isRequired: true,
                      isLoading: _isLoading && _selectedCompany == null,
                      icon: Icons.apartment_rounded,
                      defaultValue: initialCompanyLabel,
                      selectedValue: selectedCompanyLabel,
                      values: widget.mode == VoucherTypeFormMode.create ? companyLabels : const [],
                      validator: (value) {
                        return companyError ? 'This field is required' : null;
                      },
                      onChanged: (value) {
                        if (value == null || value.isEmpty) {
                          _onCompanyChanged(null);
                          return;
                        }
                        final matches = companies.where((c) => c.name == value).toList();
                        _onCompanyChanged(matches.isEmpty ? null : matches.first);
                      },
                    ),

                    const SizedBox(height: 4),
                    Text(
                      'Company cannot be changed after creation',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      isRequired: true,
                      isReadOnly: _isView,
                      label: 'Voucher Type Name',
                      hint: 'e.g., General Voucher, Sales Voucher',
                      controller: _voucherNameController,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'This field is required';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    SearchableDropdown(
                      isDense: false,
                      isRequired: true,
                      enabled: !_isView,
                      label: 'Type',
                      defaultValue: widget.mode == VoucherTypeFormMode.create ? 'General' : initialTypeLabel,
                      selectedValue: selectedTypeLabel,
                      values: widget.mode == VoucherTypeFormMode.view ? const [] : _voucherTypeLabels(),
                      validator: (value) {
                        return typeError ? 'This field is required' : null;
                      },
                      onChanged: (value) {
                        if (_isView) return;
                        setState(() {
                          _selectedVoucherType = value;
                        });
                      },
                    ),

                    const SizedBox(height: 16),

                    SearchableDropdown(
                      isDense: false,
                      isLoading: _isLoading && _selectedCurrency == null,
                      isRequired: true,
                      enabled: !_isView && _selectedCompany != null,
                      label: 'Default Currency',
                      defaultValue: currencyDefaultValue,
                      selectedValue: _selectedCompany != null ? currencySelectedLabel : null,
                      values: _selectedCompany != null ? currencyLabels : const [],
                      validator: (value) {
                        return currencyError ? 'This field is required' : null;
                      },
                      onChanged: (value) {
                        if (_isView) return;
                        if (value == null) {
                          setState(() {
                            _selectedCurrency = null;
                          });
                          return;
                        }
                        setState(() {
                          _selectedCurrency = _currencyFromLabel(currencies, value);
                        });
                      },
                    ),

                    if (widget.mode == VoucherTypeFormMode.create) ...[
                      const SizedBox(height: 4),
                      Text(
                        _selectedCompany == null ? 'Select a company to load currencies' : '',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],

                    const SizedBox(height: 16),

                    if (widget.mode != VoucherTypeFormMode.create) ...[
                      Row(
                        children: [
                          Expanded(
                            child: CustomTextFormField(
                              isReadOnly: true,
                              label: 'Voucher Code',
                              controller: _voucherCodeController,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CustomTextFormField(
                              isReadOnly: true,
                              label: 'Sequence Prefix',
                              controller: _sequencePrefixController,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Voucher code and sequence prefix are auto-generated by the system.',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ] else ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: ShapeDecoration(
                          color: Colors.teal.withAlpha(50),
                          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: TitleValueText(
                          title: 'Note: ',
                          value: 'Voucher code and sequence prefix are auto-generated by the system. Please select a company to enable currency selection.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).brightness == Brightness.dark ? Colors.teal.shade200 : Colors.teal.shade800,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Additional Fields (optional)',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (!_isView) ...[
                          OutlinedButton.icon(
                            onPressed: _addAdditionalField,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Add Field'),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 10),

                    if (_additionalFields.isEmpty)
                      _additionalFieldsEmptyCard()
                    else
                      Column(
                        children: [
                          for (int i = 0; i < _additionalFields.length; i++) ...[
                            _AdditionalFieldEditorRow(
                              key: ValueKey(_additionalFields[i]),
                              readOnly: _isView,
                              row: _additionalFields[i],
                              onRemove: () => _removeAdditionalField(i),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
              if (!_isView) ...[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          final ok = _formKey.currentState?.validate() ?? true;
                          if (!ok) return;

                          final voucher = VoucherTypeModel(
                            id: widget.initialVoucher?.id,
                            companyUuid: _selectedCompany!.id,
                            companyName: _selectedCompany!.name,
                            code: widget.initialVoucher?.code,
                            name: _voucherNameController.text.trim(),
                            category: _selectedVoucherType!.toUpperCase(),
                            allowManual: widget.initialVoucher?.allowManual,
                            sequencePrefix: widget.initialVoucher?.sequencePrefix,
                            defaultCurrencyId: _selectedCurrency!.id,
                            defaultCurrencyName: _selectedCurrency!.name,
                            requiredFields: _buildRequiredFields(),
                            requiredFieldsValues: _buildRequiredFieldValues(),
                          );

                          log(voucher.toJson().toString(), name: 'VoucherTypeFormModal.submit');
                          Navigator.pop(context, voucher);
                        },
                        icon: const Icon(Icons.save_outlined),
                        label: Text(_submitLabel()),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AdditionalFieldRow {
  final TextEditingController fieldName;
  final TextEditingController fieldValue;
  String fieldType;

  _AdditionalFieldRow({
    required this.fieldName,
    required this.fieldType,
    required this.fieldValue,
  });

  void dispose() {
    fieldName.dispose();
    fieldValue.dispose();
  }
}

class _AdditionalFieldEditorRow extends StatefulWidget {
  final bool readOnly;
  final _AdditionalFieldRow row;
  final VoidCallback onRemove;

  const _AdditionalFieldEditorRow({
    super.key,
    required this.readOnly,
    required this.row,
    required this.onRemove,
  });

  @override
  State<_AdditionalFieldEditorRow> createState() => _AdditionalFieldEditorRowState();
}

class _AdditionalFieldEditorRowState extends State<_AdditionalFieldEditorRow> {
  bool get readOnly => widget.readOnly;
  _AdditionalFieldRow get row => widget.row;
  VoidCallback get onRemove => widget.onRemove;

  static const Map<String, String> _backendToUi = {
    'string': 'Text',
    'int': 'Integer Number',
    'float': 'Decimal Number',
  };

  static const Map<String, String> _uiToBackend = {
    'Text': 'string',
    'Integer Number': 'int',
    'Decimal Number': 'float',
  };

  static const Map<String, String> _hints = {
    'string': 'e.g. Value',
    'int': 'e.g. 100',
    'float': 'e.g. 10.5',
  };

  @override
  Widget build(BuildContext context) {
    final currentUiType = _backendToUi[row.fieldType] ?? 'Text';

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      decoration: ShapeDecoration(
        color: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomTextFormField(
            autoValidateMode: AutovalidateMode.onUnfocus,
            isRequired: true,
            isReadOnly: readOnly,
            label: 'Field name',
            hint: 'Field name',
            controller: row.fieldName,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Required';
              }
              return null;
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 1,
                child: SearchableDropdown(
                  enabled: !readOnly,
                  label: 'Type',
                  defaultValue: currentUiType,
                  selectedValue: null,
                  values: _uiToBackend.keys.toList(growable: false),
                  onChanged: (value) {
                    if (readOnly) return;
                    if (value == null) return;
                    
                    if (_uiToBackend.containsKey(value)) {
                      setState(() {
                        row.fieldType = _uiToBackend[value]!;
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: CustomTextFormField(
                  isReadOnly: readOnly,
                  label: 'Value',
                  hint: _hints[row.fieldType] ?? '',
                  controller: row.fieldValue,
                  textInputType: row.fieldType == 'string' 
                      ? TextInputType.text 
                      : const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: row.fieldType == 'string' 
                      ? null 
                      : row.fieldType == 'int' 
                          ? [InputFormatting.digitsOnly]
                          : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!readOnly)
            IconButton(
              onPressed: onRemove,
              tooltip: 'Remove',
              icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.dangerColor),
            ),
        ],
      ),
    );
  }
}
