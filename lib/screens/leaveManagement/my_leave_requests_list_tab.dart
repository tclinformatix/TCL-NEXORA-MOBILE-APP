import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../providers/leaveManagementProviders/my_leave_requests_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_bottom_sheet.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/my_leave_request_form_modal.dart';
import 'utils/employee_leave_request_list_card.dart';
import 'utils/leave_filter_date_field.dart';
import '../../routes/app_navigation.dart';

/// "My Requests" tab of My Leave Requests: the signed-in employee's own leave
/// requests as a paginated list, each leading to the details page.
///
/// A standalone list hosted inside a tab (own permissions, utils, search,
/// pagination and FAB, in its own nested `Scaffold`), so — per the guide's
/// "List tab" pattern — its filters open as a bottom sheet rather than an end
/// drawer.
class MyLeaveRequestsListTab extends StatefulWidget {
  const MyLeaveRequestsListTab({super.key});

  @override
  State<MyLeaveRequestsListTab> createState() => _MyLeaveRequestsListTabState();
}

class _MyLeaveRequestsListTabState extends State<MyLeaveRequestsListTab> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _leavePolicySearchController = TextEditingController();
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();

  Timer? _searchDebounce;
  Timer? _leavePolicySearchDebounce;

  @override
  void initState() {
    super.initState();
    _leavePolicySearchController.addListener(_onLeavePolicySearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<MyLeaveRequestsProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        slot: 'requests',
        extra: () => {
          'picks': captureFilterPicks({
            'leavePolicy': _leavePolicySearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        _startDateController.text = restored['startDate'] as String? ?? '';
        _endDateController.text = restored['endDate'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'leavePolicy': _leavePolicySearchController,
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
    _leavePolicySearchDebounce?.cancel();
    _jumpController.dispose();
    _searchController.dispose();
    _companySearchController.dispose();
    _leavePolicySearchController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  void _onLeavePolicySearchChanged() {
    _leavePolicySearchDebounce?.cancel();
    _leavePolicySearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<MyLeaveRequestsProvider>().searchFilterLeavePolicies(
        _leavePolicySearchController.text,
      );
    });
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<MyLeaveRequestsProvider>().handleSearch(query);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<MyLeaveRequestsProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    final provider = context.read<MyLeaveRequestsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  Future<void> _openCreateModal(MyLeaveRequestsProvider provider) async {
    final result = await showModalBottomSheet<MyLeaveRequestFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MyLeaveRequestFormModal.create(
        companies: provider.companies,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
    if (result == null || !mounted) return;
    await provider.createLeaveRequest(
      leavePolicyId: result.leavePolicyId,
      leaveStartDate: result.leaveStartDate,
      leaveEndDate: result.leaveEndDate,
      leaveReason: result.leaveReason,
      documents: result.newDocuments,
    );
  }

  void _openDetails(int leaveRequestId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.myLeaveRequestDetails,
      arguments: leaveRequestId,
    );
  }

  void _openFiltersSheet() {
    showFeatureFilterBottomSheet(
      context,
      builder: (context) => Consumer<MyLeaveRequestsProvider>(
        builder: (context, provider, _) => FeatureFilterBottomSheet(
          utilsStatus: provider.utilsStatus,
          utilsError: provider.utilsError,
          skeletonItemCount: 5,
          onReset: () {
            provider.resetFilters();
            setState(() {
              _companySearchController.clear();
              _leavePolicySearchController.clear();
              _startDateController.clear();
              _endDateController.clear();
              _searchController.clear();
            });
          },
          children: [
            CompanyFilterDropdown<EmployeeLeaveCompanyModel>(
              isDense: true,
              items: provider.companies,
              displayText: (company) => company.name,
              idOf: (company) => company.id,
              selectedId: provider.selectedCompanyId,
              searchController: _companySearchController,
              onChanged: (id) {
                provider.selectCompany(id as int?);
                _leavePolicySearchController.clear();
              },
            ),
            EntityFilterDropdown<EmployeeLeaveEligiblePolicyModel>(
              isDense: true,
              label: 'Leave Policy',
              icon: Icons.event_note_outlined,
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
              defaultValue: 'All Statuses',
              items: provider.statusOptions,
              displayText: (status) => status.label,
              idOf: (status) => status.key,
              selectedId: provider.selectedStatus,
              onChanged: (value) => provider.selectStatus(value as String?),
            ),
            LeaveFilterDateField(
              controller: _startDateController,
              label: 'Start Date',
              selectedDate: DateTime.tryParse(provider.selectedStartDate ?? ''),
              onChanged: (date) => provider.selectStartDate(_apiDate(date)),
            ),
            LeaveFilterDateField(
              controller: _endDateController,
              label: 'End Date',
              selectedDate: DateTime.tryParse(provider.selectedEndDate ?? ''),
              onChanged: (date) => provider.selectEndDate(_apiDate(date)),
            ),
          ],
        ),
      ),
    );
  }

  String? _apiDate(DateTime? date) =>
      date == null ? null : DateFormat('yyyy-MM-dd').format(date);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyLeaveRequestsProvider>();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: provider.leaveRequests.isEmpty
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
      floatingActionButton: _buildFab(provider),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search leave requests...',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear search',
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      IconButton(
                        tooltip: 'Leave Request Filters',
                        onPressed: _openFiltersSheet,
                        icon: Badge(
                          isLabelVisible: provider.activeFilterCount > 0,
                          label: Text('${provider.activeFilterCount}'),
                          child: const Icon(Icons.filter_alt_rounded),
                        ),
                      ),
                    ],
                  ),
                  onChanged: (value) => _onSearchChanged(value ?? ''),
                  maxLines: 1,
                ),
              ),
            ),
            ..._buildBodySlivers(provider),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers(MyLeaveRequestsProvider provider) {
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
              PermissionFeature.myLeaveRequests,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [_messageSliver(provider.utilsError ?? 'Failed to load filters')];
    }
    if (provider.listStatus == DataUiStatus.error) {
      return [
        _messageSliver(provider.listError ?? 'Failed to load leave requests'),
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

  Widget? _buildFab(MyLeaveRequestsProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission ||
        !provider.hasCreatePermission ||
        provider.companies.isEmpty) {
      return null;
    }
    return FloatingActionButton(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      onPressed: () => _openCreateModal(provider),
      tooltip: 'Apply for Leave',
      child: const Icon(Icons.add_rounded),
    );
  }

  Widget _buildList(MyLeaveRequestsProvider provider) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 72),
      sliver: SliverList.builder(
        itemCount: provider.leaveRequests.length,
        itemBuilder: (context, index) {
          final request = provider.leaveRequests[index];
          return SelectableListItem(
            onTap: () => _openDetails(request.id),
            child: EmployeeLeaveRequestListCard(request: request),
          );
        },
      ),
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

  Widget _emptySliver(MyLeaveRequestsProvider provider) {
    final filtered = provider.hasActiveFilters;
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
                    : 'You have not made any leave requests yet.',
                textAlign: TextAlign.center,
              ),
              if (!filtered &&
                  provider.hasCreatePermission &&
                  provider.companies.isNotEmpty) ...[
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
