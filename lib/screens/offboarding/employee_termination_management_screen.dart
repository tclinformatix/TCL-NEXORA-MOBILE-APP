import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/termination_models.dart';
import '../../models/permission_models.dart';
import '../../providers/offboardingProviders/employee_terminations_provider.dart';
import '../../repositories/offboardingRepositories/employee_termination_repository.dart';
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
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/layout/master_detail_layout.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'employee_termination_details_screen.dart';
import 'modals/termination_form_modal.dart';
import 'utils/offboarding_widgets.dart';
import 'utils/termination_widgets.dart';
import '../../routes/app_navigation.dart';

/// Employee Termination Management: a company's terminations as HR files them. A
/// searchable, paginated list with a Company filter that scopes the Employee and
/// Notice Period Type lookups, plus Type / Reason / Initiated By / Status filters,
/// the employee-picking create form, and the audit history (model-wide from the
/// FAB, per termination from each card). A card opens the termination's details
/// page, where it is edited, submitted and cancelled; a freshly created
/// termination (a Draft) opens straight into it.
class EmployeeTerminationManagementScreen extends StatefulWidget {
  const EmployeeTerminationManagementScreen({super.key});

  @override
  State<EmployeeTerminationManagementScreen> createState() =>
      _EmployeeTerminationManagementScreenState();
}

