import 'dart:developer';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/input_formatting.dart';

import '../../models/accounting/configuration/accounting_config_model.dart';
import '../../models/accounting/configuration/currency_model.dart';
import '../../widgets/filters/searchable_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';

enum AccountingConfigurationFormMode { create, edit }

class AccountingConfigurationFormModal extends StatefulWidget {
  final AccountingConfigurationFormMode mode;
  final AccountingConfig initialConfig;
  final List<CurrencyModel> currencies;
  final List<List<String>> coaEntityTypes;

  const AccountingConfigurationFormModal({
    super.key,
    required this.mode,
    required this.initialConfig,
    required this.currencies,
    required this.coaEntityTypes,
  });

  @override
  State<AccountingConfigurationFormModal> createState() => _AccountingConfigurationFormModalState();
}

class _AccountingConfigurationFormModalState extends State<AccountingConfigurationFormModal> {

  final GlobalKey<FormState> configurationFormKey = GlobalKey<FormState>();

  bool? isSingleCOA = true;
  String? selectedCodeFormat;
  String? selectedSpacingStrategy;
  bool? allowTransactionsOnHeader;
  bool? enforceParentTypeMatch;
  bool? allowMultiCurrency;
  String? selectedCoaEntityType;

  int? fiscalYearStartMonth;
  int? fiscalYearStartDay;
  String? currencyCode;
  String? industryTemplate;

  late final TextEditingController _syncDepthController;
  late final TextEditingController _maxHierarchyDepthController;
  late final TextEditingController _currencyCodeController;
  late final TextEditingController _industryTemplateController;

  CurrencyModel? _selectedCurrency;

  bool hasChartOfAccountsError = false;
  bool hasCodeGenerationSettingsError = false;

  // final List<List<String>> coaEntityTypes = const [
  //   ["LOCATION", "Location/Branch"],
  //   ["SISTER_CONCERN", "Sister Concern"],
  //   ["PROJECT", "Project"],
  //   ["DEPARTMENT", "Department"],
  //   ["COST_CENTER", "Cost Center"],
  // ];

  // List<List<String>> coaEntityTypes = const [];

  final List<List<String>> codeFormats = const [
    ["HIERARCHICAL", "Hierarchical (1000, 1100, 1110)"],
    ["SEQUENTIAL", "Sequential (1000, 1001, 1002)"],
  ];

  final List<List<String>> spacingStrategies = const [
    ["SMALL", "Small Spacing (10)"],
    ["MEDIUM", "Medium Spacing (100)"],
    ["LARGE", "Large Spacing (1000)"],
    ["INTELLIGENT", "Intelligent (Auto-adjust)"],
  ];

  String? _displayFromValue(List<List<String>> pairs, String? value) {
    if (value == null) return null;
    try {
      return pairs.firstWhere((p) => p.first == value).last;
    } catch (_) {
      return null;
    }
  }

  String? _valueFromDisplay(List<List<String>> pairs, String? display) {
    if (display == null) return null;
    try {
      return pairs.firstWhere((p) => p.last == display).first;
    } catch (_) {
      return null;
    }
  }

  final List<ExpansibleController> _controllers = List.generate(6, (index) => ExpansibleController());

  @override
  void initState() {
    super.initState();
    final initial = widget.initialConfig;

    isSingleCOA = (initial.coaType ?? 'SINGLE') == 'SINGLE';

    selectedCoaEntityType = initial.coaEntityType;

    selectedCodeFormat = initial.codeFormat;
    selectedSpacingStrategy = initial.spacingStrategy;

    allowTransactionsOnHeader = initial.allowTransactionsOnHeader ?? false;
    enforceParentTypeMatch = initial.enforceParentTypeMatch ?? false;
    allowMultiCurrency = initial.enableMultiCurrency ?? false;

    fiscalYearStartMonth = initial.fiscalYearStartMonth ?? 1;
    fiscalYearStartDay = initial.fiscalYearStartDay ?? 1;

    currencyCode = initial.currencyCode;
    industryTemplate = initial.industryTemplate;

    _syncDepthController = TextEditingController(text: (initial.syncDepth ?? 0).toString());
    _maxHierarchyDepthController = TextEditingController(text: (initial.maxHierarchyDepth ?? 5).toString());
    _currencyCodeController = TextEditingController(text: (initial.currencyCode ?? '').toString());
    _industryTemplateController = TextEditingController(text: (initial.industryTemplate ?? '').toString());

    // Initialize selected currency by matching existing currency code if available
    if (initial.currencyCode != null) {
      _selectedCurrency = widget.currencies.where((c) => c.code == initial.currencyCode).firstOrNull;
    }
  }

