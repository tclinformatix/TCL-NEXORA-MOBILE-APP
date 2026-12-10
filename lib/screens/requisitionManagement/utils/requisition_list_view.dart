import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../modals/audit_history_by_id_modal.dart';
import '../../../modals/audit_history_modal.dart';
import '../../../models/permission_models.dart';
import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../models/requisitionManagement/requisition_utils_models.dart';
import '../../../providers/requisitionManagementProviders/approved_requisition_list_provider.dart';
import '../../../providers/requisitionManagementProviders/requisition_list_provider.dart';
import '../../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../../routes/app_navigation.dart';
import '../../../routes/app_routes.dart';
import '../../../services/api_service.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_endpoints.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/permission_registry.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/feature_filter_drawer.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/custom_sliver_app_bar.dart';
import '../../../widgets/general/no_permission.dart';
import '../../../widgets/general/pagination_navigation_widget.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../app_shell.dart';
import '../modals/requisition_action_modals.dart';
import '../modals/requisition_form_modal.dart';
import '../requisition_analytics_modal.dart';
import 'requisition_widgets.dart';

/// The body of both requisition list pages: [P] decides which one.
class RequisitionListView<P extends RequisitionListProvider>
    extends StatefulWidget {
  const RequisitionListView({super.key});

  @override
  State<RequisitionListView<P>> createState() => _RequisitionListViewState<P>();
}

