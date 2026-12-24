import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/offboarding/resignation_models.dart';
import '../../models/permission_models.dart';
import '../../providers/offboardingProviders/resignations_provider_base.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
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
import 'utils/offboarding_widgets.dart';
import 'utils/resignation_widgets.dart';
import '../../routes/app_navigation.dart';

/// The list screen both resignation features are built on: a paginated list with
/// a Status filter and a create action. My Resignation Requests and Employee
/// Resignation Management only differ in the provider, the titles / routes /
/// permission key and a few opt-ins, all passed in here:
///
/// * [searchHint] — null leaves out the search field (the self-service endpoint
///   can't search), which moves the filter icon into the app bar.
/// * [leadingFilters] — more filter fields, placed before Reason / Status (HR's
///   Company, Employee and Notice Period Type); [onFiltersReset] tells the host to
///   clear its own search controllers when the filters are reset, since those
///   controllers live in the host's `State`.
/// * [showReasonFilter] — HR can filter by reason; the self-service list can't.
/// * [extraFabActions] — actions offered next to create (model audit history).
/// * [showEmployee] / [onViewHistory] — whose resignation a card is and its
///   optional "View History" menu.
///
/// Update, cancel and submit live on the details page only, so a freshly created
/// resignation (a Draft) opens straight into it. The host rebuilds this when its
/// provider notifies (it watches the provider).
class ResignationsListScreen extends StatefulWidget {
  final ResignationsProviderBase provider;
  final String title;
  final String? subtitle;
  final String? searchHint;
  final String filtersTooltip;
  final String emptyMessage;
  final String currentRoute;
  final String detailsRoute;

  /// The details page for a resignation, shown beside the list on wide
  /// windows (narrower ones push [detailsRoute]).
  final Widget Function(BuildContext context, int resignationId) detailsBuilder;

  /// What a resignation id is only unique within (HR's company): the pane
  /// closes when it changes.
  final Object? Function()? selectionScope;
  final String permissionFeature;
  final bool showEmployee;
  final bool showReasonFilter;

  /// Builds the create form (each feature configures its own).
  /// The form saves through `save` ([createResignation]) and stays open when it
  /// fails.
  final Widget Function(
    BuildContext context,
    Future<int?> Function(ResignationFormData data) save,
  )
  createModalBuilder;

  /// Performs the create call for what the form returned; the new resignation's
  /// id, or null when it failed.
  final Future<int?> Function(ResignationFormData data) createResignation;

  /// Whether the create action is available right now (HR needs a company).
  final bool canCreateNow;

  final List<Widget> Function(double width)? leadingFilters;

  /// The pick memory of the wrapper's own filter dropdowns, kept in the
  /// navigation snapshot alongside the screen's.
  final Map<String, TextEditingController> pickControllers;
  final VoidCallback? onFiltersReset;
  final List<ActionButton> extraFabActions;
  final void Function(ResignationListItemModel resignation)? onViewHistory;

  const ResignationsListScreen({
    super.key,
    required this.provider,
    required this.title,
    this.subtitle,
    this.searchHint,
    required this.filtersTooltip,
    required this.emptyMessage,
    required this.currentRoute,
    required this.detailsRoute,
    required this.detailsBuilder,
    this.selectionScope,
    required this.permissionFeature,
    required this.createModalBuilder,
    required this.createResignation,
    this.canCreateNow = true,
    this.showEmployee = false,
    this.showReasonFilter = false,
    this.leadingFilters,
    this.pickControllers = const {},
    this.onFiltersReset,
    this.extraFabActions = const [],
    this.onViewHistory,
  });

  @override
  State<ResignationsListScreen> createState() => _ResignationsListScreenState();
}

class _ResignationsListScreenState extends State<ResignationsListScreen> {
  final _searchController = TextEditingController();
  final _reasonSearchController = TextEditingController();

  Timer? _searchDebounce;

  int? _selectedId;
  Object? _selectedScope;

  ResignationsProviderBase get _provider => widget.provider;

