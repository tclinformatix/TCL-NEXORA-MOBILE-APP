import 'package:flutter/material.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_model.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';
import '../../../modals/audit_history_modal.dart';
import '../../../modals/accounting/accounting_configuration_form_modal.dart';
import '../../../utils/color_utils.dart';
import '../../../utils/common_primitives.dart';

class Configuration extends StatefulWidget {
  final Future<dynamic> Function() refresh;

  const Configuration({super.key, required this.refresh});

  @override
  State<Configuration> createState() => _ConfigurationState();
}

class _ConfigurationState extends State<Configuration> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AccountingConfigurationProvider>().updateTabIndex(
        DefaultTabController.of(context).index
      );
    });
    widget.refresh();
    // _refresh();
  }

  // void _refresh() {
  //   WidgetsBinding.instance.addPostFrameCallback((_) {
  //     final provider = context.read<AccountingConfigurationProvider>();
  //     widget.checkPermissions(forceRefresh: true);
  //     final uuid = provider.selectedCompanyUuid;
  //     if (uuid != null) {
  //       provider.fetchConfig(primaryKey: uuid);
  //     }
  //   });
  // }

  Future<void> _openCreateModal(BuildContext context) async {
    final AccountingConfig? result = await showModalBottomSheet<AccountingConfig>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigurationFormModal(
        mode: AccountingConfigurationFormMode.create,
        initialConfig: AccountingConfig.fromDefault(
          companyUuid: context.read<AccountingConfigurationProvider>().selectedCompanyUuid!,
          companyName: context.read<AccountingConfigurationProvider>().selectedCompany?.name ?? ''
        ),
        currencies: context.select((AccountingConfigurationProvider provider) => provider.currencies),
        coaEntityTypes: context.select((AccountingConfigurationProvider provider) => provider.entityTypes),
      ),
    );

    if (result == null || !context.mounted) return;
    await context.read<AccountingConfigurationProvider>().createConfig(config: result);
  }

  Future<void> _openEditModal(BuildContext context, {required String companyUuid, required AccountingConfig existing}) async {
    final AccountingConfig? result = await showModalBottomSheet<AccountingConfig>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigurationFormModal(
        mode: AccountingConfigurationFormMode.edit,
        initialConfig: existing,
        currencies: context.select((AccountingConfigurationProvider provider) => provider.currencies),
        coaEntityTypes: context.select((AccountingConfigurationProvider provider) => provider.entityTypes),
      ),
    );

    if (!context.mounted || result == null) return;
    await context.read<AccountingConfigurationProvider>().updateConfig(primaryKey: companyUuid, newConfig: result);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AccountingConfigurationProvider>(
      builder: (context, provider, _) {

        final selectedUuid = provider.selectedCompanyUuid;
        final hasCompanies = provider.companies.isNotEmpty;

        final showNoCompanies =
            provider.utilsStatus == DataUiStatus.loaded && !hasCompanies;

        final floatingActionButton = (selectedUuid == null || showNoCompanies)
            ? null
            : provider.configStatus == DataUiStatus.loaded && provider.config != null
                ? provider.hasEditPermission || provider.hasAuditViewPermission || provider.hasDeletePermission
                ? ExpandableFab(
                    distance: 140,
                    children: [
                      if (provider.hasDeletePermission)...[
                        ActionButton(
                          onPressed: () => showDialog(
                            context: context,
                            builder: (context) => DeleteSettingsDialog(
                              companyName: provider.selectedCompany?.name,
                              onDelete: () async {
                                await context.read<AccountingConfigurationProvider>().deleteConfig(primaryKey: selectedUuid);
                                if (!context.mounted) return;
                                Navigator.pop(context);
                              },
                            ),
                          ),
                          icon: Icons.delete_rounded,
                          color: AppTheme.dangerColor,
                          tooltip: 'Delete Configuration',
                        ),
                      ],

                      if (provider.hasAuditViewPermission)...[
                        ActionButton(
                          onPressed: () {
                            // Open history modal
                            showModalBottomSheet(
                              context: context,
                              useSafeArea: true,
                              isScrollControlled: true,
                              requestFocus: false,
                              builder: (context) => Consumer<AccountingConfigurationProvider>(
                                builder: (context, provider, _) {
                                  return AuditHistoryModal(
                                    fetchHistory: () => provider.fetchConfigHistory(force: true),
                                    modelHistory: provider.configHistory,
                                    status: provider.configHistoryStatus,
                                    error: provider.configHistoryError,
                                  );
                                }
                              ),
                            );
                          },
                          icon: Icons.history_rounded,
                          color: AppTheme.secondaryColor,
                          tooltip: 'View Configuration History',
                        ),
                      ],

                      if (provider.hasEditPermission)...[
                        ActionButton(
                          onPressed: () => _openEditModal(
                            context,
                            companyUuid: selectedUuid,
                            existing: provider.config!,
                          ),
                          icon: Icons.edit,
                          color: AppTheme.primaryColor,
                          tooltip: 'Edit Configuration',
                        ),
                      ],

                    ],
                  ) : null
                : provider.hasCreatePermission
                ? FloatingActionButton(
                    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                    onPressed: () => _openCreateModal(context),
                    tooltip: 'Add New Configuration',
                    child: const Icon(Icons.add_rounded),
                  ) : null;

        if (provider.permissionStatus == DataUiStatus.loaded && !provider.hasViewPermission) {
          // return const NoPermission();
          return NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.accountingConfiguration,
              PermissionAction.view
            )
          );
        }

        if (provider.utilsStatus == DataUiStatus.loading) {
          return const GenericSkeletonLoader(itemCount: 5, itemHeight: 150);
        }

        if (showNoCompanies) {
          return const Center(child: Text('No companies found'));
        }

        if (selectedUuid == null) {
          return const Center(child: Text('Select a company from filters'));
        }

        final body = switch (provider.configStatus) {
          DataUiStatus.loading => const GenericSkeletonLoader(itemCount: 5, itemHeight: 150),
          DataUiStatus.error => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(provider.configError ?? 'Failed to load configuration', textAlign: TextAlign.center,),
            ],
          ),
          DataUiStatus.empty => _noConfigView(),
          DataUiStatus.loaded => _buildConfigView(provider.config),
          DataUiStatus.initial => const SizedBox.shrink(),
        };

        return Scaffold(
          floatingActionButton: floatingActionButton,
          body: body,
        );
      },
    );
  }

  Widget _noConfigView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Icon(Icons.settings_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                'No Accounting configuration',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                "This company doesn't have an accounting configuration yet.",
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _openCreateModal(context),
                icon: const Icon(Icons.add),
                label: const Text('Add new configuration'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConfigView(AccountingConfig? config) {
    if (config == null) {
      return const Center(child: Text('No configurations found'));
    }

    String yn(bool? v) => (v ?? false) ? 'Yes' : 'No';

    return CustomScrollView(
      slivers: [
        SliverList(
          delegate: SliverChildListDelegate.fixed([
            const SizedBox(height: 12,),

            ConfigDisplayCard(
              title: "Chart of Accounts Setup",
              icon: Icons.manage_accounts_rounded,
              headerColor: AppTheme.primaryColor,
              children: [
                KpiBlockBadge(
                  title: "COA Type",
                  subtitle: (config.coaType ?? '-'),
                ),
                if(config.coaType?.toLowerCase() == 'multiple')...[
                  if ((config.coaEntityTypeDisplay ?? '').isNotEmpty)
                    KpiBlock(
                      title: "Entity Type",
                      subtitle: config.coaEntityTypeDisplay ?? '-',
                    ),

                  KpiBlock(
                    title: "Sync Depth",
                    subtitle: "${config.syncDepth ?? 0} levels",
                  ),
                ],

              ],
            ),

            const SizedBox(height: 16,),

            ConfigDisplayCard(
              title: "Code Generation Settings",
              icon: Icons.code_rounded,
              headerColor: Colors.teal,
              children: [
                KpiBlockBadge(
                  title: "Code Format",
                  subtitle: (config.codeFormat ?? '-'),
                ),
                KpiBlock(
                  title: "Spacing Strategy",
                  subtitle: config.getSpacingStrategyDisplay ?? (config.spacingStrategy ?? '-'),
                ),
                KpiBlock(
                  title: "Max Hierarchy Depth",
                  subtitle: "${config.maxHierarchyDepth ?? '-'} levels",
                ),
              ],
            ),

            const SizedBox(height: 16,),

            ConfigDisplayCard(
              title: "Account Settings",
              icon: Icons.settings,
              headerColor: Colors.orange,
              children: [
                KpiBlockBadge(
                  title: "Allow Transactions on header",
                  subtitle: yn(config.allowTransactionsOnHeader),
                  badgeColor: (config.allowTransactionsOnHeader ?? false) ? Colors.green.shade400 : AppTheme.dangerColor,
                ),
                KpiBlockBadge(
                  title: "Enforce Parent Type Match",
                  subtitle: yn(config.enforceParentTypeMatch),
                  badgeColor: (config.enforceParentTypeMatch ?? false) ? Colors.green.shade400 : AppTheme.dangerColor,
                ),
              ],
            ),

            const SizedBox(height: 16,),

            ConfigDisplayCard(
              title: "Fiscal Year Settings",
              icon: Icons.date_range_rounded,
              headerColor: Colors.green,
              children: [
                KpiBlock(
                  title: "Fiscal Year Start",
                  subtitle: "${config.fiscalYearStartMonth ?? '-'} / ${config.fiscalYearStartDay ?? '-'}",
                ),
              ],
            ),

            const SizedBox(height: 16,),

            ConfigDisplayCard(
              title: "Currency Settings",
              icon: Icons.monetization_on_outlined,
              headerColor: AppTheme.primaryColor,
              children: [
                KpiBlockBadge(
                  title: "Base Currency",
                  subtitle: config.currencyCode ?? 'Not Set',
                ),
                KpiBlockBadge(
                  title: "Multi Currency Enabled",
                  subtitle: yn(config.enableMultiCurrency),
                  badgeColor: (config.enableMultiCurrency ?? false) ? Colors.green.shade400 : AppTheme.dangerColor,
                ),
              ],
            ),

            const SizedBox(height: 80,),
          ]),
        )
      ],
    );
  }
}

class ConfigDisplayCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Color headerColor;
  // final Color headerBackgroundColor;
  // final Color headerForegroundColor;

  const ConfigDisplayCard({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    required this.headerColor,
    // required this.headerBackgroundColor,
    // required this.headerForegroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final foregroundColor = Theme.of(context).colorScheme.brightness == Brightness.dark ?
    headerColor.toMaterialColor.shade300 :
    headerColor.toMaterialColor.shade800;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: ShapeDecoration(
              color: headerColor.withAlpha(Theme.of(context).colorScheme.brightness == Brightness.dark ? 40 : 70),
              shape: const RoundedSuperellipseBorder(
                borderRadius: BorderRadiusDirectional.vertical(top: Radius.circular(16))
              )
            ),
            width: double.infinity,

            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: foregroundColor,
                ),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: TextStyle(
                    color: foregroundColor,
                  )
                ),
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
      actionsPadding: const EdgeInsets.all(16),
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







