import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/screens/attendance/widgets/misc_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/manual_attendance_models.dart';
import '../../models/permission_models.dart';
import '../../providers/attendanceProviders/manual_attendance_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/color_resolver.dart';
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
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../../modals/audit_history_modal.dart';
import 'modals/manual_attendance_bulk_update_modal.dart';
import 'modals/manual_attendance_bulk_upload_modal.dart';
import 'modals/manual_attendance_form_modal.dart';
import 'utils/attendance_records_utils.dart';
import '../../routes/app_navigation.dart';

class ManualAttendanceScreen extends StatefulWidget {
  const ManualAttendanceScreen({super.key});

  @override
  State<ManualAttendanceScreen> createState() => _ManualAttendanceScreenState();
}

class _ManualAttendanceScreenState extends State<ManualAttendanceScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterLocationSearchController =
      TextEditingController();
  final TextEditingController _filterDepartmentSearchController =
      TextEditingController();
  final TextEditingController _filterEmployeeSearchController =
      TextEditingController();
  final TextEditingController _filterDateController = TextEditingController();

  Timer? _searchDebounce;
  Timer? _filterLocationSearchDebounce;
  Timer? _filterDepartmentSearchDebounce;
  Timer? _filterEmployeeSearchDebounce;

  @override
  void initState() {
    super.initState();
    _filterLocationSearchController.addListener(_onFilterLocationSearchChanged);
    _filterDepartmentSearchController.addListener(
      _onFilterDepartmentSearchChanged,
    );
    _filterEmployeeSearchController.addListener(_onFilterEmployeeSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<ManualAttendanceProvider>();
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
            'employee': _filterEmployeeSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'location': _filterLocationSearchController,
          'department': _filterDepartmentSearchController,
          'employee': _filterEmployeeSearchController,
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
    _filterEmployeeSearchController.dispose();
    _filterDateController.dispose();
    _searchDebounce?.cancel();
    _filterLocationSearchDebounce?.cancel();
    _filterDepartmentSearchDebounce?.cancel();
    _filterEmployeeSearchDebounce?.cancel();
    super.dispose();
  }

  void _onFilterLocationSearchChanged() {
    _filterLocationSearchDebounce?.cancel();
    _filterLocationSearchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (!mounted) return;
        context.read<ManualAttendanceProvider>().searchFilterLocations(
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
        context.read<ManualAttendanceProvider>().searchFilterDepartments(
          _filterDepartmentSearchController.text,
        );
      },
    );
  }

  void _onFilterEmployeeSearchChanged() {
    _filterEmployeeSearchDebounce?.cancel();
    _filterEmployeeSearchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (!mounted) return;
        context.read<ManualAttendanceProvider>().searchFilterEmployees(
          _filterEmployeeSearchController.text,
        );
      },
    );
  }

  Future<void> _refresh() async {
    final provider = context.read<ManualAttendanceProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<ManualAttendanceProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<ManualAttendanceProvider>().clearSearch();
  }

  Future<void> _pickFilterDate(
    BuildContext context,
    ManualAttendanceProvider provider,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: provider.selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    await provider.selectDate(picked);
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.manualAttendanceModelHistory,
        fallbackModelName: 'Attendance Record',
        backend: BackendSource.hrm,
      ),
    );
  }

  Future<void> _openFormModal(
    BuildContext context, {
    ManualAttendanceListItemModel? item,
  }) async {
    final provider = context.read<ManualAttendanceProvider>();
    if (provider.selectedCompanyId == null) return;

    final isEdit = item != null && item.hasRecord;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          ManualAttendanceFormModal(isEdit: isEdit, item: item),
    );

    if (result == null || !context.mounted) return;
    if (isEdit) {
      await provider.updateAttendance(result);
    } else {
      await provider.createAttendance(result);
    }
  }

  void _openBulkUploadModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const ManualAttendanceBulkUploadModal(),
    );
  }

  void _openBulkUpdateModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const ManualAttendanceBulkUpdateModal(),
    );
  }

  /// Single "bulk operations" FAB entry — a small chooser between the two
  /// bulk flows (each gated on its own permission).
  void _openBulkOperationsChooser(
    BuildContext context,
    ManualAttendanceProvider provider,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bulk Operations'),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (provider.hasUpdatePermission)
              _bulkOptionTile(
                dialogContext,
                icon: Icons.edit_calendar_rounded,
                color: AppTheme.primaryColor,
                title: 'Bulk Update',
                subtitle: 'Modify existing attendance records',
                onTap: () {
                  Navigator.pop(dialogContext);
                  _openBulkUpdateModal(context);
                },
              ),
            if (provider.hasBulkUploadPermission)
              _bulkOptionTile(
                dialogContext,
                icon: Icons.upload_file_rounded,
                color: Colors.lightBlue,
                title: 'Bulk Upload',
                subtitle: 'Download Excel template and upload',
                onTap: () {
                  Navigator.pop(dialogContext);
                  _openBulkUploadModal(context);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _bulkOptionTile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: color.withAlpha(30),
        foregroundColor: color,
        child: Icon(icon),
      ),
      title: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(subtitle, style: Theme.of(context).textTheme.labelLarge),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ManualAttendanceProvider>();

    return AppShell(
      currentRoute: AppRoutes.attendanceManualAttendance,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.items.isNotEmpty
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
                  title: 'Manual Attendance',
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
                        hint: 'Search by employee name or ID...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Manual Attendance Filters',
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

                if (provider.permissionStatus == DataUiStatus.initial ||
                    provider.permissionStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ] else if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.manualAttendance,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 6, itemHeight: 140),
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
                          provider.listError ??
                              'Failed to load manual attendance',
                        ),
                      ),
                    ),
                  ),
                ] else if (provider.listStatus == DataUiStatus.empty) ...[
                  _noItemsView(provider),
                ] else if (provider.listStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  _buildListView(context, provider),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget? _buildFab(BuildContext context, ManualAttendanceProvider provider) {
    if (!provider.hasViewPermission || provider.selectedCompany == null) {
      return null;
    }
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = <ActionButton>[];

    if (provider.hasAuditViewModelPermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openModelHistoryModal(context),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      );
    }

    if (provider.hasUpdatePermission || provider.hasBulkUploadPermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openBulkOperationsChooser(context, provider),
          icon: Icons.dynamic_feed_rounded,
          color: Colors.lightBlue,
          tooltip: 'Bulk Operations',
        ),
      );
    }

    if (provider.hasCreatePermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openFormModal(context),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Add Manual Attendance',
        ),
      );
    }

    if (actions.isEmpty) return null;

    if (actions.length == 1) {
      final action = actions.first;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        backgroundColor: action.color,
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }

    return ExpandableFab(distance: 140, children: actions);
  }

  Widget _buildListView(
    BuildContext context,
    ManualAttendanceProvider provider,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64, top: 8),
      sliver: SliverList.builder(
        itemCount: provider.items.length,
        itemBuilder: (context, index) {
          final item = provider.items[index];
          return ManualAttendanceCard(
            item: item,
            statusChoices: provider.statusChoices,
            canEdit:
                provider.hasUpdatePermission || provider.hasCreatePermission,
            onEdit: () => _openFormModal(context, item: item),
          );
        },
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<ManualAttendanceProvider>(
          builder: (context, provider, _) {
            _filterDateController.text = DateFormat(
              'dd/MM/yyyy',
            ).format(provider.selectedDate);

            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 6,
              onReset: () {
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterLocationSearchController.clear();
                  _filterDepartmentSearchController.clear();
                  _filterEmployeeSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<ManualAttendanceCompanyModel>(
                  isDense: true,
                  isRequired: true,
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
                    _filterEmployeeSearchController.clear();
                  },
                ),

                EntityFilterDropdown<ManualAttendanceLocationModel>(
                  isDense: true,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                  width: filterWidth,
                  defaultValue: 'All Locations',
                  items: provider.filterLocations,
                  displayText: (l) => nameWithCode(l.name, l.locationCode),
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

                EntityFilterDropdown<ManualAttendanceDepartmentModel>(
                  isDense: true,
                  label: 'Department',
                  icon: Icons.groups_2_outlined,
                  width: filterWidth,
                  defaultValue: 'All Departments',
                  items: provider.filterDepartments,
                  displayText: (d) => nameWithCode(d.name, d.departmentCode),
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

                EntityFilterDropdown<ManualAttendanceEmployeeRefModel>(
                  isDense: true,
                  label: 'Employee',
                  icon: Icons.person_outline_rounded,
                  width: filterWidth,
                  defaultValue: 'All Employees',
                  items: provider.filterEmployees,
                  displayText: (e) => '${e.fullName} (${e.employeeId})',
                  idOf: (e) => e.employeeId,
                  selectedId: provider.selectedEmployeeId,
                  searchController: _filterEmployeeSearchController,
                  hasMore: provider.filterEmployeesHasMore,
                  isLoadingMore: provider.filterEmployeesLoadingMore,
                  onLoadMore: provider.loadMoreFilterEmployees,
                  onChanged: (id) {
                    provider.selectEmployee(id as String?);
                    _filterEmployeeSearchController.clear();
                  },
                ),

                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  width: filterWidth,
                  defaultValue: 'All Statuses',
                  items: provider.statusChoices.entries.toList(),
                  displayText: (e) => e.value,
                  idOf: (e) => e.key,
                  selectedId: provider.selectedStatus,
                  onChanged: (id) => provider.selectStatus(id as String?),
                ),

                SizedBox(
                  width: filterWidth,
                  child: CustomTextFormField(
                    controller: _filterDateController,
                    label: 'Date',
                    isRequired: true,
                    isReadOnly: true,
                    isDense: true,
                    hint: 'Select date',
                    suffixIcon: const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                    ),
                    onTap: () => _pickFilterDate(context, provider),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _noItemsView(ManualAttendanceProvider provider) {
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedLocationId != null ||
        provider.selectedDepartmentId != null ||
        provider.selectedEmployeeId != null ||
        provider.selectedStatus != null;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered
                    ? Icons.search_off_rounded
                    : Icons.event_busy_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Employees Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No employees found for the selected date.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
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
            'No Company Selected.\nSelect a company from filters to load Manual Attendance.',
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

// ── Manual Attendance Card ──────────────────────────────────────────────────

class ManualAttendanceCard extends StatelessWidget {
  final ManualAttendanceListItemModel item;
  final Map<String, String> statusChoices;
  final bool canEdit;
  final VoidCallback? onEdit;

  const ManualAttendanceCard({
    super.key,
    required this.item,
    required this.statusChoices,
    required this.canEdit,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final record = item.attendanceRecord;
    final entityLine = [
      item.department?.name,
      item.designation?.name,
    ].where((e) => e != null && e.isNotEmpty).join(' • ');

    final chipRow = [
      if (record != null) ...[
        GenericChip(
          label: '${record.workhours} hr worked',
          color: AppTheme.primaryColor,
        ),
        if ((double.tryParse(record.overtimeHours) ?? 0) > 0)
          GenericChip(
            label: '${record.overtimeHours} hr OT',
            color: Colors.teal,
          ),
        if (record.lateMinutes > 0)
          GenericChip(
            label: '${record.lateMinutes}m Late',
            color: Colors.orange,
          ),
        if (record.isRegularized)
          const GenericChip(label: 'Regularized', color: Colors.indigo),
        if (record.isLocked)
          const GenericChip(label: 'Locked', color: AppTheme.dangerColor),
      ] else ...[
        if (item.isHoliday)
          const GenericChip(label: 'Holiday', color: Colors.purple),
      ],
    ];

    return InkWell(
      onTap: canEdit ? onEdit : null,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, left: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          if (record != null) ...[
                            if (record.leave != null) ...[
                              DualLabelChip(
                                label1:
                                    statusChoices[record.status] ??
                                    record.status,
                                label1color:
                                    ColorResolver.attendanceStatusColor(
                                      record.status,
                                    ),
                                label1style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                label2: record.leave?.leaveTypeName,
                                label2color:
                                    ColorResolver.attendanceStatusColor(
                                      record.status,
                                    ).withAlpha(50),
                                label2style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(
                                      color:
                                          ColorResolver.attendanceStatusColor(
                                            record.status,
                                          ),
                                    ),
                              ),
                            ] else ...[
                              SolidColorChip(
                                label:
                                    statusChoices[record.status] ??
                                    record.status,
                                color: ColorResolver.attendanceStatusColor(
                                  record.status,
                                ),
                                fontSize: Theme.of(
                                  context,
                                ).textTheme.labelLarge?.fontSize,
                              ),
                            ],
                          ] else ...[
                            GenericChip(
                              label: 'No Record',
                              color: Colors.blueGrey,
                              fontSize: Theme.of(
                                context,
                              ).textTheme.labelLarge?.fontSize,
                            ),
                          ],
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              Text(
                                item.fullName,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              GenericChip(
                                label: 'ID: ${item.employeeId}',
                                color: Colors.grey,
                                fontSize: Theme.of(
                                  context,
                                ).textTheme.labelLarge?.fontSize,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (canEdit) ...[
                    PopupMenuButton<String>(
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          onTap: onEdit,
                          child: Text(record == null ? 'Add Record' : 'Edit'),
                        ),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(width: 12),
                  ],
                ],
              ),

              if (entityLine.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.badge_outlined,
                        size: 14,
                        color: Theme.of(context).textTheme.labelLarge?.color,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          entityLine,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 6),

              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                padding: const EdgeInsets.all(8),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: record != null
                    ? Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.only(right: 8),
                              decoration: const BoxDecoration(
                                border: Border(
                                  right: BorderSide(color: Colors.grey),
                                ),
                              ),
                              child: CheckColumn(
                                label: 'Check In',
                                time: record.checkInTime,
                                location: record.checkInLocation,
                                method: record.checkInMethod,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.only(left: 8),
                              child: CheckColumn(
                                label: 'Check Out',
                                time: record.checkOutTime,
                                location: record.checkOutLocation,
                                method: record.checkOutMethod,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Text(
                        'No attendance recorded for this date.',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
              ),

              if (chipRow.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 12, right: 12, top: 6),
                  child: Wrap(spacing: 8, runSpacing: 4, children: chipRow),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
