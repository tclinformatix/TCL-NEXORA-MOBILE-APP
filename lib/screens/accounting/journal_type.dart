import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/modals/accounting/accounting_config_history_by_id_modal.dart';
import 'package:nexora/modals/accounting/accounting_config_history_modal.dart';
import 'package:nexora/modals/accounting/journal_type_form_modal.dart';
import 'package:nexora/providers/accounting/accounting_journal_type_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/widgets/dialogs/delete_dialog.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:provider/provider.dart';

import '../../models/accounting_journal_type_models.dart';
import '../../models/permission_models.dart';
import '../../providers/authProviders/auth_provider.dart';
import '../../providers/permissions_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/loaders/skeleton/filters_list_skeleton_loader.dart';

import '../../widgets/general/chips.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/accounting_configuration_skeleton_loaders.dart';

class JournalType extends StatefulWidget {
  const JournalType({super.key});

  @override
  State<JournalType> createState() => _JournalTypeState();
}

class _JournalTypeState extends State<JournalType> {

  Future<void> _openCreateModal(BuildContext context) async {
    final JournalModel? result = await showModalBottomSheet<JournalModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => const JournalTypeFormModal(mode: JournalTypeFormMode.create),
    );

    if (result == null || !context.mounted) return;
    await context.read<AccountingJournalTypeProvider>().createJournal(journal: result);
  }

  Future<void> _openEditModal(BuildContext context, {required JournalModel existing}) async {
    final JournalModel? result = await showModalBottomSheet<JournalModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => JournalTypeFormModal(mode: JournalTypeFormMode.edit, initialJournal: existing),
    );

    if (result == null || !context.mounted) return;
    await context.read<AccountingJournalTypeProvider>().updateJournal(originalJournal: existing, updatedJournal: result);
  }

  Future<void> _openViewModal(BuildContext context, {required JournalModel existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => JournalTypeFormModal(mode: JournalTypeFormMode.view, initialJournal: existing),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => const AccountingConfigHistoryModal(
        feature: HistoryFeature.journalType,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AccountingConfigHistoryByIdModal(
        feature: HistoryFeature.journalType,
        // historyType: null,
        id: id,
      ),
    );
  }

  Future<void> _checkActionPermissions({bool? forceRefresh}) async {
    final permissionProvider = context.read<PermissionsProvider>();
    final accountingConfigurationProvider = context.read<AccountingJournalTypeProvider>();

    final permissionResult = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.journalType, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.journalType, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.journalType, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.journalType, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.journalType, PermissionAction.auditView),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    bool viewPermission = false;
    bool editPermission = false;
    bool deletePermission = false;
    bool createPermission = false;
    bool auditViewPermission = false;

    for (var result in permissionResult) {
      switch (result.action) {
        case PermissionAction.view:
          viewPermission = result.allowed;
          break;
        case PermissionAction.create:
          createPermission = result.allowed;
          break;
        case PermissionAction.update:
          editPermission = result.allowed;
          break;
        case PermissionAction.delete:
          deletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          auditViewPermission = result.allowed;
          break;
      }
    }

    accountingConfigurationProvider.setPermissions(
      viewPermission: viewPermission,
      editPermission: editPermission,
      deletePermission: deletePermission,
      createPermission: createPermission,
      auditViewPermission: auditViewPermission,
    );

    log(
      "viewPermission: $viewPermission, "
        "createPermission: $createPermission, "
        "editPermission: $editPermission, "
        "deletePermission: $deletePermission, "
        "auditViewPermission: $auditViewPermission",
      name: "JournalType._checkActionPermissions"
    );

  }

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _refresh();
    });
    super.initState();
  }

  _refresh() async {
    final provider = context.read<AccountingJournalTypeProvider>();
    await _checkActionPermissions(forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await context.read<AccountingJournalTypeProvider>().fetchUtils(force: true);
    if (!mounted) return;
    if (provider.selectedCompanyUuid == null) return;
    await context.read<AccountingJournalTypeProvider>().fetchJournals(companyUuid: provider.selectedCompanyUuid!);
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AccountingJournalTypeProvider>();

    return AppShell(
      currentRoute: AppRoutes.accountingJournalType,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.journalsStatus == AccountingJournalTypeStatus.loading
      ? null
      : provider.journals.isNotEmpty && provider.journalsStatus == AccountingJournalTypeStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewPermission
          ? ExpandableFab(
              distance: 112,
              children: [
                if (provider.hasAuditViewPermission)...[
                  ActionButton(
                    onPressed: () {
                      _openModelHistoryModal(context);
                    },
                    icon: Icons.history_rounded,
                    color: AppTheme.secondaryColor,
                    tooltip: 'View Journal History',
                  ),
                ],

                if (provider.hasCreatePermission)...[
                  ActionButton(
                    onPressed: () {
                      _openCreateModal(context);
                    },
                    icon: Icons.add_rounded,
                    color: AppTheme.primaryColor,
                    tooltip: 'Create Journal',
                  ),
                ],
              ],
            ) : null
          : provider.hasCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
              onPressed: () {
                _openCreateModal(context);
              },
              tooltip: 'Create Journal',
              child: const Icon(Icons.add_rounded),
            ) : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: () {
              _refresh();
              return Future.delayed(const Duration(seconds: 1));
            },
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Journal Type Management',
                  actions: [
                    IconButton(
                      tooltip: 'Journal Type Filters',
                      onPressed: () {
                        Scaffold.of(context).openEndDrawer();
                      },
                      icon: const Icon(Icons.filter_alt_rounded,)
                    ),
                  ],
                ),

                !provider.hasViewPermission
                ? SliverFillRemaining(
                  hasScrollBody: false,
                  child: NoPermissionDialog(
                    requiredPermission: PermissionCheckRequest(
                      PermissionFeature.accountingConfiguration,
                      PermissionAction.view
                    )
                  )
                ) :
                provider.journalsStatus == AccountingJournalTypeStatus.loading
                ? const SliverFillRemaining(child: AccountingConfigSkeletonLoader(itemCount: 7, itemHeight: 80))
                : provider.journalsStatus == AccountingJournalTypeStatus.error
                ? SliverFillRemaining(child: Center(child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(provider.journalsError ?? 'Failed to load currencies'),
                )))
                : provider.selectedCompanyUuid == null
                ? _noCompanySelectedView()
                : provider.journalsStatus == AccountingJournalTypeStatus.empty || provider.journals.isEmpty
                ? _noJournalsView()
                : provider.journalsStatus == AccountingJournalTypeStatus.initial ? const SizedBox.shrink()
                : _buildJournalsView(provider.journals),
              ],
            ),
          );
        }
      ),
    );
  }

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect Company to load Types.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      )
    );
  }

  Widget _noJournalsView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.book_rounded, size: 60),
              const SizedBox(height: 12),
              Text(
                'No Journals Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'No Types found for the selected company. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {

                },
                icon: const Icon(Icons.add),
                label: const Text('Create Journal'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildJournalsView(List<JournalModel> journals) {
    return SliverPadding(
      padding: const EdgeInsetsGeometry.fromLTRB(16, 0, 16, 64),
      sliver: SliverList.separated(
        itemBuilder: (context, index) {
          final journal = journals[index];
          return JournalListTile(journal: journal);
        },
        separatorBuilder: (context, index) {
          return const SizedBox(height: 8);
        },
        itemCount: journals.length,
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
        builder: (context, constraints) {
          double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
          return Consumer<AccountingJournalTypeProvider>(
              builder: (context, provider, _) {
                final companyValues = provider.companies
                    .map((e) => e.name)
                    .where((e) => e.isNotEmpty)
                    .toList()
                  ..sort();

                return ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight,
                    maxWidth: filterWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DrawerHeader(
                        padding: const EdgeInsetsGeometry.only(top: 30),
                        child: Column(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Expanded(child: Text("Journal Types")),

                                  IconButton(
                                    onPressed: () {
                                      Scaffold.of(context).closeEndDrawer();
                                    },
                                    icon: const Icon(Icons.close),
                                  ),
                                ],
                              ),
                            ),

                          ],
                        ),
                      ),

                      provider.utilsStatus == AccountingJournalTypeStatus.loading ?
                      const FiltersListSkeletonLoader(itemCount: 1) :
                      provider.utilsStatus == AccountingJournalTypeStatus.error ?
                      OutlinedErrorCard(
                        title: 'Filter Data Error',
                        message: provider.utilsError ?? 'Failed to load company filter data',
                        isExpanded: true,
                      ) :
                      SearchFilterDropdown(
                        isDense: false,
                        label: 'Company',
                        icon: Icons.apartment_rounded,
                        width: filterWidth,
                        defaultValue: 'All Companies',
                        selectedValue: provider.selectedCompany?.name,
                        values: companyValues,
                        onChanged: (value) {
                          if (value == null || value == 'All Companies') {
                            provider.selectCompany(null);
                            return;
                          }

                          final matches = provider.companies.where((c) => c.name == value).toList();
                          provider.selectCompany(matches.isEmpty ? null : matches.first.id);
                        },
                      ),

                      const Divider(height: 40,),

                      if(provider.selectedCompanyUuid != null)...[
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: ElevatedButton(
                            onPressed: () {
                              provider.selectCompany(null);
                            },
                            child: const Text('Clear All'),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }
          );
        }
    );
  }
}

