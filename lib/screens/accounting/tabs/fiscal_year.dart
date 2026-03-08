import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/modals/accounting/accounting_config_history_modal.dart';
import 'package:nexora/modals/accounting/accounting_config_history_by_id_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fiscal_year_form_modal.dart';
import 'package:nexora/models/accounting_config_fiscal_models.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/title_value_text.dart';
import 'package:nexora/widgets/loaders/skeleton/accounting_configuration_skeleton_loaders.dart';
import 'package:provider/provider.dart';

class FiscalYear extends StatefulWidget {
  final Function() refresh;
  const FiscalYear({super.key, required this.refresh});

  @override
  State<FiscalYear> createState() => _FiscalYearState();
}

class _FiscalYearState extends State<FiscalYear> {
  final TextEditingController _searchController = TextEditingController();
  final _filterExpansibleController = ExpansibleController();

  String _statusFilter = 'All Status';

  @override
  void initState() {
    super.initState();
    // _refresh();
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
  //       provider.fetchFiscalYears();
  //     }
  //   });
  // }

  List<FiscalYearModel> get _filteredFiscalYears {
    final provider = context.read<AccountingConfigurationProvider>();
    final years = provider.fiscalYearsByCompany;
    final q = _searchController.text.toLowerCase().trim();

    return years.where((y) {
      final statusOk = switch (_statusFilter) {
        'Active' => y.isActive,
        'Inactive' => !y.isActive,
        'Closed' => y.isClosed,
        _ => true,
      };

      if (!statusOk) return false;

      if (q.isEmpty) return true;
      final start = DateFormat('dd/MM/yyyy').format(y.startDate).toLowerCase();
      final end = DateFormat('dd/MM/yyyy').format(y.endDate).toLowerCase();
      return y.companyName.toLowerCase().contains(q) || start.contains(q) || end.contains(q);
    }).toList();
  }

  Future<void> _openCreateModal(BuildContext context) async {
    final provider = context.read<AccountingConfigurationProvider>();
    final companyUuid = provider.selectedCompanyUuid;
    if (companyUuid == null) return;

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AccountingConfigurationFiscalYearFormModal(
        mode: AccountingConfigurationFiscalYearFormMode.create,
        companyUuid: companyUuid,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AccountingConfigurationProvider>(
      builder: (context, provider, _) {
        return Scaffold(
          floatingActionButton: provider.fiscalYearsByCompany.isNotEmpty && provider.fiscalYearsStatus == AccountingConfigurationStatus.loaded
              ? provider.hasCreatePermission || provider.hasAuditViewPermission
              ? ExpandableFab(
                  distance: 112,
                  children: [
                    if (provider.hasAuditViewPermission)...[
                      ActionButton(
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            useSafeArea: true,
                            isScrollControlled: true,
                            builder: (context) => const AccountingConfigHistoryModal(
                              historyType: AccountingHistoryType.fiscalYear,
                            ),
                          );
                        },
                        icon: Icons.history_rounded,
                        color: AppTheme.secondaryColor,
                        tooltip: 'View Fiscal Year History',
                      ),
                    ],

                    if (provider.hasCreatePermission)...[
                      ActionButton(
                        onPressed: () => _openCreateModal(context),
                        icon: Icons.add_rounded,
                        color: AppTheme.primaryColor,
                        tooltip: 'Add New Fiscal Year',
                      ),
                    ],

                  ],
                ) : null
              : provider.hasCreatePermission ? FloatingActionButton(
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                  onPressed: () => _openCreateModal(context),
                  tooltip: 'Add New Fiscal Year',
                  child: const Icon(Icons.add_rounded),
                ) : null,
          body: !provider.hasViewPermission ? const NoPermission() : provider.fiscalYearsStatus == AccountingConfigurationStatus.loading
              ? const AccountingConfigSkeletonLoader(itemCount: 7, itemHeight: 130)
              : provider.fiscalYearsStatus == AccountingConfigurationStatus.error
                  ? Center(child: Text(provider.fiscalYearsError ?? 'Failed to load fiscal years'))
                  : provider.fiscalYearsStatus == AccountingConfigurationStatus.empty || provider.fiscalYearsByCompany.isEmpty
                      ? _noConfigView()
                      : provider.fiscalYearsStatus == AccountingConfigurationStatus.initial
                          ? const SizedBox.shrink()
                          : _buildFiscalYearsView(),
        );
      },
    );
  }

