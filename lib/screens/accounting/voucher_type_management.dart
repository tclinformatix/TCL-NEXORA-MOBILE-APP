import 'package:flutter/material.dart';
import 'package:nexora/modals/audit_history_by_id_modal.dart';
import 'package:nexora/modals/audit_history_modal.dart';
import 'package:nexora/modals/accounting/voucher_type_form_modal.dart';
import 'package:nexora/providers/accounting/accounting_voucher_type_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:provider/provider.dart';
import '../../models/accounting/accounting_voucher_type_models.dart';
import '../../models/permission_models.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/loaders/skeleton/filters_list_skeleton_loader.dart';

import '../../widgets/general/chips.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';

class VoucherTypeManagement extends StatefulWidget {
  const VoucherTypeManagement({super.key});

  @override
  State<VoucherTypeManagement> createState() => _VoucherTypeManagementState();
}

class _VoucherTypeManagementState extends State<VoucherTypeManagement> {

  Future<void> _openCreateModal(BuildContext context) async {
    final VoucherTypeModel? result = await showModalBottomSheet<VoucherTypeModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const VoucherTypeFormModal(mode: VoucherTypeFormMode.create),
    );

    if (result == null || !context.mounted) return;
    await context.read<AccountingVoucherTypeProvider>().createVoucherType(voucherType: result);
  }

  Future<void> _openEditModal(BuildContext context, {required VoucherTypeModel existing}) async {
    final VoucherTypeModel? result = await showModalBottomSheet<VoucherTypeModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => VoucherTypeFormModal(mode: VoucherTypeFormMode.edit, initialVoucher: existing),
    );

    if (result == null || !context.mounted) return;
    await context.read<AccountingVoucherTypeProvider>().updateVoucherType(originalVoucherType: existing, updatedVoucherType: result);
  }

  Future<void> _openViewModal(BuildContext context, {required VoucherTypeModel existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => VoucherTypeFormModal(mode: VoucherTypeFormMode.view, initialVoucher: existing),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AccountingVoucherTypeProvider>(
        builder: (context, provider, _) {
          return AuditHistoryModal(
            fetchHistory: () => provider.fetchVoucherTypesModelHistory(force: true),
            modelHistory: provider.voucherTypesModelHistory,
            status: provider.voucherTypeHistoryStatus,
            error: provider.voucherTypeHistoryError,
          );
        }
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, {required VoucherTypeModel voucher}) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AccountingVoucherTypeProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () => provider.fetchVoucherTypeHistoryById(voucherTypeUuid: voucher.id!, force: true),
            title: 'Voucher Type History',
            moduleHeaderWidget: _voucherTypeHeader(voucher),
            data: provider.voucherTypeHistoryById,
            status: provider.voucherTypeHistoryByIdStatus,
            error: provider.voucherTypeHistoryByIdError,
          );
        }
      ),
    );
  }

  Widget _voucherTypeHeader(VoucherTypeModel voucherType) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          voucherType.name,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        GenericChip(label: voucherType.code ?? 'N/A', color: AppTheme.primaryColor),
        Text(
          voucherType.companyName ?? 'N/A',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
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
    final provider = context.read<AccountingVoucherTypeProvider>();
    await provider.checkActionPermissions(context: context,forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await context.read<AccountingVoucherTypeProvider>().fetchUtils(force: true);
    if (!mounted) return;
    if (provider.selectedCompanyUuid == null) return;
    await context.read<AccountingVoucherTypeProvider>().fetchVoucherTypes(companyUuid: provider.selectedCompanyUuid!);
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AccountingVoucherTypeProvider>();

    return AppShell(
      currentRoute: AppRoutes.accountingVoucherTypeManagement,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.voucherTypesStatus == DataUiStatus.loading
      ? null
      : provider.voucherTypes.isNotEmpty && provider.voucherTypesStatus == DataUiStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
          ? ExpandableFab(
              distance: 112,
              children: [
                if (provider.hasAuditViewModelPermission)...[
                  ActionButton(
                    onPressed: () {
                      _openModelHistoryModal(context);
                    },
                    icon: Icons.history_rounded,
                    color: AppTheme.secondaryColor,
                    tooltip: 'View Voucher Type History',
                  ),
                ],

                if (provider.hasCreatePermission)...[
                  ActionButton(
                    onPressed: () {
                      _openCreateModal(context);
                    },
                    icon: Icons.add_rounded,
                    color: AppTheme.primaryColor,
                    tooltip: 'Create Voucher Type',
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
              tooltip: 'Create Voucher Type',
              child: const Icon(Icons.add_rounded),
            ) : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: () {
              return _refresh();
            },
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Voucher Type Management',
                  actions: [
                    IconButton(
                      tooltip: 'Voucher Type Filters',
                      onPressed: () {
                        Scaffold.of(context).openEndDrawer();
                      },
                      icon: const Icon(Icons.filter_alt_rounded,)
                    ),
                  ],
                  // appBarBottomWidget: ,
                ),

                !provider.hasViewPermission
                ? SliverFillRemaining(
                  hasScrollBody: false,
                  child: NoPermissionDialog(
                    requiredPermission: PermissionCheckRequest(
                      PermissionFeature.voucherTypeManagement,
                      PermissionAction.view
                    )
                  )
                ) :
                provider.voucherTypesStatus == DataUiStatus.loading || provider.utilsStatus == DataUiStatus.loading
                ? const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 7, itemHeight: 80))
                : provider.voucherTypesStatus == DataUiStatus.error
                ? SliverFillRemaining(child: Center(child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(provider.voucherTypesError ?? 'Failed to load currencies'),
                )))
                : provider.selectedCompanyUuid == null
                ? _noCompanySelectedView()
                : provider.voucherTypesStatus == DataUiStatus.empty || provider.voucherTypes.isEmpty
                ? _noVoucherTypesView()
                : provider.voucherTypesStatus == DataUiStatus.initial ? const SizedBox.shrink()
                : _buildVoucherTypesView(provider.voucherTypes),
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

  Widget _noVoucherTypesView() {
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
                'No Voucher Types Found',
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
                label: const Text('Create Voucher Type'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVoucherTypesView(List<VoucherTypeModel> voucherTypes) {
    return SliverPadding(
      padding: const EdgeInsetsGeometry.fromLTRB(16, 0, 16, 64),
      sliver: SliverList.separated(
        itemBuilder: (context, index) {
          final voucherType = voucherTypes[index];
          return VoucherListTile(voucher: voucherType);
        },
        separatorBuilder: (context, index) {
          return const SizedBox(height: 8);
        },
        itemCount: voucherTypes.length,
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
        builder: (context, constraints) {
          double filterWidth = constraints.maxWidth > 600 ? 300 : constraints.maxWidth;
          return Consumer<AccountingVoucherTypeProvider>(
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
                                  const Expanded(child: Text("Voucher Types Filters")),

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

                      provider.utilsStatus == DataUiStatus.loading ?
                      const FiltersListSkeletonLoader(itemCount: 1) :
                      provider.utilsStatus == DataUiStatus.error ?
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

class VoucherListTile extends StatelessWidget {
  final VoucherTypeModel voucher;
  const VoucherListTile({super.key, required this.voucher});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
        title: Wrap(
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
              label2: voucher.code ?? 'N/A',
              label2style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold
              ),
              label2color: Colors.teal.shade600,
            ),

            Text(
              voucher.name,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),

            GenericChip(label: voucher.category, color: AppTheme.primaryColor),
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
                  value: voucher.companyName ?? 'N/A',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
              IconLeadingRow(
                icon: Icons.attach_money_rounded,
                child: TitleValueText(
                  title: 'Currency:',
                  value: voucher.defaultCurrencyName ?? 'N/A',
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
            if (context.read<AccountingVoucherTypeProvider>().hasViewPermission) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!context.mounted) return;
                      final state = context.findAncestorStateOfType<_VoucherTypeManagementState>();
                      state?._openViewModal(context, existing: voucher);
                    });
                  },
                  child: const Text('View Details'),
                )
              );
            }

            if (context.read<AccountingVoucherTypeProvider>().hasAuditViewPermission) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!context.mounted) return;
                      final state = context.findAncestorStateOfType<_VoucherTypeManagementState>();
                      state?._openHistoryByIdModal(context, voucher: voucher);
                    });
                  },
                  child: const Text('View Edit History'),
                )
              );
            }

            if (context.read<AccountingVoucherTypeProvider>().hasEditPermission) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!context.mounted) return;
                      final state = context.findAncestorStateOfType<_VoucherTypeManagementState>();
                      state?._openEditModal(context, existing: voucher);
                    });
                  },
                  child: const Text('Edit Voucher'),
                ),
              );
            }

            if (context.read<AccountingVoucherTypeProvider>().hasDeletePermission && voucher.id != null) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) {
                        return DeleteDialog(
                          title: 'Delete Voucher',
                          subtitle: 'Are you sure you want to delete this voucher?',
                          content: Text(
                            voucher.category,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold
                            ),
                          ),
                          isIrreversible: true,
                          onDelete: () {
                            context.read<AccountingVoucherTypeProvider>().deleteVoucherType(
                                voucherTypeUuid: voucher.id!
                            );
                            if (!context.mounted) return;
                            Navigator.pop(context);
                          }
                        );
                      }
                    );

                  },
                  child: const Text('Delete Voucher'),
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

