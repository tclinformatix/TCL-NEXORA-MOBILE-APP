import 'package:flutter/material.dart';
import 'package:nexora/theme/app_theme.dart';
import '../../../modals/accounting/accounting_configuration_edit_modal.dart';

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
                  KpiBlock(
                    title: "Allow Transactions on header",
                    subtitle: "No"
                  ),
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
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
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
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Chip(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsetsGeometry.symmetric(horizontal: 12, vertical: 2),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          color: WidgetStateProperty.all(badgeColor ?? AppTheme.primaryColor),
          label: Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold
            ),
          ),
        ),
      ],
    );
  }
}





