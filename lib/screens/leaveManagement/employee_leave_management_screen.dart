import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/leaveManagementProviders/employee_leave_management_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/employee_leave_bulk_action_dialogs.dart';
import 'modals/employee_leave_export_modal.dart';
import 'modals/employee_leave_form_modal.dart';
import 'utils/employee_leave_management_utils.dart';

enum _EmployeeLeaveMenuAction { exportSummary, bulkApproveReject }

class EmployeeLeaveManagementScreen extends StatefulWidget {
  const EmployeeLeaveManagementScreen({super.key});

  @override
  State<EmployeeLeaveManagementScreen> createState() =>
      _EmployeeLeaveManagementScreenState();
}

class _EmployeeLeaveManagementScreenState
    extends State<EmployeeLeaveManagementScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _leavePolicySearchController = TextEditingController();
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;
  Timer? _searchDebounce;
  Timer? _locationSearchDebounce;
  Timer? _employeeSearchDebounce;
  Timer? _leavePolicySearchDebounce;

  @override
  void initState() {
    super.initState();
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    _leavePolicySearchController.addListener(_onLeavePolicySearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<EmployeeLeaveManagementProvider>();
      provider.resetDataAndState();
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
    _locationSearchDebounce?.cancel();
    _employeeSearchDebounce?.cancel();
    _leavePolicySearchDebounce?.cancel();
    _jumpController.dispose();
    _searchController.dispose();
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _employeeSearchController.dispose();
    _leavePolicySearchController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  void _onEmployeeSearchChanged() {
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<EmployeeLeaveManagementProvider>().searchFilterEmployees(
        _employeeSearchController.text,
      );
    });
  }

  void _onLeavePolicySearchChanged() {
    _leavePolicySearchDebounce?.cancel();
    _leavePolicySearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<EmployeeLeaveManagementProvider>().searchFilterLeavePolicies(
        _leavePolicySearchController.text,
      );
    });
  }

  void _onLocationSearchChanged(String query) {
    _locationSearchDebounce?.cancel();
    _locationSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<EmployeeLeaveManagementProvider>().searchFilterLocations(
        query,
      );
    });
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<EmployeeLeaveManagementProvider>().handleSearch(query);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<EmployeeLeaveManagementProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeeLeaveManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeLeaveManagementModelHistory,
        fallbackModelName: 'Employee Leave Request',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(int leaveRequestId) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<EmployeeLeaveManagementProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(
            leaveRequestId: leaveRequestId,
            force: true,
          ),
          title: 'Leave Request History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.employeeName ?? 'Leave Request',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  void _openExportSummary(EmployeeLeaveManagementProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => EmployeeLeaveExportSummaryModal(
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
  }

  void _handleMenuAction(
    _EmployeeLeaveMenuAction action,
    EmployeeLeaveManagementProvider provider,
  ) {
    switch (action) {
      case _EmployeeLeaveMenuAction.exportSummary:
        _openExportSummary(provider);
        break;
      case _EmployeeLeaveMenuAction.bulkApproveReject:
        provider.startBulkSelection();
        break;
    }
  }

  Future<void> _confirmBulkAction(
    EmployeeLeaveBulkAction action,
    EmployeeLeaveManagementProvider provider,
  ) async {
    if (!provider.hasSelection) {
      CustomToast.showToast(
        'Select at least one leave request',
        type: ToastType.warning,
      );
      return;
    }
    final comments = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => EmployeeLeaveBulkActionConfirmationModal(
        action: action,
        requests: provider.selectedRequestItems,
      ),
    );
    if (comments == null || !mounted) return;

    final result = await provider.performBulkAction(
      action: action,
      comments: comments,
    );
    if (result == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) =>
          EmployeeLeaveBulkActionResultsDialog(result: result),
    );
  }

  Future<void> _openCreateModal(
    EmployeeLeaveManagementProvider provider,
  ) async {
    provider.resetFormState();
    final result = await showModalBottomSheet<EmployeeLeaveFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeLeaveFormModal.create(
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
    if (result == null || !mounted) return;
    await provider.createLeaveRequest(
      employeeId: result.employeeId,
      leavePolicyId: result.leavePolicyId,
      leaveStartDate: result.leaveStartDate,
      leaveEndDate: result.leaveEndDate,
      leaveReason: result.leaveReason,
      documents: result.newDocuments,
    );
  }

  void _openDetails(int leaveRequestId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeeLeaveManagementDetails,
      arguments: leaveRequestId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeLeaveManagementProvider>();
    final isSelecting = provider.isSelectionMode;

    return AppShell(
      currentRoute: AppRoutes.employeeLeaveManagement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.leaveRequests.isEmpty
          ? null
          : PaginationNavigationWidget(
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
            ),
      floatingActionButton: isSelecting
          ? _buildBulkActionBar(provider)
          : _buildFab(provider),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: isSelecting
                    ? '${provider.selectedCount} Selected'
                    : 'Employee Leave Management',
                subtitle: isSelecting ? null : provider.selectedCompany?.name,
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
                          top: 6,
                          bottom: isSelecting ? 4 : 8,
                        ),
                        child: CustomTextFormField(
                          controller: _searchController,
                          hint: 'Search leave requests...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                ),
                          suffixIcon: IconButton(
                            tooltip: 'Employee Leave Filters',
                            onPressed: () =>
                                Scaffold.of(context).openEndDrawer(),
                            icon: const Icon(Icons.filter_alt_rounded),
                          ),
                          onChanged: (value) => _onSearchChanged(value ?? ''),
                          maxLines: 1,
                        ),
                      ),
                      if (isSelecting)
                        SelectionModeBar(
                          selectedCount: provider.selectedCount,
                          selectableCount: provider.selectionBarSelectableCount,
                          onToggleSelectAll: provider.toggleSelectAll,
                          onCancel: provider.cancelSelectionMode,
                        ),
                    ],
                  ),
                ),
                actions: isSelecting
                    ? const []
                    : [
                        if (provider.hasExportPermission ||
                            provider.hasBulkPermission)
                          PopupMenuButton<_EmployeeLeaveMenuAction>(
                            tooltip: 'More',
                            onSelected: (action) =>
                                _handleMenuAction(action, provider),
                            itemBuilder: (context) => [
                              if (provider.hasExportPermission)
                                const PopupMenuItem(
                                  value: _EmployeeLeaveMenuAction.exportSummary,
                                  child: ListTile(
                                    leading: Icon(
                                      Icons.picture_as_pdf_outlined,
                                    ),
                                    title: Text('Export Summary'),
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              if (provider.hasBulkPermission)
                                const PopupMenuItem(
                                  value: _EmployeeLeaveMenuAction
                                      .bulkApproveReject,
                                  child: ListTile(
                                    leading: Icon(Icons.rule_rounded),
                                    title: Text('Bulk Approve/Reject'),
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                            ],
                          ),
                      ],
              ),
              ..._buildBodySlivers(provider),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers(EmployeeLeaveManagementProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading ||
        provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 7, itemHeight: 142),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.employeeLeaveManagement,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [_messageSliver(provider.utilsError ?? 'Failed to load filters')];
    }
    if (provider.selectedCompany == null) {
      return [
        _messageSliver(
          'No company selected. Open filters and select a company to load '
          'leave requests.',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.error) {
      return [
        _messageSliver(
          provider.listError ?? 'Failed to load employee leave requests',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      return [_emptySliver(provider)];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [_buildList(provider)];
  }

  Widget _buildBulkActionBar(EmployeeLeaveManagementProvider provider) {
    final isLoading = provider.bulkActionStatus == DataUiStatus.loading;
    return BulkActionBar(
      actions: [
        ElevatedButton.icon(
          onPressed: provider.hasSelection && !isLoading
              ? () => _confirmBulkAction(
                  EmployeeLeaveBulkAction.approve,
                  provider,
                )
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade700,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.done_all_rounded),
          label: Text('Approve (${provider.selectedCount})'),
        ),
        ElevatedButton.icon(
          onPressed: provider.hasSelection && !isLoading
              ? () =>
                    _confirmBulkAction(EmployeeLeaveBulkAction.reject, provider)
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.dangerColor,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.block_rounded),
          label: Text('Reject (${provider.selectedCount})'),
        ),
      ],
    );
  }

  Widget? _buildFab(EmployeeLeaveManagementProvider provider) {
    if (!provider.hasViewPermission ||
        provider.permissionStatus != DataUiStatus.loaded) {
      return null;
    }
    final canCreate = provider.hasCreatePermission;
    final canViewAudit = provider.hasAuditViewModelPermission;
    final actionCount = (canCreate ? 1 : 0) + (canViewAudit ? 1 : 0);
    if (actionCount == 0) return null;
    if (actionCount == 1) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: canCreate
            ? () => _openCreateModal(provider)
            : _openModelHistory,
        tooltip: canCreate ? 'Create Leave Request' : 'View Audit History',
        child: Icon(canCreate ? Icons.add_rounded : Icons.history_rounded),
      );
    }
    return ExpandableFab(
      distance: 112,
      children: [
        ActionButton(
          onPressed: _openModelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Employee Leave Audit History',
        ),
        ActionButton(
          onPressed: () => _openCreateModal(provider),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Leave Request',
        ),
      ],
    );
  }

  Widget _buildList(EmployeeLeaveManagementProvider provider) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 72),
      sliver: SliverList.builder(
        itemCount: provider.leaveRequests.length,
        itemBuilder: (context, index) {
          final request = provider.leaveRequests[index];
          final isSelectionMode = provider.isSelectionMode;
          return SelectableListItem(
            isSelectionMode: isSelectionMode,
            isSelected: provider.isSelected(request.id),
            isSelectable: provider.isItemSelectable(request),
            onTap: () => _openDetails(request.id),
            onLongPress: () => provider.startSelectionMode(request),
            onToggleSelected: () => provider.toggleItemSelection(request),
            child: EmployeeLeaveRequestListCard(
              request: request,
              onViewHistory: !isSelectionMode && provider.hasAuditViewPermission
                  ? () => _openHistoryById(request.id)
                  : null,
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterWidth = constraints.maxWidth > 600
            ? 320.0
            : constraints.maxWidth;
        return Consumer<EmployeeLeaveManagementProvider>(
          builder: (context, provider, _) => FeatureFilterDrawer(
            width: filterWidth,
            maxHeight: constraints.maxHeight,
            utilsStatus: provider.utilsStatus,
            utilsError: provider.utilsError,
            skeletonItemCount: 7,
            onReset: () {
              provider.resetFilters();
              setState(() {
                _companySearchController.clear();
                _locationSearchController.clear();
                _employeeSearchController.clear();
                _leavePolicySearchController.clear();
                _startDateController.clear();
                _endDateController.clear();
                _searchController.clear();
                _startDate = null;
                _endDate = null;
              });
            },
            children: [
              CompanyFilterDropdown<EmployeeLeaveCompanyModel>(
                isDense: true,
                width: filterWidth,
                items: provider.companies,
                displayText: (company) => company.name,
                idOf: (company) => company.id,
                selectedId: provider.selectedCompanyId,
                searchController: _companySearchController,
                onChanged: (id) {
                  provider.selectCompany(id as int?);
                  _locationSearchController.clear();
                  _employeeSearchController.clear();
                  _leavePolicySearchController.clear();
                  setState(() {
                    _startDate = null;
                    _endDate = null;
                    _startDateController.clear();
                    _endDateController.clear();
                  });
                },
              ),
              MultiSelectSearchableDropdown<EmployeeLeaveLocationModel>(
                label: 'Location',
                // icon: Icons.location_on_outlined,
                isDense: true,
                hint: 'All Locations',
                searchHint: 'Search locations by name or code...',
                options: provider.filterLocations,
                selectedItems: provider.selectedLocations,
                showItemSeparator: true,
                idOf: (location) => location.id,
                chipLabel: (location) => location.displayName,
                optionBuilder: (context, location, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      location.name,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    if (location.locationCode.isNotEmpty)
                      Text(
                        location.locationCode,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                  ],
                ),
                onChanged: (locations) {
                  _employeeSearchController.clear();
                  provider.selectLocations(locations);
                },
                searchController: _locationSearchController,
                onSearchChanged: _onLocationSearchChanged,
                hasMore: provider.filterLocationsHasMore,
                isLoadingMore: provider.filterLocationsLoadingMore,
                onLoadMore: provider.loadMoreFilterLocations,
              ),
              EntityFilterDropdown<EmployeeLeaveEmployeeOptionModel>(
                isDense: true,
                label: 'Employee',
                icon: Icons.badge_outlined,
                width: filterWidth,
                defaultValue: 'All Employees',
                items: provider.filterEmployees,
                displayText: (employee) => employee.displayName,
                idOf: (employee) => employee.employeeId,
                selectedId: provider.selectedEmployeeId,
                searchController: _employeeSearchController,
                hasMore: provider.filterEmployeesHasMore,
                isLoadingMore: provider.filterEmployeesLoadingMore,
                onLoadMore: provider.loadMoreFilterEmployees,
                onChanged: (id) {
                  provider.selectEmployee(id as String?);
                  _employeeSearchController.clear();
                },
              ),
              EntityFilterDropdown<EmployeeLeavePolicyOptionModel>(
                isDense: true,
                label: 'Leave Policy',
                icon: Icons.event_note_outlined,
                width: filterWidth,
                defaultValue: 'All Leave Policies',
                items: provider.filterLeavePolicies,
                displayText: (policy) => policy.leaveType,
                idOf: (policy) => policy.id,
                selectedId: provider.selectedLeavePolicyId,
                searchController: _leavePolicySearchController,
                hasMore: provider.filterLeavePoliciesHasMore,
                isLoadingMore: provider.filterLeavePoliciesLoadingMore,
                onLoadMore: provider.loadMoreFilterLeavePolicies,
                onChanged: (id) {
                  provider.selectLeavePolicy(id as int?);
                  _leavePolicySearchController.clear();
                },
              ),
              EntityFilterDropdown<EmployeeLeaveStatusOption>(
                isDense: true,
                label: 'Status',
                icon: Icons.rule_rounded,
                width: filterWidth,
                defaultValue: 'All Statuses',
                items: provider.statusOptions,
                displayText: (status) => status.label,
                idOf: (status) => status.key,
                selectedId: provider.selectedStatus,
                onChanged: (value) => provider.selectStatus(value as String?),
              ),
              _filterDateField(
                controller: _startDateController,
                label: 'Start Date',
                selectedDate: _startDate,
                onChanged: (date) {
                  setState(() => _startDate = date);
                  provider.selectStartDate(
                    date == null ? null : DateFormat('yyyy-MM-dd').format(date),
                  );
                },
              ),
              _filterDateField(
                controller: _endDateController,
                label: 'End Date',
                selectedDate: _endDate,
                onChanged: (date) {
                  setState(() => _endDate = date);
                  provider.selectEndDate(
                    date == null ? null : DateFormat('yyyy-MM-dd').format(date),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _filterDateField({
    required TextEditingController controller,
    required String label,
    required DateTime? selectedDate,
    required ValueChanged<DateTime?> onChanged,
  }) {
    return CustomTextFormField(
      isDense: true,
      controller: controller,
      label: label,
      hint: 'Select date',
      isReadOnly: true,
      suffixIcon: selectedDate == null
          ? const Icon(Icons.calendar_today_outlined, size: 18)
          : IconButton(
              tooltip: 'Clear $label',
              onPressed: () {
                controller.clear();
                onChanged(null);
              },
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: selectedDate ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked == null) return;
        controller.text = DateFormat('yyyy-MM-dd').format(picked);
        onChanged(picked);
      },
    );
  }

  Widget _messageSliver(String message) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _emptySliver(EmployeeLeaveManagementProvider provider) {
    final filtered =
        _searchController.text.isNotEmpty ||
        provider.selectedLocations.isNotEmpty ||
        provider.selectedEmployeeId != null ||
        provider.selectedLeavePolicyId != null ||
        provider.selectedStatus != null ||
        provider.selectedStartDate != null ||
        provider.selectedEndDate != null;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                filtered ? Icons.search_off_rounded : Icons.event_busy_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                filtered ? 'No Results Found' : 'No Leave Requests Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                filtered
                    ? 'Try adjusting your search or filters.'
                    : 'There are no employee leave requests for this company.',
                textAlign: TextAlign.center,
              ),
              if (!filtered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(provider),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create Leave Request'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class EmployeeLeaveRequestListCard extends StatelessWidget {
  final EmployeeLeaveRequestListItemModel request;
  final VoidCallback? onViewHistory;

  const EmployeeLeaveRequestListCard({
    super.key,
    required this.request,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 0, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10, right: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              GenericChip(
                                label: request.employee.employeeId,
                                color: AppTheme.secondaryColor,
                              ),
                              SolidColorChip(
                                label: request.status,
                                color: employeeLeaveStatusColor(request.status),
                                fontSize: Theme.of(
                                  context,
                                ).textTheme.labelLarge?.fontSize,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          request.employee.fullName,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
                if (onViewHistory != null)
                  PopupMenuButton<void>(
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        onTap: onViewHistory,
                        child: const Text('View History'),
                      ),
                    ],
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  if (request.employee.designation.isNotEmpty ||
                      request.employee.department.isNotEmpty ||
                      request.employee.workingLocation.isNotEmpty) ...[
                    IconLeadingRow(
                      icon: Icons.badge_outlined,
                      iconAlignment: CrossAxisAlignment.start,
                      iconSize: Theme.of(
                        context,
                      ).textTheme.labelLarge?.fontSize,
                      textChild: [
                        request.employee.designation,
                        request.employee.department,
                        request.employee.workingLocation,
                      ].where((part) => part.isNotEmpty).join('  •  '),
                      textStyle: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: ShapeDecoration(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      color: Colors.blueGrey.withAlpha(40),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${request.leavePolicy.leaveType}  •  '
                          '${request.leaveDays} day${request.leaveDays == 1 ? '' : 's'}',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        TitleValueText(
                          title: 'Leave Period:',
                          value: employeeLeavePeriod(
                            request.leaveStartDate,
                            request.leaveEndDate,
                          ),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),

                  Text(
                    'Created ${formatEmployeeLeaveDateTime(request.createdAt)}'
                    '${request.createdBy.fullName.isEmpty ? '' : ' by ${request.createdBy.fullName}'}',
                    style: Theme.of(context).textTheme.labelMedium,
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