  @override
  void initState() {
    super.initState();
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
            'reason': _reasonSearchController,
          }),
        },
      );
      if (restored != null) {
        _provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          ...widget.pickControllers,
          'reason': _reasonSearchController,
        });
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
    _searchController.dispose();
    _reasonSearchController.dispose();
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

  void _openDetails(int resignationId) {
    if (MasterDetailLayout.isSplit(context)) {
      setState(() {
        _selectedId = resignationId;
        _selectedScope = widget.selectionScope?.call();
      });
      return;
    }
    AppRoutes.navigatorKey.currentState?.pushNamed(
      widget.detailsRoute,
      arguments: resignationId,
    );
  }

  Future<void> _openCreateModal() async {
    final createdId = await showAppSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (sheetContext) =>
          widget.createModalBuilder(sheetContext, widget.createResignation),
    );
    if (createdId == null || !mounted) return;
    _openDetails(createdId);
  }

  /// The details page refreshes the list itself after a change.
  void _onDetailsClosed(Object? _) => setState(() => _selectedId = null);

  int? get _selection =>
      _selectedScope == widget.selectionScope?.call() ? _selectedId : null;

  bool get _canCreate =>
      _provider.hasCreatePermission &&
      _provider.utilsStatus == DataUiStatus.loaded &&
      widget.canCreateNow;

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    final searchHint = widget.searchHint;
    final fab = _buildFab();
    return AppShell(
      currentRoute: widget.currentRoute,
      endDrawer: _buildFilters(),
      floatingActionButton: MasterDetailLayout.shellFab(context, fab),
      child: MasterDetailLayout<int>(
        selectedId: _selection,
        onClosed: _onDetailsClosed,
        listFloatingActionButton: fab,
        detailBuilder: widget.detailsBuilder,
        list: Builder(
          builder: (context) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: InfiniteScroll(
                list: provider.list,
                child: CustomScrollView(
                  key: PageStorageKey(widget.currentRoute),
                  slivers: [
                    CustomSliverAppBar(
                      floating: true,
                      pinned: true,
                      title: widget.title,
                      subtitle: widget.subtitle,
                      // With no search field there is nowhere to put the filter icon
                      // but the app bar.
                      actions: searchHint != null
                          ? null
                          : [
                              IconButton(
                                tooltip: widget.filtersTooltip,
                                onPressed: () =>
                                    Scaffold.of(context).openEndDrawer(),
                                icon: Badge(
                                  isLabelVisible:
                                      _provider.activeFilterCount > 0,
                                  label: Text('${_provider.activeFilterCount}'),
                                  child: const Icon(Icons.filter_alt_rounded),
                                ),
                              ),
                            ],
                      appBarBottomWidget: searchHint == null
                          ? null
                          : PreferredSize(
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
                                  hint: searchHint,
                                  prefixIcon: const Icon(Icons.search_rounded),
                                  suffix: _searchController.text.isNotEmpty
                                      ? IconButton(
                                          tooltip: 'Clear',
                                          onPressed: _clearSearch,
                                          icon: const Icon(Icons.close_rounded),
                                        )
                                      : null,
                                  suffixIcon: IconButton(
                                    tooltip: widget.filtersTooltip,
                                    onPressed: () =>
                                        Scaffold.of(context).openEndDrawer(),
                                    icon: Badge(
                                      isLabelVisible:
                                          _provider.activeFilterCount > 0,
                                      label: Text(
                                        '${_provider.activeFilterCount}',
                                      ),
                                      child: const Icon(
                                        Icons.filter_alt_rounded,
                                      ),
                                    ),
                                  ),
                                  onChanged: (value) =>
                                      _onSearchChanged(value ?? ''),
                                  maxLines: 1,
                                ),
                              ),
                            ),
                    ),
                    ..._buildBody(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget? _buildFab() {
    final provider = _provider;
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return null;
    }
    final canCreate = _canCreate;
    final actions = <ActionButton>[
      ...widget.extraFabActions,
      if (canCreate)
        ActionButton(
          onPressed: _openCreateModal,
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'New Resignation Request',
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
              SkeletonLoaderCard(height: 130),
              SkeletonLoaderCard(height: 130),
              SkeletonLoaderCard(height: 130),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          OffboardingMessageSliver(
            message:
                provider.listError ?? 'Failed to load resignation requests',
          ),
        ];
      case DataUiStatus.empty:
        return [
          OffboardingEmptySliver(
            filtered: provider.hasActiveFilters,
            icon: Icons.person_remove_alt_1_outlined,
            title: 'No Resignation Requests',
            emptyMessage: widget.emptyMessage,
            action: _canCreate
                ? ElevatedButton.icon(
                    onPressed: _openCreateModal,
                    icon: const Icon(Icons.add),
                    label: const Text('New Resignation Request'),
                  )
                : null,
          ),
        ];
      case DataUiStatus.loaded:
        final onViewHistory = widget.onViewHistory;
        final selected = _selection;
        return [
          SliverMainAxisGroup(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(0, 4, 0, 0),
                sliver: SliverList.builder(
                  itemCount: provider.items.length,
                  itemBuilder: (context, index) {
                    final resignation = provider.items[index];
                    return ResignationListCard(
                      resignation: resignation,
                      statusLabels: provider.statuses,
                      showEmployee: widget.showEmployee,
                      selected: resignation.id == selected,
                      onTap: () => _openDetails(resignation.id),
                      onViewHistory: onViewHistory == null
                          ? null
                          : () => onViewHistory(resignation),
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
                widget.onFiltersReset?.call();
                setState(_searchController.clear);
                _reasonSearchController.clear();
              },
              children: [
                ...?widget.leadingFilters?.call(width),
                if (widget.showReasonFilter)
                  EntityFilterDropdown<MapEntry<String, String>>(
                    isDense: true,
                    label: 'Reason',
                    icon: Icons.help_outline_rounded,
                    width: width,
                    defaultValue: 'All Reasons',
                    items: provider.reasons.entries.toList(),
                    displayText: (entry) => entry.value,
                    idOf: (entry) => entry.key,
                    selectedId: provider.selectedReason,
                    searchController: _reasonSearchController,
                    filterLocally: true,
                    onChanged: (id) => provider.selectReason(id as String?),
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
