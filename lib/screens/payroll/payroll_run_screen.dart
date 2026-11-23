import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/payroll_run_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/payroll_cost_center_modal.dart';
import 'modals/payroll_run_modals.dart';
import 'modals/payroll_run_simulation_modal.dart';
import 'utils/payroll_disbursement_utils.dart';
import 'utils/payroll_disbursement_widgets.dart';
import 'utils/payroll_run_widgets.dart';
import 'utils/tax_utils.dart' show TaxDateField;
import '../../routes/app_navigation.dart';

enum _RunMenu { costCenters, simulate, exportPayPeriod }

/// Payroll Run Management (`payroll-run-management`): a company's runs, newest
/// first, with a filter drawer (company, location, pay period, status, date
/// range).
///
/// The web's pipeline strip — runs and net pay per stage — is a bottom sheet
/// behind the app bar's pipeline icon; tapping a stage there filters the list.
/// The cost-centre icon (badged while employees are unassigned) opens the
/// Employee Cost Centres sheet; the menu holds Simulate Payroll and Export by
/// Pay Period; the FAB creates a run and opens the model history. A card opens
/// the run's page.
class PayrollRunScreen extends StatefulWidget {
  const PayrollRunScreen({super.key});

  @override
  State<PayrollRunScreen> createState() => _PayrollRunScreenState();
}