class _RequisitionListViewState<P extends RequisitionListProvider>
    extends State<RequisitionListView<P>> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  late final DebouncedSearchController _projectSearch;
  late final DebouncedSearchController _creatorSearch;
  Timer? _searchDebounce;

  bool get _isApproved => P == ApprovedRequisitionListProvider;

  P get _provider => context.read<P>();

  @override
  void initState() {
    super.initState();
    _projectSearch = DebouncedSearchController(
      (query) => _provider.searchProjects(query),
    );
    _creatorSearch = DebouncedSearchController(
      (query) => _provider.searchEmployees(query),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = _provider;
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'project': _projectSearch,
            'creator': _creatorSearch,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'project': _projectSearch,
          'creator': _creatorSearch,
        });
        setState(() {});
      }
      await _load(provider);
    });
  }

  Future<void> _load(P provider, {bool force = false}) async {
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: force);
    if (!mounted) return;
    await provider.fetchRequisitions(page: force ? provider.currentPage : null);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _jumpController.dispose();
    _searchController.dispose();
    _projectSearch.dispose();
    _creatorSearch.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) _provider.handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    _provider.handleSearch('');
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetails(String id) => AppRoutes.navigatorKey.currentState
      ?.pushNamed(AppRoutes.requisitionDetails, arguments: id);

  void _openAnalytics() {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      requestFocus: false,
      enableDrag: false,
      scrollControlDisabledMaxHeightRatio: 0.6,
      builder: (_) => RequisitionAnalyticsModal(
        analyticsContext: _isApproved
            ? RequisitionAnalyticsContext.approvedList
            : RequisitionAnalyticsContext.list,
      ),
    );
  }

  void _openModelHistory() {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.requisitionModelHistory,
        fallbackModelName: 'Requisition',
        backend: BackendSource.erp,
      ),
    );
  }

  void _openHistory(RequisitionListItem requisition) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<P>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistory(requisition.id),
          title: 'Requisition History',
          moduleHeaderWidget: Text(
            requisition.requisitionNo,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.history,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  Future<void> _create() async {
    final provider = _provider;
    final companyId = provider.company?.id;
    if (companyId == null) return;
    final data = await showRequisitionSheet<Map<String, dynamic>>(
      context,
      RequisitionFormModal(
        repository: context.read<RequisitionRepository>(),
        priorities: provider.priorityMap,
        companyId: companyId,
      ),
    );
    if (data == null || !mounted) return;
    final id = await provider.createRequisition(data);
    // A new requisition has no lines yet: go straight to adding them.
    if (id != null && mounted) _openDetails(id);
  }

  Future<void> _confirmDelete(RequisitionListItem requisition) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Requisition',
        subtitle: 'Delete ${requisition.requisitionNo} and all its line items?',
        isIrreversible: true,
        onDelete: () => Navigator.pop(context, true),
      ),
    );
    if (confirmed == true && mounted) {
      await _provider.deleteRequisition(requisition.id);
    }
  }

  Future<void> _raiseForPo(RequisitionListItem requisition) async {
    final repository = context.read<RequisitionRepository>();
    final picked = await showRequisitionSheet<({List<String>? lineIds})>(
      context,
      RequisitionLinePickerModal(
        fetchLines: () async =>
            (await repository.fetchLines(requisition.id)).items,
      ),
    );
    if (picked == null || !mounted) return;
    final count = picked.lineIds?.length;
    final remarks = await showRaiseForPoDialog(
      context,
      subtitle: count == null
          ? 'Raise every item of ${requisition.requisitionNo} for a purchase order.'
          : 'Raise $count item(s) of ${requisition.requisitionNo} for a purchase order.',
    );
    if (remarks == null || !mounted) return;
    await _provider.raiseForPo(
      requisition.id,
      remarks,
      lineIds: picked.lineIds,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<P>();
    final title = _isApproved ? 'Approved Requisitions' : 'Requisitions';

    return AppShell(
      currentRoute: _isApproved
          ? AppRoutes.approvedRequisitionList
          : AppRoutes.requisitionList,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.requisitions.isNotEmpty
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
      floatingActionButton: _buildFab(provider),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: () => _load(provider, force: true),
          child: CustomScrollView(
            key: PageStorageKey(
              _isApproved ? 'approved_requisitions' : 'requisition_list',
            ),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: title,
                subtitle: provider.company?.companyName,
                actions: [
                  if (provider.hasViewPermission)
                    IconButton(
                      tooltip: 'Requisition Analytics',
                      onPressed: _openAnalytics,
                      icon: const Icon(Icons.analytics_outlined),
                    ),
                ],
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search by number, description, project...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null,
                      suffixIcon: IconButton(
                        tooltip: 'Requisition Filters',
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
                ),
              ),
              ..._buildBody(provider),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBody(P provider) {
    const skeleton = SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 6, itemHeight: 140),
    );

    bool waiting(DataUiStatus status) =>
        status == DataUiStatus.initial || status == DataUiStatus.loading;

    if (waiting(provider.permissionStatus)) return const [skeleton];
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              provider.viewFeature,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (waiting(provider.utilsStatus)) return const [skeleton];
    if (provider.utilsStatus == DataUiStatus.error) {
      return [_message(provider.utilsError ?? 'Failed to load filters')];
    }
    return switch (provider.listStatus) {
      DataUiStatus.initial || DataUiStatus.loading => const [skeleton],
      DataUiStatus.error => [
        _message(provider.listError ?? 'Failed to load requisitions'),
      ],
      DataUiStatus.empty => [
        _message(
          provider.hasActiveFilters
              ? 'No requisitions match these filters.'
              : _isApproved
              ? 'There are no approved requisitions yet.'
              : 'There are no requisitions yet.',
        ),
      ],
      _ => [
        SliverPadding(
          padding: const EdgeInsets.only(top: 4, bottom: 72),
          sliver: SliverList.builder(
            itemCount: provider.requisitions.length,
            itemBuilder: (context, index) {
              final requisition = provider.requisitions[index];
              return RequisitionCard(
                requisition: requisition,
                onTap: () => _openDetails(requisition.id),
                menu: _cardMenu(provider, requisition),
              );
            },
          ),
        ),
      ],
    };
  }

  Widget _message(String text) => SliverFillRemaining(
    hasScrollBody: false,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(text, textAlign: TextAlign.center),
      ),
    ),
  );

  Widget? _cardMenu(P provider, RequisitionListItem requisition) {
    final actions = <(IconData, String, VoidCallback)>[
      if (_isApproved &&
          provider.hasRaiseForPoPermission &&
          requisition.canRaiseForPo.can)
        (
          Icons.shopping_cart_checkout_rounded,
          'Raise for PO',
          () => _raiseForPo(requisition),
        ),
      if (provider.hasAuditViewPermission)
        (
          Icons.history_rounded,
          'View History',
          () => _openHistory(requisition),
        ),
      if (provider.hasDeletePermission && requisition.isDraft)
        (
          Icons.delete_outline_rounded,
          'Delete',
          () => _confirmDelete(requisition),
        ),
    ];
    if (actions.isEmpty) return null;

    return PopupMenuButton<VoidCallback>(
      tooltip: 'Requisition actions',
      icon: const Icon(Icons.more_vert_rounded, size: 20),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        for (final (icon, label, action) in actions)
          PopupMenuItem(
            value: action,
            child: Row(
              spacing: 12,
              children: [Icon(icon, size: 20), Text(label)],
            ),
          ),
      ],
    );
  }

  Widget? _buildFab(P provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final canCreate =
        !_isApproved &&
        provider.hasCreatePermission &&
        provider.company != null;
    return requisitionFab([
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View All Requisition History',
          onPressed: _openModelHistory,
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Requisition',
          onPressed: _create,
        ),
    ]);
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<P>(
          builder: (context, provider, _) => FeatureFilterDrawer(
            width: width,
            maxHeight: constraints.maxHeight,
            utilsStatus: provider.utilsStatus,
            utilsError: provider.utilsError,
            skeletonItemCount: 4,
            onReset: () {
              _searchDebounce?.cancel();
              provider.resetFilters();
              setState(() {
                _searchController.clear();
                _projectSearch.clear();
                _creatorSearch.clear();
              });
            },
            children: [
              EntityFilterDropdown<RequisitionProjectOption>(
                label: 'Project',
                icon: Icons.work_outline_rounded,
                isDense: true,
                width: width,
                defaultValue: 'All Projects',
                items: provider.projectOptions.items,
                displayText: (p) => '${p.label} (${p.id})',
                idOf: (p) => p.id,
                selectedId: provider.selectedProjectCode,
                searchController: _projectSearch,
                searchHint: 'Search projects',
                hasMore: provider.projectOptions.hasMore,
                isLoadingMore: provider.projectOptions.isLoadingMore,
                onLoadMore: provider.loadMoreProjects,
                onChanged: (id) => provider.selectProject(id as String?),
              ),
              if (!_isApproved)
                _choiceFilter(
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  allLabel: 'All Statuses',
                  width: width,
                  choices: provider.statusMap,
                  selected: provider.selectedStatus,
                  onChanged: provider.selectStatus,
                ),
              _choiceFilter(
                label: 'Priority',
                icon: Icons.priority_high_rounded,
                allLabel: 'All Priorities',
                width: width,
                choices: provider.priorityMap,
                selected: provider.selectedPriority,
                onChanged: provider.selectPriority,
              ),
              EntityFilterDropdown<RequisitionOption>(
                label: 'Created By',
                icon: Icons.person_outline_rounded,
                isDense: true,
                width: width,
                defaultValue: 'Anyone',
                items: provider.employeeOptions.items,
                displayText: (e) => e.label,
                idOf: (e) => e.id,
                selectedId: provider.selectedCreatedById,
                searchController: _creatorSearch,
                searchHint: 'Search employees',
                hasMore: provider.employeeOptions.hasMore,
                isLoadingMore: provider.employeeOptions.isLoadingMore,
                onLoadMore: provider.loadMoreEmployees,
                onChanged: (id) => provider.selectCreatedBy(id as String?),
              ),
              if (_isApproved) ...[
                CupertinoSlidingSegmentedControl<String>(
                  groupValue: switch (provider.selectedRaisedForPo) {
                    true => 'raised',
                    false => 'pending',
                    null => 'all',
                  },
                  children: const {
                    'all': Text('All'),
                    'raised': Text('Raised'),
                    'pending': Text('Not Raised'),
                  },
                  onValueChanged: (value) =>
                      provider.selectRaisedForPo(switch (value) {
                        'raised' => true,
                        'pending' => false,
                        _ => null,
                      }),
                ),
                RequisitionDateField(
                  label: 'Approved From',
                  isDense: true,
                  value: provider.approvalDateFrom,
                  onChanged: provider.selectApprovalDateFrom,
                ),
                RequisitionDateField(
                  label: 'Approved To',
                  isDense: true,
                  value: provider.approvalDateTo,
                  onChanged: provider.selectApprovalDateTo,
                ),
              ] else ...[
                RequisitionDateField(
                  label: 'Created From',
                  isDense: true,
                  value: provider.dateFrom,
                  onChanged: provider.selectDateFrom,
                ),
                RequisitionDateField(
                  label: 'Created To',
                  isDense: true,
                  value: provider.dateTo,
                  onChanged: provider.selectDateTo,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _choiceFilter({
    required String label,
    required IconData icon,
    required String allLabel,
    required double width,
    required Map<String, String> choices,
    required String? selected,
    required void Function(String?) onChanged,
  }) => EntityFilterDropdown<MapEntry<String, String>>(
    label: label,
    icon: icon,
    isDense: true,
    width: width,
    defaultValue: allLabel,
    items: choices.entries.toList(growable: false),
    displayText: (e) => e.value,
    idOf: (e) => e.key,
    selectedId: selected,
    onChanged: (id) => onChanged(id as String?),
  );
}
