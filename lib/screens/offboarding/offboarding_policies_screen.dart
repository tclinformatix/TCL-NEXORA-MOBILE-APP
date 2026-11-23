import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/offboarding_policy_models.dart';
import '../../models/permission_models.dart';
import '../../providers/offboardingProviders/offboarding_policies_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/offboarding_policy_form_modal.dart';
import 'utils/offboarding_policy_widgets.dart';
import 'utils/offboarding_widgets.dart';
import '../../routes/app_navigation.dart';

/// The list screen both notice-policy features are built on — Resignation Policy
/// and Termination Policy are the same feature under two names: a searchable,
/// paginated list of one company's policies with a Company filter, create,
/// edit / delete / audit history on each card, and the model-wide audit history.
/// A card opens the policy's details page.
///
/// Each feature supplies its provider, titles, routes, permission key and the
/// audit-history endpoint; the host rebuilds this when its provider notifies (it
/// watches the provider).
class OffboardingPoliciesScreen extends StatefulWidget {
  final OffboardingPoliciesProviderBase provider;

  /// "Resignation Policy" / "Termination Policy" — the screen's title.
  final String title;

  /// "Resignation" / "Termination" — what the policy is used by.
  final String recordName;
  final String currentRoute;
  final String detailsRoute;
  final String permissionFeature;
  final String modelHistoryEndpoint;

  const OffboardingPoliciesScreen({
    super.key,
    required this.provider,
    required this.title,
    required this.recordName,
    required this.currentRoute,
    required this.detailsRoute,
    required this.permissionFeature,
    required this.modelHistoryEndpoint,
  });

  @override
  State<OffboardingPoliciesScreen> createState() =>
      _OffboardingPoliciesScreenState();
}

class _OffboardingPoliciesScreenState extends State<OffboardingPoliciesScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  // Owned here rather than in the filter drawer, so the dropdown keeps showing
  // its pick when the drawer is reopened.
  final _companySearchController = TextEditingController();

  Timer? _searchDebounce;

  OffboardingPoliciesProviderBase get _provider => widget.provider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, _provider);
      if (restored != null) {
        _provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        setState(() {});
      }
      await _provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !_provider.hasViewPermission) return;
      await _provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _companySearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _provider.checkActionPermissions(
      context: context,
      forceRefresh: true,
    );
    if (!mounted || !_provider.hasViewPermission) return;
    await _provider.fetchUtils(force: true);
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

  void _openDetails(OffboardingPolicyModel policy) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      widget.detailsRoute,
      arguments: policy.id,
    );
  }

  Future<void> _openCreateModal() async {
    final provider = _provider;
    final result = await showModalBottomSheet<OffboardingPolicyFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => OffboardingPolicyFormModal(
        policyTitle: widget.title,
        companies: provider.companies,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
    if (result == null || !mounted) return;
    await provider.createPolicy(
      companyId: result.companyId,
      name: result.name,
      days: result.days,
      description: result.description,
    );
  }

  Future<void> _openEditModal(OffboardingPolicyModel policy) async {
    final provider = _provider;
    final result = await showModalBottomSheet<OffboardingPolicyFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => OffboardingPolicyFormModal(
        policyTitle: widget.title,
        initial: policy,
      ),
    );
    if (result == null || !mounted) return;
    await provider.updatePolicy(
      policy.id,
      name: result.name,
      days: result.days,
      description: result.description,
    );
  }

  Future<void> _confirmDelete(OffboardingPolicyModel policy) {
    final provider = _provider;
    return confirmOffboardingDelete(
      context,
      title: 'Delete ${widget.title}',
      message: 'Are you sure you want to delete this notice period policy?',
      content: Text(
        '${policy.name} — ${policy.daysLabel}',
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      onDelete: () => provider.deletePolicy(policy.id),
    );
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AuditHistoryModal(
        baseEndpoint: widget.modelHistoryEndpoint,
        fallbackModelName: widget.title,
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(OffboardingPolicyModel policy) {
    final provider = _provider;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(policy.id, force: true),
          title: '${widget.title} History',
          moduleHeaderWidget: Text(
            policy.name,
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
    final provider = _provider;
    return AppShell(
      currentRoute: widget.currentRoute,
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
      floatingActionButton: _buildFab(),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              key: PageStorageKey(widget.currentRoute),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: widget.title,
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
                        hint: 'Search by name or description...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: '${widget.title} Filters',
                          onPressed: () => Scaffold.of(context).openEndDrawer(),
                          icon: const Icon(Icons.filter_alt_rounded),
                        ),
                        onChanged: (value) => _onSearchChanged(value ?? ''),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
                ..._buildBody(),
              ],
            ),
          );
        },
      ),
    );
  }

  bool get _canCreate =>
      _provider.hasCreatePermission &&
      _provider.utilsStatus == DataUiStatus.loaded &&
      _provider.selectedCompanyId != null;

  Widget? _buildFab() {
    final provider = _provider;
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return null;
    }
    final canCreate = _canCreate;
    final actions = <ActionButton>[
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: _openModelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View ${widget.title} Audit History',
        ),
      if (canCreate)
        ActionButton(
          onPressed: _openCreateModal,
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'New ${widget.title}',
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
    return ExpandableFab(distance: 112, children: actions);
  }

  List<Widget> _buildBody() {
    final provider = _provider;
    const skeleton = [
      SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 6, itemHeight: 110),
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
              widget.permissionFeature,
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
    return _buildList();
  }

  List<Widget> _buildList() {
    final provider = _provider;
    switch (provider.listStatus) {
      case DataUiStatus.initial:
        return const [];
      case DataUiStatus.loading:
        return [
          SliverList.list(
            children: const [
              SkeletonLoaderCard(height: 100),
              SkeletonLoaderCard(height: 100),
              SkeletonLoaderCard(height: 100),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          OffboardingMessageSliver(
            message:
                provider.listError ?? 'Failed to load notice period policies',
          ),
        ];
      case DataUiStatus.empty:
        return [
          OffboardingEmptySliver(
            filtered: provider.hasActiveFilters,
            icon: Icons.policy_outlined,
            title: 'No Notice Period Policies',
            emptyMessage:
                'No ${widget.recordName.toLowerCase()} policies have been set up for the selected company.',
            action: _canCreate
                ? ElevatedButton.icon(
                    onPressed: _openCreateModal,
                    icon: const Icon(Icons.add),
                    label: const Text('Create Policy'),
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
                final policy = provider.items[index];
                return OffboardingPolicyCard(
                  policy: policy,
                  recordName: widget.recordName,
                  onTap: () => _openDetails(policy),
                  onEdit: provider.hasUpdatePermission
                      ? () => _openEditModal(policy)
                      : null,
                  onDelete: provider.hasDeletePermission
                      ? () => _confirmDelete(policy)
                      : null,
                  onViewHistory: provider.hasAuditViewPermission
                      ? () => _openHistoryById(policy)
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
        final width = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return ListenableBuilder(
          listenable: _provider,
          builder: (context, _) {
            final provider = _provider;
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 1,
              onReset: () {
                provider.resetFilters();
                _companySearchController.clear();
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
                    _companySearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }
}
