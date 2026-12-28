import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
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
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/salary_advance_disburse_modal.dart';
import 'modals/salary_advance_form_modal.dart';
import 'modals/salary_advance_overview_modal.dart';
import 'modals/salary_advance_pay_period_modal.dart';
import 'utils/emergency_open_records_banner.dart';
import 'utils/salary_advance_utils.dart';
import '../../routes/app_navigation.dart';
import '../../utils/date_formats.dart';

class SalaryAdvanceManagement extends StatefulWidget {
  const SalaryAdvanceManagement({super.key});

  @override
  State<SalaryAdvanceManagement> createState() =>
      _SalaryAdvanceManagementState();
}

class _SalaryAdvanceManagementState extends State<SalaryAdvanceManagement> {
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterEmployeeSearchController =
      TextEditingController();
  final TextEditingController _filterPayPeriodSearchController =
      TextEditingController();
  final TextEditingController _filterStartDateController =
      TextEditingController();
  final TextEditingController _filterEndDateController =
      TextEditingController();

  DateTime? _filterStartDate;
  DateTime? _filterEndDate;

  Timer? _searchDebounce;
  Timer? _filterEmployeeSearchDebounce;
  Timer? _filterPayPeriodSearchDebounce;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged hook of its own (its
    // TextEditingController is only used internally for dropdown_button2's
    // client-side filtering of whatever page is already loaded) — listening
    // on the controller directly is what drives the actual server-side
    // `employee_search`/`pay_period_search` requests.
    _filterEmployeeSearchController.addListener(_onFilterEmployeeSearchChanged);
    _filterPayPeriodSearchController.addListener(
      _onFilterPayPeriodSearchChanged,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<SalaryAdvanceManagementProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'employee': _filterEmployeeSearchController,
            'payPeriod': _filterPayPeriodSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'employee': _filterEmployeeSearchController,
          'payPeriod': _filterPayPeriodSearchController,
        });
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterEmployeeSearchController.dispose();
    _filterPayPeriodSearchController.dispose();
    _filterStartDateController.dispose();
    _filterEndDateController.dispose();
    _searchDebounce?.cancel();
    _filterEmployeeSearchDebounce?.cancel();
    _filterPayPeriodSearchDebounce?.cancel();
    super.dispose();
  }

  void _onFilterEmployeeSearchChanged() {
    _filterEmployeeSearchDebounce?.cancel();
    _filterEmployeeSearchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (!mounted) return;
        context.read<SalaryAdvanceManagementProvider>().searchFilterEmployees(
          _filterEmployeeSearchController.text,
        );
      },
    );
  }

  void _onFilterPayPeriodSearchChanged() {
    _filterPayPeriodSearchDebounce?.cancel();
    _filterPayPeriodSearchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (!mounted) return;
        context.read<SalaryAdvanceManagementProvider>().searchFilterPayPeriods(
          _filterPayPeriodSearchController.text,
        );
      },
    );
  }

  Future<void> _refresh() async {
    final provider = context.read<SalaryAdvanceManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<SalaryAdvanceManagementProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<SalaryAdvanceManagementProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.salaryAdvanceManagementModelHistory,
        fallbackModelName: 'Salary Advance',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, int id) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<SalaryAdvanceManagementProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Salary Advance History',
            moduleHeaderWidget: Text(
              provider.historyById?.moduleData?.name ?? 'Salary Advance',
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

  Future<void> _openCreateModal(
    BuildContext context,
    SalaryAdvanceManagementProvider provider,
  ) async {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => SalaryAdvanceFormModal(defaultCompanyId: companyId),
    );

    if (result == null || !context.mounted) return;
    final created = await provider.createSalaryAdvance(result);
    // Like the web, land on the advance that was just made.
    final createdId = provider.lastCreatedAdvanceId;
    if (created && createdId != null) {
      _openDetails(createdId, companyId);
    }
  }

  void _openDetails(int advanceId, int? companyId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.salaryAdvanceManagementDetails,
      arguments: SalaryAdvanceDetailsArgs(
        advanceId: advanceId,
        companyId: companyId,
      ),
    );
  }

  /// "Export Reports" makes no API call: it opens the separate Advance Reports
  /// feature, which has its own catalogue, permission and screens.
  void _openReports() {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.salaryAdvanceReports,
    );
  }

  void _openPayPeriodModal(
    BuildContext context,
    SalaryAdvanceManagementProvider provider,
  ) {
    final companyId = provider.selectedCompanyId;
    if (companyId == null || provider.selectedPayPeriodId == null) return;
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (sheetContext) => SalaryAdvancePayPeriodModal(
        onOpenAdvance: (advanceId) {
          Navigator.pop(sheetContext);
          _openDetails(advanceId, companyId);
        },
      ),
    );
  }

  /// The list endpoint filters on dates only, so picking a pay period also
  /// fills the date range; mirror the provider's dates into the drawer fields.
  void _syncDateFields(SalaryAdvanceManagementProvider provider) {
    setState(() {
      _filterStartDateController.text = provider.selectedStartDate ?? '';
      _filterEndDateController.text = provider.selectedEndDate ?? '';
      _filterStartDate = DateTime.tryParse(provider.selectedStartDate ?? '');
      _filterEndDate = DateTime.tryParse(provider.selectedEndDate ?? '');
    });
  }

  void _confirmDelete(BuildContext context, SalaryAdvanceListItemModel item) {
    final provider = context.read<SalaryAdvanceManagementProvider>();
    showAppDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Salary Advance',
        subtitle: 'Are you sure you want to delete this salary advance?',
        content: Text(
          '${item.employeeName} — ${formatAmount(item.advanceAmount)}',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          await provider.deleteSalaryAdvance(item.id);
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  void _openOverviewModal(
    BuildContext context,
    SalaryAdvanceManagementProvider provider,
  ) {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => SalaryAdvanceOverviewModal(companyId: companyId),
    );
  }

  void _startBulkDisburse(SalaryAdvanceManagementProvider provider) {
    if (!provider.hasDisbursePermission) return;
    if (provider.selectableIds.isEmpty) {
      CustomToast.showToast(
        'No salary advances are waiting to be disbursed',
        type: ToastType.warning,
      );
      return;
    }
    provider.enterSelectionMode();
  }

  Future<void> _openDisburseModal(
    BuildContext context,
    SalaryAdvanceManagementProvider provider,
  ) async {
    final companyId = provider.selectedCompanyId;
    if (companyId == null || !provider.hasSelection) return;

    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => SalaryAdvanceBulkDisburseModal(
        companyId: companyId,
        items: [
          for (final item in provider.selectedItems)
            (
              id: item.id,
              employeeName: item.employeeName,
              employeeId: item.employeeId,
              periodName: item.recoveryPeriodName,
              outstanding: item.outstandingToDisburse,
            ),
        ],
        pickers: provider,
        onSubmit: provider.disburseSelected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryAdvanceManagementProvider>();
    final isSelecting = provider.isSelectionMode;

    return AppShell(
      currentRoute: AppRoutes.salaryAdvanceManagement,
      endDrawer: _buildFilters(),
      floatingActionButton: isSelecting
          ? BulkActionBar(
              actions: [
                ElevatedButton.icon(
                  onPressed: provider.hasSelection
                      ? () => _openDisburseModal(context, provider)
                      : null,
                  icon: const Icon(Icons.payments_outlined),
                  label: Text('Disburse Selected (${provider.selectedCount})'),
                ),
              ],
            )
          : _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: isSelecting
                        ? '${provider.selectedCount} Selected'
                        : 'Salary Advance Management',
                    subtitle: isSelecting
                        ? null
                        : provider.selectedCompany?.name,
                    appBarBottomWidget: PreferredSize(
                      preferredSize: Size.fromHeight(
                        kToolbarHeight + 6 + (isSelecting ? 28 : 0),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: EdgeInsets.only(
                              left: 16,
                              right: 16,
                              bottom: isSelecting ? 4 : 8,
                              top: 6,
                            ),
                            child: CustomTextFormField(
                              controller: _searchController,
                              hint: 'Search salary advances...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffix: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear',
                                      onPressed: _clearSearch,
                                      icon: const Icon(Icons.close_rounded),
                                    )
                                  : null,
                              suffixIcon: IconButton(
                                tooltip: 'Salary Advance Filters',
                                onPressed: () =>
                                    Scaffold.of(context).openEndDrawer(),
                                icon: Badge(
                                  isLabelVisible:
                                      provider.activeFilterCount > 0,
                                  label: Text('${provider.activeFilterCount}'),
                                  child: const Icon(Icons.filter_alt_rounded),
                                ),
                              ),
                              onChanged: (v) => _onSearchChanged(v ?? ''),
                              maxLines: 1,
                            ),
                          ),
                          if (isSelecting)
                            SelectionModeBar(
                              selectedCount: provider.selectedCount,
                              selectableCount: provider.selectableIds.length,
                              onToggleSelectAll: provider.toggleSelectAll,
                              onCancel: provider.exitSelectionMode,
                            ),
                        ],
                      ),
                    ),
                    actions: isSelecting
                        ? const []
                        : [
                            if (provider.hasOverviewPermission &&
                                provider.selectedCompany != null)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Advance Overview',
                                onPressed: () =>
                                    _openOverviewModal(context, provider),
                                icon: const Icon(
                                  Icons.insert_chart_outlined_rounded,
                                ),
                              ),
                            if (provider.selectedPayPeriodId != null &&
                                provider.selectedCompany != null)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Pay Period Detail',
                                onPressed: () =>
                                    _openPayPeriodModal(context, provider),
                                icon: const Icon(Icons.calculate_outlined),
                              ),
                            if (provider.hasDisbursePermission ||
                                provider.hasExportPermission)
                              PopupMenuButton(
                                tooltip: 'More',
                                style: IconButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                itemBuilder: (context) => [
                                  if (provider.hasDisbursePermission)
                                    PopupMenuItem(
                                      onTap: () => _startBulkDisburse(provider),
                                      child: const Text('Bulk Disburse'),
                                    ),
                                  if (provider.hasExportPermission)
                                    PopupMenuItem(
                                      onTap: _openReports,
                                      child: const Text('Export Reports'),
                                    ),
                                ],
                              ),
                          ],
                  ),

                  // Emergency requests waiting for an advance to be raised or
                  // disbursed, with a way to them. Silent without the emergency
                  // permission or when nothing is open.
                  if (provider.hasViewPermission &&
                      provider.selectedCompanyId != null &&
                      provider.listStatus != DataUiStatus.loading)
                    SliverToBoxAdapter(
                      child: EmergencyOpenRecordsBanner(
                        companyId: provider.selectedCompanyId!,
                        focus: EmergencyBannerFocus.advance,
                      ),
                    ),

                  if (provider.actionPermissionStatus == DataUiStatus.initial ||
                      provider.actionPermissionStatus == DataUiStatus.loading ||
                      provider.utilsStatus == DataUiStatus.loading ||
                      provider.listStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 150,
                      ),
                    ),
                  ] else if (!provider.hasViewPermission) ...[
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: NoPermissionDialog(
                        requiredPermission: PermissionCheckRequest(
                          PermissionFeature.salaryAdvanceManagement,
                          PermissionAction.view,
                        ),
                      ),
                    ),
                  ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            provider.utilsError ?? 'Failed to load filter data',
                          ),
                        ),
                      ),
                    ),
                  ] else if (provider.selectedCompany == null) ...[
                    _noCompanySelectedView(),
                  ] else if (provider.listStatus == DataUiStatus.error) ...[
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            provider.listError ??
                                'Failed to load salary advances',
                          ),
                        ),
                      ),
                    ),
                  ] else if (provider.listStatus == DataUiStatus.empty) ...[
                    _noItemsView(provider),
                  ] else if (provider.listStatus == DataUiStatus.initial) ...[
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
                  ] else ...[
                    _buildListView(provider.salaryAdvances, provider),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget? _buildFab(
    BuildContext context,
    SalaryAdvanceManagementProvider provider,
  ) {
    if (!provider.hasViewPermission) return null;

    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;
    final canShowModelHistory = provider.hasAuditViewModelPermission;

    if (provider.listStatus == DataUiStatus.loading) return null;

    if (provider.salaryAdvances.isNotEmpty &&
        provider.listStatus == DataUiStatus.loaded) {
      if (!canCreate && !canShowModelHistory) return null;
      return ExpandableFab(
        children: [
          if (canShowModelHistory)
            ActionButton(
              onPressed: () => _openModelHistoryModal(context),
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View Salary Advance History',
            ),
          if (canCreate)
            ActionButton(
              onPressed: () => _openCreateModal(context, provider),
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Salary Advance',
            ),
        ],
      );
    }

    if (canCreate) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: () => _openCreateModal(context, provider),
        tooltip: 'Create Salary Advance',
        child: const Icon(Icons.add_rounded),
      );
    }

    return null;
  }

  Widget _buildListView(
    List<SalaryAdvanceListItemModel> items,
    SalaryAdvanceManagementProvider provider,
  ) {
    return SliverMainAxisGroup(
      slivers: [
        SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final isSelectionMode = provider.isSelectionMode;
            return SelectableListItem(
              isSelectionMode: isSelectionMode,
              onRangeSelect: () => provider.selectRangeTo(
                items,
                item,
                idOf: (e) => e.id,
                isSelectable: provider.isItemSelectable,
                select: provider.toggleItemSelection,
              ),
              isSelected: provider.isSelected(item.id),
              isSelectable: provider.isItemSelectable(item),
              onTap: () => _openDetails(item.id, provider.selectedCompanyId),
              onLongPress: () => provider.startSelectionMode(item),
              onToggleSelected: () => provider.toggleItemSelection(item),
              child: SalaryAdvanceListCard(
                item: item,
                hasDeletePermission: provider.hasDeletePermission,
                hasAuditViewPermission: provider.hasAuditViewPermission,
                onDelete: isSelectionMode
                    ? null
                    : () => _confirmDelete(context, item),
                onViewHistory: isSelectionMode
                    ? null
                    : () => _openHistoryByIdModal(context, item.id),
              ),
            );
          },
        ),
        PagedListFooter(
          list: context.read<SalaryAdvanceManagementProvider>().list,
        ),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<SalaryAdvanceManagementProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 5,
              onReset: () {
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterEmployeeSearchController.clear();
                  _filterPayPeriodSearchController.clear();
                  _filterStartDateController.clear();
                  _filterEndDateController.clear();
                  _filterStartDate = null;
                  _filterEndDate = null;
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<SalaryAdvanceCompanyModel>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _filterCompanySearchController.clear();
                    _filterEmployeeSearchController.clear();
                    _filterPayPeriodSearchController.clear();
                    // A pay period (and the dates it filled) belongs to a company.
                    _syncDateFields(provider);
                  },
                ),

                EntityFilterDropdown<SalaryAdvanceEmployeeOptionModel>(
                  isDense: true,
                  label: 'Employee',
                  icon: Icons.badge_outlined,
                  width: filterWidth,
                  defaultValue: 'All Employees',
                  items: provider.filterEmployees,
                  displayText: employeeOptionDisplay,
                  idOf: (e) => e.employeeId,
                  selectedId: provider.selectedEmployeeId,
                  searchController: _filterEmployeeSearchController,
                  hasMore: provider.filterEmployeesHasMore,
                  isLoadingMore: provider.filterEmployeesLoadingMore,
                  onLoadMore: provider.loadMoreFilterEmployees,
                  onChanged: (id) {
                    provider.selectEmployee(id as String?);
                    _filterEmployeeSearchController.clear();
                  },
                ),

                EntityFilterDropdown<SalaryAdvanceStatusOption>(
                  isDense: true,
                  label: 'Status',
                  icon: Icons.rule_rounded,
                  width: filterWidth,
                  defaultValue: 'All Statuses',
                  items: provider.statusOptions,
                  displayText: (o) => o.label,
                  idOf: (o) => o.key,
                  selectedId: provider.selectedStatus,
                  onChanged: (id) => provider.selectStatus(id as String?),
                ),

                EntityFilterDropdown<SalaryAdvancePayPeriodModel>(
                  isDense: true,
                  label: 'Pay Period',
                  icon: Icons.calendar_month_outlined,
                  width: filterWidth,
                  defaultValue: 'All Pay Periods',
                  items: provider.filterPayPeriods,
                  displayText: payPeriodOptionDisplay,
                  idOf: (p) => p.id,
                  selectedId: provider.selectedPayPeriodId,
                  searchController: _filterPayPeriodSearchController,
                  hasMore: provider.filterPayPeriodsHasMore,
                  isLoadingMore: provider.filterPayPeriodsLoadingMore,
                  onLoadMore: provider.loadMoreFilterPayPeriods,
                  onChanged: (id) {
                    // Sets the date range synchronously, then fetches.
                    provider.selectPayPeriod(id as int?);
                    _syncDateFields(provider);
                    _filterPayPeriodSearchController.clear();
                  },
                ),

                CustomTextFormField(
                  isDense: true,
                  controller: _filterStartDateController,
                  label: 'Start Date',
                  hint: 'Select date',
                  isReadOnly: true,
                  suffixIcon: _filterStartDateController.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            setState(() {
                              _filterStartDate = null;
                              _filterStartDateController.clear();
                            });
                            provider.selectStartDate(null);
                          },
                        )
                      : const Icon(Icons.calendar_today_outlined, size: 18),
                  onTap: () async {
                    final picked = await showAppDatePicker(
                      context: context,
                      initialDate: _filterStartDate ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked == null) return;
                    final formatted = dateFormat('yyyy-MM-dd').format(picked);
                    setState(() {
                      _filterStartDate = picked;
                      _filterStartDateController.text = formatted;
                    });
                    if (context.mounted) {
                      unawaited(provider.selectStartDate(formatted));
                    }
                  },
                ),

                CustomTextFormField(
                  isDense: true,
                  controller: _filterEndDateController,
                  label: 'End Date',
                  hint: 'Select date',
                  isReadOnly: true,
                  suffixIcon: _filterEndDateController.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            setState(() {
                              _filterEndDate = null;
                              _filterEndDateController.clear();
                            });
                            provider.selectEndDate(null);
                          },
                        )
                      : const Icon(Icons.calendar_today_outlined, size: 18),
                  onTap: () async {
                    final picked = await showAppDatePicker(
                      context: context,
                      initialDate: _filterEndDate ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked == null) return;
                    final formatted = dateFormat('yyyy-MM-dd').format(picked);
                    setState(() {
                      _filterEndDate = picked;
                      _filterEndDateController.text = formatted;
                    });
                    if (context.mounted) {
                      unawaited(provider.selectEndDate(formatted));
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _noItemsView(SalaryAdvanceManagementProvider provider) {
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedEmployeeId != null ||
        provider.selectedPayPeriodId != null ||
        provider.selectedStatus != null ||
        provider.selectedStartDate != null ||
        provider.selectedEndDate != null;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered ? Icons.search_off_rounded : Icons.payments_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Salary Advances Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No salary advances found. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered &&
                  provider.hasCreatePermission &&
                  provider.selectedCompany != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Salary Advance'),
                ),
              ],
            ],
          ),
        ),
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
            'No Company Selected.\nSelect a company from filters to load Salary Advances.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

