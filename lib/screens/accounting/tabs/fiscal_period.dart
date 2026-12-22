
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/modals/audit_history_modal.dart';
import 'package:nexora/modals/audit_history_by_id_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fiscal_period_form_modal.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/accounting/configuration/accounting_config_fiscal_models.dart';
import '../../../models/permission_models.dart';
import '../../../utils/api_endpoints.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/permission_registry.dart';
import '../../../widgets/general/no_permission.dart';
import '../../../utils/date_formats.dart';

class FiscalPeriod extends StatefulWidget {
  final Function() refresh;
  const FiscalPeriod({super.key, required this.refresh});

  @override
  State<FiscalPeriod> createState() => _FiscalPeriodState();
}

class _FiscalPeriodState extends State<FiscalPeriod> {
  final TextEditingController _searchController = TextEditingController();
  final _filterExpansibleController = ExpansibleController();

  String _statusFilter = 'All Status';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AccountingConfigurationProvider>().updateTabIndex(
          DefaultTabController.of(context).index
      );
    });
    widget.refresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filterExpansibleController.dispose();
    super.dispose();
  }

  // void _refresh() {
  //   WidgetsBinding.instance.addPostFrameCallback((_) {
  //     final provider = context.read<AccountingConfigurationProvider>();
  //     final uuid = provider.selectedCompanyUuid;
  //     if (uuid != null) {
  //       provider.fetchFiscalPeriods();
  //     }
  //   });
  // }

  List<FiscalPeriodModel> get _filteredFiscalPeriods {
    final provider = context.read<AccountingConfigurationProvider>();
    final periods = provider.fiscalPeriodsByCompany;
    final q = _searchController.text.toLowerCase().trim();

    return periods.where((p) {
      final statusOk = switch (_statusFilter) {
        'Open' => p.status == FiscalPeriodStatus.open,
        'Closed' => p.status == FiscalPeriodStatus.closed,
        'Locked' => p.status == FiscalPeriodStatus.locked,
        _ => true,
      };
      if (!statusOk) return false;

      if (q.isEmpty) return true;

      final fyLabel = _fiscalYearLabelById(p.fiscalYearId).toLowerCase();
      final start = DateFormat('dd-MM-yyyy').format(p.startDate).toLowerCase();
      final end = DateFormat('dd-MM-yyyy').format(p.endDate).toLowerCase();
      return p.name.toLowerCase().contains(q) || fyLabel.contains(q) || start.contains(q) || end.contains(q);
    }).toList();
  }

  String _fiscalYearLabelById(String fiscalYearId) {
    final provider = context.read<AccountingConfigurationProvider>();
    final years = provider.fiscalYearsByCompany;

    try {
      final fy = years.firstWhere((e) => e.id == fiscalYearId);
      return '${dateFormat('dd-MM-yyyy').format(fy.startDate)} to ${dateFormat('dd-MM-yyyy').format(fy.endDate)}';
    } catch (_) {
      return '';
    }
  }

  Future<void> _openCreateModal(BuildContext context) async {
    final provider = context.read<AccountingConfigurationProvider>();
    final companyUuid = provider.selectedCompanyUuid;
    if (companyUuid == null) return;

    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigurationFiscalPeriodFormModal(
        mode: AccountingConfigurationFiscalPeriodFormMode.create,
        companyUuid: companyUuid,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The tabs share one provider: rebuild only for what this one shows.
    context.select<AccountingConfigurationProvider, Object?>(
      (p) => (
        p.fiscalPeriodsByCompany,
        p.fiscalPeriodsStatus,
        p.fiscalPeriodsError,
        p.fiscalYearsByCompany,
        p.hasViewPermission,
        p.hasCreatePermission,
        p.hasAuditViewPermission,
      ),
    );
    final provider = context.read<AccountingConfigurationProvider>();
    return Scaffold(
      floatingActionButton: provider.fiscalPeriodsByCompany.isNotEmpty && provider.fiscalPeriodsStatus == DataUiStatus.loaded
          ? provider.hasCreatePermission || provider.hasAuditViewPermission
          ? ExpandableFab(
              children: [
                if (provider.hasAuditViewPermission)...[
                  ActionButton(
                    onPressed: () {
                      showAppSheet(
                        context: context,
                        useSafeArea: true,
                        isScrollControlled: true,
                        requestFocus: false,
                        builder: (context) => AuditHistoryModal(
                          baseEndpoint: ApiEndpoints.accountingFiscalPeriodHistory,
                          fallbackModelName: 'Fiscal Period',
                          extraQueryParams: {'company_uuid': provider.selectedCompanyUuid ?? ''},
                        ),
                      );
                    },
                    icon: Icons.history_rounded,
                    color: AppTheme.secondaryColor,
                    tooltip: 'View Fiscal Period History',
                  ),
                ],

                if (provider.hasCreatePermission)...[
                  ActionButton(
                    onPressed: () => _openCreateModal(context),
                    icon: Icons.add_rounded,
                    color: AppTheme.primaryColor,
                    tooltip: 'Add New Fiscal Period',
                  ),
                ],

              ],
            ) : null
          : provider.hasCreatePermission ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
              onPressed: () => _openCreateModal(context),
              tooltip: 'Add New Fiscal Period',
              child: const Icon(Icons.add_rounded),
            ) : null,
      body: !provider.hasViewPermission
          ? NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.accountingConfiguration,
                PermissionAction.view
              )
            )
          : provider.fiscalPeriodsStatus == DataUiStatus.loading
          ? const GenericSkeletonLoader(itemCount: 7, itemHeight: 130)
          : provider.fiscalPeriodsStatus == DataUiStatus.error
              ? Center(child: Text(provider.fiscalPeriodsError ?? 'Failed to load fiscal periods'))
              : provider.fiscalPeriodsStatus == DataUiStatus.empty || provider.fiscalPeriodsByCompany.isEmpty
                  ? _noConfigView()
                  : provider.fiscalPeriodsStatus == DataUiStatus.initial
                      ? const SizedBox.shrink()
                      : _buildFiscalPeriodsView(),
    );
  }

  Widget _buildFiscalPeriodsView() {
    final filtered = _filteredFiscalPeriods;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            sliver: SliverToBoxAdapter(
              child: Expansible(
                headerBuilder: (context, animation) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search by period name, fiscal year, or dates...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      onChanged: (_) => setState(() {}),
                      suffix: _searchController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear',
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.clear_rounded, size: 20),
                            )
                          : null,
                      suffixIcon: IconButton(
                        tooltip: _filterExpansibleController.isExpanded
                            ? 'Close Status Filter'
                            : 'Open Status Filter',
                        onPressed: () {
                          if (_filterExpansibleController.isExpanded) {
                            _filterExpansibleController.collapse();
                          } else {
                            _filterExpansibleController.expand();
                          }
                        },
                        icon: Badge(
                          isLabelVisible: const {'Open', 'Closed', 'Locked'}.contains(_statusFilter),
                          label: const Text('1'),
                          child: Icon(
                            _filterExpansibleController.isExpanded
                                ? Icons.filter_alt_off_rounded
                                : Icons.filter_alt_rounded,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  );
                },
                bodyBuilder: (context, animation) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: SearchableDropdown(
                      isDense: false,
                      label: 'Status',
                      defaultValue: 'All Statuses',
                      values: const ['Open', 'Closed', 'Locked'],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _statusFilter = value;
                        });
                      },
                    ),
                  );
                },
                expansibleBuilder: (context, header, body, animation) {
                  return Column(
                    children: [
                      header,
                      body,
                    ],
                  );
                },
                controller: _filterExpansibleController,
              ),
            ),
          ),
          if (filtered.isEmpty && _searchController.text.isNotEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.search_off_rounded, size: 100, color: Colors.grey.withAlpha(120)),
                    const SizedBox(height: 12),
                    Text(
                      'No results found',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverList.separated(
              itemBuilder: (context, index) {
                final fp = filtered[index];
                return FiscalPeriodListTile(index: index + 1, fiscalPeriod: fp);
              },
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemCount: filtered.length,
            ),
        ],
      ),
    );
  }

  Widget _noConfigView() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                'No Fiscal Periods Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'No fiscal periods have been configured yet.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _openCreateModal(context),
                icon: const Icon(Icons.add),
                label: const Text('Add First Fiscal Period'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class FiscalPeriodListTile extends StatelessWidget {
  final int index;
  final FiscalPeriodModel fiscalPeriod;

  const FiscalPeriodListTile({super.key, required this.index, required this.fiscalPeriod});

  int get durationDays => fiscalPeriod.endDate.difference(fiscalPeriod.startDate).inDays + 1;

  String _fiscalYearLabel(BuildContext context) {
    final provider = context.read<AccountingConfigurationProvider>();
    final years = provider.fiscalYearsByCompany;
    try {
      final fy = years.firstWhere((e) => e.id == fiscalPeriod.fiscalYearId);
      return '${dateFormat('dd-MM-yyyy').format(fy.startDate)} to ${dateFormat('dd-MM-yyyy').format(fy.endDate)}';
    } catch (_) {
      return '';
    }
  }

  Future<void> _openEditModal(BuildContext context) async {
    final provider = context.read<AccountingConfigurationProvider>();
    final companyUuid = provider.selectedCompanyUuid;
    if (companyUuid == null) return;

    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigurationFiscalPeriodFormModal(
        mode: AccountingConfigurationFiscalPeriodFormMode.edit,
        companyUuid: companyUuid,
        initialFiscalPeriod: fiscalPeriod,
      ),
    );
  }

  Future<void> _openViewModal(BuildContext context) async {
    final provider = context.read<AccountingConfigurationProvider>();
    final companyUuid = provider.selectedCompanyUuid;
    if (companyUuid == null) return;

    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccountingConfigurationFiscalPeriodFormModal(
        mode: AccountingConfigurationFiscalPeriodFormMode.view,
        companyUuid: companyUuid,
        initialFiscalPeriod: fiscalPeriod,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (fiscalPeriod.status) {
      FiscalPeriodStatus.open => 'Open',
      FiscalPeriodStatus.closed => 'Closed',
      FiscalPeriodStatus.locked => 'Locked',
    };

    final statusColor = switch (fiscalPeriod.status) {
      FiscalPeriodStatus.open => Colors.green,
      FiscalPeriodStatus.closed => AppTheme.secondaryColor,
      FiscalPeriodStatus.locked => Colors.blueGrey,
    };

    final provider = context.read<AccountingConfigurationProvider>();

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.start,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  fiscalPeriod.name,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                GenericChip(label: statusLabel, color: statusColor),
              ],
            ),

            if (_fiscalYearLabel(context).isNotEmpty) ...[
              const SizedBox(height: 4),

              IconLeadingRow(
                icon: Icons.calendar_month_outlined,
                child: TitleValueText(
                  title: 'Fiscal Year:',
                  value: _fiscalYearLabel(context),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            ],
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: ShapeDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconLeadingRow(
                      icon: Icons.calendar_today_rounded,
                      child: RichText(
                        text: TextSpan(
                          text: dateFormat('dd MMM yyyy').format(fiscalPeriod.startDate),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          children: [
                            const WidgetSpan(
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 4),
                                child: Icon(Icons.arrow_right_alt_rounded),
                              ),
                              alignment: PlaceholderAlignment.middle,
                            ),
                            TextSpan(
                              text: dateFormat('dd MMM yyyy').format(fiscalPeriod.endDate),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    IconLeadingRow(
                      icon: Icons.timelapse_rounded,
                      child: TitleValueText(
                        title: 'Duration:',
                        value: '$durationDays days',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
        trailing: PopupMenuButton(
          padding: EdgeInsets.zero,
          itemBuilder: (context) {
            final items = <PopupMenuEntry<dynamic>>[];
            if (provider.hasViewPermission) {
              items.add(
                PopupMenuItem(
                  onTap: () => _openViewModal(context),
                  child: const Text('View Details'),
                ),
              );
            }

            if (provider.hasAuditViewPermission && provider.fiscalPeriodHistoryById != null) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    showAppSheet(
                      context: context,
                      useSafeArea: true,
                      isScrollControlled: true,
                      requestFocus: false,
                      builder: (context) => Consumer<AccountingConfigurationProvider>(
                        builder: (context, provider, _) {
                          return AuditHistoryByIdModal(
                            fetchAuditHistory: () => provider.fetchHistoryById(id: fiscalPeriod.id),
                            title: fiscalPeriod.name,
                            moduleHeaderWidget: _fiscalPeriodHeader(
                              context,
                              fiscalPeriod.startDate,
                              fiscalPeriod.endDate,
                            ),
                            data: provider.fiscalPeriodHistoryById!,
                            status: provider.fiscalPeriodHistoryByIdStatus,
                            error: provider.fiscalPeriodHistoryByIdError,
                          );
                        }
                      ),
                    );
                  },
                  child: const Text('View Edit History'),
                ),
              );
            }

            if (provider.hasEditPermission) {
              if (fiscalPeriod.status != FiscalPeriodStatus.locked) {
                items.add(
                  PopupMenuItem(
                    onTap: () => _openEditModal(context),
                    child: const Text('Edit Fiscal Period'),
                  ),
                );
              }
            }

            if (provider.hasViewPermission) {
              if (fiscalPeriod.status != FiscalPeriodStatus.locked) {
                items.add(
                  PopupMenuItem(
                    onTap: () {
                      showAppDialog(
                        context: context,
                        builder: (context) => _DeleteFiscalPeriodDialog(
                          fiscalPeriod: fiscalPeriod,
                          onDelete: () async {
                            await provider.deleteFiscalPeriod(fiscalPeriodUuid: fiscalPeriod.id);
                            if (!context.mounted) return;
                            Navigator.pop(context);
                          },
                        ),
                      );
                    },
                    child: const Text('Delete Fiscal Period'),
                  ),
                );
              }
            }

            return items;
          },
        ),
      ),
    );
  }

  Widget _fiscalPeriodHeader(BuildContext context, DateTime? startDate, DateTime? endDate) {
    return RichText(
      text: TextSpan(
        text: startDate != null ? dateFormat('dd MMM yyyy').format(startDate) : 'N/A',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.bold,
        ),
        children: [
          const WidgetSpan(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.arrow_right_alt_rounded),
            ),
            alignment: PlaceholderAlignment.middle,
          ),
          TextSpan(
              text: endDate != null ? dateFormat('dd MMM yyyy').format(endDate) : 'N/A',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              )
          )
        ],
      ),
    );
  }
}

class _DeleteFiscalPeriodDialog extends StatelessWidget {
  final FiscalPeriodModel fiscalPeriod;
  final Function()? onDelete;

  const _DeleteFiscalPeriodDialog({required this.fiscalPeriod, this.onDelete});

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
        'Delete Fiscal Period',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppTheme.dangerColor),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Are you sure you want to delete this fiscal period?',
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fiscalPeriod.name,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                RichText(
                  text: TextSpan(
                    text: dateFormat('dd MMM yyyy').format(fiscalPeriod.startDate),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                    children: [
                      const WidgetSpan(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(Icons.arrow_right_alt_rounded),
                        ),
                        alignment: PlaceholderAlignment.middle,
                      ),
                      TextSpan(
                        text: dateFormat('dd MMM yyyy').format(fiscalPeriod.endDate),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'This action can not be undone.',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
      actions: [
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: onDelete,
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.dangerColor, foregroundColor: Colors.white),
          icon: const Icon(Icons.delete_rounded),
          label: const Text('Delete'),
        ),
      ],
    );
  }
}
