import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:nexora/utils/input_formatting.dart';
import 'package:provider/provider.dart';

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
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';

final NumberFormat _amountFormat = NumberFormat.decimalPatternDigits(
  decimalDigits: 2,
);

String _formatDate(DateTime? dt) {
  if (dt == null) return 'N/A';
  return DateFormat('MMM dd, yyyy').format(dt.toLocal());
}

String _formatAmount(String amount) {
  return _amountFormat.format(double.tryParse(amount) ?? 0);
}

Color salaryAdvanceStatusColor(String status) => switch (status) {
  'DRAFT' => Colors.blueGrey,
  'PENDING' => Colors.orange,
  'APPROVED' => Colors.teal,
  'DISBURSED' => Colors.blue,
  'PAID' => Colors.green,
  'RECOVERED' => AppTheme.primaryColor,
  'REJECTED' => AppTheme.dangerColor,
  'CANCELLED' => Colors.grey,
  _ => Colors.grey,
};

String employeeOptionDisplay(SalaryAdvanceEmployeeOptionModel e) =>
    '${e.fullName} (${e.employeeId})';

String payPeriodOptionDisplay(SalaryAdvancePayPeriodModel p) => p.periodName;

class SalaryAdvanceManagement extends StatefulWidget {
  const SalaryAdvanceManagement({super.key});

  @override
  State<SalaryAdvanceManagement> createState() =>
      _SalaryAdvanceManagementState();
}

class _SalaryAdvanceManagementState extends State<SalaryAdvanceManagement> {
  final TextEditingController _jumpController = TextEditingController();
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
    _jumpController.dispose();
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
    showModalBottomSheet(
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
    showModalBottomSheet(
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

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => SalaryAdvanceFormModal(defaultCompanyId: companyId),
    );

    if (result == null || !context.mounted) return;
    await context.read<SalaryAdvanceManagementProvider>().createSalaryAdvance(
      result,
    );
  }

  void _confirmDelete(BuildContext context, SalaryAdvanceListItemModel item) {
    final provider = context.read<SalaryAdvanceManagementProvider>();
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Salary Advance',
        subtitle: 'Are you sure you want to delete this salary advance?',
        content: Text(
          '${item.employeeName} — ${_formatAmount(item.advanceAmount)}',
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryAdvanceManagementProvider>();

    return AppShell(
      currentRoute: AppRoutes.salaryAdvanceManagement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.salaryAdvances.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Salary Advance Management',
                  subtitle: provider.selectedCompany?.name,
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 16,
                        right: 16,
                        bottom: 8,
                        top: 6,
                      ),
                      child: CustomTextFormField(
                        controller: _searchController,
                        hint: 'Search salary advances...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        onChanged: (v) => _onSearchChanged(v ?? ''),
                        maxLines: 1,
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Salary Advance Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                  ],
                ),

                if (provider.actionPermissionStatus == DataUiStatus.initial ||
                    provider.actionPermissionStatus == DataUiStatus.loading ||
                    provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 150),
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
        distance: 112,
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
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => SalaryAdvanceListCard(
          item: items[index],
          hasDeletePermission: provider.hasDeletePermission,
          hasAuditViewPermission: provider.hasAuditViewPermission,
          onDelete: () => _confirmDelete(context, items[index]),
          onViewHistory: () => _openHistoryByIdModal(context, items[index].id),
        ),
      ),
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
                    provider.selectPayPeriod(id as int?);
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
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _filterStartDate ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked == null) return;
                    final formatted = DateFormat('yyyy-MM-dd').format(picked);
                    setState(() {
                      _filterStartDate = picked;
                      _filterStartDateController.text = formatted;
                    });
                    if (context.mounted) provider.selectStartDate(formatted);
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
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _filterEndDate ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked == null) return;
                    final formatted = DateFormat('yyyy-MM-dd').format(picked);
                    setState(() {
                      _filterEndDate = picked;
                      _filterEndDateController.text = formatted;
                    });
                    if (context.mounted) provider.selectEndDate(formatted);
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
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Text(
                    '${item.employeeName} (${item.employeeId})',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SolidColorChip(
                        label: item.status,
                        color: salaryAdvanceStatusColor(item.status),
                        fontSize: Theme.of(
                          context,
                        ).textTheme.labelMedium?.fontSize,
                      ),
                      if (item.recoveryPeriodName.isNotEmpty)
                        GenericChip(
                          label: 'Recovery: ${item.recoveryPeriodName}',
                          color: Colors.blueGrey,
                          fontSize: Theme.of(
                            context,
                          ).textTheme.labelMedium?.fontSize,
                        ),
                      if (item.createdAt != null)
                        GenericChip(
                          label: 'Created ${_formatDate(item.createdAt)}',
                          color: Colors.blueGrey,
                          fontSize: Theme.of(
                            context,
                          ).textTheme.labelMedium?.fontSize,
                        ),
                    ],
                  ),

                  Text(
                    'Advance: ${_formatAmount(item.advanceAmount)}  •  Installment: ${_formatAmount(item.installmentAmount)} × ${item.recoveryInstallments}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(
                    'Remaining Balance: ${_formatAmount(item.remainingBalance)}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),

                  const SizedBox(height: 2),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: item.recoveredFraction,
                      minHeight: 6,
                      backgroundColor: Theme.of(context).dividerColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Recovered: ${_formatAmount(item.totalRecovered)} / ${_formatAmount(item.advanceAmount)}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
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
      ),
    );
  }
}

