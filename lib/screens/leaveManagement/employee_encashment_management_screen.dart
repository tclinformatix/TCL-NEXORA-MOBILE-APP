import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/leaveManagementProviders/employee_encashment_management_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/employee_encashment_form_modal.dart';
import 'utils/my_encashment_widgets.dart';
import '../../routes/app_navigation.dart';

/// HR's view of every employee's leave-encashment requests in a company: a
/// paginated list with a search, Company / Employee / Status / Year filters, a
/// create action (a Draft raised on an employee's behalf) and the audit history.
///
/// The counterpart of `MyEncashmentRequestsScreen`, which shares its list card,
/// filter fields and states. Update, submit and cancel live on the details page
/// only, so a freshly created request opens straight into it.
class EmployeeEncashmentManagementScreen extends StatefulWidget {
  const EmployeeEncashmentManagementScreen({super.key});

  @override
  State<EmployeeEncashmentManagementScreen> createState() =>
      _EmployeeEncashmentManagementScreenState();
}

class _EmployeeEncashmentManagementScreenState
    extends State<EmployeeEncashmentManagementScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  Timer? _searchDebounce;
  Timer? _employeeSearchDebounce;

  @override
  void initState() {
    super.initState();
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<EmployeeEncashmentManagementProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({'employee': _employeeSearchController}),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'employee': _employeeSearchController,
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
    _employeeSearchDebounce?.cancel();
    _jumpController.dispose();
    _searchController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    super.dispose();
  }

  void _onEmployeeSearchChanged() {
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context
          .read<EmployeeEncashmentManagementProvider>()
          .searchFilterEmployees(_employeeSearchController.text);
    });
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<EmployeeEncashmentManagementProvider>().handleSearch(query);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<EmployeeEncashmentManagementProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeeEncashmentManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _openDetails(int requestId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeeEncashmentDetails,
      arguments: requestId,
    );
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeEncashmentModelHistory,
        fallbackModelName: 'Employee Encashment Request',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(int requestId) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<EmployeeEncashmentManagementProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(requestId: requestId, force: true),
          title: 'Encashment Request History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.employeeName ??
                'Encashment Request',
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

  Future<void> _openCreateModal(
    EmployeeEncashmentManagementProvider provider,
  ) async {
    provider.resetFormState();
    final result = await showModalBottomSheet<EmployeeEncashmentFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeEncashmentFormModal.create(
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
    if (result == null || !mounted) return;
    final createdId = await provider.createRequest(
      employeeId: result.employeeId,
      numberOfDays: result.numberOfDays,
      employeeComments: result.employeeComments,
    );
    if (createdId == null || !mounted) return;
    _openDetails(createdId);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeEncashmentManagementProvider>();
    return AppShell(
      currentRoute: AppRoutes.employeeEncashmentManagement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.items.isEmpty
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
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Employee Encashment Management',
                subtitle: provider.selectedCompany?.name,
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 6,
                      bottom: 8,
                    ),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search by Name, Employee id...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            ),
                      suffixIcon: IconButton(
                        tooltip: 'Employee Encashment Filters',
                        onPressed: () => Scaffold.of(context).openEndDrawer(),
                        icon: Badge(
                          isLabelVisible: provider.activeFilterCount > 0,
                          label: Text('${provider.activeFilterCount}'),
                          child: const Icon(Icons.filter_alt_rounded),
                        ),
                      ),
                      onChanged: (value) => _onSearchChanged(value ?? ''),
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
              ..._buildBody(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _buildFab(EmployeeEncashmentManagementProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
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
        tooltip: canCreate ? 'New Encashment Request' : 'View Audit History',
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
          tooltip: 'View Employee Encashment Audit History',
        ),
        ActionButton(
          onPressed: () => _openCreateModal(provider),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'New Encashment Request',
        ),
      ],
    );
  }

  List<Widget> _buildBody(EmployeeEncashmentManagementProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const [_skeletonSliver];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.hrEncashment,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading) {
      return const [_skeletonSliver];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        EncashmentMessageSliver(
          message: provider.utilsError ?? 'Failed to load filter data',
        ),
      ];
    }
    if (provider.selectedCompany == null) {
      return const [
        EncashmentMessageSliver(
          message:
              'No company selected. Open filters and select a company to load '
              'encashment requests.',
        ),
      ];
    }
    return _buildList(provider);
  }

  static const _skeletonSliver = SliverFillRemaining(
    child: GenericSkeletonLoader(itemCount: 6, itemHeight: 138),
  );

  List<Widget> _buildList(EmployeeEncashmentManagementProvider provider) {
    switch (provider.listStatus) {
      case DataUiStatus.initial:
        return const [];
      case DataUiStatus.loading:
        return [
          SliverList.list(
            children: const [
              SkeletonLoaderCard(height: 130),
              SkeletonLoaderCard(height: 130),
              SkeletonLoaderCard(height: 130),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          EncashmentMessageSliver(
            message:
                provider.listError ??
                'Failed to load employee encashment requests',
          ),
        ];
      case DataUiStatus.empty:
        return [
          EncashmentEmptySliver(
            filtered: provider.hasActiveFilters,
            emptyMessage: 'There are no encashment requests for this company.',
            filteredMessage: 'Try adjusting your search or filters.',
            action: provider.hasCreatePermission
                ? ElevatedButton.icon(
                    onPressed: () => _openCreateModal(provider),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('New Encashment Request'),
                  )
                : null,
          ),
        ];
      case DataUiStatus.loaded:
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 88),
            sliver: SliverList.builder(
              itemCount: provider.items.length,
              itemBuilder: (context, index) {
                final request = provider.items[index];
                return MyEncashmentListCard(
                  request: request,
                  showEmployee: true,
                  onTap: () => _openDetails(request.id),
                  onViewHistory: provider.hasAuditViewPermission
                      ? () => _openHistoryById(request.id)
                      : null,
                );
              },
            ),
          ),
        ];
    }
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 320.0 : constraints.maxWidth;
        return Consumer<EmployeeEncashmentManagementProvider>(
          builder: (context, provider, child) {
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 4,
              onReset: () {
                provider.resetFilters();
                setState(() {
                  _companySearchController.clear();
                  _employeeSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<EmployeeLeaveCompanyModel>(
                  isDense: true,
                  width: width,
                  items: provider.companies,
                  displayText: (company) => company.name,
                  idOf: (company) => company.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _companySearchController,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _employeeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<EmployeeLeaveEmployeeOptionModel>(
                  isDense: true,
                  label: 'Employee',
                  icon: Icons.badge_outlined,
                  width: width,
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
                ...encashmentStatusYearFilters(
                  width: width,
                  statuses: provider.statuses,
                  selectedStatus: provider.selectedStatus,
                  onStatusChanged: provider.selectStatus,
                  years: provider.years,
                  selectedYear: provider.selectedYear,
                  onYearChanged: provider.selectYear,
                ),
              ],
            );
          },
        );
      },
    );
  }
}
