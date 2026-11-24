import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../providers/salaryAdvanceProviders/early_payouts_provider_base.dart';
import '../../routes/app_routes.dart';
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
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/early_payout_form_modal.dart';
import 'utils/early_payout_prefill.dart';
import 'utils/my_early_payout_widgets.dart';
import '../../routes/app_navigation.dart';

/// The list screen both early-payout features are built on: a searchable,
/// paginated list with Company / Payroll Run / Status filters and a create
/// action. My Early Payouts and Employee Early Payouts only differ in the
/// provider, the titles / routes / permission key and a few opt-ins, all passed
/// in here:
///
/// * [extraRunFilters] — more filter fields, placed right after Payroll Run (the
///   Employee filter, which is scoped on it); [onRunScopeChanged] tells the host
///   to clear its own search controllers when the company or run changes or the
///   filters are reset, since those controllers live in the host's `State`.
/// * [extraFabActions] — actions offered next to create (model audit history).
/// * [showEmployee] / [onViewHistory] — whose request a card is and its optional
///   "View History" menu.
///
/// Update, submit, delete and the PDF live on the details page only, so a freshly
/// created request (a Draft) opens straight into it. The host rebuilds this when
/// its provider notifies (it watches the provider).
///
/// A [prefill] is how another screen sends the user here to request an early
/// payout (see [EarlyPayoutPrefill]): once the permissions and filters have
/// loaded the create form opens with it, once. Without the `create` permission
/// the screen says so instead.
class EarlyPayoutsListScreen extends StatefulWidget {
  final EarlyPayoutsProviderBase provider;
  final String title;
  final String searchHint;
  final String filtersTooltip;
  final String currentRoute;
  final String detailsRoute;
  final String permissionFeature;
  final bool showEmployee;

  /// Builds the create form (each feature configures its own); [prefill] is
  /// null unless the user arrived with one.
  final Widget Function(BuildContext context, EarlyPayoutPrefill? prefill)
  createModalBuilder;

  /// Open the create form with this on arrival.
  final EarlyPayoutPrefill? prefill;

  /// Performs the create call for what the form returned; the new request's id,
  /// or null when it failed.
  final Future<int?> Function(EarlyPayoutFormResult result) createRequest;

  final List<Widget> Function(double width)? extraRunFilters;

  /// The pick memory of the wrapper's own filter dropdowns, kept in the
  /// navigation snapshot alongside the screen's.
  final Map<String, TextEditingController> pickControllers;
  final VoidCallback? onRunScopeChanged;
  final List<ActionButton> extraFabActions;
  final void Function(MyEarlyPayoutListItemModel request)? onViewHistory;

  const EarlyPayoutsListScreen({
    super.key,
    required this.provider,
    required this.title,
    required this.searchHint,
    required this.filtersTooltip,
    required this.currentRoute,
    required this.detailsRoute,
    required this.permissionFeature,
    required this.createModalBuilder,
    required this.createRequest,
    this.prefill,
    this.showEmployee = false,
    this.extraRunFilters,
    this.pickControllers = const {},
    this.onRunScopeChanged,
    this.extraFabActions = const [],
    this.onViewHistory,
  });

  @override
  State<EarlyPayoutsListScreen> createState() => _EarlyPayoutsListScreenState();
}

