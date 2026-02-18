import 'package:flutter/material.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import '../../../modals/accounting/accounting_configuration_form_modal.dart';

class Configuration extends StatelessWidget {
  const Configuration({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: ExpandableFab(
        distance: 112,
        children: [
          ActionButton(
            onPressed: () => showDialog(
              context: context,
              builder: (context) => DeleteSettingsDialog(
                companyName: "Company Name",
                onDelete: () {},
              ),
            ),
            icon: Icons.delete_rounded,
            color: AppTheme.dangerColor,
          ),
          ActionButton(
            onPressed: () => showModalBottomSheet(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (context) => const AccountingConfigurationFormModal(),
            ),
            icon: Icons.edit,
            color: AppTheme.primaryColor,
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverList(
            delegate: SliverChildListDelegate.fixed([
              const SizedBox(height: 12,),

              const ConfigDisplayCard(
                title: "Chart of Accounts Setup",
                icon: Icons.manage_accounts_rounded,
                headerBackgroundColor: AppTheme.primaryColor,
                headerForegroundColor: Colors.white,
                children: [
                  KpiBlockBadge(
                    title: "COA Type",
                    subtitle: "Multiple"
                  ),
                  KpiBlock(
                    title: "Entity Type",
                    subtitle: "Location/Branch"
                  ),
                  KpiBlock(
                    title: "Sync Depth",
                    subtitle: "0 levels"
                  ),
                ],
              ),

              const SizedBox(height: 16,),

              ConfigDisplayCard(
                title: "Code Generation Settings",
                icon: Icons.code_rounded,
                headerBackgroundColor: Colors.teal.shade200,
                headerForegroundColor: Colors.teal.shade800,
                children: const [
                  KpiBlockBadge(
                    title: "Code Format",
                    subtitle: "HIERARCHICAL"
                  ),
                  KpiBlock(
                    title: "Spacing Strategy",
                    subtitle: "Large Spacing (1000)"
                  ),
                  KpiBlock(
                    title: "Max Hierarchy Depth",
                    subtitle: "5 levels"
                  ),
                ],
              ),

              const SizedBox(height: 16,),

              ConfigDisplayCard(
                title: "Account Settings",
                icon: Icons.settings,
                headerBackgroundColor: Colors.orange.shade100,
                headerForegroundColor: Colors.orange.shade800,
                children: [
                  const KpiBlockBadge(
                    title: "Allow Transactions on header",
                    subtitle: "No",
                    badgeColor: AppTheme.dangerColor,
                  ),
                  KpiBlockBadge(
                    title: "Enforce Parent Type Match",
                    subtitle: "Yes",
                    badgeColor: Colors.green.shade400
                  ),
                ],
              ),

              const SizedBox(height: 12,),

              ConfigDisplayCard(
                title: "Fiscal Year Settings",
                icon: Icons.date_range_rounded,
                headerBackgroundColor: Colors.green.shade100,
                headerForegroundColor: Colors.green.shade800,
                children: const [
                  KpiBlock(
                    title: "Fiscal Year Start",
                    subtitle: "7/6 (Month/Day)",
                  ),
                ],
              ),

              const SizedBox(height: 12,),

              const ConfigDisplayCard(
                title: "Currency Settings",
                icon: Icons.monetization_on_outlined,
                headerBackgroundColor: AppTheme.primaryColor,
                headerForegroundColor: Colors.white,
                children: [
                  KpiBlockBadge(
                    title: "Base Currency",
                    subtitle: "BDT",
                  ),
                  KpiBlockBadge(
                      title: "Multi Currency Enabled",
                      subtitle: "No",
                      badgeColor: AppTheme.dangerColor
                  ),
                ],
              ),

              const SizedBox(height: 12,),

              ConfigDisplayCard(
                title: "System Information",
                icon: Icons.info_outline_rounded,
                headerBackgroundColor: Colors.grey.shade400,
                headerForegroundColor: Colors.grey.shade900,
                children: const [
                  KpiBlock(
                    title: "Company",
                    subtitle: "Tanvir Constructions Limited",
                  ),
                  KpiBlock(
                    title: "Created At",
                    subtitle: "29/01/2026",
                  ),
                  KpiBlock(
                    title: "Last Updated",
                    subtitle: "15/02/2026",
                  ),
                ],
              ),

              const SizedBox(height: 80,),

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
      margin: const EdgeInsets.symmetric(horizontal: 20),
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

            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(icon, size: 16, color: headerForegroundColor),
                const SizedBox(width: 6),
                Text(title, style: TextStyle(color: headerForegroundColor)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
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

class KpiBlock extends StatelessWidget {
  final String title;
  final String subtitle;

  const KpiBlock({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold
          ),
        ),
      ],
    );
  }
}

class KpiBlockBadge extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color? badgeColor;

  const KpiBlockBadge({super.key, required this.title, required this.subtitle, this.badgeColor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsetsGeometry.symmetric(horizontal: 8, vertical: 2),
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            color: badgeColor ?? AppTheme.primaryColor,
          ),
          child: Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold
            ),
          ),
        ),
        const SizedBox(height: 2),
      ],
    );
  }
}