  Widget _buildFiscalYearsView() {
    final filtered = _filteredFiscalYears;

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
                    child: textFormField(
                      context: context,
                      controller: _searchController,
                      hint: 'Search by company or dates...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      onChanged: (_) => setState(() {}),
                      suffix: _searchController.text.isNotEmpty ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.clear_rounded, size: 20),
                      ) : null,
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
                        icon: Icon(
                          _filterExpansibleController.isExpanded
                              ? Icons.filter_alt_off_rounded
                              : Icons.filter_alt_rounded,
                          size: 20,
                        ),
                      ),
                    ),
                  );
                },
                bodyBuilder: (context, animation) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: SearchFilterDropdown(
                      isDense: false,
                      label: 'Status',
                      defaultValue: 'All Statuses',
                      values: const ['Active', 'Inactive', 'Closed'],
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
                controller: _filterExpansibleController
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
                final fy = filtered[index];
                return FiscalYearListTile(index: index + 1, fiscalYear: fy);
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
              const Icon(Icons.calendar_month_outlined, size: 60),
              const SizedBox(height: 12),
              Text(
                'No Fiscal Years Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'No fiscal years have been configured yet.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _openCreateModal(context),
                icon: const Icon(Icons.add),
                label: const Text('Add First Fiscal Year'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class FiscalYearListTile extends StatelessWidget {
  final int index;
  final FiscalYearModel fiscalYear;

  const FiscalYearListTile({super.key, required this.index, required this.fiscalYear});

  int get durationDays => fiscalYear.endDate.difference(fiscalYear.startDate).inDays + 1;

  Future<void> _openEditModal(BuildContext context) async {
    final provider = context.read<AccountingConfigurationProvider>();
    final companyUuid = provider.selectedCompanyUuid;
    if (companyUuid == null) return;

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AccountingConfigurationFiscalYearFormModal(
        mode: AccountingConfigurationFiscalYearFormMode.edit,
        companyUuid: companyUuid,
        initialFiscalYear: fiscalYear,
      ),
    );
  }

  void _openViewModal(BuildContext context) async {
    final provider = context.read<AccountingConfigurationProvider>();
    final companyUuid = provider.selectedCompanyUuid;
    if (companyUuid == null) return;

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AccountingConfigurationFiscalYearFormModal(
        mode: AccountingConfigurationFiscalYearFormMode.view,
        companyUuid: companyUuid,
        initialFiscalYear: fiscalYear,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel = fiscalYear.isClosed
        ? 'Closed'
        : fiscalYear.isActive
            ? 'Active'
            : 'Inactive';
    final statusColor = fiscalYear.isClosed
        ? AppTheme.secondaryColor
        : fiscalYear.isActive
            ? Colors.green
            : Colors.blueGrey;

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
        title: Wrap(
          alignment: WrapAlignment.start,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              fiscalYear.companyName,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            _statusBadge(context, label: statusLabel, color: statusColor),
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
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 16),
                        const SizedBox(width: 4),
                        RichText(
                          text: TextSpan(
                            text: DateFormat('dd MMM yyyy').format(fiscalYear.startDate),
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
                                text: DateFormat('dd MMM yyyy').format(fiscalYear.endDate),
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                )
                              )
                            ],
                          ),
                        )
                      ],
                    ),

                    const SizedBox(height: 8),

                    Row(
                      children: [
                        const Icon(Icons.timelapse_rounded, size: 16),
                        const SizedBox(width: 4),
                        TitleValueText(
                          title: 'Duration:',
                          value: '$durationDays days',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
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
            if (context.read<AccountingConfigurationProvider>().hasViewPermission) {
              items.add(
                PopupMenuItem(
                  onTap: () => _openViewModal(context),
                  child: const Text('View Details'),
                ),
              );
            }

            if (context.read<AccountingConfigurationProvider>().hasAuditViewPermission) {
              items.add(
                PopupMenuItem(
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      useSafeArea: true,
                      isScrollControlled: true,
                      builder: (context) => AccountingConfigHistoryByIdModal(
                        historyType: AccountingHistoryByIdType.fiscalYear,
                        id: fiscalYear.id,
                      ),
                    );
                  },
                  child: const Text('View Edit History'),
                ),
              );
            }

            if (context.read<AccountingConfigurationProvider>().hasEditPermission) {
              if (!fiscalYear.isClosed) {
                items.add(
                  PopupMenuItem(
                    onTap: () => _openEditModal(context),
                    child: const Text('Edit Fiscal Year'),
                  ),
                );
              }
            }

            if (context.read<AccountingConfigurationProvider>().hasDeletePermission) {
              if (!fiscalYear.isClosed) {
                items.add(
                  PopupMenuItem(
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (context) => _DeleteFiscalYearDialog(
                          fiscalYear: fiscalYear,
                          onDelete: () async {
                            await context.read<AccountingConfigurationProvider>().deleteFiscalYear(fiscalYearId: fiscalYear.id);
                            if (!context.mounted) return;
                            Navigator.pop(context);
                          },
                        ),
                      );
                    },
                    enabled: !fiscalYear.isActive,
                    child: const Text('Delete Fiscal Year'),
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

  Widget _statusBadge(BuildContext context, {required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
        color: color.withAlpha(40),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}

class _DeleteFiscalYearDialog extends StatelessWidget {
  final FiscalYearModel fiscalYear;
  final Function()? onDelete;

  const _DeleteFiscalYearDialog({required this.fiscalYear, this.onDelete});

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
        'Delete Fiscal Year',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppTheme.dangerColor),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Are you sure you want to delete this fiscal year?',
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
            child: RichText(
              text: TextSpan(
                text: DateFormat('dd MMM yyyy').format(fiscalYear.startDate),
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
                      text: DateFormat('dd MMM yyyy').format(fiscalYear.endDate),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      )
                  )
                ],
              ),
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