class _EmployeeTerminationManagementScreenState
    extends State<EmployeeTerminationManagementScreen> {
  final _searchController = TextEditingController();

  /// The termination open beside the list (wide windows), and the company it
  /// is in: another company closes the pane.
  int? _selectedId;
  int? _selectedCompanyId;

  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a pick when the drawer is reopened.
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _policySearchController = TextEditingController();
  final _typeSearchController = TextEditingController();
  final _reasonSearchController = TextEditingController();
  final _initiatedBySearchController = TextEditingController();

  Timer? _searchDebounce;
  Timer? _employeeSearchDebounce;
  Timer? _policySearchDebounce;

  EmployeeTerminationsProvider get _provider =>
      context.read<EmployeeTerminationsProvider>();

  @override
  void initState() {
    super.initState();
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    _policySearchController.addListener(_onPolicySearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = _provider;
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'employee': _employeeSearchController,
            'policy': _policySearchController,
            'type': _typeSearchController,
            'reason': _reasonSearchController,
            'initiatedBy': _initiatedBySearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'employee': _employeeSearchController,
          'policy': _policySearchController,
          'type': _typeSearchController,
          'reason': _reasonSearchController,
          'initiatedBy': _initiatedBySearchController,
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
    _searchController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _policySearchController.dispose();
    _typeSearchController.dispose();
    _reasonSearchController.dispose();
    _initiatedBySearchController.dispose();
    _searchDebounce?.cancel();
    _employeeSearchDebounce?.cancel();
    _policySearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = _provider;
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      _provider.handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    _provider.clearSearch();
  }

  void _onEmployeeSearchChanged() {
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _provider.searchFilterEmployees(_employeeSearchController.text);
    });
  }

  void _onPolicySearchChanged() {
    _policySearchDebounce?.cancel();
    _policySearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _provider.searchFilterPolicies(_policySearchController.text);
    });
  }

  void _clearFilterSearches() {
    _companySearchController.clear();
    _employeeSearchController.clear();
    _policySearchController.clear();
    _typeSearchController.clear();
    _reasonSearchController.clear();
    _initiatedBySearchController.clear();
  }

  void _openDetails(int terminationId) {
    if (MasterDetailLayout.isSplit(context)) {
      setState(() {
        _selectedId = terminationId;
        _selectedCompanyId = _provider.selectedCompanyId;
      });
      return;
    }
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeeTerminationDetails,
      arguments: TerminationDetailsArgs(
        terminationId: terminationId,
        companyId: _provider.selectedCompanyId,
      ),
    );
  }

  /// The details page refreshes the list itself after a change.
  void _onDetailsClosed(Object? _) => setState(() => _selectedId = null);

  int? get _selection =>
      _selectedCompanyId == _provider.selectedCompanyId ? _selectedId : null;

  Future<void> _openCreateModal() async {
    final provider = _provider;
    final repository = context.read<EmployeeTerminationRepository>();
    final result = await showAppSheet<TerminationFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => TerminationFormModal(
        policySource: repository,
        employeeSource: repository,
        choices: provider.choices,
        companyId: provider.selectedCompanyId,
        companies: provider.companies,
      ),
    );
    if (result == null || !mounted) return;
    final createdId = await provider.createTermination(result);
    if (createdId == null || !mounted) return;
    _openDetails(createdId);
  }

  void _openModelHistory() {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeTerminationModelHistory,
        fallbackModelName: 'Termination',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(TerminationListItemModel termination) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeTerminationsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(termination.id, force: true),
          title: 'Termination History',
          moduleHeaderWidget: Text(
            termination.employee.displayName,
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

  bool _canCreate(EmployeeTerminationsProvider provider) =>
      provider.hasCreatePermission &&
      provider.utilsStatus == DataUiStatus.loaded &&
      provider.selectedCompanyId != null;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeTerminationsProvider>();
    final fab = _buildFab(provider);
    return AppShell(
      currentRoute: AppRoutes.employeeTerminationManagement,
      endDrawer: _buildFilters(),
      floatingActionButton: MasterDetailLayout.shellFab(context, fab),
      child: MasterDetailLayout<int>(
        selectedId: _selection,
        onClosed: _onDetailsClosed,
        listFloatingActionButton: fab,
        detailBuilder: (_, id) => EmployeeTerminationDetailsScreen(
          terminationId: id,
          companyId: provider.selectedCompanyId,
        ),
        list: Builder(
          builder: (context) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: InfiniteScroll(
                list: provider.list,
                child: CustomScrollView(
                  key: const PageStorageKey('employee_termination_management'),
                  slivers: [
                    CustomSliverAppBar(
                      floating: true,
                      pinned: true,
                      title: 'Employee Termination Management',
                      subtitle: provider.selectedCompany?.name,
                      appBarBottomWidget: PreferredSize(
                        preferredSize: const Size.fromHeight(
                          kToolbarHeight + 6,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(
                            left: 16,
                            right: 16,
                            bottom: 8,
                            top: 6,
                          ),
                          child: CustomTextFormField(
                            controller: _searchController,
                            hint: 'Search by name or employee ID...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffix: _searchController.text.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear',
                                    onPressed: _clearSearch,
                                    icon: const Icon(Icons.close_rounded),
                                  )
                                : null,
                            suffixIcon: IconButton(
                              tooltip: 'Termination Filters',
                              onPressed: () =>
                                  Scaffold.of(context).openEndDrawer(),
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
            );
          },
        ),
      ),
    );
  }

  Widget? _buildFab(EmployeeTerminationsProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return null;
    }
    final canCreate = _canCreate(provider);
    final actions = <ActionButton>[
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: _openModelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Termination Audit History',
        ),
      if (canCreate)
        ActionButton(
          onPressed: _openCreateModal,
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'New Termination',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.first;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        // A lone create button keeps the theme's own FAB colour.
        backgroundColor: canCreate ? null : action.color,
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(children: actions);
  }

  List<Widget> _buildBody(EmployeeTerminationsProvider provider) {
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
              PermissionFeature.employeeTerminationManagement,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        OffboardingMessageSliver(
          message: provider.utilsError ?? 'Failed to load filter data',
        ),
      ];
    }
    return _buildList(provider);
  }

  List<Widget> _buildList(EmployeeTerminationsProvider provider) {
    switch (provider.listStatus) {
      case DataUiStatus.initial:
        return const [];
      case DataUiStatus.loading:
        return [
          SliverList.list(
            children: const [
              SkeletonLoaderCard(height: 150),
              SkeletonLoaderCard(height: 150),
              SkeletonLoaderCard(height: 150),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          OffboardingMessageSliver(
            message: provider.listError ?? 'Failed to load terminations',
          ),
        ];
      case DataUiStatus.empty:
        return [
          OffboardingEmptySliver(
            filtered: provider.hasActiveFilters,
            icon: Icons.person_off_outlined,
            title: 'No Terminations',
            emptyMessage: 'No terminations have been filed for this company.',
            action: _canCreate(provider)
                ? ElevatedButton.icon(
                    onPressed: _openCreateModal,
                    icon: const Icon(Icons.add),
                    label: const Text('New Termination'),
                  )
                : null,
          ),
        ];
      case DataUiStatus.loaded:
        final selected = _selection;
        return [
          SliverMainAxisGroup(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(0, 4, 0, 0),
                sliver: SliverList.builder(
                  itemCount: provider.items.length,
                  itemBuilder: (context, index) {
                    final termination = provider.items[index];
                    return TerminationListCard(
                      termination: termination,
                      statusLabels: provider.statuses,
                      selected: termination.id == selected,
                      onTap: () => _openDetails(termination.id),
                      onViewHistory: provider.hasAuditViewPermission
                          ? () => _openHistoryById(termination)
                          : null,
                    );
                  },
                ),
              ),
              PagedListFooter(list: provider.list),
            ],
          ),
        ];
    }
  }

  Widget _choiceFilter({
    required String label,
    required IconData icon,
    required String allLabel,
    required double width,
    required Map<String, String> items,
    required String? selected,
    required TextEditingController controller,
    required Future<void> Function(String?) onPicked,
  }) {
    return EntityFilterDropdown<MapEntry<String, String>>(
      isDense: true,
      label: label,
      icon: icon,
      width: width,
      defaultValue: allLabel,
      items: items.entries.toList(),
      displayText: (entry) => entry.value,
      idOf: (entry) => entry.key,
      selectedId: selected,
      searchController: controller,
      filterLocally: true,
      onChanged: (id) {
        onPicked(id as String?);
        controller.clear();
      },
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return Consumer<EmployeeTerminationsProvider>(
          builder: (context, provider, _) {
            final choices = provider.choices;
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 7,
              onReset: () {
                provider.resetFilters();
                _clearFilterSearches();
                setState(_searchController.clear);
              },
              children: [
                CompanyFilterDropdown<OffboardingCompanyModel>(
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
                    _clearFilterSearches();
                  },
                ),
                EntityFilterDropdown<OffboardingEmployeeOption>(
                  isDense: true,
                  label: 'Employee',
                  icon: Icons.badge_outlined,
                  width: width,
                  defaultValue: 'All Employees',
                  enabled: provider.selectedCompanyId != null,
                  disabledHint: 'Select a company first',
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
                _choiceFilter(
                  label: 'Termination Type',
                  icon: Icons.category_outlined,
                  allLabel: 'All Types',
                  width: width,
                  items: choices.types,
                  selected: provider.selectedType,
                  controller: _typeSearchController,
                  onPicked: provider.selectType,
                ),
                _choiceFilter(
                  label: 'Reason',
                  icon: Icons.help_outline_rounded,
                  allLabel: 'All Reasons',
                  width: width,
                  items: choices.reasons,
                  selected: provider.selectedReason,
                  controller: _reasonSearchController,
                  onPicked: provider.selectReason,
                ),
                _choiceFilter(
                  label: 'Initiated By',
                  icon: Icons.assignment_ind_outlined,
                  allLabel: 'All Initiators',
                  width: width,
                  items: choices.initiatedBy,
                  selected: provider.selectedInitiatedBy,
                  controller: _initiatedBySearchController,
                  onPicked: provider.selectInitiatedBy,
                ),
                EntityFilterDropdown<OffboardingNoticePolicyOption>(
                  isDense: true,
                  label: 'Notice Period Type',
                  icon: Icons.policy_outlined,
                  width: width,
                  defaultValue: 'All Notice Period Types',
                  enabled: provider.selectedCompanyId != null,
                  disabledHint: 'Select a company first',
                  items: provider.filterPolicies,
                  displayText: (policy) => policy.name,
                  idOf: (policy) => policy.id,
                  selectedId: provider.selectedPolicyId,
                  searchController: _policySearchController,
                  hasMore: provider.filterPoliciesHasMore,
                  isLoadingMore: provider.filterPoliciesLoadingMore,
                  onLoadMore: provider.loadMoreFilterPolicies,
                  onChanged: (id) {
                    provider.selectPolicy(id as int?);
                    _policySearchController.clear();
                  },
                ),
                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  width: width,
                  defaultValue: 'All Statuses',
                  items: provider.statuses.entries.toList(),
                  displayText: (entry) => entry.value,
                  idOf: (entry) => entry.key,
                  selectedId: provider.selectedStatus,
                  onChanged: (id) => provider.selectStatus(id as String?),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
