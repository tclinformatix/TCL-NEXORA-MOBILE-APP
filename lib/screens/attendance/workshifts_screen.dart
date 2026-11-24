import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/utils/input_formatting.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/workshifts_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/attendanceProviders/workshifts_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../../routes/app_navigation.dart';

String _formatDate(DateTime? dt) {
  if (dt == null) return 'N/A';
  return DateFormat('MMM dd, yyyy').format(dt.toLocal());
}

String _formatTimeDisplay(String rawTime) {
  final parts = rawTime.split(':');
  if (parts.length < 2) return rawTime;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return rawTime;

  final period = hour >= 12 ? 'PM' : 'AM';
  final hour12 = hour % 12 == 0 ? 12 : hour % 12;
  final h = hour12.toString().padLeft(2, '0');
  final m = minute.toString().padLeft(2, '0');
  return '$h:$m $period';
}

String _nameWithCode(String name, String? code) {
  if (code == null || code.isEmpty) return name;
  return '$name ($code)';
}

class WorkshiftsScreen extends StatefulWidget {
  const WorkshiftsScreen({super.key});

  @override
  State<WorkshiftsScreen> createState() => _WorkshiftsScreenState();
}

class _WorkshiftsScreenState extends State<WorkshiftsScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterLocationSearchController =
      TextEditingController();
  final TextEditingController _filterDepartmentSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _filterLocationSearchDebounce;
  Timer? _filterDepartmentSearchDebounce;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged hook of its own (its
    // TextEditingController is only used internally for dropdown_button2's
    // client-side filtering of whatever page is already loaded) — listening
    // on the controller directly is what drives the actual server-side
    // `location_search`/`department_search` requests.
    _filterLocationSearchController.addListener(_onFilterLocationSearchChanged);
    _filterDepartmentSearchController.addListener(
      _onFilterDepartmentSearchChanged,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<WorkshiftsProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'location': _filterLocationSearchController,
            'department': _filterDepartmentSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'location': _filterLocationSearchController,
          'department': _filterDepartmentSearchController,
        });
        setState(() {});
      }
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterLocationSearchController.dispose();
    _filterDepartmentSearchController.dispose();
    _searchDebounce?.cancel();
    _filterLocationSearchDebounce?.cancel();
    _filterDepartmentSearchDebounce?.cancel();
    super.dispose();
  }

  void _onFilterLocationSearchChanged() {
    _filterLocationSearchDebounce?.cancel();
    _filterLocationSearchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (!mounted) return;
        context.read<WorkshiftsProvider>().searchFilterLocations(
          _filterLocationSearchController.text,
        );
      },
    );
  }

  void _onFilterDepartmentSearchChanged() {
    _filterDepartmentSearchDebounce?.cancel();
    _filterDepartmentSearchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (!mounted) return;
        context.read<WorkshiftsProvider>().searchFilterDepartments(
          _filterDepartmentSearchController.text,
        );
      },
    );
  }

  Future<void> _refresh() async {
    final provider = context.read<WorkshiftsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<WorkshiftsProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<WorkshiftsProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.attendanceWorkshiftsModelHistory,
        fallbackModelName: 'Workshift',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, int id) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<WorkshiftsProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Workshift History',
            moduleHeaderWidget: Text(
              provider.historyById?.moduleData?.name ?? 'Workshift',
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
    WorkshiftsProvider provider,
  ) async {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          WorkshiftFormModal(isEdit: false, defaultCompanyId: companyId),
    );

    if (result == null || !context.mounted) return;
    await context.read<WorkshiftsProvider>().createWorkshift(result);
  }

  Future<void> _openEditModal(
    BuildContext context,
    WorkshiftListItemModel item,
  ) async {
    final provider = context.read<WorkshiftsProvider>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => WorkshiftFormModal(
        isEdit: true,
        workshiftId: item.id,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updateWorkshift(item.id, result);
  }

  void _confirmDelete(BuildContext context, WorkshiftListItemModel item) {
    final provider = context.read<WorkshiftsProvider>();
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Workshift',
        subtitle: 'Are you sure you want to delete this workshift?',
        content: Text(
          item.name,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          await provider.deleteWorkshift(item.id);
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkshiftsProvider>();

    return AppShell(
      currentRoute: AppRoutes.attendanceWorkshifts,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.workshifts.isNotEmpty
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
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Workshifts',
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
                        hint: 'Search workshifts...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Workshift Filters',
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

                if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.workshifts,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 130),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          provider.utilsError ?? 'Failed to load filter data',
                        ),
                      ),
                    ),
                  ),
                ] else if (provider.selectedCompany == null) ...[
                  _noCompanySelectedView(),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          provider.listError ?? 'Failed to load workshifts',
                        ),
                      ),
                    ),
                  ),
                ] else if (provider.listStatus == DataUiStatus.empty) ...[
                  _noItemsView(provider),
                ] else if (provider.listStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  _buildListView(provider.workshifts, provider),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget? _buildFab(BuildContext context, WorkshiftsProvider provider) {
    if (!provider.hasViewPermission) return null;

    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;
    final canShowModelHistory = provider.hasAuditViewModelPermission;

    if (provider.listStatus == DataUiStatus.loading) return null;

    if (provider.workshifts.isNotEmpty &&
        provider.listStatus == DataUiStatus.loaded) {
      if (!canCreate && !canShowModelHistory) return null;
      return ExpandableFab(
        distance: 112,
        children: [
          if (canShowModelHistory)
            ActionButton(
              onPressed: () => _openModelHistoryModal(context),
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View Workshift History',
            ),
          if (canCreate)
            ActionButton(
              onPressed: () => _openCreateModal(context, provider),
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Workshift',
            ),
        ],
      );
    }

    if (canCreate) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: () => _openCreateModal(context, provider),
        tooltip: 'Create Workshift',
        child: const Icon(Icons.add_rounded),
      );
    }

    return null;
  }

  Widget _buildListView(
    List<WorkshiftListItemModel> items,
    WorkshiftsProvider provider,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => WorkshiftListCard(
          item: items[index],
          hasUpdatePermission: provider.hasUpdatePermission,
          hasDeletePermission: provider.hasDeletePermission,
          hasAuditViewPermission: provider.hasAuditViewPermission,
          onEdit: () => _openEditModal(context, items[index]),
          onDelete: () => _confirmDelete(context, items[index]),
          onViewHistory: () => _openHistoryByIdModal(context, items[index].id),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<WorkshiftsProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 3,
              onReset: () {
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterLocationSearchController.clear();
                  _filterDepartmentSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<WorkshiftsUtilsCompanyModel>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _filterCompanySearchController.clear();
                    _filterLocationSearchController.clear();
                    _filterDepartmentSearchController.clear();
                  },
                ),

                EntityFilterDropdown<WorkshiftLocationModel>(
                  isDense: true,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                  width: filterWidth,
                  defaultValue: 'All Locations',
                  items: provider.filterLocations,
                  displayText: (l) => _nameWithCode(l.name, l.locationCode),
                  idOf: (l) => l.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _filterLocationSearchController,
                  hasMore: provider.filterLocationsHasMore,
                  isLoadingMore: provider.filterLocationsLoadingMore,
                  onLoadMore: provider.loadMoreFilterLocations,
                  onChanged: (id) {
                    provider.selectLocation(id as int?);
                    _filterLocationSearchController.clear();
                  },
                ),

                EntityFilterDropdown<WorkshiftDepartmentModel>(
                  isDense: true,
                  label: 'Department',
                  icon: Icons.groups_2_outlined,
                  width: filterWidth,
                  defaultValue: 'All Departments',
                  items: provider.filterDepartments,
                  displayText: (d) => _nameWithCode(d.name, d.departmentCode),
                  idOf: (d) => d.id,
                  selectedId: provider.selectedDepartmentId,
                  searchController: _filterDepartmentSearchController,
                  hasMore: provider.filterDepartmentsHasMore,
                  isLoadingMore: provider.filterDepartmentsLoadingMore,
                  onLoadMore: provider.loadMoreFilterDepartments,
                  onChanged: (id) {
                    provider.selectDepartment(id as int?);
                    _filterDepartmentSearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _noItemsView(WorkshiftsProvider provider) {
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedLocationId != null ||
        provider.selectedDepartmentId != null;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered ? Icons.search_off_rounded : Icons.schedule_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Workshifts Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No workshifts found. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered &&
                  provider.hasCreatePermission &&
                  provider.selectedCompany != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Workshift'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect a company from filters to load Workshifts.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

// ── Workshift List Card ────────────────────────────────────────────────────────

class WorkshiftListCard extends StatelessWidget {
  final WorkshiftListItemModel item;
  final bool hasUpdatePermission;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const WorkshiftListCard({
    super.key,
    required this.item,
    required this.hasUpdatePermission,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.onEdit,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final canEdit = hasUpdatePermission && onEdit != null;
    final canDelete = hasDeletePermission && onDelete != null;
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;

    return InkWell(
      onTap: () {
        AppRoutes.navigatorKey.currentState?.pushNamed(
          AppRoutes.attendanceWorkshiftDetails,
          arguments: item.id,
        );
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Text(
                      item.name,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SolidColorChip(
                          label:
                              '${_formatTimeDisplay(item.startTime)} - ${_formatTimeDisplay(item.endTime)}',
                          color: AppTheme.primaryColor,
                          fontSize: Theme.of(
                            context,
                          ).textTheme.labelMedium?.fontSize,
                        ),
                        if (item.createdAt != null)
                          GenericChip(
                            label: 'Created ${_formatDate(item.createdAt)}',
                            color: Colors.blueGrey,
                            fontSize: Theme.of(
                              context,
                            ).textTheme.labelMedium?.fontSize,
                          ),
                      ],
                    ),
                    _entityRow(
                      context,
                      icon: Icons.apartment_rounded,
                      label: 'Companies',
                      items: item.companies,
                    ),
                    _entityRow(
                      context,
                      icon: Icons.location_on_outlined,
                      label: 'Locations',
                      items: item.locations,
                    ),
                    _entityRow(
                      context,
                      icon: Icons.groups_2_outlined,
                      label: 'Departments',
                      items: item.departments,
                    ),
                  ],
                ),
              ),

              PopupMenuButton(
                itemBuilder: (context) => [
                  if (canEdit)
                    PopupMenuItem(onTap: onEdit, child: const Text('Edit')),
                  if (canDelete)
                    PopupMenuItem(
                      onTap: () => onDelete?.call(),
                      child: const Text('Delete'),
                    ),
                  if (canViewHistory)
                    PopupMenuItem(
                      onTap: onViewHistory,
                      child: const Text('View History'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _entityRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required List<WorkshiftEntityRefModel> items,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 14,
          color: Theme.of(context).textTheme.labelLarge?.color,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            items.map((e) => e.name).join(', '),
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
      ],
    );
  }
}

// ── Workshift Form Modal ──────────────────────────────────────────────────────

class WorkshiftFormModal extends StatefulWidget {
  final bool isEdit;
  final int? workshiftId;
  final int? defaultCompanyId;

  const WorkshiftFormModal({
    super.key,
    required this.isEdit,
    this.workshiftId,
    this.defaultCompanyId,
  });

  @override
  State<WorkshiftFormModal> createState() => _WorkshiftFormModalState();
}

class _WorkshiftFormModalState extends State<WorkshiftFormModal> {
  final _nameController = TextEditingController();
  final _breakDurationController = TextEditingController(text: '60');
  final _gracePeriodController = TextEditingController(text: '15');
  final _repeatLateScheduleController = TextEditingController(text: '0');
  final _startTimeController = TextEditingController();
  final _endTimeController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  final _departmentSearchController = TextEditingController();

  Timer? _locationSearchDebounce;
  Timer? _departmentSearchDebounce;

  late bool _loadingDetail;
  String? _detailError;

  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedDepartmentId;
  bool _flexibleHours = false;
  bool _isNightShift = false;
  // Not surfaced in the UI, per instruction — always false for new
  // workshifts, but preserved as-is when editing an existing one that
  // already has it set (so editing unrelated fields doesn't silently flip
  // it back to false).
  bool _is24HourShift = false;

  // The currently-assigned company/location/department, captured from the
  // detail response's `*_details` arrays when editing. The form's own
  // company/location/department option lists are paginated and may not
  // include these on their first-loaded page (e.g. if the current selection
  // is on page 2), so they're merged into the dropdown's `items` in
  // `_buildFormBody` to guarantee the current selection always resolves to
  // a name instead of silently falling back to "Select...".
  WorkshiftsUtilsCompanyModel? _editCompanyRef;
  WorkshiftLocationModel? _editLocationRef;
  WorkshiftDepartmentModel? _editDepartmentRef;

  @override
  void initState() {
    super.initState();
    // Edit mode always needs the detail fetch before the form has real
    // values to show, so start in the loading state to avoid a flash of
    // empty/default fields before `_loadInitialData` sets it properly.
    _loadingDetail = widget.isEdit;
    if (!widget.isEdit) {
      _selectedCompanyId = widget.defaultCompanyId;
    }

    // See the matching comment in _WorkshiftsScreenState.initState —
    // SearchableDropdown's search box has no onChanged of its own, so the
    // actual server-side search request is driven by listening on the
    // controller directly.
    _locationSearchController.addListener(_onLocationSearchChanged);
    _departmentSearchController.addListener(_onDepartmentSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  void _onLocationSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _locationSearchDebounce?.cancel();
    _locationSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<WorkshiftsProvider>().searchFormLocations(
        companyId: companyId,
        query: _locationSearchController.text,
      );
    });
  }

  void _onDepartmentSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _departmentSearchDebounce?.cancel();
    _departmentSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<WorkshiftsProvider>().searchFormDepartments(
        companyId: companyId,
        locationId: _selectedLocationId,
        query: _departmentSearchController.text,
      );
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _breakDurationController.dispose();
    _gracePeriodController.dispose();
    _repeatLateScheduleController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _departmentSearchController.dispose();
    _locationSearchDebounce?.cancel();
    _departmentSearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final provider = context.read<WorkshiftsProvider>();

    if (widget.isEdit && widget.workshiftId != null) {
      if (!mounted) return;
      setState(() => _loadingDetail = true);
      try {
        final detail = await provider.fetchWorkshiftDetail(widget.workshiftId!);
        if (!mounted) return;
        _applyDetail(detail);
        setState(() => _loadingDetail = false);
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _loadingDetail = false;
          _detailError = 'Failed to load workshift details. Please try again.';
        });
        return;
      }
    }

    final companyId = _selectedCompanyId;
    if (companyId != null) {
      await provider.loadFormEntities(
        companyId: companyId,
        locationId: _selectedLocationId,
      );
    }
  }

  void _applyDetail(WorkshiftDetailModel d) {
    _nameController.text = d.name;
    _breakDurationController.text = d.breakDurationMinutes.toString();
    _gracePeriodController.text = d.gracePeriodMinutes.toString();
    _repeatLateScheduleController.text = d.repeatLateSchedule.toString();
    _startTime = _parseTimeOfDay(d.startTime);
    _endTime = _parseTimeOfDay(d.endTime);
    _startTimeController.text = _formatTimeOfDayDisplay(_startTime);
    _endTimeController.text = _formatTimeOfDayDisplay(_endTime);
    _selectedCompanyId = d.companyIds.firstOrNull;
    _selectedLocationId = d.locationIds.firstOrNull;
    _selectedDepartmentId = d.departmentIds.firstOrNull;
    _flexibleHours = d.flexibleHours;
    _isNightShift = d.isNightShift;
    _is24HourShift = d.is24HourShift;

    final companyRef = d.companies.firstOrNull;
    if (companyRef != null) {
      _editCompanyRef = WorkshiftsUtilsCompanyModel(
        id: companyRef.id,
        name: companyRef.name,
      );
    }
    final locationRef = d.locations.firstOrNull;
    if (locationRef != null) {
      _editLocationRef = WorkshiftLocationModel(
        id: locationRef.id,
        name: locationRef.name,
      );
    }
    final departmentRef = d.departments.firstOrNull;
    if (departmentRef != null) {
      _editDepartmentRef = WorkshiftDepartmentModel(
        id: departmentRef.id,
        name: departmentRef.name,
      );
    }
  }

  TimeOfDay? _parseTimeOfDay(String value) {
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  String _formatTimeOfDayDisplay(TimeOfDay? t) {
    if (t == null) return '';
    final hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final h = hour12.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  String _formatTimeOfDayForApi(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m:00';
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime ?? TimeOfDay.now(),
    );
    if (picked == null) return;
    setState(() {
      _startTime = picked;
      _startTimeController.text = _formatTimeOfDayDisplay(picked);
    });
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime ?? TimeOfDay.now(),
    );
    if (picked == null) return;
    setState(() {
      _endTime = picked;
      _endTimeController.text = _formatTimeOfDayDisplay(picked);
    });
  }

  Future<void> _onCompanyChanged(int? id) async {
    if (id == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = id;
      _selectedLocationId = null;
      _selectedDepartmentId = null;
      _editLocationRef = null;
      _editDepartmentRef = null;
    });
    _companySearchController.clear();
    _locationSearchController.clear();
    _departmentSearchController.clear();
    if (id != null) {
      await context.read<WorkshiftsProvider>().loadFormEntities(companyId: id);
    }
  }

  Future<void> _onLocationChanged(int? id) async {
    if (id == _selectedLocationId) return;
    setState(() {
      _selectedLocationId = id;
      _selectedDepartmentId = null;
      _editDepartmentRef = null;
    });
    _departmentSearchController.clear();
    final companyId = _selectedCompanyId;
    if (companyId != null) {
      await context.read<WorkshiftsProvider>().loadFormDepartments(
        companyId: companyId,
        locationId: id,
      );
    }
  }

  void _onDepartmentChanged(int? id) {
    setState(() => _selectedDepartmentId = id);
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'company': [_selectedCompanyId],
      'department': [_selectedDepartmentId],
      'location': [_selectedLocationId],
      'name': _nameController.text.trim(),
      'start_time': _formatTimeOfDayForApi(_startTime!),
      'end_time': _formatTimeOfDayForApi(_endTime!),
      'break_duration_minutes':
          int.tryParse(_breakDurationController.text.trim()) ?? 0,
      'flexible_hours': _flexibleHours,
      'grace_period_minutes':
          int.tryParse(_gracePeriodController.text.trim()) ?? 0,
      'is_night_shift': _isNightShift,
      'repeat_late_schedule':
          int.tryParse(_repeatLateScheduleController.text.trim()) ?? 0,
      'is_24_hour_shift': _is24HourShift,
    };
  }

  void _submit() {
    if (_nameController.text.trim().isEmpty) {
      CustomToast.showToast(
        'Please enter a workshift name',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedCompanyId == null) {
      CustomToast.showToast('Please select a company', type: ToastType.warning);
      return;
    }
    if (_selectedLocationId == null) {
      CustomToast.showToast(
        'Please select a location',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedDepartmentId == null) {
      CustomToast.showToast(
        'Please select a department',
        type: ToastType.warning,
      );
      return;
    }
    if (_startTime == null) {
      CustomToast.showToast(
        'Please select a start time',
        type: ToastType.warning,
      );
      return;
    }
    if (_endTime == null) {
      CustomToast.showToast(
        'Please select an end time',
        type: ToastType.warning,
      );
      return;
    }

    Navigator.pop(context, _buildPayload());
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: widget.isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit ? 'Edit Workshift' : 'Create Workshift',
              onClose: () => Navigator.pop(context),
            ),

            if (_loadingDetail) ...[
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                ),
              ),
            ] else if (_detailError != null) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      Text(_detailError!, textAlign: TextAlign.center),
                      ElevatedButton(
                        onPressed: () {
                          setState(() => _detailError = null);
                          _loadInitialData();
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              _buildFormBody(context),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<WorkshiftsProvider>();

    // The form's option lists are paginated and may not include the
    // currently-assigned company/location/department on their first-loaded
    // page when editing — merge in the known-correct ref captured from the
    // detail response so the dropdown never silently loses the selection's
    // display name.
    final companyItems = List<WorkshiftsUtilsCompanyModel>.from(
      provider.filterCompanies,
    );
    final companyRef = _editCompanyRef;
    if (companyRef != null && !companyItems.any((c) => c.id == companyRef.id)) {
      companyItems.insert(0, companyRef);
    }

    final locationItems = List<WorkshiftLocationModel>.from(
      provider.formLocations,
    );
    final locationRef = _editLocationRef;
    if (locationRef != null &&
        !locationItems.any((l) => l.id == locationRef.id)) {
      locationItems.insert(0, locationRef);
    }

    final departmentItems = List<WorkshiftDepartmentModel>.from(
      provider.formDepartments,
    );
    final departmentRef = _editDepartmentRef;
    if (departmentRef != null &&
        !departmentItems.any((d) => d.id == departmentRef.id)) {
      departmentItems.insert(0, departmentRef);
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          CustomTextFormField(
            isRequired: true,
            controller: _nameController,
            label: 'Workshift Name',
            hint: 'e.g. Day Shift',
          ),
          const SizedBox(height: 16),

          CompanyFilterDropdown<WorkshiftsUtilsCompanyModel>(
            isRequired: true,
            items: companyItems,
            displayText: (c) => c.name,
            idOf: (c) => c.id,
            selectedId: _selectedCompanyId,
            searchController: _companySearchController,
            onChanged: (id) => _onCompanyChanged(id as int?),
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<WorkshiftLocationModel>(
            isRequired: true,
            label: 'Location',
            icon: Icons.location_on_outlined,
            defaultValue: 'Select Location',
            enabled: _selectedCompanyId != null,
            items: locationItems,
            displayText: (l) => _nameWithCode(l.name, l.locationCode),
            idOf: (l) => l.id,
            selectedId: _selectedLocationId,
            searchController: _locationSearchController,
            isLoading: provider.formLocationsLoading,
            hasMore: provider.formLocationsHasMore,
            isLoadingMore: provider.formLocationsLoadingMore,
            onLoadMore: _selectedCompanyId == null
                ? null
                : () => provider.loadMoreFormLocations(
                    companyId: _selectedCompanyId!,
                  ),
            onChanged: (id) {
              _onLocationChanged(id as int?);
              _locationSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<WorkshiftDepartmentModel>(
            isRequired: true,
            label: 'Department',
            icon: Icons.groups_2_outlined,
            defaultValue: 'Select Department',
            enabled: _selectedCompanyId != null,
            items: departmentItems,
            displayText: (d) => _nameWithCode(d.name, d.departmentCode),
            idOf: (d) => d.id,
            selectedId: _selectedDepartmentId,
            searchController: _departmentSearchController,
            isLoading: provider.formDepartmentsLoading,
            hasMore: provider.formDepartmentsHasMore,
            isLoadingMore: provider.formDepartmentsLoadingMore,
            onLoadMore: _selectedCompanyId == null
                ? null
                : () => provider.loadMoreFormDepartments(
                    companyId: _selectedCompanyId!,
                    locationId: _selectedLocationId,
                  ),
            onChanged: (id) {
              _onDepartmentChanged(id as int?);
              _departmentSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          LayoutBuilder(
            builder: (context, constraints) {
              final startField = CustomTextFormField(
                isRequired: true,
                controller: _startTimeController,
                label: 'Start Time',
                hint: 'Select time',
                isReadOnly: true,
                suffixIcon: const Icon(Icons.access_time_rounded, size: 18),
                onTap: _pickStartTime,
              );
              final endField = CustomTextFormField(
                isRequired: true,
                controller: _endTimeController,
                label: 'End Time',
                hint: 'Select time',
                isReadOnly: true,
                suffixIcon: const Icon(Icons.access_time_rounded, size: 18),
                onTap: _pickEndTime,
              );

              if (constraints.maxWidth > 500) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: startField),
                    const SizedBox(width: 16),
                    Expanded(child: endField),
                  ],
                );
              }
              return Column(
                children: [startField, const SizedBox(height: 16), endField],
              );
            },
          ),
          const SizedBox(height: 16),

          LayoutBuilder(
            builder: (context, constraints) {
              final breakField = CustomTextFormField(
                controller: _breakDurationController,
                label: 'Break Duration (minutes)',
                hint: 'e.g. 60',
                textInputType: TextInputType.number,
              );
              final graceField = CustomTextFormField(
                controller: _gracePeriodController,
                label: 'Grace Period (minutes)',
                hint: 'e.g. 15',
                textInputType: TextInputType.number,
              );

              if (constraints.maxWidth > 500) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: breakField),
                    const SizedBox(width: 16),
                    Expanded(child: graceField),
                  ],
                );
              }
              return Column(
                children: [breakField, const SizedBox(height: 16), graceField],
              );
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _repeatLateScheduleController,
            label: 'Repeat Late Schedule (Count)',
            hint: 'e.g. 0',
            textInputType: TextInputType.number,
            inputFormatters: [InputFormatting.digitsOnly],
          ),
          const SizedBox(height: 16),

          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _flexibleHours,
            onChanged: (value) => setState(() => _flexibleHours = value),
            title: const Text('Flexible Hours'),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _isNightShift,
            onChanged: (value) => setState(() => _isNightShift = value),
            title: const Text('Night Shift'),
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _submit,
            icon: Icon(
              widget.isEdit
                  ? Icons.check_circle_outline_rounded
                  : Icons.save_rounded,
            ),
            label: Text(
              widget.isEdit ? 'Update Workshift' : 'Create Workshift',
            ),
          ),
        ],
      ),
    );
  }
}