  @override
  void dispose() {
    _syncDepthController.dispose();
    _maxHierarchyDepthController.dispose();
    _currencyCodeController.dispose();
    _industryTemplateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.mode == AccountingConfigurationFormMode.create ? 'Create Configuration' : 'Edit Configuration';
    final submitLabel = widget.mode == AccountingConfigurationFormMode.create ? 'Create Configuration' : 'Update Configuration';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: configurationFormKey,
          child: CustomScrollView(
              slivers: [
                ModalHeaderSliverAppBar(
                    icon: Icons.edit_outlined,
                    title: title,
                    onClose: () {
                      Navigator.pop(context);
                    }
                ),
          
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverList.list(
                    children: [
                      _customExpansionTile(
                        hasError: hasChartOfAccountsError,
                        index: 0,
                        icon: Icons.account_balance_outlined,
                        title: "Chart of Accounts Setup",
                        child: _chartOfAccountsSetup(),
                      ),
          
                      _customExpansionTile(
                        hasError: hasCodeGenerationSettingsError,
                        index: 1,
                        icon: Icons.code_rounded,
                        title: "Code Generation Settings",
                        child: _codeGenerationSettings(),
                      ),
          
                      _customExpansionTile(
                        index: 2,
                        icon: Icons.library_books_outlined,
                        title: "Account Settings",
                        child: _accountSettings(),
                      ),
          
                      _customExpansionTile(
                        index: 3,
                        icon: Icons.calendar_month_outlined,
                        title: "Fiscal Year Settings",
                        child: _fiscalYearSettings(),
                      ),
          
                      _customExpansionTile(
                        index: 4,
                        icon: Icons.monetization_on_outlined,
                        title: "Currency Settings",
                        child: _currencySettings(),
                      ),
          
                      _customExpansionTile(
                        index: 5,
                        icon: Icons.groups_2_outlined,
                        title: "Industry Template",
                        child: _industryTemplate(),
                      ),
          
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
      
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          if (configurationFormKey.currentState != null) {
                            final ok = configurationFormKey.currentState!.validate();
                            if (!ok) return;
                          }
      
                          final coaType = (isSingleCOA ?? true) ? 'SINGLE' : 'MULTIPLE';
      
                          final int? syncDepth = int.tryParse(_syncDepthController.text.trim());
                          final int? maxDepth = int.tryParse(_maxHierarchyDepthController.text.trim());
      
                          final config = AccountingConfig(
                            primaryKey: widget.initialConfig.primaryKey,
                            companyUuid: widget.initialConfig.companyUuid,
                            companyName: widget.initialConfig.companyName,
                            codeFormat: selectedCodeFormat ?? widget.initialConfig.codeFormat,
                            spacingStrategy: selectedSpacingStrategy ?? widget.initialConfig.spacingStrategy,
                            getSpacingStrategyDisplay: null,
                            maxHierarchyDepth: maxDepth ?? widget.initialConfig.maxHierarchyDepth,
                            allowTransactionsOnHeader: allowTransactionsOnHeader ?? widget.initialConfig.allowTransactionsOnHeader,
                            coaType: coaType,
                            syncDepth: coaType == 'MULTIPLE' ? (syncDepth ?? widget.initialConfig.syncDepth) : 0,
                            coaEntityType: coaType == 'MULTIPLE' ? (selectedCoaEntityType ?? widget.initialConfig.coaEntityType) : null,
                            coaEntityTypeDisplay: null,
                            enforceParentTypeMatch: enforceParentTypeMatch ?? widget.initialConfig.enforceParentTypeMatch,
                            fiscalYearStartMonth: fiscalYearStartMonth ?? widget.initialConfig.fiscalYearStartMonth,
                            fiscalYearStartDay: fiscalYearStartDay ?? widget.initialConfig.fiscalYearStartDay,
                            currency: _selectedCurrency?.id,
                            currencyCode: _selectedCurrency?.code,
                            enableMultiCurrency: allowMultiCurrency ?? widget.initialConfig.enableMultiCurrency,
                            industryTemplate: _industryTemplateController.text,
                            createdAt: widget.initialConfig.createdAt,
                            updatedAt: widget.initialConfig.updatedAt,
                          );
      
                          log(config.toJson().toString(), name: 'AccountingConfigurationFormModal.submit');
      
                          Navigator.pop(context, config);
                        },
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: Text(submitLabel),
                      ),
                    ],
                  ),
                )
          
              ]
          ),
        ),
      ),
    );
  }

  Widget _customExpansionTile({
    bool hasError = false,
    required int index,
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return ExpansionTile(
      controller: _controllers[index],
      // Collapsed sections keep their fields, so the form still validates them
      // and the section title turns red when one is wrong.
      maintainState: true,
      onExpansionChanged: (expanded) {
        if (expanded) {
          for (var i = 0; i < _controllers.length; i++) {
            if (i != index) {
              _controllers[i].collapse();
            }
          }
        }
      },
      leading: Icon(icon),
      title: Text(title, style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: hasError ? AppTheme.dangerColor : Theme.of(context).expansionTileTheme.textColor
      ),),
      shape: LinearBorder.none,
      splashColor: Colors.transparent,
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
              color: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12))
          ),
          // The tiles inside paint their ink on this, above the tinted box.
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ],
    );
  }

  Widget _chartOfAccountsSetup() {
    return RadioGroup(
      onChanged: (value) {
        if (!mounted) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          setState(() {
            isSingleCOA = value;
            if(isSingleCOA == true) {
              selectedCoaEntityType = null;
              _syncDepthController.text = 0.toString();
              hasChartOfAccountsError = false;
            }
          });
        });
      },
      groupValue: isSingleCOA,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("COA Type"),
          const RadioListTile<bool>(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: true,
            title: Text("Single COA"),
          ),
          const RadioListTile<bool>(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: false,
            title: Text("Multiple COA"),
          ),
          if (isSingleCOA == false)...[
            const SizedBox(height: 12),
            SearchableDropdown(
              autoValidateMode: AutovalidateMode.onUnfocus,
              isDense: false,
              label: "Entity Type",
              defaultValue: "Select Entity Type",
              selectedValue: _displayFromValue(widget.coaEntityTypes, selectedCoaEntityType),
              values: widget.coaEntityTypes.map((e) => e[1]).toList(),
              onChanged: (value) {
                if (!mounted) return;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  setState(() {
                    selectedCoaEntityType = _valueFromDisplay(widget.coaEntityTypes, value);
                  });
                });
              },
              validator: (value) {
                if (value == null || value.isEmpty || value == "Select Entity Type") {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    setState(() { hasChartOfAccountsError = true; });
                  });
                  return "Entity type is required for Multiple COA";
                }
                if (hasChartOfAccountsError) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    setState(() { hasChartOfAccountsError = false; });
                  });
                }
                return null;
              }
            ),
            const SizedBox(height: 12),
            CustomTextFormField(
              autoValidateMode: AutovalidateMode.onUnfocus,
              textInputType: TextInputType.number,
              label: "Sync Depth",
              controller: _syncDepthController,
              inputFormatters: [InputFormatting.digitsOnly],
              validator: (value) {
                if (value == null || value.isEmpty) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    setState(() { hasChartOfAccountsError = true; });
                  });

                  return "This field is required";
                }
                if (int.parse(value) < 0 || int.parse(value) > 10) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    setState(() { hasChartOfAccountsError = true; });
                  });
                  return 'Sync depth must be between 0 and 10';
                }
                if (hasChartOfAccountsError) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    setState(() { hasChartOfAccountsError = false; });
                  });
                }
                return null;
              }
            ),
            const SizedBox(height: 4),
            Text(
              'Hierarchy depth to sync with mother COA (0 = no sync)',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ],
      ),
    );
  }

  Widget _codeGenerationSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchableDropdown(
          isDense: false,
          label: "Code Format",
          defaultValue: "Hierarchical (1000, 1100, 1110)",
          selectedValue: _displayFromValue(codeFormats, selectedCodeFormat),
          onChanged: (value) {
            if (!mounted) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              setState(() {
                selectedCodeFormat = _valueFromDisplay(codeFormats, value);
              });
            });
          },
          values: codeFormats.map((e) => e[1]).toList(),
        ),
        const SizedBox(height: 12),
        SearchableDropdown(
          isDense: false,
          label: "Spacing Strategy",
          defaultValue: "Large Spacing (1000)",
          selectedValue: _displayFromValue(spacingStrategies, selectedSpacingStrategy),
          onChanged: (value) {
            if (!mounted) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              setState(() {
                selectedSpacingStrategy = _valueFromDisplay(spacingStrategies, value);
              });
            });
          },
          values: spacingStrategies.map((e) => e[1]).toList(),
        ),
        const SizedBox(height: 12),
        CustomTextFormField(
            autoValidateMode: AutovalidateMode.onUnfocus,
            textInputType: TextInputType.number,
            label: "Max Hierarchy Depth",
            controller: _maxHierarchyDepthController,
            inputFormatters: [InputFormatting.digitsOnly],
            validator: (value) {
              if (value == null || value.isEmpty) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  setState(() { hasCodeGenerationSettingsError = true; });
                });
                return "This field is required";
              }

              if (int.tryParse(value) == null) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  setState(() { hasCodeGenerationSettingsError = true; });
                });
                return "Invalid number";
              }

              if (int.parse(value) < 2 || int.parse(value) > 10) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  setState(() { hasCodeGenerationSettingsError = true; });
                });
                return "Max hierarchy depth must be between 2 and 10";
              } else {
                if(hasCodeGenerationSettingsError) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    setState(() { hasCodeGenerationSettingsError = false; });
                  });
                }
                return null;
              }
            }
        ),
        const SizedBox(height: 4),
        Text(
          "Maximum allowed hierarchy depth (2-10)",
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
    );
  }

  Widget _accountSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: allowTransactionsOnHeader ?? false,
          onChanged: (value) {
            if (!mounted) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              setState(() {
                allowTransactionsOnHeader = value;
              });
            });
          },
          title: const Text("Allow Transactions on Header Accounts"),
          subtitle: const Text("Allow direct transactions on header (parent) accounts"),
        ),
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: enforceParentTypeMatch ?? false,
          onChanged: (value) {
            if (!mounted) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              setState(() {
                enforceParentTypeMatch = value;
              });
            });
          },
          title: const Text("Enforce Parent Type Match"),
          subtitle: const Text("Child accounts must have same type as parent"),
        ),
      ],
    );
  }

  Widget _fiscalYearSettings() {
    List<String> months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchableDropdown(
            isDense: false,
            label: "Fiscal Year Start Month",
            defaultValue: "January",
            selectedValue: (fiscalYearStartMonth != null && fiscalYearStartMonth! >= 1 && fiscalYearStartMonth! <= 12)
              ? months[fiscalYearStartMonth! - 1]
              : null,
            values: months,
            onChanged: (value) {
              if (!mounted) return;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                setState(() {
                  final i = months.indexOf(value ?? '');
                  fiscalYearStartMonth = i < 0 ? 1 : (i + 1);
                });
              });
            }
        ),
        const SizedBox(height: 8),
        SearchableDropdown(
            isDense: false,
            label: "Fiscal Year Start Day",
            defaultValue: "1",
            selectedValue: fiscalYearStartDay?.toString(),
            values: List.generate(31, (index) => (index + 1).toString()),
            onChanged: (value) {
              if (!mounted) return;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                setState(() {
                  fiscalYearStartDay = int.tryParse(value ?? '') ?? 1;
                });
              });
            }
        ),
      ],
    );
  }

  Widget _currencySettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchableDropdown(
          isDense: false,
          values: widget.currencies.map((c) => '${c.code} - ${c.name}').toList(),
          defaultValue: 'Select Currency',
          selectedValue: _selectedCurrency != null ? '${_selectedCurrency!.code} - ${_selectedCurrency!.name}' : null,
          label: 'Base Currency',
          onChanged: (value) {
            if (value != null) {
              final selected = widget.currencies.firstWhere((c) => '${c.code} - ${c.name}' == value);
              setState(() {
                _selectedCurrency = selected;
              });
            }
            else {
              setState(() {
                _selectedCurrency = null;
              });
            }
          },
        ),

        const SizedBox(height: 12),

        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: allowMultiCurrency ?? false,
          onChanged: (value) {
            if (!mounted) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              setState(() {
                allowMultiCurrency = value;
              });
            });
          },
          title: const Text("Enable Multi-Currency Support"),
          subtitle: const Text("Allow transactions in multiple currencies"),
        ),
      ],
    );
  }

  Widget _industryTemplate() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextFormField(
          textInputType: TextInputType.text,
          label: "Industry Template (Optional)",
          hint: "e.g., Construction, Retail, Manufacturing",
          controller: _industryTemplateController,
        ),
        const SizedBox(height: 4),
        Text(
          "Industry template used for initial COA setup",
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
    );
  }
}