class _EarlyPayoutsListScreenState extends State<EarlyPayoutsListScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _filterCompanySearchController = TextEditingController();
  final _filterRunSearchController = TextEditingController();

  Timer? _searchDebounce;
  Timer? _filterRunSearchDebounce;

  EarlyPayoutsProviderBase get _provider => widget.provider;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side `payroll_run_search` is driven by listening on the controller.
    _filterRunSearchController.addListener(_onFilterRunSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        _provider,
        extra: () => {
          'picks': captureFilterPicks({
            ...widget.pickControllers,
            'run': _filterRunSearchController,
          }),
        },
      );
      if (restored != null) {
        _provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          ...widget.pickControllers,
          'run': _filterRunSearchController,
        });
        setState(() {});
      }
      await _provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !_provider.hasViewPermission) return;
      await _provider.fetchUtils();
      if (!mounted) return;
      await _openPrefilledCreate();
    });
  }

  /// Arriving from another screen with an approved payroll: open the request
  /// form pre-filled. The screen only ever does this once.
  Future<void> _openPrefilledCreate() async {
    final prefill = widget.prefill;
    if (prefill == null) return;
    if (!_provider.hasCreatePermission) {
      CustomToast.showToast(
        'You do not have permission to request an early payout.',
        type: ToastType.error,
      );
      return;
    }
    await _openCreateModal(prefill: prefill);
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterRunSearchController.dispose();
    _searchDebounce?.cancel();
    _filterRunSearchDebounce?.cancel();
    super.dispose();
  }

  void _onFilterRunSearchChanged() {
    _filterRunSearchDebounce?.cancel();
    _filterRunSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _provider.searchFilterRuns(_filterRunSearchController.text);
    });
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

  void _openDetails(int requestId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      widget.detailsRoute,
      arguments: requestId,
    );
  }

  Future<void> _openCreateModal({EarlyPayoutPrefill? prefill}) async {
    final result = await showModalBottomSheet<EarlyPayoutFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => widget.createModalBuilder(context, prefill),
    );
    if (result == null || !mounted) return;
    final createdId = await widget.createRequest(result);
    if (createdId == null || !mounted) return;
    _openDetails(createdId);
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
                        hint: widget.searchHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: widget.filtersTooltip,
                          onPressed: () => Scaffold.of(context).openEndDrawer(),
                          icon: Badge(
                            isLabelVisible: _provider.activeFilterCount > 0,
                            label: Text('${_provider.activeFilterCount}'),
                            child: const Icon(Icons.filter_alt_rounded),
                          ),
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

  Widget? _buildFab() {
    final provider = _provider;
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return null;
    }
    final canCreate = provider.hasCreatePermission;
    final actions = <ActionButton>[
      ...widget.extraFabActions,
      if (canCreate)
        ActionButton(
          onPressed: _openCreateModal,
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Request Early Payout',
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
        child: GenericSkeletonLoader(itemCount: 6, itemHeight: 138),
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
        EarlyPayoutMessageSliver(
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
              SkeletonLoaderCard(height: 130),
              SkeletonLoaderCard(height: 130),
              SkeletonLoaderCard(height: 130),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          EarlyPayoutMessageSliver(
            message: provider.listError ?? 'Failed to load early payouts',
          ),
        ];
      case DataUiStatus.empty:
        return [
          EarlyPayoutEmptySliver(
            filtered: provider.hasActiveFilters,
            action: provider.hasCreatePermission
                ? ElevatedButton.icon(
                    onPressed: _openCreateModal,
                    icon: const Icon(Icons.add),
                    label: const Text('Request Early Payout'),
                  )
                : null,
          ),
        ];
      case DataUiStatus.loaded:
        final onViewHistory = widget.onViewHistory;
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 88),
            sliver: SliverList.builder(
              itemCount: provider.items.length,
              itemBuilder: (context, index) {
                final request = provider.items[index];
                return MyEarlyPayoutListCard(
                  request: request,
                  statusLabels: provider.statuses,
                  showEmployee: widget.showEmployee,
                  onTap: () => _openDetails(request.id),
                  onViewHistory: onViewHistory == null
                      ? null
                      : () => onViewHistory(request),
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
              skeletonItemCount: 3,
              onReset: () {
                provider.resetFilters();
                widget.onRunScopeChanged?.call();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterRunSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<MyEarlyPayoutCompanyModel>(
                  isDense: true,
                  width: width,
                  items: provider.companies,
                  displayText: (company) => company.name,
                  idOf: (company) => company.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    widget.onRunScopeChanged?.call();
                    _filterCompanySearchController.clear();
                    _filterRunSearchController.clear();
                  },
                ),
                EntityFilterDropdown<MyEarlyPayoutRunOptionModel>(
                  isDense: true,
                  label: 'Payroll Run',
                  icon: Icons.event_repeat_rounded,
                  width: width,
                  defaultValue: 'All Payroll Runs',
                  items: provider.filterRuns,
                  displayText: (run) => run.displayName,
                  idOf: (run) => run.id,
                  selectedId: provider.selectedRunId,
                  searchController: _filterRunSearchController,
                  hasMore: provider.filterRunsHasMore,
                  isLoadingMore: provider.filterRunsLoadingMore,
                  onLoadMore: provider.loadMoreFilterRuns,
                  onChanged: (id) {
                    provider.selectRun(id as int?);
                    widget.onRunScopeChanged?.call();
                    _filterRunSearchController.clear();
                  },
                ),
                ...?widget.extraRunFilters?.call(width),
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
