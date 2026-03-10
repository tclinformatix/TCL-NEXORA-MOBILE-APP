import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nexora/models/accounting_journal_type_models.dart';
import 'package:nexora/models/currency_model.dart';
import 'package:nexora/providers/accounting/accounting_journal_type_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/string_transformations.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/accounting_config_company_model.dart';
import '../../widgets/forms/text_form_field.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';

enum JournalTypeFormMode { create, edit, view }

class JournalTypeFormModal extends StatefulWidget {
  final JournalTypeFormMode mode;
  final JournalModel? initialJournal;

  const JournalTypeFormModal({
    super.key,
    required this.mode,
    this.initialJournal,
  });

  @override
  State<JournalTypeFormModal> createState() => _JournalTypeFormModalState();
}

class _JournalTypeFormModalState extends State<JournalTypeFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _journalNameController = TextEditingController();
  final TextEditingController _journalCodeController = TextEditingController();
  final TextEditingController _sequencePrefixController = TextEditingController();

  AccountingConfigCompanyModel? _selectedCompany;
  String? _selectedJournalType = 'General';
  CurrencyModel? _selectedCurrency;

  final List<_AdditionalFieldRow> _additionalFields = [];

  bool get _isView => widget.mode == JournalTypeFormMode.view;

  @override
  void initState() {
    super.initState();

    final initial = widget.initialJournal;
    _journalNameController.text = initial?.name ?? '';
    _journalCodeController.text = initial?.code ?? '';
    _sequencePrefixController.text = initial?.sequencePrefix ?? '';

    if (widget.mode != JournalTypeFormMode.create) {
      _selectedJournalType = (initial?.category ?? '').isNotEmpty ? initial?.category : null;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      final provider = context.read<AccountingJournalTypeProvider>();

      if (widget.mode == JournalTypeFormMode.edit) {
        final companyUuid = widget.initialJournal?.companyUuid;
        if (companyUuid != null && companyUuid.isNotEmpty) {
          try {
            await provider.fetchUtilsForCompany(companyUuid: companyUuid);
          } catch (_) {}
        }
      }

      _hydrateInitialSelections(provider);
    });
  }

  void _hydrateInitialSelections(AccountingJournalTypeProvider provider) {

    if (widget.mode != JournalTypeFormMode.create) {
      final initial = widget.initialJournal;
      if (initial != null) {
        try {
          _selectedCompany = provider.companies.firstWhere((c) => c.id == initial.companyUuid);
        } catch (_) {
          _selectedCompany = null;
        }

        try {
          _selectedCurrency = provider.companyCurrenciesFromUtils.firstWhere((c) => c.id == initial.defaultCurrencyId);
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
    _journalNameController.dispose();
    _journalCodeController.dispose();
    _sequencePrefixController.dispose();
    for (final row in _additionalFields) {
      row.dispose();
    }
    super.dispose();
  }

  String _title() {
    return switch (widget.mode) {
      JournalTypeFormMode.create => 'Create Journal',
      JournalTypeFormMode.edit => 'Edit Journal',
      JournalTypeFormMode.view => 'View Journal Details',
    };
  }

  String _submitLabel() {
    return widget.mode == JournalTypeFormMode.create ? 'Save Journal' : 'Save Journal';
  }

  List<String> _journalTypeLabels() {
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
    });

    if (widget.mode == JournalTypeFormMode.create && company?.id != null) {
      try {
        await context.read<AccountingJournalTypeProvider>().fetchUtilsForCompany(companyUuid: company!.id);
      } catch (_) {}
      if (!mounted) return;
      setState(() {});
    }
  }

  bool _validateCompany() {
    if (_selectedCompany == null) {
      return false;
    }
    return true;
  }

  bool _validateJournalType() {
    if ((_selectedJournalType ?? '').isEmpty) {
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
    final provider = context.watch<AccountingJournalTypeProvider>();

    final companies = provider.companies;
    final companyLabels = companies.map((e) => e.name).where((e) => e.isNotEmpty).toList()..sort();

    final currencies = provider.companyCurrenciesFromUtils;
    final currencyLabels = _currencyLabels(currencies);

    final initialCompanyLabel = widget.mode == JournalTypeFormMode.create
        ? 'Select Company'
        : (_selectedCompany?.name ?? widget.initialJournal?.companyName ?? '');

    final selectedCompanyLabel = widget.mode == JournalTypeFormMode.create ? _selectedCompany?.name : null;

    final initialTypeLabel = widget.mode == JournalTypeFormMode.create
        ? 'General'
        : ((_selectedJournalType ?? '').isNotEmpty ? _selectedJournalType!.capitalize() : '');

    final selectedTypeLabel = widget.mode == JournalTypeFormMode.create ? _selectedJournalType : null;

    final currencyDefaultValue = _selectedCompany == null ? 'Select company first' : 'Select currency';
    final currencySelectedLabel = _selectedCurrency != null ? '${_selectedCurrency!.code} - ${_selectedCurrency!.name}' : null;

    final companyError = !_isView && !_validateCompany();
    final typeError = !_isView && !_validateJournalType();
    final currencyError = !_isView && !_validateCurrency();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: widget.mode == JournalTypeFormMode.edit
                    ? Icons.edit_outlined
                    : widget.mode == JournalTypeFormMode.view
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
                    SearchFilterDropdown(
                      isDense: false,
                      enabled: widget.mode == JournalTypeFormMode.create && !_isView,
                      label: 'Company',
                      isRequired: true,
                      icon: Icons.apartment_rounded,
                      defaultValue: initialCompanyLabel,
                      selectedValue: selectedCompanyLabel,
                      values: widget.mode == JournalTypeFormMode.create ? companyLabels : const [],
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

                    textFormField(
                      context: context,
                      isRequired: true,
                      isReadOnly: _isView,
                      label: 'Journal Name',
                      hint: 'e.g., General Journal, Sales Journal',
                      controller: _journalNameController,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'This field is required';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    SearchFilterDropdown(
                      isDense: false,
                      enabled: !_isView,
                      label: 'Journal Type',
                      defaultValue: widget.mode == JournalTypeFormMode.create ? 'General' : initialTypeLabel,
                      selectedValue: selectedTypeLabel,
                      values: widget.mode == JournalTypeFormMode.view ? const [] : _journalTypeLabels(),
                      validator: (value) {
                        return typeError ? 'This field is required' : null;
                      },
                      onChanged: (value) {
                        if (_isView) return;
                        setState(() {
                          _selectedJournalType = value;
                        });
                      },
                    ),

                    const SizedBox(height: 16),

                    SearchFilterDropdown(
                      isDense: false,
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

                    if (widget.mode == JournalTypeFormMode.create) ...[
                      const SizedBox(height: 4),
                      Text(
                        _selectedCompany == null ? 'Select a company to load currencies' : '',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],

                    const SizedBox(height: 16),

                    if (widget.mode != JournalTypeFormMode.create) ...[
                      Row(
                        children: [
                          Expanded(
                            child: textFormField(
                              context: context,
                              isReadOnly: true,
                              label: 'Journal Code',
                              controller: _journalCodeController,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: textFormField(
                              context: context,
                              isReadOnly: true,
                              label: 'Sequence Prefix',
                              controller: _sequencePrefixController,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Journal code and sequence prefix are auto-generated by the system.',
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
                          value: 'Journal code and sequence prefix are auto-generated by the system. Please select a company to enable currency selection.',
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

                          final journal = JournalModel(
                            id: widget.initialJournal?.id,
                            companyUuid: _selectedCompany!.id,
                            companyName: _selectedCompany!.name,
                            code: widget.initialJournal?.code,
                            name: _journalNameController.text.trim(),
                            category: _selectedJournalType!.toUpperCase(),
                            allowManual: widget.initialJournal?.allowManual,
                            sequencePrefix: widget.initialJournal?.sequencePrefix,
                            defaultCurrencyId: _selectedCurrency!.id,
                            defaultCurrencyName: _selectedCurrency!.name,
                            requiredFields: _buildRequiredFields(),
                            requiredFieldsValues: _buildRequiredFieldValues(),
                          );

                          log(journal.toJson().toString(), name: 'JournalTypeFormModal.submit');
                          Navigator.pop(context, journal);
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
          textFormField(
            autoValidateMode: AutovalidateMode.onUnfocus,
            context: context,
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
                child: SearchFilterDropdown(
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
                child: textFormField(
                  context: context,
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
                          ? [FilteringTextInputFormatter.digitsOnly] 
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
