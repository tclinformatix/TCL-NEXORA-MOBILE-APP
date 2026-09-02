import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/attendance_records_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/attendanceProviders/attendance_record_provider.dart';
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
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/attendance_action_modals.dart';
import 'modals/attendance_analytics_modal.dart';
import 'modals/company_export_modals.dart';
import 'modals/employee_report_modals.dart';
import 'utils/attendance_records_utils.dart';

class AttendanceRecordsScreen extends StatefulWidget {
  const AttendanceRecordsScreen({super.key});

  @override
  State<AttendanceRecordsScreen> createState() =>
      _AttendanceRecordsScreenState();
}

class _AttendanceRecordsScreenState extends State<AttendanceRecordsScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterLocationSearchController =
      TextEditingController();
  final TextEditingController _filterDepartmentSearchController =
      TextEditingController();
  final TextEditingController _filterDateController = TextEditingController();

  Timer? _searchDebounce;
  Timer? _filterLocationSearchDebounce;
  Timer? _filterDepartmentSearchDebounce;

  @override
  void initState() {
    super.initState();
    _filterLocationSearchController.addListener(_onFilterLocationSearchChanged);
    _filterDepartmentSearchController.addListener(
      _onFilterDepartmentSearchChanged,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AttendanceRecordProvider>();
      provider.resetDataAndState();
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
    _filterDateController.dispose();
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
        context.read<AttendanceRecordProvider>().searchFilterLocations(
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
        context.read<AttendanceRecordProvider>().searchFilterDepartments(
          _filterDepartmentSearchController.text,
        );
      },
    );
  }

  Future<void> _refresh() async {
    final provider = context.read<AttendanceRecordProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AttendanceRecordProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AttendanceRecordProvider>().clearSearch();
  }

  Future<void> _pickFilterDate(
    BuildContext context,
    AttendanceRecordProvider provider,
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
        baseEndpoint: ApiEndpoints.attendanceRecordsModelHistory,
        fallbackModelName: 'Attendance Record',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    int id,
    String employeeName,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AttendanceRecordProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Attendance Record History',
            moduleHeaderWidget: Text(
              provider.historyById?.moduleData?.employeeName ?? employeeName,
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

  void _openAnalyticsModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AttendanceAnalyticsModal(),
    );
  }

  Future<void> _openCompanyExportModal(
    BuildContext context,
    AttendanceRecordProvider provider,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;

    await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const CompanyExportReportModal(),
    );
  }

  Future<void> _openEmployeeReportModal(
    BuildContext context,
    AttendanceRecordListItemModel attendanceEmployee,
  ) async {
    await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          EmployeeReportTypeModal(attendanceEmployee: attendanceEmployee),
    );
  }

  Future<void> _openLockUnlockModal(
    BuildContext context,
    AttendanceRecordProvider provider, {
    required bool isLock,
  }) async {
    final company = provider.selectedCompany;
    if (company == null) return;

    final result = await showModalBottomSheet<Map<String, DateTime?>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => LockUnlockAttendanceModal(
        isLock: isLock,
        companyName: company.name,
        initialStartDate: provider.selectedDate,
        initialEndDate: provider.selectedDate,
      ),
    );

    if (result == null || !context.mounted) return;
    final start = result['start']!;
    final end = result['end']!;
    if (isLock) {
      await context.read<AttendanceRecordProvider>().lockAttendance(
        startDate: start,
        endDate: end,
      );
    } else {
      await context.read<AttendanceRecordProvider>().unlockAttendance(
        startDate: start,
        endDate: end,
      );
    }
  }

  Future<void> _openSyncBiotimeModal(
    BuildContext context,
    AttendanceRecordProvider provider,
  ) async {
    final company = provider.selectedCompany;
    if (company == null) return;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          SyncBiotimeModal(companyId: company.id, companyName: company.name),
    );

    if (result == null || !context.mounted) return;
    await context.read<AttendanceRecordProvider>().syncBiotime(
      startDate: result['start'] as DateTime,
      endDate: result['end'] as DateTime,
      locationId: result['locationId'] as int?,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceRecordProvider>();

    return AppShell(
      currentRoute: AppRoutes.attendanceRecords,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.records.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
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
                  title: 'Attendance Records',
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
                        onChanged: (v) => _onSearchChanged(v ?? ''),
                        maxLines: 1,
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'View Analytics',
                      onPressed: () => _openAnalyticsModal(context),
                      icon: const Icon(Icons.bar_chart_rounded),
                    ),
                    IconButton(
                      tooltip: 'Attendance Records Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                  ],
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
                        PermissionFeature.attendanceRecords,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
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
                              'Failed to load attendance records',
                        ),
                      ),
                    ),
                  ),
                ] else if (provider.listStatus == DataUiStatus.empty) ...[
                  _buildInfoBanner(provider),
                  _noItemsView(provider),
                ] else if (provider.listStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  _buildInfoBanner(provider),
                  _buildListView(context, provider),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget? _buildFab(BuildContext context, AttendanceRecordProvider provider) {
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

    if (provider.hasExportPermission || provider.hasExcelExportPermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openCompanyExportModal(context, provider),
          icon: Icons.file_download_outlined,
          color: Colors.lightBlue,
          tooltip: 'Export Reports',
        ),
      );
    }

    // Sync BioTime modifies attendance records, so it's gated on the
    // `update` permission — the API doc doesn't list a dedicated permission
    // for this action, and `update` is otherwise unused on this page.
    if (provider.hasUpdatePermission) {
      actions.add(
        ActionButton(
          onPressed: () => _openSyncBiotimeModal(context, provider),
          icon: Icons.sync_rounded,
          color: Colors.teal,
          tooltip: 'Sync BioTime',
        ),
      );
    }

    if (provider.hasLockUnlockPermission) {
      final isLocked = provider.isDateLocked;
      actions.add(
        ActionButton(
          onPressed: () =>
              _openLockUnlockModal(context, provider, isLock: !isLocked),
          icon: isLocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
          color: isLocked ? Colors.orange : AppTheme.dangerColor,
          tooltip: isLocked ? 'Unlock Attendance' : 'Lock Attendance',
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

    return ExpandableFab(distance: 160, children: actions);
  }

  Widget _buildInfoBanner(AttendanceRecordProvider provider) {
    final chips = <Widget>[];
    if (provider.weekday != null && provider.weekday!.isNotEmpty) {
      chips.add(GenericChip(label: provider.weekday!, color: Colors.blueGrey));
    }
    chips.add(
      GenericChip(
        label: provider.isDateLocked ? 'Locked' : 'Unlocked',
        color: provider.isDateLocked ? AppTheme.dangerColor : Colors.green,
      ),
    );
    if (provider.isHoliday) {
      final holidayName = provider.holidayName;
      chips.add(
        GenericChip(
          label: holidayName != null && holidayName.isNotEmpty
              ? 'Holiday: $holidayName'
              : 'Holiday',
          color: Colors.purple,
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      sliver: SliverToBoxAdapter(
        child: Wrap(spacing: 8, runSpacing: 4, children: chips),
      ),
    );
  }

  Widget _buildListView(
    BuildContext context,
    AttendanceRecordProvider provider,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64, top: 8),
      sliver: SliverList.builder(
        itemCount: provider.records.length,
        itemBuilder: (context, index) {
          final item = provider.records[index];
          return AttendanceRecordCard(
            item: item,
            statusChoices: provider.statusChoices,
            methodChoices: provider.methodChoices,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onViewHistory: () =>
                _openHistoryByIdModal(context, item.id, item.employeeName),
            hasExcelExportPermission: provider.hasExcelExportPermission,
            hasPdfExportPermission: provider.hasExportPermission,
            onOpenEmployeeReport: () => _openEmployeeReportModal(context, item),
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
        return Consumer<AttendanceRecordProvider>(
          builder: (context, provider, _) {
            _filterDateController.text = DateFormat(
              'dd/MM/yyyy',
            ).format(provider.selectedDate);

            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 5,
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
                CompanyFilterDropdown<AttendanceRecordsCompanyModel>(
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
                  },
                ),

                EntityFilterDropdown<AttendanceRecordsLocationModel>(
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

                EntityFilterDropdown<AttendanceRecordsDepartmentModel>(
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

  Widget _noItemsView(AttendanceRecordProvider provider) {
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedLocationId != null ||
        provider.selectedDepartmentId != null ||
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
                isFiltered ? 'No Results Found' : 'No Attendance Records Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No attendance records found for the selected date.',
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
            'No Company Selected.\nSelect a company from filters to load Attendance Records.',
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

// ── Attendance Record Card ──────────────────────────────────────────────────

class AttendanceRecordCard extends StatelessWidget {
  final AttendanceRecordListItemModel item;
  final Map<String, String> statusChoices;
  final Map<String, String> methodChoices;
  final bool hasAuditViewPermission;
  final VoidCallback? onViewHistory;
  final bool hasExcelExportPermission;
  final bool hasPdfExportPermission;
  final VoidCallback? onOpenEmployeeReport;

  const AttendanceRecordCard({
    super.key,
    required this.item,
    required this.statusChoices,
    required this.methodChoices,
    required this.hasAuditViewPermission,
    this.onViewHistory,
    required this.hasExcelExportPermission,
    required this.hasPdfExportPermission,
    this.onOpenEmployeeReport,
  });

  @override
  Widget build(BuildContext context) {
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;
    final canViewEmployeeReport =
        (hasExcelExportPermission || hasPdfExportPermission) &&
        onOpenEmployeeReport != null;

    final statusColorValue = statusColor(item.status);
    final statusLabel = statusChoices[item.status] ?? item.status;

    final entityLine = [
      item.employeeDepartment,
      item.designation,
      item.employeeLocation,
    ].where((e) => e != null && e.isNotEmpty).join(' • ');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          // spacing: 4,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              spacing: 2,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    if (item.leaveDetails != null &&
                                        item.leaveDetails!.appliedForLeave) ...[
                                      GenericChip(
                                        label: 'Applied for Leave',
                                        color: Colors.teal,
                                        fontSize: Theme.of(
                                          context,
                                        ).textTheme.labelLarge?.fontSize,
                                      ),
                                    ],
                                    if (item.regularizationDetails != null &&
                                        item
                                            .regularizationDetails!
                                            .appliedForRegularization) ...[
                                      GenericChip(
                                        label: 'Applied for Regularization',
                                        color: Colors.amber,
                                        fontSize: Theme.of(
                                          context,
                                        ).textTheme.labelLarge?.fontSize,
                                      ),
                                    ],
                                  ],
                                ),

                                Text(
                                  item.employeeName,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),

                                Text(
                                  'ID: ${item.employee}',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                              ],
                            ),
                          ),

                          SolidColorChip(
                            label: statusLabel,
                            color: statusColorValue,
                            fontSize: Theme.of(
                              context,
                            ).textTheme.labelLarge?.fontSize,
                          ),
                        ],
                      ),
                    ),
                  ),

                  PopupMenuButton(
                    itemBuilder: (context) => [
                      if (canViewHistory) ...[
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                      ],
                      if (canViewEmployeeReport) ...[
                        PopupMenuItem(
                          onTap: onOpenEmployeeReport,
                          child: const Text('Employee Reports'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            if (entityLine.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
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

            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.all(6),
              decoration: ShapeDecoration(
                color: Colors.blueGrey.withAlpha(40),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.only(right: 8),
                      decoration: const BoxDecoration(
                        border: Border(right: BorderSide(color: Colors.grey)),
                      ),
                      child: _CheckColumn(
                        label: 'Check In',
                        time: item.checkInTime,
                        location: item.checkInLocation,
                        method:
                            methodChoices[item.checkInMethod] ??
                            item.checkInMethod,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.only(left: 8),
                      child: _CheckColumn(
                        label: 'Check Out',
                        time: item.checkOutTime,
                        location: item.checkOutLocation,
                        method:
                            methodChoices[item.checkOutMethod] ??
                            item.checkOutMethod,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 4),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  GenericChip(
                    label: '${item.workhours} hr worked',
                    color: AppTheme.primaryColor,
                  ),
                  if ((double.tryParse(item.overtimeHours) ?? 0) > 0)
                    GenericChip(
                      label: '${item.overtimeHours}hr OT',
                      color: Colors.teal,
                    ),
                  if (item.lateMinutes > 0)
                    GenericChip(
                      label: '${item.lateMinutes}m Late',
                      color: Colors.orange,
                    ),
                  if (item.isLocked)
                    const GenericChip(
                      label: 'Locked',
                      color: AppTheme.dangerColor,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckColumn extends StatelessWidget {
  final String label;
  final DateTime? time;
  final String? location;
  final String? method;

  const _CheckColumn({
    required this.label,
    this.time,
    this.location,
    this.method,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        Text(
          time != null
              ? DateFormat('MMM dd, hh:mm a').format(time!.toLocal())
              : '-',
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (location != null && location!.isNotEmpty) ...[
              _iconEntry(
                context,
                icon: Icons.location_on,
                label: location!,
                textStyle: Theme.of(context).textTheme.labelLarge,
              ),
            ],
            if (method != null && method!.isNotEmpty) ...[
              _iconEntry(
                context,
                icon: Icons.lock,
                label: method!,
                textStyle: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _iconEntry(
    BuildContext context, {
    required IconData icon,
    required String label,
    TextStyle? textStyle,
  }) {
    final resolvedTextStyle =
        textStyle ?? Theme.of(context).textTheme.labelLarge;
    return RichText(
      text: TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Icon(icon, size: resolvedTextStyle!.fontSize! - 1),
            ),
          ),
          TextSpan(text: label, style: resolvedTextStyle),
        ],
      ),
    );
  }
}
