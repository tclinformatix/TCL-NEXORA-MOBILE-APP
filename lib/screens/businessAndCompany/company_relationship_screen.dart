import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/businessCompany/company_relationship_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/businessCompanyProviders/company_relationship_provider.dart';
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
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/company_relationship_modals.dart';
import 'utils/company_group_utils.dart';
import 'utils/company_hierarchy_canvas.dart';
import 'utils/company_relationship_utils.dart';
import '../../routes/app_navigation.dart';

/// Company Relationship (`company-relationship`): the relationships one company
/// is part of — as the source or the target — on two tabs. **Inter-Company
/// Relationships** is the cards, with search (either company, the type, the
/// notes) under the tab bar and type and validity filters in the end drawer;
/// **Corporate Hierarchy & Network** is the company's hierarchy on a pan-and-zoom
/// canvas, whose end drawer holds the root company. A card opens the details
/// page, where a relationship is edited or deleted; the card's own menu holds the
/// record's history.
class CompanyRelationshipScreen extends StatefulWidget {
  const CompanyRelationshipScreen({super.key});

  @override
  State<CompanyRelationshipScreen> createState() =>
      _CompanyRelationshipScreenState();
}

class _CompanyRelationshipScreenState extends State<CompanyRelationshipScreen>
    with SingleTickerProviderStateMixin {
  // The two tabs, by index.
  static const int _tabList = 0;
  static const int _tabHierarchy = 1;

  /// The tab bar's height, and the search field's under it, which only the
  /// list tab has: the app bar's bottom is exactly as tall as what it holds.
  static const double _tabBarHeight = kToolbarHeight - 14;
  static const double _searchHeight = kToolbarHeight + 6;

  late final TabController _tabs = TabController(length: 2, vsync: this);

  /// The tab showing (the one the swipe is past the middle of), which decides
  /// the app bar's bottom, its action, the end drawer and the pagination bar.
  int _tab = _tabList;

  /// True while a finger is on the hierarchy canvas, so the page neither scrolls
  /// nor swipes to the other tab while the canvas is dragged.
  final ValueNotifier<bool> _canvasTouched = ValueNotifier(false);

  /// The nested scroll view's outer (header) scroller, which is brought back to
  /// the top when the hierarchy tab opens.
  final ScrollController _outerScroll = ScrollController();

  /// The hierarchy tab is showing and the app bar is back out: the title row
  /// can no longer be scrolled away by a drag on the bar.
  bool _titleLocked = false;

  /// Whether the app bar is fully out (not scrolled away at all).
  bool get _headerExpanded =>
      !_outerScroll.hasClients || _outerScroll.offset <= 0.5;

  /// Whether the drag in progress began with the app bar fully out. The
  /// refresh indicator can start a pull from an update or an overscroll, not
  /// only from the start of a drag, so the answer is taken once, at the start,
  /// and holds for the whole drag.
  bool _dragBeganExpanded = true;

  bool _pullAllowed(ScrollNotification notification) {
    if (notification.depth > 2) return false;
    if (notification is ScrollStartNotification) {
      _dragBeganExpanded = _headerExpanded;
    }
    return _dragBeganExpanded;
  }

  /// The hierarchy tab's own scroller. It has no extent (the canvas fills the
  /// page) and is only there for the pull-down; with a controller of its own it is
  /// not part of the nested scroll view's coordination, so a drag on it can never
  /// collapse the app bar.
  final ScrollController _hierarchyScroll = ScrollController();
  final CompanyHierarchyViewportController _canvasController =
      CompanyHierarchyViewportController();

  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _rootCompanySearchController =
      TextEditingController();
  final TextEditingController _filterTypeSearchController =
      TextEditingController();
  final TextEditingController _filterStatusSearchController =
      TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _tabs.animation!.addListener(_onTabAnimation);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<CompanyRelationshipProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await _loadData(provider);
    });
  }

  @override
  void dispose() {
    _tabs.animation?.removeListener(_onTabAnimation);
    _tabs.dispose();
    _canvasTouched.dispose();
    _outerScroll.dispose();
    _hierarchyScroll.dispose();
    _canvasController.dispose();
    _jumpController.dispose();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _rootCompanySearchController.dispose();
    _filterTypeSearchController.dispose();
    _filterStatusSearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  /// Follows the swipe: the tab changes when it is past its middle, which is
  /// when the app bar's action, the end drawer and the pagination bar change and
  /// the provider is told which view is showing (it fetches the one that went
  /// out of date meanwhile). The search field follows the swipe itself.
  void _onTabAnimation() {
    final shown = _tabs.animation!.value.round();
    if (shown == _tab) return;
    setState(() {
      _tab = shown;
      if (shown != _tabHierarchy) _titleLocked = false;
    });
    // A list scrolled up has the app bar collapsed; the canvas has no scroll to
    // bring it back, so it is brought back here, and only then is the title row
    // made un-collapsible (that changes the bar's size, which would jump it).
    if (shown == _tabHierarchy) {
      final back = _outerScroll.hasClients
          ? _outerScroll.animateTo(
              0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
            )
          : Future<void>.value();
      back.whenComplete(() {
        if (mounted && _tab == _tabHierarchy) {
          setState(() => _titleLocked = true);
        }
      });
    }
    context.read<CompanyRelationshipProvider>().setViewMode(
      shown == _tabHierarchy
          ? CompanyRelationshipViewMode.hierarchy
          : CompanyRelationshipViewMode.table,
    );
  }

  /// The list is scoped to a company, so the utils (which choose the first one)
  /// load first; then whichever tab is showing.
  Future<void> _loadData(
    CompanyRelationshipProvider provider, {
    bool force = false,
  }) async {
    await provider.fetchUtils(force: force);
    if (!mounted) return;
    if (provider.viewMode == CompanyRelationshipViewMode.hierarchy) {
      await provider.fetchHierarchy();
    } else {
      await provider.fetchRelationships();
    }
  }

  Future<void> _refresh() async {
    final provider = context.read<CompanyRelationshipProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await _loadData(provider, force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<CompanyRelationshipProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<CompanyRelationshipProvider>().clearSearch();
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetails(CompanyRelationshipListItem relationship) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.companyRelationshipDetails,
      arguments: relationship.id,
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.companyRelationshipModelHistory,
        fallbackModelName: 'Company Relationship',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    CompanyRelationshipListItem relationship,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<CompanyRelationshipProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: relationship.id, force: true),
            title: 'Company Relationship History',
            moduleHeaderWidget: Text(
              relationship.title,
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
    CompanyRelationshipProvider provider,
  ) async {
    final result = await showModalBottomSheet<CompanyRelationshipFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyRelationshipFormModal(
        companies: provider.companies,
        relationshipTypes: provider.relationshipTypes,
        preselectedCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createRelationship(result);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyRelationshipProvider>();
    final inList = _tab == _tabList;
    final gate = _gateSlivers(provider);

    return AppShell(
      currentRoute: AppRoutes.companyRelationship,
      endDrawer: inList ? _buildFilters() : _buildHierarchyFilters(),
      bottomNavBar: gate == null && inList && provider.relationships.isNotEmpty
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
          // Until the user may see the feature and has a company to look at,
          // there are no tabs: just the app bar and what is wrong.
          if (gate != null) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: 'Company Relationship',
                    subtitle: provider.selectedCompany?.name,
                  ),
                  ...gate,
                ],
              ),
            );
          }

          // The tab pages, built once: the header below is rebuilt on every frame
          // of a tab switch, the pages are not.
          final pages = ValueListenableBuilder<bool>(
            valueListenable: _canvasTouched,
            builder: (context, touched, _) => TabBarView(
              controller: _tabs,
              // A finger on the canvas pans it; it must not swipe away.
              physics: touched ? const NeverScrollableScrollPhysics() : null,
              children: [_listTab(provider), _hierarchyTab(provider)],
            ),
          );

          // The refresh is around the whole nested scroll view, not in each tab:
          // a pull-down on a tab is taken by the header's scroller first, which
          // a tab's own indicator never hears.
          return RefreshIndicator(
            onRefresh: _refresh,
            // The pull-down reaches the page as an overscroll of the tab body
            // (depth 2: the swipe view is between), or of the header's scroller
            // (depth 0). A sideways overscroll is ignored by the indicator.
            // Only for a drag that began with the header fully out: a list
            // scrolled up collapses the app bar first, and the list under it is
            // at its own top the whole time the bar comes back, which would
            // pass for a pull.
            notificationPredicate: _pullAllowed,
            child: AnimatedBuilder(
              animation: _tabs.animation!,
              child: pages,
              builder: (context, pages) {
                // 1 on the list tab, 0 on the hierarchy tab, and in between while
                // the tabs change: the search field grows into view and shrinks
                // away with the swipe, the app bar's bottom with it.
                final search = (1 - _tabs.animation!.value).clamp(0.0, 1.0);
                return NestedScrollView(
                  controller: _outerScroll,
                  // The hierarchy tab is a canvas: the header neither collapses
                  // nor moves while it is showing.
                  physics: inList ? null : const NeverScrollableScrollPhysics(),
                  headerSliverBuilder: (context, innerBoxIsScrolled) {
                    final bar = CustomSliverAppBar(
                      floating: true,
                      pinned: true,
                      isTitleCollapsible: !_titleLocked,
                      title: 'Company Relationship',
                      subtitle: provider.selectedCompany?.name,
                      // The list's filter is the search field's; the hierarchy
                      // has no search field, so its filter is a button here.
                      actions: inList
                          ? null
                          : [
                              IconButton(
                                tooltip: 'Hierarchy Filters',
                                onPressed: () =>
                                    Scaffold.of(context).openEndDrawer(),
                                icon: const Icon(Icons.filter_alt_rounded),
                              ),
                            ],
                      appBarBottomWidget: PreferredSize(
                        preferredSize: Size.fromHeight(
                          _tabBarHeight + _searchHeight * search,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: _tabBarHeight,
                              child: TabBar(
                                controller: _tabs,
                                isScrollable: true,
                                tabAlignment: TabAlignment.start,
                                tabs: const [
                                  TabHeader(
                                    title: 'Inter-Company Relationships',
                                    icon: Icons.link_rounded,
                                  ),
                                  TabHeader(
                                    title: 'Corporate Hierarchy & Network',
                                    icon: Icons.account_tree_outlined,
                                  ),
                                ],
                              ),
                            ),
                            if (search > 0)
                              ClipRect(
                                child: Align(
                                  alignment: Alignment.topCenter,
                                  heightFactor: search,
                                  child: Opacity(
                                    opacity: search,
                                    child: _searchField(context, provider),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                    return [
                      SliverOverlapAbsorber(
                        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                          context,
                        ),
                        sliver: bar,
                      ),
                    ];
                  },
                  body: pages!,
                );
              },
            ),
          );
        },
      ),
    );
  }

  /// The search field with its filter button, [_searchHeight] tall: what the app
  /// bar's bottom grows by on the list tab.
  Widget _searchField(BuildContext context, CompanyRelationshipProvider provider) {
    return SizedBox(
      height: _searchHeight,
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 6),
        child: CustomTextFormField(
          controller: _searchController,
          hint: 'Search by company, type, notes...',
          prefixIcon: const Icon(Icons.search_rounded),
          suffix: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close_rounded),
                )
              : null,
          suffixIcon: IconButton(
            tooltip: 'Company Relationship Filters',
            onPressed: () => Scaffold.of(context).openEndDrawer(),
            icon: Badge(
              isLabelVisible: provider.activeFilterCount > 0,
              label: Text('${provider.activeFilterCount}'),
              child: const Icon(Icons.filter_alt_rounded),
            ),
          ),
          onChanged: (v) => _onSearchChanged(v ?? ''),
          maxLines: 1,
        ),
      ),
    );
  }

  /// What shows instead of the tabs while the feature cannot be used yet, or
  /// `null` once it can.
  List<Widget>? _gateSlivers(CompanyRelationshipProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.companyRelationship,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        _messageView(
          provider.utilsError ?? 'Failed to load company relationship filters',
        ),
      ];
    }
    if (provider.selectedCompanyId == null) {
      return [_messageView('No companies are available to you.')];
    }
    return null;
  }

  Widget? _buildFab(
    BuildContext context,
    CompanyRelationshipProvider provider,
  ) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Company Relationship History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      // A relationship joins two companies, so there must be two to choose from.
      if (provider.hasCreatePermission && provider.companies.length > 1)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Company Relationship',
          onPressed: () => _openCreateModal(context, provider),
        ),
    ];

    if (actions.isEmpty) return null;

    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }

    return ExpandableFab(
      distance: 112,
      children: [
        for (final action in actions)
          ActionButton(
            onPressed: action.onPressed,
            icon: action.icon,
            color: action.color,
            tooltip: action.tooltip,
          ),
      ],
    );
  }

  // ── Tabs ──────────────────────────────────────────────────────────────────

  /// The cards. Pulling the list down refreshes it.
  Widget _listTab(CompanyRelationshipProvider provider) {
    final Widget body;
    if (provider.listStatus == DataUiStatus.loading) {
      body = const SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
      );
    } else if (provider.listStatus == DataUiStatus.error) {
      body = _messageView(
        provider.listError ?? 'Failed to load company relationships',
      );
    } else if (provider.listStatus == DataUiStatus.empty) {
      body = _noItemsView(provider);
    } else if (provider.listStatus == DataUiStatus.initial) {
      body = const SliverToBoxAdapter(child: SizedBox.shrink());
    } else {
      body = _buildListView(provider);
    }

    return CustomScrollView(
      key: const PageStorageKey('company_relationship_list'),
      slivers: [_overlapInjector(), body],
    );
  }

  Widget _buildListView(CompanyRelationshipProvider provider) {
    final relationships = provider.relationships;
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 64),
      sliver: SliverList.builder(
        itemCount: relationships.length,
        itemBuilder: (context, index) {
          final relationship = relationships[index];
          return CompanyRelationshipListCard(
            relationship: relationship,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(relationship),
            onViewHistory: () => _openHistoryByIdModal(context, relationship),
          );
        },
      ),
    );
  }

  /// The room the app bar takes, which a tab's first sliver gives up: the bar is
  /// wrapped in an overlap absorber (see the header builder), which keeps what it
  /// pins out of the header's scroll extent, so with the bar unable to collapse
  /// (the hierarchy tab) the header has nothing to scroll at all.
  Widget _overlapInjector() => Builder(
    builder: (context) => SliverOverlapInjector(
      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
    ),
  );

  /// The company's hierarchy: the counts above, the canvas filling the rest. The
  /// strip of counts is where a pull-down refreshes (a finger on the canvas pans
  /// it), and the root company is changed from the filter button in the app bar.
  Widget _hierarchyTab(CompanyRelationshipProvider provider) {
    final theme = Theme.of(context);
    final hierarchy = provider.hierarchy;
    final labelSize = theme.textTheme.labelLarge?.fontSize;

    // The canvas is deliberately *not* inside a scroll view: a scrollable around
    // it would compete for the vertical drags the canvas pans with (and win,
    // being a scrollable that can overscroll). Only the strip of counts is one,
    // and it is the handle for the pull-down refresh. It has a controller of
    // its own and is not primary, so it is not part of the nested scroll view's
    // coordination and cannot collapse the app bar.
    return Column(
      children: [
        CustomScrollView(
          key: const PageStorageKey('company_relationship_hierarchy'),
          controller: _hierarchyScroll,
          primary: false,
          shrinkWrap: true,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _overlapInjector(),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: hierarchy == null
                    ? const SizedBox(height: 28)
                    : Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedChip(
                            label:
                                'Parents / Holdings: ${hierarchy.parents.length}',
                            color: Colors.blueGrey,
                            fontSize: labelSize,
                          ),
                          OutlinedChip(
                            label:
                                'Subsidiaries: ${hierarchy.subsidiaries.length}',
                            color: Colors.blue,
                            fontSize: labelSize,
                          ),
                          OutlinedChip(
                            label:
                                'Sister Concerns: ${hierarchy.sisters.length}',
                            color: Colors.cyan,
                            fontSize: labelSize,
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: theme.cardColor,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: CompanyHierarchyPanel(
                  status: provider.hierarchyStatus,
                  hierarchy: hierarchy,
                  error: provider.hierarchyError,
                  onRetry: provider.fetchHierarchy,
                  onSelectCompany: provider.selectCompany,
                  controller: _canvasController,
                  onOpenFullScreen: () =>
                      CompanyHierarchyFullScreenPage.open(provider),
                  onTouchChanged: (touching) => _canvasTouched.value = touching,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<CompanyRelationshipProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 3,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _filterTypeSearchController.clear();
                  _filterStatusSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<CompanyRelationshipCompany>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.companies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    provider.selectCompany(value as int?);
                    _filterCompanySearchController.clear();
                  },
                ),
                EntityFilterDropdown<CompanyRelationshipChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Relationship Type',
                  icon: Icons.category_outlined,
                  defaultValue: 'All Relationship Types',
                  items: provider.relationshipTypes,
                  displayText: (t) => t.label,
                  idOf: (t) => t.value,
                  selectedId: provider.selectedType,
                  searchController: _filterTypeSearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    provider.selectRelationshipType(value as String?);
                    _filterTypeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<CompanyRelationshipStatusChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Validity Status',
                  icon: Icons.flag_outlined,
                  defaultValue: 'All Statuses',
                  items: companyRelationshipStatusChoices,
                  displayText: (s) => s.label,
                  idOf: (s) => s.value,
                  selectedId: provider.selectedIsActive,
                  searchController: _filterStatusSearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    provider.selectIsActive(value as bool?);
                    _filterStatusSearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// The hierarchy tab's drawer: only the root company (the hierarchy has no
  /// type or validity to filter by).
  Widget _buildHierarchyFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<CompanyRelationshipProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              title: 'Hierarchy Filters',
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 1,
              children: [
                CompanyFilterDropdown<CompanyRelationshipCompany>(
                  label: 'Root Company',
                  isDense: true,
                  width: filterWidth,
                  items: provider.companies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _rootCompanySearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    provider.selectCompany(value as int?);
                    _rootCompanySearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _messageView(String message) {
    return SliverFillRemaining(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _noItemsView(CompanyRelationshipProvider provider) {
    final isFiltered = provider.hasActiveFilters;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered ? Icons.search_off_rounded : Icons.link_off_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered
                    ? 'No Results Found'
                    : 'No Company Relationships Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'This company has no relationships yet. Create the first '
                          'one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered &&
                  provider.hasCreatePermission &&
                  provider.companies.length > 1) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Company Relationship'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Company Relationship List Card ────────────────────────────────────────────

/// One relationship. Tapping opens the details page; the menu holds the
/// record's history, only when the user may view it (and is absent otherwise).
///
/// Header: the relationship type (coloured outlined chip) with the validity
/// chip at the right and the menu at the far right. Under it the two companies,
/// source then target. The translucent panel under the header: the ownership
/// stake, the period, the notes and when it was created.
class CompanyRelationshipListCard extends StatelessWidget {
  final CompanyRelationshipListItem relationship;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onViewHistory;

  const CompanyRelationshipListCard({
    super.key,
    required this.relationship,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final hasMenu = hasAuditViewPermission && onViewHistory != null;
    final stake = relationship.ownershipPercentage;
    final period = formatRelationshipPeriod(
      relationship.startDate,
      relationship.endDate,
    );
    final notes = relationship.description.trim();

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: hasMenu ? 8 : 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 8,
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    CompanyRelationshipTypeChip(
                                      type: relationship.relationshipType,
                                      label: relationship.typeLabel,
                                    ),
                                  ],
                                ),
                              ),

                              SolidColorChip(
                                label: relationship.statusLabel,
                                color: companyRelationshipStatusColor(
                                  relationship.isActive,
                                ),
                                fontSize: labelStyle?.fontSize,
                              ),
                            ],
                          ),

                          Wrap(
                            spacing: 30,
                            runSpacing: 2,
                            children: [
                              if (stake != null)
                                TitleValueText(
                                  title: 'Ownership:',
                                  value: formatOwnershipPercentage(stake),
                                  style: labelStyle,
                                ),

                              if (period != null)
                                TitleValueText(
                                  title: 'Period:',
                                  value: period,
                                  style: labelStyle,
                                ),

                              if (notes.isNotEmpty)
                                TitleValueText(
                                  title: 'Notes:',
                                  value: notes,
                                  style: labelStyle,
                                ),

                              TitleValueText(
                                title: 'Created:',
                                value: formatCompanyGroupDate(
                                  relationship.createdAt,
                                ),
                                style: labelStyle,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (hasMenu)
                    PopupMenuButton(
                      padding: EdgeInsets.zero,
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                      ],
                    ),
                ],
              ),

              // Source and target, side by side with an arrow between them.
              Padding(
                padding: EdgeInsets.only(
                  right: hasMenu ? 8 : 0,
                  top: hasMenu ? 0 : 6,
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 2,
                    children: [
                      Expanded(
                        child: _CompanyBox(
                          key: const ValueKey('card-from'),
                          name: relationship.fromCompanyName,
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 20,
                        color: companyRelationshipTypeStyle(
                          relationship.relationshipType,
                        ).color,
                      ),
                      Expanded(
                        child: _CompanyBox(
                          key: const ValueKey('card-to'),
                          name: relationship.toCompanyName,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One company of a relationship in a translucent blue-grey box: its name, bold.
class _CompanyBox extends StatelessWidget {
  final String name;

  const _CompanyBox({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      alignment: Alignment.centerLeft,
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(40),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Text(
        name.isEmpty ? 'Company' : name,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.textTheme.bodyMedium?.color,
          fontWeight: FontWeight.bold,
        ),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
