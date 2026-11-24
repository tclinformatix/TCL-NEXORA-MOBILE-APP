import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../models/salary/bonus_record_models.dart' show BonusEmployeeOption;
import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../providers/salaryAppraisalProviders/salary_increment_management_provider.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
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
import 'modals/salary_increment_form_modal.dart';
import 'utils/salary_increment_utils.dart';
import 'utils/salary_increment_widgets.dart';
import '../../routes/app_navigation.dart';

/// Employee Salary Increment Management (`employee-salary-increment-
/// management`): HR's view of every employee's salary increment requests in a
/// company — a paginated list with a search and Company / Employee / Status
/// filters, a create action (a draft raised on an employee's behalf) and the
/// audit history.
///
/// The counterpart of `MySalaryIncrementsScreen`, which shares its card, its
/// form and its details page. Update, submit and cancel live on the details
/// page only, so a freshly created request opens straight into it.
class SalaryIncrementManagementScreen extends StatefulWidget {
  const SalaryIncrementManagementScreen({super.key});

  @override
  State<SalaryIncrementManagementScreen> createState() =>
      _SalaryIncrementManagementScreenState();
}

class _SalaryIncrementManagementScreenState
    extends State<SalaryIncrementManagementScreen> {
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
      final provider = context.read<SalaryIncrementManagementProvider>();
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
      final provider = context.read<SalaryIncrementManagementProvider>();
      final text = _employeeSearchController.text.trim();
      // A pick or a reset empties the box without wanting a re-search.
      if (text == provider.filterEmployeesSearchText) return;
      provider.searchFilterEmployees(text);
    });
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<SalaryIncrementManagementProvider>().handleSearch(query);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<SalaryIncrementManagementProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    final provider = context.read<SalaryIncrementManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _openDetails(int requestId, {int? companyId}) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.salaryIncrementManagementDetails,
      arguments: SalaryIncrementDetailsArgs(
        requestId: requestId,
        companyId: companyId,
      ),
    );
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.salaryIncrementManagementModelHistory,
        fallbackModelName: 'Salary Increment Request',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(SalaryIncrementListItem request) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<SalaryIncrementManagementProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(id: request.id, force: true),
          title: 'Salary Increment Request History',
          moduleHeaderWidget: Text(
            request.employee?.displayName ?? 'Salary Increment Request',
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
    SalaryIncrementManagementProvider provider,
  ) async {
    final repository = context.read<SalaryIncrementManagementRepository>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryIncrementFormModal(
        repository: repository,
        pickEmployee: true,
        companies: provider.companies,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
    if (result == null || !mounted) return;
    final createdId = await provider.createRequest(result);
    if (createdId == null || !mounted) return;
    _openDetails(createdId, companyId: provider.selectedCompanyId);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryIncrementManagementProvider>();
    return AppShell(
      currentRoute: AppRoutes.salaryIncrementManagement,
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
            key: const PageStorageKey('salary_increment_management'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Salary Increment Management',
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
                      hint: 'Search by name or employee ID...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            ),
                      suffixIcon: IconButton(
                        tooltip: 'Salary Increment Filters',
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

  Widget? _buildFab(SalaryIncrementManagementProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return null;
    }
    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;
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
        tooltip: canCreate
            ? 'New Salary Increment Request'
            : 'View Audit History',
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
          tooltip: 'View Salary Increment Audit History',
        ),
        ActionButton(
          onPressed: () => _openCreateModal(provider),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'New Salary Increment Request',
        ),
      ],
    );
  }

  List<Widget> _buildBody(SalaryIncrementManagementProvider provider) {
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
              PermissionFeature.employeeSalaryIncrementManagement,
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
        SalaryIncrementMessageSliver(
          message: provider.utilsError ?? 'Failed to load filter data',
        ),
      ];
    }
    if (provider.selectedCompany == null) {
      return const [
        SalaryIncrementMessageSliver(
          message:
              'No company selected. Open filters and select a company to load '
              'salary increment requests.',
        ),
      ];
    }
    return _buildList(provider);
  }

  static const _skeletonSliver = SliverFillRemaining(
    child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
  );

  List<Widget> _buildList(SalaryIncrementManagementProvider provider) {
    switch (provider.listStatus) {
      case DataUiStatus.initial:
        return const [];
      case DataUiStatus.loading:
        return [
          SliverList.list(
            children: const [
              SkeletonLoaderCard(height: 140),
              SkeletonLoaderCard(height: 140),
              SkeletonLoaderCard(height: 140),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          SalaryIncrementMessageSliver(
            message:
                provider.listError ??
                'Failed to load salary increment requests',
          ),
        ];
      case DataUiStatus.empty:
        return [
          SalaryIncrementEmptySliver(
            filtered: provider.hasActiveFilters,
            emptyMessage:
                'There are no salary increment requests for this company.',
            action: provider.hasCreatePermission
                ? ElevatedButton.icon(
                    onPressed: () => _openCreateModal(provider),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('New Salary Increment Request'),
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
                return SalaryIncrementListCard(
                  request: request,
                  statuses: provider.statuses,
                  showEmployee: true,
                  onTap: () => _openDetails(
                    request.id,
                    companyId: provider.selectedCompanyId,
                  ),
                  onViewHistory: provider.hasAuditViewPermission
                      ? () => _openHistoryById(request)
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
        return Consumer<SalaryIncrementManagementProvider>(
          builder: (context, provider, child) {
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 3,
              onReset: () {
                provider.resetFilters();
                setState(() {
                  _companySearchController.clear();
                  _employeeSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<SalaryTypeCompanyModel>(
                  isDense: true,
                  width: width,
                  items: provider.companies,
                  displayText: (company) => company.name,
                  idOf: (company) => company.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _companySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _companySearchController.clear();
                    _employeeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<BonusEmployeeOption>(
                  isDense: true,
                  label: 'Employee',
                  icon: Icons.badge_outlined,
                  width: width,
                  defaultValue: 'All Employees',
                  items: provider.filterEmployees,
                  displayText: (employee) => employee.label,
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
                EntityFilterDropdown<SalaryTypeChoice>(
                  isDense: true,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  width: width,
                  defaultValue: 'All Statuses',
                  items: provider.statuses,
                  displayText: (status) => status.label,
                  idOf: (status) => status.value,
                  selectedId: provider.selectedStatus,
                  onChanged: (value) => provider.selectStatus(value as String?),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