class _PayrollRunScreenState extends State<PayrollRunScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterLocationSearchController =
      TextEditingController();
  final TextEditingController _filterPayPeriodSearchController =
      TextEditingController();
  final TextEditingController _filterStatusSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _locationDebounce;
  Timer? _payPeriodDebounce;

  @override
  void initState() {
    super.initState();
    _filterLocationSearchController.addListener(_onLocationSearchChanged);
    _filterPayPeriodSearchController.addListener(_onPayPeriodSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<PayrollRunProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'location': _filterLocationSearchController,
            'payPeriod': _filterPayPeriodSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        restoreFilterPicks(restored['picks'], {
          'location': _filterLocationSearchController,
          'payPeriod': _filterPayPeriodSearchController,
        });
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _locationDebounce?.cancel();
    _payPeriodDebounce?.cancel();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterLocationSearchController.dispose();
    _filterPayPeriodSearchController.dispose();
    _filterStatusSearchController.dispose();
    super.dispose();
  }

  void _onLocationSearchChanged() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<PayrollRunProvider>().searchLocations(
        _filterLocationSearchController.text,
      );
    });
  }

  void _onPayPeriodSearchChanged() {
    _payPeriodDebounce?.cancel();
    _payPeriodDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<PayrollRunProvider>().searchPayPeriods(
        _filterPayPeriodSearchController.text,
      );
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<PayrollRunProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    if (provider.utilsStatus != DataUiStatus.loaded) {
      await provider.fetchUtils(force: true);
    } else {
      await provider.refresh();
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<PayrollRunProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<PayrollRunProvider>().clearSearch();
  }

  // ── Navigation ────────────────────────────────────────────────────────────

  Future<void> _openRun(int id) async {
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.payrollRunDetails,
      arguments: id,
    );
    if (!mounted) return;
    // Calculating, finalizing or deleting on the run's page changes its row.
    await context.read<PayrollRunProvider>().refresh();
  }

  Future<void> _openDisbursement(PayrollRunListItem run) async {
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.payrollDisbursementDetails,
      arguments: run.id,
    );
    if (!mounted) return;
    await context.read<PayrollRunProvider>().refresh();
  }

  // ── Sheets ────────────────────────────────────────────────────────────────

  Future<T?> _sheet<T>(Widget child) {
    return showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => child,
    );
  }

  void _openPipeline() => _sheet<void>(const PayrollRunPipelineSheet());

  void _openCostCenters() {
    final provider = context.read<PayrollRunProvider>();
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;
    showPayrollCostCenterSheet(
      context,
      companyId: companyId,
      onChanged: provider.refreshAccountingStatus,
    );
  }

  Future<void> _openCreate() async {
    final provider = context.read<PayrollRunProvider>();
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await _sheet<Map<String, dynamic>>(
      PayrollRunFormModal(companyId: company.id, companyName: company.name),
    );
    if (result == null || !mounted) return;
    final id = await provider.createRun(result);
    // A new run opens on its own page, where it is calculated.
    if (id != null && id > 0 && mounted) await _openRun(id);
  }

  void _openSimulate() {
    final company = context.read<PayrollRunProvider>().selectedCompany;
    if (company == null) return;
    _sheet<void>(
      PayrollRunSimulationModal(
        companyId: company.id,
        companyName: company.name,
      ),
    );
  }

  void _openModelHistory() {
    _sheet<void>(
      const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.payrollRunModelHistory,
        fallbackModelName: 'Payroll Run',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(PayrollRunListItem run) {
    _sheet<void>(
      Consumer<PayrollRunProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: run.id, force: true),
            title: 'Payroll Run History',
            moduleHeaderWidget: Text(
              '${run.runName} (${run.payPeriodName})',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  void _confirmDelete(PayrollRunListItem run) {
    final provider = context.read<PayrollRunProvider>();
    var busy = false;
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Payroll Run',
        subtitle: 'Are you sure you want to delete this payroll run?',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(
              run.runName,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              run.payPeriodName,
              style: Theme.of(dialogContext).textTheme.labelLarge,
            ),
          ],
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          await provider.deleteRun(run.id);
          if (dialogContext.mounted) Navigator.pop(dialogContext);
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRunProvider>();
    final status = provider.listStatus;
    final can = provider.permissions;
    final ready =
        provider.hasViewPermission && provider.selectedCompany != null;

    return AppShell(
      currentRoute: AppRoutes.payrollRun,
      endDrawer: _buildFilters(),
      floatingActionButton: _buildFab(provider),
      bottomNavBar: provider.runs.isNotEmpty
          ? PayrollPageBar(
              currentPage: provider.currentPage,
              totalPages: provider.totalPages,
              pageSize: provider.pageSize,
              isLoading: status == DataUiStatus.loading,
              onGoToPage: provider.goToPage,
              onPageSizeChanged: provider.changePageSize,
            )
          : null,
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            key: const PageStorageKey('payroll_run_list'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Payroll Runs',
                subtitle: provider.selectedCompany?.name,
                actions: [
                  if (ready) ...[
                    IconButton(
                      tooltip: 'Payroll pipeline',
                      onPressed: _openPipeline,
                      icon: Badge(
                        isLabelVisible: provider.selectedStatus != null,
                        smallSize: 8,
                        child: const Icon(Icons.account_tree_outlined),
                      ),
                    ),
                    PopupMenuButton<_RunMenu>(
                      // The cost centres' warning count is on the menu, as
                      // it was on the icon that used to sit beside it.
                      icon: Badge(
                        isLabelVisible: provider.unassignedCostCenterCount > 0,
                        smallSize: 8,
                        child: const Icon(Icons.more_vert_rounded),
                      ),
                      onSelected: (item) => switch (item) {
                        _RunMenu.costCenters => _openCostCenters(),
                        _RunMenu.simulate => _openSimulate(),
                        _RunMenu.exportPayPeriod => _sheet<void>(
                          const PayrollRunPayPeriodExportModal(),
                        ),
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: _RunMenu.costCenters,
                          child: Row(
                            spacing: 8,
                            children: [
                              const Text('Employee Cost Centres'),
                              if (provider.unassignedCostCenterCount > 0)
                                Badge(
                                  label: Text(
                                    '${provider.unassignedCostCenterCount}',
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (can.simulate)
                          const PopupMenuItem(
                            value: _RunMenu.simulate,
                            child: Text('Simulate Payroll'),
                          ),
                        if (can.canExport)
                          const PopupMenuItem(
                            value: _RunMenu.exportPayPeriod,
                            child: Text('Export by Pay Period'),
                          ),
                      ],
                    ),
                  ],
                ],
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      bottom: 8,
                      top: 6,
                    ),
                    child: _searchField(context, provider),
                  ),
                ),
              ),
              ..._statusSlivers(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchField(BuildContext context, PayrollRunProvider p) {
    return CustomTextFormField(
      controller: _searchController,
      hint: 'Search payroll runs...',
      prefixIcon: const Icon(Icons.search_rounded),
      suffix: _searchController.text.isNotEmpty
          ? IconButton(
              onPressed: _clearSearch,
              icon: const Icon(Icons.close_rounded),
            )
          : null,
      suffixIcon: IconButton(
        tooltip: 'Payroll Run Filters',
        onPressed: () => Scaffold.of(context).openEndDrawer(),
        icon: Badge(
          isLabelVisible: p.activeFilterCount > 0,
          label: Text('${p.activeFilterCount}'),
          child: const Icon(Icons.filter_alt_rounded),
        ),
      ),
      onChanged: (v) => _onSearchChanged(v ?? ''),
      maxLines: 1,
    );
  }

  Widget? _buildFab(PayrollRunProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;
    final can = provider.permissions;

    final actions = [
      if (can.auditViewModel)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Payroll Run History',
          onPressed: _openModelHistory,
        ),
      if (can.create && provider.selectedCompany != null)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Payroll Run',
          onPressed: _openCreate,
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(
      distance: 112,
      children: [
        for (final action in actions)
          ActionButton(
            onPressed: action.onPressed,
            icon: action.icon,
            color: action.color,
            tooltip: action.tooltip,
          ),
      ],
    );
  }

  List<Widget> _statusSlivers(PayrollRunProvider provider) {
    const skeleton = [
      SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
      ),
    ];
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.payrollRunManagement,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        PayrollListMessage(
          icon: Icons.error_outline_rounded,
          title: 'Could not load the filters',
          message: provider.utilsError ?? 'Failed to load filter data',
          action: OutlinedButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ];
    }
    if (provider.selectedCompany == null) {
      return const [
        PayrollListMessage(
          icon: Icons.apartment_rounded,
          title: 'No Company Selected',
          message:
              'There is no company you may run payroll for. Open the filters '
              'to choose one.',
        ),
      ];
    }

    final can = provider.permissions;
    final alert = provider.unassignedCostCenterCount > 0
        ? SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            sliver: SliverToBoxAdapter(
              child: PayrollCostCenterAlert(
                unassignedCount: provider.unassignedCostCenterCount,
                onAssign: can.create ? _openCostCenters : null,
              ),
            ),
          )
        : null;

    if (provider.listStatus == DataUiStatus.error) {
      return [
        PayrollListMessage(
          icon: Icons.error_outline_rounded,
          title: 'Could not load the payroll runs',
          message: provider.listError ?? 'Failed to load the payroll runs',
          action: OutlinedButton.icon(
            onPressed: provider.refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      final filtered =
          provider.searchQuery.isNotEmpty || provider.activeFilterCount > 0;
      return [
        ?alert,
        PayrollListMessage(
          icon: filtered ? Icons.search_off_rounded : Icons.receipt_long,
          title: filtered ? 'No Results Found' : 'No Payroll Runs',
          message: provider.selectedStatus != null
              ? 'No run is at this stage under the current filters.'
              : (filtered
                    ? 'No payroll runs match these filters.'
                    : 'No payroll run has been created for this company yet.'),
          action: !filtered && can.create
              ? OutlinedButton.icon(
                  onPressed: _openCreate,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create Payroll Run'),
                )
              : null,
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      ?alert,
      SliverPadding(
        padding: const EdgeInsets.only(top: 6, bottom: 72),
        sliver: SliverList.builder(
          itemCount: provider.runs.length,
          itemBuilder: (context, index) {
            final run = provider.runs[index];
            return PayrollRunListCard(
              run: run,
              onTap: () => _openRun(run.id),
              onDelete: can.delete && run.canDelete
                  ? () => _confirmDelete(run)
                  : null,
              onViewHistory: can.auditView ? () => _openHistoryById(run) : null,
              onDisburse: can.canPay && run.isApproved
                  ? () => _openDisbursement(run)
                  : null,
            );
          },
        ),
      ),
    ];
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<PayrollRunProvider>(
          builder: (context, provider, _) {
            final today = DateTime.now();
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 6,
              onReset: () {
                provider.resetFilters();
                _filterLocationSearchController.clear();
                _filterPayPeriodSearchController.clear();
                _filterStatusSearchController.clear();
                _searchController.clear();
                setState(() {});
              },
              children: [
                CompanyFilterDropdown<PayrollDisbursementCompany>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _filterLocationSearchController.clear();
                    _filterPayPeriodSearchController.clear();
                    _searchController.clear();
                  },
                ),
                EntityFilterDropdown<PayrollDisbursementLocation>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Location',
                  icon: Icons.place_outlined,
                  defaultValue: 'All Locations',
                  items: provider.filterLocations,
                  displayText: (l) => l.name,
                  idOf: (l) => l.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _filterLocationSearchController,
                  hasMore: provider.filterLocationsHasMore,
                  isLoadingMore: provider.filterLocationsLoadingMore,
                  onLoadMore: provider.loadMoreLocations,
                  onChanged: (id) {
                    provider.selectLocation(id as int?);
                    _filterLocationSearchController.clear();
                  },
                ),
                EntityFilterDropdown<PayrollDisbursementPayPeriod>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Pay Period',
                  icon: Icons.event_note_outlined,
                  defaultValue: 'All Pay Periods',
                  items: provider.filterPayPeriods,
                  displayText: payrollPeriodLabel,
                  idOf: (p) => p.id,
                  selectedId: provider.selectedPayPeriodId,
                  searchController: _filterPayPeriodSearchController,
                  hasMore: provider.filterPayPeriodsHasMore,
                  isLoadingMore: provider.filterPayPeriodsLoadingMore,
                  onLoadMore: provider.loadMorePayPeriods,
                  onChanged: (id) {
                    provider.selectPayPeriod(id as int?);
                    _filterPayPeriodSearchController.clear();
                  },
                ),
                EntityFilterDropdown<PayrollRunStatusOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  defaultValue: 'All Statuses',
                  items: provider.statusOptions,
                  displayText: (s) => s.label,
                  idOf: (s) => s.value,
                  selectedId: provider.selectedStatus,
                  searchController: _filterStatusSearchController,
                  filterLocally: true,
                  onChanged: (id) => provider.selectStatus(id as String?),
                ),
                TaxDateField(
                  isDense: true,
                  label: 'Start Date',
                  value: provider.startDate,
                  lastDate: provider.endDate ?? today,
                  onChanged: provider.setStartDate,
                ),
                TaxDateField(
                  isDense: true,
                  label: 'End Date',
                  value: provider.endDate,
                  firstDate: provider.startDate,
                  lastDate: today,
                  onChanged: provider.setEndDate,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// One payroll run in the list: its name, period and id, where it applies,
/// how many people and how much, how far the money has gone out (once
/// approved) and its status. The menu is absent when no action is permitted.
class PayrollRunListCard extends StatelessWidget {
  final PayrollRunListItem run;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;
  final VoidCallback? onDisburse;

  const PayrollRunListCard({
    super.key,
    required this.run,
    this.onTap,
    this.onDelete,
    this.onViewHistory,
    this.onDisburse,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = run.disbursement;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 0, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, right: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PayrollRunStatusChip(
                            status: run.status,
                            label: run.statusDisplay,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            run.runName.isEmpty ? '—' : run.runName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${run.payPeriodName.isEmpty ? '—' : run.payPeriodName}'
                            ' · #${run.id}',
                            style: theme.textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                  PopupMenuButton(
                    itemBuilder: (context) => [
                      PopupMenuItem(onTap: onTap, child: const Text('View')),
                      if (onDisburse != null)
                        PopupMenuItem(
                          onTap: onDisburse,
                          child: const Text('Disburse'),
                        ),
                      if (onDelete != null)
                        PopupMenuItem(
                          onTap: onDelete,
                          child: const Text('Delete'),
                        ),
                      if (onViewHistory != null)
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                    ],
                  ),
                ],
              ),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  spacing: 24,
                  runSpacing: 2,
                  children: [
                    TitleValueText(
                      title: 'Net Pay:',
                      value: payrollMoney(run.totalNetPay),
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Employees:',
                      value: '${run.totalEmployees}',
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Locations:',
                      value: run.locationNames.isEmpty
                          ? '—'
                          : run.locationNames,
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Created:',
                      value: payrollDate(run.createdAt),
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              if (progress != null)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: PayrollProgressSummary(
                    compact: true,
                    netTotal: progress.netTotal,
                    paidTotal: progress.paidTotal,
                    heldAmount: progress.heldAmount,
                    partialCount: progress.partialCount,
                    heldCount: progress.heldCount,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
