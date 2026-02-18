import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/filters/search_filter_dropdown.dart';
import '../../widgets/forms/text_form_field.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';

class AccountingConfigurationFormModal extends StatefulWidget {
  const AccountingConfigurationFormModal({super.key});

  @override
  State<AccountingConfigurationFormModal> createState() => _AccountingConfigurationFormModalState();
}

class _AccountingConfigurationFormModalState extends State<AccountingConfigurationFormModal> {

  GlobalKey codeGenerationSettingsFormKey = GlobalKey();

  bool? isSingleCOA = true;
  String? selectedCodeFormat;
  bool? allowTransactionsOnHeader;
  bool? enforceParentTypeMatch;
  bool? allowMultiCurrency;
  String? selectedCoaEntityType;

  List<List<String>> coaEntityTypes = [
    [
      "LOCATION",
      "Location/Branch"
    ],
    [
      "SISTER_CONCERN",
      "Sister Concern"
    ],
    [
      "PROJECT",
      "Project"
    ],
    [
      "DEPARTMENT",
      "Department"
    ],
    [
      "COST_CENTER",
      "Cost Center"
    ]
  ];

  final List<ExpansibleController> _controllers = List.generate(6, (index) => ExpansibleController());

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
      child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
                icon: Icons.edit_outlined,
                title: "Edit Configuration",
                onClose: () {
                  Navigator.pop(context);
                }
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _customExpansionTile(
                    index: 0,
                    icon: Icons.account_balance_outlined,
                    title: "Chart of Accounts Setup",
                    child: _chartOfAccountsSetup(),
                  ),

                  _customExpansionTile(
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

                  ElevatedButton.icon(
                    onPressed: () {

                    },
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: const Text("Update Configuration"),
                  ),
                ],
              ),
            ),
          ]
      ),
    );
  }


  Widget _customExpansionTile({
    required int index,
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return ExpansionTile(
      controller: _controllers[index],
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
          color: Theme.of(context).expansionTileTheme.textColor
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
          child: child,
        ),
      ],
    );
  }

  Widget _chartOfAccountsSetup() {
    final syncDepthController = TextEditingController();
    return RadioGroup(
      onChanged: (value) {
        if (!mounted) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          setState(() {
            isSingleCOA = value;
          });
        });
      },
      groupValue: isSingleCOA,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("COA Type"),
          RadioListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: true,
            title: Text("Single COA"),
          ),
          RadioListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: false,
            title: Text("Multiple COA"),
          ),
          if(isSingleCOA == false)...[
            SizedBox(height: 12),
            SearchFilterDropdown(
              isDense: false,
              label: "Entity Type",
              defaultValue: "Select Entity Type",
              values: coaEntityTypes.map((e) => e[1]).toList(),
              onChanged: (value) {
                if (!mounted) return;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  setState(() {
                    selectedCoaEntityType = value;
                  });
                });
              },
            ),
            SizedBox(height: 12),
            textFormField(
              context: context,
              textInputType: TextInputType.number,
              label: "Sync Depth",
              controller: syncDepthController,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly]
            ),
            SizedBox(height: 4),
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

    final maxHierarchyDepthController = TextEditingController();
    return Form(
      key: codeGenerationSettingsFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SearchFilterDropdown(
            isDense: false,
            label: "Code Format",
            defaultValue: "Hierarchical (1000, 1100, 1110)",
            onChanged: (value) {
              if (!mounted) return;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                setState(() {
                  selectedCodeFormat = value;
                });
              });
            },
            values: const [
              "Hierarchical (1000, 1100, 1110)",
              "Sequential (1000, 1001, 1002)",
            ],
          ),
          const SizedBox(height: 12),
          SearchFilterDropdown(
            isDense: false,
            label: "Spacing Strategy",
            defaultValue: "Large Spacing (1000)",
            onChanged: (value) {
              if (!mounted) return;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                setState(() {
                  selectedCodeFormat = value;
                });
              });
            },
            values: const [
              "Small Spacing (10)",
              "Medium Spacing (100)",
              "Large Spacing (1000)",
              "Intelligent (Auto-adjust)"
            ],
          ),
          const SizedBox(height: 12),
          textFormField(
              context: context,
              textInputType: TextInputType.number,
              label: "Max Hierarchy Depth",
              controller: maxHierarchyDepthController,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (value) {
                if (value == null || value.isEmpty) return "This field is required";

                if (int.tryParse(value) == null) return "Invalid number";

                if (int.parse(value) < 2 || int.parse(value) > 10) {
                  return "Must be between 2 and 10";
                } else {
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
      ),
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
        SearchFilterDropdown(
            isDense: false,
            label: "Fiscal Year Start Month",
            defaultValue: "January",
            values: months,
            onChanged: (value) {

            }
        ),
        const SizedBox(height: 8),
        SearchFilterDropdown(
            isDense: false,
            label: "Fiscal Year Start Day",
            defaultValue: "January",
            values: List.generate(31, (index) => (index + 1).toString()),
            onChanged: (value) {

            }
        ),
      ],
    );
  }

  Widget _currencySettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchFilterDropdown(
            isDense: false,
            label: "Base Currency",
            defaultValue: "Select Currency",
            values: [],
            onChanged: (value) {

            }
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
    final industryTemplateController = TextEditingController();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        textFormField(
          context: context,
          textInputType: TextInputType.number,
          label: "Industry Template (Optional)",
          hint: "e.g., Construction, Retail, Manufacturing",
          controller: industryTemplateController,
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