// ── Salary Advance Form Modal (create only) ─────────────────────────────────

class SalaryAdvanceFormModal extends StatefulWidget {
  final int? defaultCompanyId;

  const SalaryAdvanceFormModal({super.key, this.defaultCompanyId});

  @override
  State<SalaryAdvanceFormModal> createState() => _SalaryAdvanceFormModalState();
}

class _SalaryAdvanceFormModalState extends State<SalaryAdvanceFormModal> {
  final _advanceAmountController = TextEditingController();
  final _advanceDateController = TextEditingController();
  final _recoveryInstallmentsController = TextEditingController(text: '1');
  final _reasonController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _payPeriodSearchController = TextEditingController();

  Timer? _employeeSearchDebounce;
  Timer? _payPeriodSearchDebounce;

  DateTime? _advanceDate;
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedPayPeriodId;

  @override
  void initState() {
    super.initState();
    _selectedCompanyId = widget.defaultCompanyId;

    // See the matching comment in _SalaryAdvanceManagementState.initState —
    // SearchableDropdown's search box has no onChanged of its own, so the
    // actual server-side search request is driven by listening on the
    // controller directly.
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    _payPeriodSearchController.addListener(_onPayPeriodSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final companyId = _selectedCompanyId;
      if (companyId != null) {
        context.read<SalaryAdvanceManagementProvider>().loadFormEntities(
          companyId: companyId,
        );
      }
    });
  }

  void _onEmployeeSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<SalaryAdvanceManagementProvider>().searchFormEmployees(
        companyId: companyId,
        query: _employeeSearchController.text,
      );
    });
  }

  void _onPayPeriodSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _payPeriodSearchDebounce?.cancel();
    _payPeriodSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<SalaryAdvanceManagementProvider>().searchFormPayPeriods(
        companyId: companyId,
        query: _payPeriodSearchController.text,
      );
    });
  }

  @override
  void dispose() {
    _advanceAmountController.dispose();
    _advanceDateController.dispose();
    _recoveryInstallmentsController.dispose();
    _reasonController.dispose();
    _remarksController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _payPeriodSearchController.dispose();
    _employeeSearchDebounce?.cancel();
    _payPeriodSearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _onCompanyChanged(int? id) async {
    if (id == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = id;
      _selectedEmployeeId = null;
      _selectedPayPeriodId = null;
    });
    _employeeSearchController.clear();
    _payPeriodSearchController.clear();
    if (id != null) {
      await context.read<SalaryAdvanceManagementProvider>().loadFormEntities(
        companyId: id,
      );
    }
  }

  Future<void> _pickAdvanceDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _advanceDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _advanceDate = picked;
      _advanceDateController.text = DateFormat('yyyy-MM-dd').format(picked);
    });
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'employee': _selectedEmployeeId,
      'advance_amount':
          double.tryParse(_advanceAmountController.text.trim()) ?? 0,
      'advance_date': _advanceDateController.text.trim(),
      'recovery_installments':
          int.tryParse(_recoveryInstallmentsController.text.trim()) ?? 1,
      'recovery_start_period': _selectedPayPeriodId,
      'reason': _reasonController.text.trim(),
      'remarks': _remarksController.text.trim(),
    };
  }

  void _submit() {
    if (_selectedCompanyId == null) {
      CustomToast.showToast('Please select a company', type: ToastType.warning);
      return;
    }
    if (_selectedEmployeeId == null) {
      CustomToast.showToast(
        'Please select an employee',
        type: ToastType.warning,
      );
      return;
    }
    final amount = double.tryParse(_advanceAmountController.text.trim());
    if (amount == null || amount <= 0) {
      CustomToast.showToast(
        'Please enter a valid advance amount',
        type: ToastType.warning,
      );
      return;
    }
    if (_advanceDate == null) {
      CustomToast.showToast(
        'Please select an advance date',
        type: ToastType.warning,
      );
      return;
    }
    final installments = int.tryParse(
      _recoveryInstallmentsController.text.trim(),
    );
    if (installments == null || installments < 1) {
      CustomToast.showToast(
        'Please enter valid recovery installments',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedPayPeriodId == null) {
      CustomToast.showToast(
        'Please select a recovery start period',
        type: ToastType.warning,
      );
      return;
    }
    if (_reasonController.text.trim().isEmpty) {
      CustomToast.showToast('Please enter a reason', type: ToastType.warning);
      return;
    }

    Navigator.pop(context, _buildPayload());
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.add_circle_outline_rounded,
              title: 'Create Salary Advance',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<SalaryAdvanceManagementProvider>();

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          CompanyFilterDropdown<SalaryAdvanceCompanyModel>(
            isRequired: true,
            items: provider.filterCompanies,
            displayText: (c) => c.name,
            idOf: (c) => c.id,
            selectedId: _selectedCompanyId,
            searchController: _companySearchController,
            onChanged: (id) => _onCompanyChanged(id as int?),
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<SalaryAdvanceEmployeeOptionModel>(
            isRequired: true,
            label: 'Employee',
            icon: Icons.badge_outlined,
            defaultValue: 'Select Employee',
            enabled: _selectedCompanyId != null,
            items: provider.formEmployees,
            displayText: employeeOptionDisplay,
            idOf: (e) => e.employeeId,
            selectedId: _selectedEmployeeId,
            searchController: _employeeSearchController,
            isLoading: provider.formEmployeesLoading,
            hasMore: provider.formEmployeesHasMore,
            isLoadingMore: provider.formEmployeesLoadingMore,
            onLoadMore: _selectedCompanyId == null
                ? null
                : () => provider.loadMoreFormEmployees(
                    companyId: _selectedCompanyId!,
                  ),
            onChanged: (id) {
              setState(() => _selectedEmployeeId = id as String?);
              _employeeSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _advanceAmountController,
            label: 'Advance Amount',
            hint: 'e.g. 40000',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces(decimalPlaces: 3)],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _advanceDateController,
            label: 'Advance Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickAdvanceDate,
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<SalaryAdvancePayPeriodModel>(
            isRequired: true,
            label: 'Recovery Start Period',
            icon: Icons.calendar_month_outlined,
            defaultValue: 'Select Pay Period',
            enabled: _selectedCompanyId != null,
            items: provider.formPayPeriods,
            displayText: payPeriodOptionDisplay,
            idOf: (p) => p.id,
            selectedId: _selectedPayPeriodId,
            searchController: _payPeriodSearchController,
            isLoading: provider.formPayPeriodsLoading,
            hasMore: provider.formPayPeriodsHasMore,
            isLoadingMore: provider.formPayPeriodsLoadingMore,
            onLoadMore: _selectedCompanyId == null
                ? null
                : () => provider.loadMoreFormPayPeriods(
                    companyId: _selectedCompanyId!,
                  ),
            onChanged: (id) {
              setState(() => _selectedPayPeriodId = id as int?);
              _payPeriodSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _recoveryInstallmentsController,
            label: 'Recovery Installments',
            hint: 'e.g. 1',
            textInputType: TextInputType.number,
            inputFormatters: [InputFormatting.digitsOnly],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _reasonController,
            label: 'Reason',
            hint: 'e.g. Personal financial requirements',
            minLines: 3,
            maxLines: 7,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _remarksController,
            label: 'Remarks',
            hint: 'Optional remarks',
            minLines: 2,
            maxLines: 5,
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.save_rounded),
            label: const Text('Create Salary Advance'),
          ),
        ],
      ),
    );
  }
}