// ── Salary Advance List Card ───────────────────────────────────────────────

/// Plain content card — deliberately has no idea selection mode exists.
/// Selection (the checkbox, long-press-to-select, tap-to-toggle) is handled
/// entirely by wrapping this in `SelectableListItem`
/// (`lib/widgets/general/selection_mode_widgets.dart`) at the call site; to
/// hide the popup menu while selecting, the caller just passes
/// `onDelete`/`onViewHistory` as `null` rather than this widget taking an
/// `isSelectionMode` flag.
class SalaryAdvanceListCard extends StatelessWidget {
  final SalaryAdvanceListItemModel item;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const SalaryAdvanceListCard({
    super.key,
    required this.item,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final canDelete = hasDeletePermission && item.canDelete && onDelete != null;
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 0, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12, right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: 2,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 16,
                            runSpacing: 4,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              GenericChip(
                                label: item.employeeId,
                                color: AppTheme.secondaryColor,
                                fontSize: Theme.of(
                                  context,
                                ).textTheme.labelLarge?.fontSize,
                              ),

                              SolidColorChip(
                                label: salaryAdvanceStatusLabel(item.status),
                                color: salaryAdvanceStatusColor(item.status),
                                fontSize: Theme.of(
                                  context,
                                ).textTheme.labelLarge?.fontSize,
                              ),
                              // Its period's payroll is approved: open it to
                              // pay it as part of the salary.
                              if (item.canConvert)
                                GenericChip(
                                  label: 'Convert to salary',
                                  color: Colors.blue,
                                  fontSize: Theme.of(
                                    context,
                                  ).textTheme.labelLarge?.fontSize,
                                ),
                            ],
                          ),
                        ),
                        Text(
                          item.employeeName,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),

                if (canDelete || canViewHistory)
                  PopupMenuButton(
                    itemBuilder: (context) => [
                      if (canDelete)
                        PopupMenuItem(
                          onTap: () => onDelete?.call(),
                          child: const Text('Delete'),
                        ),
                      if (canViewHistory)
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                    ],
                  ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  // Wrap(
                  //   spacing: 8,
                  //   runSpacing: 4,
                  //   crossAxisAlignment: WrapCrossAlignment.center,
                  //   children: [
                  //     if (item.recoveryPeriodName.isNotEmpty)
                  //       GenericChip(
                  //         label: 'Recovery: ${item.recoveryPeriodName}',
                  //         color: Colors.blueGrey,
                  //         fontSize: Theme.of(
                  //           context,
                  //         ).textTheme.labelMedium?.fontSize,
                  //       ),
                  //     if (item.createdAt != null)
                  //       GenericChip(
                  //         label: 'Created ${formatDate(item.createdAt)}',
                  //         color: Colors.blueGrey,
                  //         fontSize: Theme.of(
                  //           context,
                  //         ).textTheme.labelMedium?.fontSize,
                  //       ),
                  //   ],
                  // ),

                  Text(
                    'Recovery: ${item.recoveryPeriodName}  •  Created: ${formatDate(item.createdAt)}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),

                  // Repaid in full from one salary now; only advances raised
                  // before that rule still carry installments.
                  Text(
                    isSinglePeriodAdvance(item.recoveryInstallments)
                        ? 'Advance: ${formatAmount(item.advanceAmount)}  •  Repaid in full from this salary'
                        : 'Advance: ${formatAmount(item.advanceAmount)}  •  Installment: ${formatAmount(item.installmentAmount)} × ${item.recoveryInstallments}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),

                  if (item.isPartiallyDisbursed)
                    Text(
                      'Disbursed: ${formatAmount(item.disbursedTotal)}  •  Left to disburse: ${formatAmount(item.outstandingToDisburse)}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: salaryAdvanceStatusColor(item.status),
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                  const SizedBox(height: 2),
                  LinearProgressIndicator(
                    borderRadius: BorderRadius.circular(6),
                    value: item.recoveredFraction,
                    minHeight: 6,
                    color: AppTheme.primaryColor,
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        TitleValueText(
                          title: 'Recovered: ',
                          value: formatAmount(item.totalRecovered),
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        TitleValueText(
                          title: 'Remaining Balance: ',
                          value: formatAmount(item.remainingBalance),
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