class JournalListTile extends StatelessWidget {
  final JournalModel journal;
  const JournalListTile({super.key, required this.journal});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.start,
              spacing: 12,
              runSpacing: 4,
              children: [

                DualLabelChip(
                  // label1Widget: Row(
                  //   mainAxisSize: MainAxisSize.min,
                  //   children: [
                  //     Icon(
                  //       Icons.code_rounded,
                  //       size: 16,
                  //       color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black54,
                  //     ),
                  //     // const SizedBox(width: 4),
                  //     // Text(
                  //     //   'Code',
                  //     //   style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  //     //     color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black54,
                  //     //   ),
                  //     // ),
                  //
                  //     // TitleValueText(
                  //     //   title: 'Code',
                  //     //   value: journal.code ?? 'N/A',
                  //     //   style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  //     //     color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black54,
                  //     //   ),
                  //     // ),
                  //   ],
                  // ),
                  label2: journal.code ?? 'N/A',
                  label2style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold
                  ),
                  label2color: Colors.teal.shade600,
                ),

                Text(
                  journal.name,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),

                GenericChip(label: journal.category, color: AppTheme.primaryColor),
              ],
            ),

            Text(
                journal.companyName ?? 'N/A',
                style: Theme.of(context).textTheme.bodySmall
            ),
          ],
        ),
        subtitle: Container(
          margin: const EdgeInsets.only(top: 8),
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: ShapeDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // IconLeadingRow(
              //   icon: Icons.code_rounded,
              //   child: TitleValueText(
              //     title: 'Code:',
              //     value: journal.code ?? 'N/A',
              //     style: Theme.of(context).textTheme.bodySmall,
              //   ),
              // ),
              // const SizedBox(height: 8),
              IconLeadingRow(
                icon: Icons.apartment_rounded,
                child: TitleValueText(
                  title: 'Company:',
                  value: journal.companyName ?? 'N/A',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
              IconLeadingRow(
                icon: Icons.attach_money_rounded,
                child: TitleValueText(
                  title: 'Currency:',
                  value: journal.defaultCurrencyName ?? 'N/A',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        trailing: PopupMenuButton(
          padding: EdgeInsets.zero,
          itemBuilder: (context) {
            final items = <PopupMenuEntry<dynamic>>[];
            if (context.read<AccountingJournalTypeProvider>().hasViewPermission) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!context.mounted) return;
                      final state = context.findAncestorStateOfType<_JournalTypeState>();
                      state?._openViewModal(context, existing: journal);
                    });
                  },
                  child: const Text('View Details'),
                )
              );
            }

            if (context.read<AccountingJournalTypeProvider>().hasAuditViewPermission) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    final id = journal.id;
                    if (id == null) return;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!context.mounted) return;
                      final state = context.findAncestorStateOfType<_JournalTypeState>();
                      state?._openHistoryByIdModal(context, id: id);
                    });
                  },
                  child: const Text('View Edit History'),
                )
              );
            }

            if (context.read<AccountingJournalTypeProvider>().hasEditPermission) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!context.mounted) return;
                      final state = context.findAncestorStateOfType<_JournalTypeState>();
                      state?._openEditModal(context, existing: journal);
                    });
                  },
                  child: const Text('Edit Journal'),
                ),
              );
            }

            if (context.read<AccountingJournalTypeProvider>().hasDeletePermission && journal.id != null) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) {
                        return DeleteDialog(
                          title: 'Delete Journal',
                          subtitle: 'Are you sure you want to delete this journal?',
                          content: Text(
                            journal.category,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold
                            ),
                          ),
                          isIrreversible: true,
                          onDelete: () {
                            context.read<AccountingJournalTypeProvider>().deleteJournal(
                                journalUuid: journal.id!
                            );
                            if (!context.mounted) return;
                            Navigator.pop(context);
                          }
                        );
                      }
                    );

                  },
                  child: const Text('Delete Journal'),
                )
              );
            }

            return items;
          }
        ),
      ),
    );
  }
}

