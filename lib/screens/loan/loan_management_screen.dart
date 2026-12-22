import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/loan/loan_management_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../providers/loanProviders/loan_management_provider.dart';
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
import '../salaryAdvance/utils/salary_advance_utils.dart'
    show formatAmount, formatDate;
import 'modals/loan_disburse_modal.dart';
import 'modals/loan_form_modal.dart';
import 'modals/loan_overview_modal.dart';
import 'modals/loan_pay_period_modal.dart';
import 'utils/loan_utils.dart';
import '../../routes/app_navigation.dart';
import '../../utils/date_formats.dart';

/// Loan Management: every loan of a company — filtered, searched and paged —
/// with create, delete, audit history, bulk disburse, the company's Loan
/// Overview and a Pay Period Detail panel.
///
/// It is the twin of Salary Advance Management and works the same way: tapping
/// a card opens the loan's own page (`LoanDetailsScreen`), where it is edited,
/// submitted, disbursed and so on; a successful create opens the new loan, as
/// the web does.
class LoanManagementScreen extends StatefulWidget {
  const LoanManagementScreen({super.key});

  @override
  State<LoanManagementScreen> createState() => _LoanManagementScreenState();
}

class _LoanManagementScreenState extends State<LoanManagementScreen> {
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterEmployeeSearchController =
      TextEditingController();
  final TextEditingController _filterLoanTypeSearchController =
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
    // SearchableDropdown's search box has no onChanged hook of its own — the
    // server-side employee / pay period search is driven by listening on the
    // controller directly.
    _filterEmployeeSearchController.addListener(_onFilterEmployeeSearchChanged);
    _filterPayPeriodSearchController.addListener(
      _onFilterPayPeriodSearchChanged,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<LoanManagementProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'employee': _filterEmployeeSearchController,
            'loanType': _filterLoanTypeSearchController,
            'payPeriod': _filterPayPeriodSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'employee': _filterEmployeeSearchController,
          'loanType': _filterLoanTypeSearchController,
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
    _filterLoanTypeSearchController.dispose();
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
        context.read<LoanManagementProvider>().searchFilterEmployees(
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
        context.read<LoanManagementProvider>().searchFilterPayPeriods(
          _filterPayPeriodSearchController.text,
        );
      },
    );
  }

  Future<void> _refresh() async {
    final provider = context.read<LoanManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<LoanManagementProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<LoanManagementProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.loanManagementModelHistory,
        fallbackModelName: 'Loan',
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
      builder: (context) => Consumer<LoanManagementProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Loan History',
            moduleHeaderWidget: Text(
              provider.historyById?.moduleData?.name ?? 'Loan',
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
    LoanManagementProvider provider,
  ) async {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => LoanFormModal(defaultCompanyId: companyId),
    );

    if (result == null || !context.mounted) return;
    final created = await provider.createLoan(result);
    // Like the web, land on the loan that was just made.
    final createdId = provider.lastCreatedLoanId;
    if (created && createdId != null) {
      _openDetails(createdId, companyId);
    }
  }

  void _openDetails(int loanId, int? companyId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.loanManagementDetails,
      arguments: LoanDetailsArgs(loanId: loanId, companyId: companyId),
    );
  }

  /// "Export Reports" makes no API call: it opens the separate Loan Reports
  /// feature, which has its own catalogue, permission and screens.
  void _openReports() {
    AppRoutes.navigatorKey.currentState?.pushNamed(AppRoutes.loanReports);
  }

  void _openPayPeriodModal(
    BuildContext context,
    LoanManagementProvider provider,
  ) {
    final companyId = provider.selectedCompanyId;
    if (companyId == null || provider.selectedPayPeriodId == null) return;
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (sheetContext) => LoanPayPeriodModal(
        onOpenLoan: (loanId) {
          Navigator.pop(sheetContext);
          _openDetails(loanId, companyId);
        },
      ),
    );
  }

  /// A pay period and a date range are alternatives (the backend lists a
  /// period's loans by the period's own dates), so picking one clears the
  /// other in the provider; mirror that into the drawer's date fields.
  void _syncDateFields(LoanManagementProvider provider) {
    setState(() {
      _filterStartDateController.text = provider.selectedStartDate ?? '';
      _filterEndDateController.text = provider.selectedEndDate ?? '';
      _filterStartDate = DateTime.tryParse(provider.selectedStartDate ?? '');
      _filterEndDate = DateTime.tryParse(provider.selectedEndDate ?? '');
    });
  }

  void _confirmDelete(BuildContext context, LoanListItemModel item) {
    final provider = context.read<LoanManagementProvider>();
    showAppDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Loan Request',
        subtitle: 'Are you sure you want to delete this loan request?',
        content: Text(
          '${item.employeeName} — ${formatAmount(item.loanAmount)}',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          await provider.deleteLoan(item.id);
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  void _openOverviewModal(
    BuildContext context,
    LoanManagementProvider provider,
  ) {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => LoanOverviewModal(companyId: companyId),
    );
  }

  void _startBulkDisburse(LoanManagementProvider provider) {
    if (!provider.hasDisbursePermission) return;
    if (provider.selectableIds.isEmpty) {
      CustomToast.showToast(
        'No approved loans available to disburse',
        type: ToastType.warning,
      );
      return;
    }
    provider.enterSelectionMode();
  }

  Future<void> _openDisburseModal(
    BuildContext context,
    LoanManagementProvider provider,
  ) async {
    final companyId = provider.selectedCompanyId;
    if (companyId == null || !provider.hasSelection) return;

    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => LoanBulkDisburseModal(
        companyId: companyId,
        items: provider.selectedItems,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LoanManagementProvider>();
    final isSelecting = provider.isSelectionMode;

    return AppShell(
      currentRoute: AppRoutes.loanManagement,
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
                        : 'Loan Management',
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
                              hint: 'Search employee, loan type, status...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffix: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear',
                                      onPressed: _clearSearch,
                                      icon: const Icon(Icons.close_rounded),
                                    )
                                  : null,
                              suffixIcon: IconButton(
                                tooltip: 'Loan Filters',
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
                            if (provider.hasViewPermission &&
                                provider.selectedCompany != null)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Loan Overview',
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
                          PermissionFeature.loanManagement,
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
                            provider.listError ?? 'Failed to load loans',
                          ),
                        ),
                      ),
                    ),
                  ] else if (provider.listStatus == DataUiStatus.empty) ...[
                    _noItemsView(provider),
                  ] else if (provider.listStatus == DataUiStatus.initial) ...[
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
                  ] else ...[
                    _buildListView(provider.loans, provider),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget? _buildFab(BuildContext context, LoanManagementProvider provider) {
    if (!provider.hasViewPermission) return null;

    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;
    final canShowModelHistory = provider.hasAuditViewModelPermission;

    if (provider.listStatus == DataUiStatus.loading) return null;

    if (provider.loans.isNotEmpty &&
        provider.listStatus == DataUiStatus.loaded) {
      if (!canCreate && !canShowModelHistory) return null;
      return ExpandableFab(
        children: [
          if (canShowModelHistory)
            ActionButton(
              onPressed: () => _openModelHistoryModal(context),
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View Loan History',
            ),
          if (canCreate)
            ActionButton(
              onPressed: () => _openCreateModal(context, provider),
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Loan Request',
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
        tooltip: 'Create Loan Request',
        child: const Icon(Icons.add_rounded),
      );
    }

    return null;
  }

  Widget _buildListView(
    List<LoanListItemModel> items,
    LoanManagementProvider provider,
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
              child: LoanListCard(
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
        PagedListFooter(list: provider.list),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600
            ? 300.0
            : constraints.maxWidth;
        return Consumer<LoanManagementProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 6,
              onReset: () {
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterEmployeeSearchController.clear();
                  _filterLoanTypeSearchController.clear();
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
                    _filterLoanTypeSearchController.clear();
                    _filterPayPeriodSearchController.clear();
                    // Everything below the company belongs to it.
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

                EntityFilterDropdown<LoanTypeOptionModel>(
                  isDense: true,
                  label: 'Loan Type',
                  icon: Icons.category_outlined,
                  width: filterWidth,
                  defaultValue: 'All Loan Types',
                  filterLocally: true,
                  items: provider.filterLoanTypes,
                  displayText: loanTypeOptionDisplay,
                  idOf: (t) => t.id,
                  selectedId: provider.selectedLoanTypeId,
                  searchController: _filterLoanTypeSearchController,
                  onChanged: (id) {
                    provider.selectLoanType(id as int?);
                    _filterLoanTypeSearchController.clear();
                  },
                ),

                EntityFilterDropdown<SalaryAdvancePayPeriodModel>(
                  isDense: true,
                  label: 'Pay Period',
                  icon: Icons.calendar_month_outlined,
                  width: filterWidth,
                  defaultValue: 'All Pay Periods',
                  items: provider.filterPayPeriods,
                  displayText: (p) => p.periodName,
                  idOf: (p) => p.id,
                  selectedId: provider.selectedPayPeriodId,
                  searchController: _filterPayPeriodSearchController,
                  hasMore: provider.filterPayPeriodsHasMore,
                  isLoadingMore: provider.filterPayPeriodsLoadingMore,
                  onLoadMore: provider.loadMoreFilterPayPeriods,
                  onChanged: (id) {
                    // A pay period replaces the date range.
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
                    if (!context.mounted) return;
                    unawaited(provider.selectStartDate(formatted));
                    // Choosing dates drops the pay period they replace.
                    _filterPayPeriodSearchController.clear();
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
                    if (!context.mounted) return;
                    unawaited(provider.selectEndDate(formatted));
                    _filterPayPeriodSearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _noItemsView(LoanManagementProvider provider) {
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedEmployeeId != null ||
        provider.selectedLoanTypeId != null ||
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
                isFiltered
                    ? Icons.search_off_rounded
                    : Icons.account_balance_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Loans Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No loans found. Create the first one.',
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
                  label: const Text('Create Loan Request'),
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
            'No Company Selected.\nSelect a company from filters to load Loans.',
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

// ── Loan List Card ──────────────────────────────────────────────────────────

/// Plain content card — deliberately has no idea selection mode exists.
/// Selection (the checkbox, long-press-to-select, tap-to-toggle) is handled
/// entirely by wrapping this in `SelectableListItem`
/// (`lib/widgets/general/selection_mode_widgets.dart`) at the call site; to hide
/// the popup menu while selecting, the caller passes `onDelete` /
/// `onViewHistory` as `null` rather than this widget taking a flag.
class LoanListCard extends StatelessWidget {
  final LoanListItemModel item;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const LoanListCard({
    super.key,
    required this.item,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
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
                                fontSize: textTheme.labelLarge?.fontSize,
                              ),
                              SolidColorChip(
                                label: loanStatusLabel(item.status),
                                color: loanStatusColor(item.status),
                                fontSize: textTheme.labelLarge?.fontSize,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          item.employeeName,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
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
                  Text(
                    '${item.loanTypeName.isEmpty ? 'Loan' : item.loanTypeName}  •  Interest: ${formatPercent(item.interestRate)}  •  ${formatDate(item.loanDate)}',
                    style: textTheme.labelLarge,
                  ),
                  Text(
                    'Loan: ${formatAmount(item.loanAmount)}  •  ${item.totalInstallments} × ${formatAmount(item.installmentAmount)}',
                    style: textTheme.labelLarge,
                  ),
                  const SizedBox(height: 2),
                  LinearProgressIndicator(
                    borderRadius: BorderRadius.circular(6),
                    value: item.repaidFraction,
                    minHeight: 6,
                    color: item.repaidFraction >= 1
                        ? Colors.green
                        : AppTheme.primaryColor,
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
                          title: 'Paid: ',
                          value: formatAmount(item.totalPaid),
                          style: textTheme.labelMedium,
                        ),
                        TitleValueText(
                          title: 'Remaining: ',
                          value: formatAmount(item.remainingBalance),
                          style: textTheme.labelMedium,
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
