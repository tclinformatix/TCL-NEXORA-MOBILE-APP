import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/permission_models.dart';
import '../../models/salary/bonus_record_models.dart' show BonusEmployeeOption;
import '../../models/salaryAppraisal/salary_appraisal_record_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../providers/salaryAppraisalProviders/salary_appraisal_records_provider_base.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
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
import 'utils/salary_appraisal_record_utils.dart';
import 'utils/salary_increment_widgets.dart' show SalaryIncrementMessageSliver;
import '../../routes/app_navigation.dart';

/// What differs between the two salary appraisal list screens: where they live,
/// what they are called and what their status filter means.
class SalaryAppraisalRecordsConfig {
  /// The screen title and the sidebar route it is reached by.
  final String title;
  final String route;

  /// The details route, pushed with the record's id as its argument.
  final String detailsRoute;

  /// `…/model-history/` for the feature's audit history of every record.
  final String modelHistoryEndpoint;

  /// What a record is called in the audit history headers.
  final String historyTitle;
  final String statusFilterLabel;

  /// The status filter's "all" entry.
  final String statusFilterDefault;

  /// Whether the status is the approval of a policy-created appraisal.
  final bool automated;
  final String emptyMessage;

  const SalaryAppraisalRecordsConfig({
    required this.title,
    required this.route,
    required this.detailsRoute,
    required this.modelHistoryEndpoint,
    required this.historyTitle,
    required this.statusFilterLabel,
    required this.statusFilterDefault,
    required this.automated,
    required this.emptyMessage,
  });
}

/// The list screen of Employee Promotion and Appraisals and Automated Salary
/// Appraisals: a paginated list with a search and Company / Employee /
/// Appraisal Type / Status filters, and the audit history. Both features list
/// the same rows, so one screen serves both; [config] names what differs and the
/// hooks add what only one feature has — HR's create action and report export.
///
/// A record opens its details page, where every change to it lives.
class SalaryAppraisalRecordsScreen<P extends SalaryAppraisalRecordsProviderBase>
    extends StatefulWidget {
  final SalaryAppraisalRecordsConfig config;

  /// The app bar's extra actions (HR's report export).
  final List<Widget> Function(BuildContext context, P provider)? appBarActions;

  /// Floating actions that come after the audit history (HR's create).
  final List<ActionButton> Function(BuildContext context, P provider)?
  extraFabActions;

  /// The button the empty list offers (HR's create); null for none.
  final Widget? Function(BuildContext context, P provider)? emptyAction;

  const SalaryAppraisalRecordsScreen({
    super.key,
    required this.config,
    this.appBarActions,
    this.extraFabActions,
    this.emptyAction,
  });

  @override
  State<SalaryAppraisalRecordsScreen<P>> createState() =>
      _SalaryAppraisalRecordsScreenState<P>();
}

class _SalaryAppraisalRecordsScreenState<
  P extends SalaryAppraisalRecordsProviderBase
>
    extends State<SalaryAppraisalRecordsScreen<P>> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  Timer? _searchDebounce;
  Timer? _employeeSearchDebounce;

  SalaryAppraisalRecordsConfig get _config => widget.config;

  @override
  void initState() {
    super.initState();
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<P>();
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
      final provider = context.read<P>();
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
      context.read<P>().handleSearch(query);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<P>().clearSearch();
  }

  Future<void> _refresh() async {
    final provider = context.read<P>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _openDetails(int recordId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      _config.detailsRoute,
      arguments: recordId,
    );
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AuditHistoryModal(
        baseEndpoint: _config.modelHistoryEndpoint,
        fallbackModelName: _config.historyTitle,
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(SalaryAppraisalListItem record) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<P>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(id: record.id, force: true),
          title: '${_config.historyTitle} History',
          moduleHeaderWidget: Text(
            record.employee?.displayName ?? _config.historyTitle,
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<P>();
    return AppShell(
      currentRoute: _config.route,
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
            key: PageStorageKey('salary_appraisal_${_config.route}'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: _config.title,
                subtitle: provider.selectedCompany?.name,
                actions:
                    provider.permissionStatus == DataUiStatus.loaded &&
                        provider.hasViewPermission
                    ? widget.appBarActions?.call(context, provider)
                    : null,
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
                        tooltip: 'Salary Appraisal Filters',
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

  Widget? _buildFab(P provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: _openModelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View ${_config.historyTitle} Audit History',
        ),
      ...?widget.extraFabActions?.call(context, provider),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final only = actions.first;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        backgroundColor: only.color,
        onPressed: only.onPressed,
        tooltip: only.tooltip,
        child: Icon(only.icon),
      );
    }
    return ExpandableFab(distance: 112, children: actions);
  }

  List<Widget> _buildBody(P provider) {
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
              provider.permissionFeature,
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
              'salary appraisals.',
        ),
      ];
    }
    return _buildList(provider);
  }

  static const _skeletonSliver = SliverFillRemaining(
    child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
  );

  List<Widget> _buildList(P provider) {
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
            message: provider.listError ?? 'Failed to load salary appraisals',
          ),
        ];
      case DataUiStatus.empty:
        return [
          SalaryAppraisalEmptySliver(
            filtered: provider.hasActiveFilters,
            emptyMessage: _config.emptyMessage,
            action: widget.emptyAction?.call(context, provider),
          ),
        ];
      case DataUiStatus.loaded:
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 88),
            sliver: SliverList.builder(
              itemCount: provider.items.length,
              itemBuilder: (context, index) {
                final record = provider.items[index];
                return SalaryAppraisalListCard(
                  record: record,
                  automated: _config.automated,
                  approvalStatuses: _config.automated
                      ? provider.statuses
                      : defaultSalaryAppraisalApprovalStatuses,
                  onTap: () => _openDetails(record.id),
                  onViewHistory: provider.hasAuditViewPermission
                      ? () => _openHistoryById(record)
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
        return Consumer<P>(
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
                // A policy only raises salaries, so there is no action to
                // filter an automated appraisal by.
                if (!_config.automated)
                  EntityFilterDropdown<SalaryTypeChoice>(
                    isDense: true,
                    label: 'Action Type',
                    icon: Icons.work_history_outlined,
                    width: width,
                    defaultValue: 'All Actions',
                    items: defaultSalaryAppraisalActionTypes,
                    displayText: (type) => type.label,
                    idOf: (type) => type.value,
                    selectedId: provider.selectedActionType,
                    onChanged: (value) =>
                        provider.selectActionType(value as String?),
                  ),
                EntityFilterDropdown<SalaryTypeChoice>(
                  isDense: true,
                  // The web's names: HR's list calls it Salary Change (it
                  // also has an Action Type), the automated one does not.
                  label: _config.automated ? 'Appraisal Type' : 'Salary Change',
                  icon: Icons.compare_arrows_rounded,
                  width: width,
                  defaultValue: _config.automated
                      ? 'All Appraisal Types'
                      : 'All Salary Changes',
                  items: provider.appraisalTypes,
                  displayText: (type) => type.label,
                  idOf: (type) => type.value,
                  selectedId: provider.selectedAppraisalType,
                  onChanged: (value) =>
                      provider.selectAppraisalType(value as String?),
                ),
                EntityFilterDropdown<SalaryTypeChoice>(
                  isDense: true,
                  label: _config.statusFilterLabel,
                  icon: Icons.flag_outlined,
                  width: width,
                  defaultValue: _config.statusFilterDefault,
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
