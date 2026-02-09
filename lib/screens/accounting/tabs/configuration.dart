import 'package:flutter/material.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/form_validators.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';

import '../../../widgets/general/modal_header_sliver_app_bar.dart';

class Configuration extends StatelessWidget {
  const Configuration({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: "delete-hero",
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
            onPressed: () => showDialog(
              context: context,
              builder: (context) => DeleteSettingsDialog(
                companyName: "Company Name",
                onDelete: () {},
              ),
            ),
            backgroundColor: AppTheme.dangerColor,
            foregroundColor: Colors.white,
            child: const Icon(Icons.delete_rounded),
          ),
          const SizedBox(height: 12),
          FloatingActionButton(
            heroTag: "edit-hero",
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
            onPressed: () => showModalBottomSheet(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (context) => const EditConfigurationModal(),
            ),
            child: const Icon(Icons.edit),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverList(
            delegate: SliverChildListDelegate([
              const SizedBox(height: 8,),
      
              ConfigDisplayCard(
                title: "Account Settings",
                icon: Icons.settings,
                headerBackgroundColor: Colors.orange.shade100,
                headerForegroundColor: Colors.orange.shade800,
                children: [
                  const Text("Allow Transactions on header"),
                  const Text("Enforce Parent Type Match"),
                ],
              )
            ]),
          )
        ],
      ),
    );
  }
}

class ConfigDisplayCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Color headerBackgroundColor;
  final Color headerForegroundColor;

  const ConfigDisplayCard({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    required this.headerBackgroundColor,
    required this.headerForegroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: ShapeDecoration(
              color: headerBackgroundColor,
              shape: const RoundedSuperellipseBorder(
                borderRadius: BorderRadiusDirectional.vertical(top: Radius.circular(16))
              )
            ),
            width: double.infinity,

            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, size: 16, color: headerForegroundColor),
                const SizedBox(width: 6),
                Text(title, style: TextStyle(color: headerForegroundColor)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children.map((child) {
                return Padding(
                  padding: const EdgeInsetsGeometry.only(bottom: 8),
                  child: child,
                );
              }).toList(),
            ),
          )
        ],
      ),
    );
  }
}

class DeleteSettingsDialog extends StatelessWidget {
  final String? companyName;
  final Function()? onDelete;

  const DeleteSettingsDialog({super.key, required this.companyName, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(Icons.warning_amber_rounded, size: 48),
      iconColor: AppTheme.dangerColor,
      titlePadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.all(16),
      title: Text(
        "Delete Accounting Configuration",
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: AppTheme.dangerColor,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "Are you sure you want to delete this accounting configuration?"
                "This action will remove all accounting settings for this company.",
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
            ),
            padding: const EdgeInsets.all(16),
            child: Text(companyName ?? "Company Name"),
          ),
          const SizedBox(height: 16),
          Text(
            "This action can not be undone.",
            style: Theme.of(context).textTheme.labelLarge,
          )
        ],
      ),
      actions: [
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text("Cancel"),
        ),
        ElevatedButton.icon(
          onPressed: onDelete,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.dangerColor,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.delete_rounded),
          label: const Text("Delete"),
        )
      ],
    );
  }
}

class EditConfigurationModal extends StatefulWidget {
  const EditConfigurationModal({super.key});

  @override
  State<EditConfigurationModal> createState() => _EditConfigurationModalState();
}

class _EditConfigurationModalState extends State<EditConfigurationModal> {

  GlobalKey codeGenerationSettingsFormKey = GlobalKey();

  bool? isSingleCOA = true;
  String? selectedCodeFormat;
  bool? allowTransactionsOnHeader;
  bool? enforceParentTypeMatch;
  bool? allowMultiCurrency;

  @override
  Widget build(BuildContext context) {
    // return Padding(
    //   padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
    //   child: NestedScrollView(
    //     headerSliverBuilder: (context, innerBoxIsScrolled) => [
    //       ModalHeaderSliverAppBar(
    //         icon: Icons.edit_outlined,
    //         title: "Edit Configuration",
    //         onClose: () {
    //           Navigator.pop(context);
    //         }
    //       ),
    //     ],
    //     body: SingleChildScrollView(
    //       child: Column(
    //         children: [
    //           const SizedBox(height: 16),
    //
    //           _customExpansionTile(
    //             icon: Icons.account_balance_outlined,
    //             title: "Chart of Accounts Setup",
    //             child: _chartOfAccountsSetup(),
    //           ),
    //
    //           _customExpansionTile(
    //             icon: Icons.code_rounded,
    //             title: "Code Generation Settings",
    //             child: _codeGenerationSettings(),
    //           ),
    //
    //           _customExpansionTile(
    //             icon: Icons.library_books_outlined,
    //             title: "Account Settings",
    //             child: _accountSettings(),
    //           ),
    //
    //           _customExpansionTile(
    //             icon: Icons.calendar_month_outlined,
    //             title: "Fiscal Year Settings",
    //             child: _fiscalYearSettings(),
    //           ),
    //
    //           _customExpansionTile(
    //             icon: Icons.monetization_on_outlined,
    //             title: "Currency Settings",
    //             child: _currencySettings(),
    //           ),
    //
    //           _customExpansionTile(
    //             icon: Icons.groups_2_outlined,
    //             title: "Industry Template",
    //             child: _industryTemplate(),
    //           ),
    //
    //           const SizedBox(height: 16),
    //         ],
    //       ),
    //     )
    //   ),
    // );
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
          SliverToBoxAdapter(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 16),

                _customExpansionTile(
                  icon: Icons.account_balance_outlined,
                  title: "Chart of Accounts Setup",
                  child: _chartOfAccountsSetup(),
                ),

                _customExpansionTile(
                  icon: Icons.code_rounded,
                  title: "Code Generation Settings",
                  child: _codeGenerationSettings(),
                ),

                _customExpansionTile(
                  icon: Icons.library_books_outlined,
                  title: "Account Settings",
                  child: _accountSettings(),
                ),

                _customExpansionTile(
                  icon: Icons.calendar_month_outlined,
                  title: "Fiscal Year Settings",
                  child: _fiscalYearSettings(),
                ),

                _customExpansionTile(
                  icon: Icons.monetization_on_outlined,
                  title: "Currency Settings",
                  child: _currencySettings(),
                ),

                _customExpansionTile(
                  icon: Icons.groups_2_outlined,
                  title: "Industry Template",
                  child: _industryTemplate(),
                ),

                const SizedBox(height: 16),
              ],
            ),
          )
        ]
      ),
    );
  }


  
  Widget _customExpansionTile({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return ExpansionTile(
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
      child: const Column(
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


